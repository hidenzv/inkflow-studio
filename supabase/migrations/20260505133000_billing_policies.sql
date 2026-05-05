-- Add stricter RLS policies for billing tables

-- subscription_plans: only super_admin can create/update/delete
CREATE POLICY "subscription_plans_manage_super" ON public.subscription_plans FOR ALL
TO authenticated
USING (public.is_super_admin(auth.uid()))
WITH CHECK (public.is_super_admin(auth.uid()));

-- studio_subscriptions: select allowed to members/super; inserts/updates/deletes only via server functions (deny client writes)
CREATE POLICY "studio_subscriptions_select_member_or_super" ON public.studio_subscriptions FOR SELECT TO authenticated
USING (public.is_super_admin(auth.uid()) OR public.is_studio_member(auth.uid(), studio_id));

CREATE POLICY "studio_subscriptions_no_client_writes" ON public.studio_subscriptions FOR INSERT, UPDATE, DELETE
TO authenticated
WITH CHECK (false);

-- billing_invoices: members and super can select; creating invoice allowed via RPC (deny direct client insert)
CREATE POLICY "billing_invoices_select_member_or_super" ON public.billing_invoices FOR SELECT TO authenticated
USING (public.is_super_admin(auth.uid()) OR public.is_studio_member(auth.uid(), studio_id));

CREATE POLICY "billing_invoices_no_client_writes" ON public.billing_invoices FOR INSERT, UPDATE, DELETE
TO authenticated
WITH CHECK (false);

-- billing_events: select limited; writes only via server functions
CREATE POLICY "billing_events_select_member_or_super" ON public.billing_events FOR SELECT TO authenticated
USING (public.is_super_admin(auth.uid()) OR (studio_id IS NOT NULL AND public.is_studio_member(auth.uid(), studio_id)));

CREATE POLICY "billing_events_no_client_writes" ON public.billing_events FOR INSERT, UPDATE, DELETE
TO authenticated
WITH CHECK (false);
