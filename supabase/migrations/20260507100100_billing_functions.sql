-- Billing: RPCs and helpers (SECURITY DEFINER). Depends on billing_schema.

DROP FUNCTION IF EXISTS public.create_studio_workspace_with_subscription(
  TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT
);

CREATE OR REPLACE FUNCTION public.has_plan_feature(_studio_id UUID, _feature_key TEXT)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  _plan_id UUID;
  _features JSONB;
BEGIN
  SELECT plan_id INTO _plan_id FROM public.studio_subscriptions WHERE studio_id = _studio_id ORDER BY started_at DESC LIMIT 1;
  IF _plan_id IS NULL THEN
    RETURN FALSE;
  END IF;
  SELECT features INTO _features FROM public.subscription_plans WHERE id = _plan_id AND active = TRUE;
  IF _features IS NULL THEN
    RETURN FALSE;
  END IF;
  RETURN (_features ->> _feature_key) IS NOT NULL OR (_features ? _feature_key);
END;
$$;

GRANT EXECUTE ON FUNCTION public.has_plan_feature(UUID, TEXT) TO authenticated;

CREATE OR REPLACE FUNCTION public.get_subscription_status(_studio_id UUID)
RETURNS TEXT
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  s RECORD;
  now_ts TIMESTAMPTZ := now();
BEGIN
  SELECT * INTO s FROM public.studio_subscriptions WHERE studio_id = _studio_id ORDER BY started_at DESC LIMIT 1;
  IF NOT FOUND THEN
    RETURN 'no_subscription';
  END IF;
  IF s.blocked_at IS NOT NULL THEN
    RETURN 'blocked';
  END IF;
  IF s.trial_ends_at IS NOT NULL AND s.trial_ends_at > now_ts THEN
    RETURN 'trialing';
  END IF;
  IF s.grace_period_ends_at IS NOT NULL AND s.grace_period_ends_at > now_ts THEN
    RETURN 'grace';
  END IF;
  RETURN 'active';
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_subscription_status(UUID) TO authenticated;

CREATE OR REPLACE FUNCTION public.assert_studio_subscription_active(_studio_id UUID)
RETURNS TEXT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  s RECORD;
  now_ts TIMESTAMPTZ := now();
BEGIN
  SELECT * INTO s FROM public.studio_subscriptions WHERE studio_id = _studio_id ORDER BY started_at DESC LIMIT 1;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'no active subscription';
  END IF;
  IF s.blocked_at IS NOT NULL THEN
    RAISE EXCEPTION 'studio subscription blocked';
  END IF;
  IF s.trial_ends_at IS NOT NULL AND s.trial_ends_at < now_ts THEN
    RAISE EXCEPTION 'trial expired';
  END IF;
  IF s.grace_period_ends_at IS NOT NULL AND s.grace_period_ends_at < now_ts THEN
    RAISE EXCEPTION 'grace period expired';
  END IF;
  RETURN 'active';
END;
$$;

GRANT EXECUTE ON FUNCTION public.assert_studio_subscription_active(UUID) TO authenticated;

CREATE OR REPLACE FUNCTION public.check_plan_limit(_studio_id UUID, _resource_type TEXT)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  _plan_id UUID;
  _plan RECORD;
  _count INT := 0;
BEGIN
  SELECT plan_id INTO _plan_id FROM public.studio_subscriptions WHERE studio_id = _studio_id ORDER BY started_at DESC LIMIT 1;
  IF _plan_id IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'no_subscription');
  END IF;
  SELECT * INTO _plan FROM public.subscription_plans WHERE id = _plan_id;
  IF _plan.id IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'plan_not_found');
  END IF;
  IF _resource_type = 'artists' THEN
    SELECT COUNT(1) INTO _count FROM public.studio_members WHERE studio_id = _studio_id AND role = 'artist' AND status = 'active';
    IF _plan.max_artists IS NULL THEN
      RETURN jsonb_build_object('ok', true, 'limit', NULL, 'current', _count);
    END IF;
    RETURN jsonb_build_object('ok', _count < _plan.max_artists, 'limit', _plan.max_artists, 'current', _count);
  ELSIF _resource_type = 'users' THEN
    SELECT COUNT(1) INTO _count FROM public.studio_members WHERE studio_id = _studio_id AND status = 'active';
    IF _plan.max_users IS NULL THEN
      RETURN jsonb_build_object('ok', true, 'limit', NULL, 'current', _count);
    END IF;
    RETURN jsonb_build_object('ok', _count < _plan.max_users, 'limit', _plan.max_users, 'current', _count);
  ELSIF _resource_type = 'appointments_month' THEN
    SELECT COUNT(1) INTO _count FROM public.appointments WHERE studio_id = _studio_id AND scheduled_start >= date_trunc('month', now()) AND scheduled_start < (date_trunc('month', now()) + interval '1 month');
    IF _plan.max_appointments_month IS NULL THEN
      RETURN jsonb_build_object('ok', true, 'limit', NULL, 'current', _count);
    END IF;
    RETURN jsonb_build_object('ok', _count < _plan.max_appointments_month, 'limit', _plan.max_appointments_month, 'current', _count);
  ELSE
    RETURN jsonb_build_object('ok', true, 'limit', NULL, 'current', NULL);
  END IF;
