-- Billing RLS: super_admin full access; studio_owner read-only on tenant billing rows; no direct client writes.
-- create_studio_workspace: creates Starter trial subscription (14 days).

REVOKE ALL ON TABLE public.subscription_plans FROM anon;
REVOKE ALL ON TABLE public.studio_subscriptions FROM anon;
REVOKE ALL ON TABLE public.billing_invoices FROM anon;

DROP POLICY IF EXISTS "subscription_plans_select_all" ON public.subscription_plans;
DROP POLICY IF EXISTS "subscription_plans_manage_super" ON public.subscription_plans;

DROP POLICY IF EXISTS "studio_subscriptions_select_member_or_super" ON public.studio_subscriptions;
DROP POLICY IF EXISTS "studio_subscriptions_no_client_writes" ON public.studio_subscriptions;

DROP POLICY IF EXISTS "billing_invoices_select_member_or_super" ON public.billing_invoices;
DROP POLICY IF EXISTS "billing_invoices_no_client_writes" ON public.billing_invoices;

-- Plans: readable by any authenticated user (catalog); only super_admin may mutate
CREATE POLICY "subscription_plans_select_authenticated"
ON public.subscription_plans FOR SELECT
TO authenticated
USING (true);

CREATE POLICY "subscription_plans_manage_super"
ON public.subscription_plans FOR ALL
TO authenticated
USING (public.is_super_admin(auth.uid()))
WITH CHECK (public.is_super_admin(auth.uid()));

-- Subscriptions: super_admin all commands; studio_owner read own studio; no other writes via PostgREST
CREATE POLICY "studio_subscriptions_super_admin_all"
ON public.studio_subscriptions FOR ALL
TO authenticated
USING (public.is_super_admin(auth.uid()))
WITH CHECK (public.is_super_admin(auth.uid()));

CREATE POLICY "studio_subscriptions_select_owner_or_super"
ON public.studio_subscriptions FOR SELECT
TO authenticated
USING (
  public.is_super_admin(auth.uid())
  OR public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner']::public.app_role[])
);

CREATE POLICY "studio_subscriptions_no_client_writes"
ON public.studio_subscriptions FOR INSERT, UPDATE, DELETE
TO authenticated
WITH CHECK (false);

-- Invoices: same pattern
CREATE POLICY "billing_invoices_super_admin_all"
ON public.billing_invoices FOR ALL
TO authenticated
USING (public.is_super_admin(auth.uid()))
WITH CHECK (public.is_super_admin(auth.uid()));

CREATE POLICY "billing_invoices_select_owner_or_super"
ON public.billing_invoices FOR SELECT
TO authenticated
USING (
  public.is_super_admin(auth.uid())
  OR public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner']::public.app_role[])
);

CREATE POLICY "billing_invoices_no_client_writes"
ON public.billing_invoices FOR INSERT, UPDATE, DELETE
TO authenticated
WITH CHECK (false);

-- Core onboarding RPC: studio + settings + Starter trial subscription
CREATE OR REPLACE FUNCTION public.create_studio_workspace(
  _name TEXT,
  _slug TEXT,
  _cnpj TEXT DEFAULT NULL,
  _phone TEXT DEFAULT NULL,
  _email TEXT DEFAULT NULL,
  _address TEXT DEFAULT NULL,
  _city TEXT DEFAULT NULL,
  _state TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  _uid UUID := auth.uid();
  _studio_id UUID;
  _normalized_slug TEXT;
  _starter_plan_id UUID;
BEGIN
  IF _uid IS NULL THEN
    RAISE EXCEPTION 'not authenticated';
  END IF;

  IF _name IS NULL OR length(trim(_name)) < 2 THEN
    RAISE EXCEPTION 'invalid studio name';
  END IF;

  _normalized_slug := lower(regexp_replace(coalesce(_slug, _name), '[^a-zA-Z0-9]+', '-', 'g'));
  _normalized_slug := trim(both '-' from _normalized_slug);

  IF length(_normalized_slug) < 3 THEN
    RAISE EXCEPTION 'invalid slug';
  END IF;

  IF EXISTS (SELECT 1 FROM public.studios WHERE slug = _normalized_slug) THEN
    _normalized_slug := _normalized_slug || '-' || substr(gen_random_uuid()::text, 1, 6);
  END IF;

  INSERT INTO public.studios (name, slug, cnpj, phone, email, address, city, state, owner_id, status, plan)
  VALUES (trim(_name), _normalized_slug, _cnpj, _phone, _email, _address, _city, _state, _uid, 'trial', 'trial')
  RETURNING id INTO _studio_id;

  INSERT INTO public.studio_members (studio_id, user_id, role, status)
  VALUES (_studio_id, _uid, 'studio_owner', 'active');

  INSERT INTO public.studio_settings (studio_id)
  VALUES (_studio_id);

  SELECT id INTO _starter_plan_id FROM public.subscription_plans WHERE name = 'Starter' LIMIT 1;
  IF _starter_plan_id IS NULL THEN
    RAISE EXCEPTION 'starter plan not found';
  END IF;

  INSERT INTO public.studio_subscriptions (studio_id, plan_id, status, billing_cycle, started_at, trial_ends_at)
  VALUES (_studio_id, _starter_plan_id, 'trialing', 'monthly', now(), now() + interval '14 days');

  RETURN _studio_id;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.create_studio_workspace(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_studio_workspace(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) TO authenticated;

-- Wrapper stays single-path (trial is created inside create_studio_workspace)
CREATE OR REPLACE FUNCTION public.create_studio_workspace_with_subscription(
  _name TEXT,
  _slug TEXT,
  _cnpj TEXT DEFAULT NULL,
  _phone TEXT DEFAULT NULL,
  _email TEXT DEFAULT NULL,
  _address TEXT DEFAULT NULL,
  _city TEXT DEFAULT NULL,
  _state TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN public.create_studio_workspace(_name, _slug, _cnpj, _phone, _email, _address, _city, _state);
END;
$$;

REVOKE ALL ON FUNCTION public.create_studio_workspace_with_subscription(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.create_studio_workspace_with_subscription(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) TO authenticated;
