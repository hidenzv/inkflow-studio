-- Billing: RLS for billing tables (depends on billing_schema)

REVOKE ALL ON TABLE public.subscription_plans FROM anon;
REVOKE ALL ON TABLE public.studio_subscriptions FROM anon;
REVOKE ALL ON TABLE public.billing_invoices FROM anon;
REVOKE ALL ON TABLE public.billing_events FROM anon;

DROP POLICY IF EXISTS "subscription_plans_select_all" ON public.subscription_plans;
DROP POLICY IF EXISTS "subscription_plans_manage_super" ON public.subscription_plans;
DROP POLICY IF EXISTS "subscription_plans_select_authenticated" ON public.subscription_plans;

DROP POLICY IF EXISTS "studio_subscriptions_select_member_or_super" ON public.studio_subscriptions;
DROP POLICY IF EXISTS "studio_subscriptions_no_client_writes" ON public.studio_subscriptions;
DROP POLICY IF EXISTS "studio_subscriptions_super_admin_all" ON public.studio_subscriptions;
DROP POLICY IF EXISTS "studio_subscriptions_select_owner_or_super" ON public.studio_subscriptions;

DROP POLICY IF EXISTS "billing_invoices_select_member_or_super" ON public.billing_invoices;
DROP POLICY IF EXISTS "billing_invoices_no_client_writes" ON public.billing_invoices;
DROP POLICY IF EXISTS "billing_invoices_super_admin_all" ON public.billing_invoices;
DROP POLICY IF EXISTS "billing_invoices_select_owner_or_super" ON public.billing_invoices;

DROP POLICY IF EXISTS "billing_events_select_super_or_owner" ON public.billing_events;
DROP POLICY IF EXISTS "billing_events_select_member_or_super" ON public.billing_events;
DROP POLICY IF EXISTS "billing_events_no_client_writes" ON public.billing_events;
DROP POLICY IF EXISTS "billing_events_super_admin_all" ON public.billing_events;
DROP POLICY IF EXISTS "billing_events_select_owner_or_super" ON public.billing_events;

ALTER TABLE public.subscription_plans ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.studio_subscriptions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.billing_invoices ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.billing_events ENABLE ROW LEVEL SECURITY;

CREATE POLICY "subscription_plans_select_authenticated"
ON public.subscription_plans FOR SELECT
TO authenticated
USING (true);

CREATE POLICY "subscription_plans_manage_super"
ON public.subscription_plans FOR ALL
TO authenticated
USING (public.is_super_admin(auth.uid()))
WITH CHECK (public.is_super_admin(auth.uid()));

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

CREATE POLICY "billing_events_super_admin_all"
ON public.billing_events FOR ALL
TO authenticated
USING (public.is_super_admin(auth.uid()))
WITH CHECK (public.is_super_admin(auth.uid()));

CREATE POLICY "billing_events_select_owner_or_super"
ON public.billing_events FOR SELECT
TO authenticated
USING (
  public.is_super_admin(auth.uid())
  OR (
    studio_id IS NOT NULL
    AND public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner']::public.app_role[])
  )
);

CREATE POLICY "billing_events_no_client_writes"
ON public.billing_events FOR INSERT, UPDATE, DELETE
TO authenticated
WITH CHECK (false);