END;
$$;

GRANT EXECUTE ON FUNCTION public.check_plan_limit(UUID, TEXT) TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_set_studio_status(_studio_id UUID, _status public.studio_status)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT public.is_super_admin(auth.uid()) THEN
    RAISE EXCEPTION 'not authorized';
  END IF;
  UPDATE public.studios SET status = _status WHERE id = _studio_id;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.admin_set_studio_status(UUID, public.studio_status) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.admin_set_studio_status(UUID, public.studio_status) TO authenticated;

CREATE OR REPLACE FUNCTION public.get_saas_overview()
RETURNS TABLE(
  total_studios bigint,
  active_studios bigint,
  mrr numeric,
  arr numeric,
  total_active_users bigint,
  invoices_overdue bigint
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    (SELECT COUNT(1) FROM public.studios) AS total_studios,
    (SELECT COUNT(1) FROM public.studios WHERE status = 'active') AS active_studios,
    COALESCE((SELECT SUM(sp.monthly_price) FROM public.studio_subscriptions ss JOIN public.subscription_plans sp ON ss.plan_id = sp.id WHERE ss.status = 'active'), 0) AS mrr,
    COALESCE((SELECT SUM(sp.yearly_price) FROM public.studio_subscriptions ss JOIN public.subscription_plans sp ON ss.plan_id = sp.id WHERE ss.status = 'active'), 0) AS arr,
    (SELECT COUNT(1) FROM public.studio_members WHERE status = 'active') AS total_active_users,
    (SELECT COUNT(1) FROM public.billing_invoices WHERE status = 'overdue') AS invoices_overdue
;
$$;

REVOKE EXECUTE ON FUNCTION public.get_saas_overview() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_saas_overview() TO authenticated;

CREATE OR REPLACE FUNCTION public.record_billing_event(_studio_id UUID, _invoice_id UUID, _event_type TEXT, _gateway_name TEXT DEFAULT NULL, _payload JSONB DEFAULT NULL)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.billing_events(studio_id, invoice_id, event_type, gateway_name, payload)
  VALUES (_studio_id, _invoice_id, _event_type, _gateway_name, _payload);
END;
$$;

GRANT EXECUTE ON FUNCTION public.record_billing_event(UUID, UUID, TEXT, TEXT, JSONB) TO authenticated;

CREATE OR REPLACE FUNCTION public.create_invoice_manual(_studio_id UUID, _amount NUMERIC, _due_date DATE, _created_by UUID)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  _invoice_id UUID;
BEGIN
  IF NOT public.is_super_admin(auth.uid()) AND NOT public.is_studio_member(auth.uid(), _studio_id) THEN
    RAISE EXCEPTION 'not authorized to create invoice';
  END IF;
  INSERT INTO public.billing_invoices(studio_id, amount, due_date, status, created_by)
  VALUES (_studio_id, _amount, _due_date, 'pending', _created_by)
  RETURNING id INTO _invoice_id;

  PERFORM public.record_billing_event(_studio_id, _invoice_id, 'invoice_created', NULL, jsonb_build_object('amount', _amount, 'due_date', _due_date));

  RETURN _invoice_id;
END;
$$;

REVOKE ALL ON FUNCTION public.create_invoice_manual(UUID, NUMERIC, DATE, UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.create_invoice_manual(UUID, NUMERIC, DATE, UUID) TO authenticated;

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
