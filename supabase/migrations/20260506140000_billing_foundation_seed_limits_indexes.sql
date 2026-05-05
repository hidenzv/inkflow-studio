-- Billing foundation: plan limits (incl. unlimited), seed prices, indexes, plan-limit helper

-- Allow NULL = unlimited on plan caps
ALTER TABLE public.subscription_plans
  ALTER COLUMN max_artists DROP NOT NULL,
  ALTER COLUMN max_users DROP NOT NULL,
  ALTER COLUMN max_appointments_month DROP NOT NULL;

-- Seed / refresh catalog (BRL monthly; yearly at 10× monthly)
UPDATE public.subscription_plans SET
  monthly_price = 97.00,
  yearly_price = 970.00,
  max_artists = 2,
  max_users = 3,
  max_appointments_month = 50,
  features = '{"basic_dashboard": true, "basic_clients": true, "basic_appointments": true}'::jsonb,
  active = TRUE
WHERE name = 'Starter';

UPDATE public.subscription_plans SET
  monthly_price = 197.00,
  yearly_price = 1970.00,
  max_artists = 8,
  max_users = 10,
  max_appointments_month = 200,
  features = '{"finance_module": true, "notifications": true, "multiple_artists": true}'::jsonb,
  active = TRUE
WHERE name = 'Professional';

UPDATE public.subscription_plans SET
  monthly_price = 397.00,
  yearly_price = 3970.00,
  max_artists = NULL,
  max_users = NULL,
  max_appointments_month = NULL,
  features = '{"all_features": true, "unlimited": true}'::jsonb,
  active = TRUE
WHERE name = 'Premium';

INSERT INTO public.subscription_plans (name, monthly_price, yearly_price, max_artists, max_users, max_appointments_month, features, active)
SELECT 'Starter', 97.00, 970.00, 2, 3, 50, '{"basic_dashboard": true, "basic_clients": true, "basic_appointments": true}'::jsonb, TRUE
WHERE NOT EXISTS (SELECT 1 FROM public.subscription_plans WHERE name = 'Starter');

INSERT INTO public.subscription_plans (name, monthly_price, yearly_price, max_artists, max_users, max_appointments_month, features, active)
SELECT 'Professional', 197.00, 1970.00, 8, 10, 200, '{"finance_module": true, "notifications": true, "multiple_artists": true}'::jsonb, TRUE
WHERE NOT EXISTS (SELECT 1 FROM public.subscription_plans WHERE name = 'Professional');

INSERT INTO public.subscription_plans (name, monthly_price, yearly_price, max_artists, max_users, max_appointments_month, features, active)
SELECT 'Premium', 397.00, 3970.00, NULL, NULL, NULL, '{"all_features": true, "unlimited": true}'::jsonb, TRUE
WHERE NOT EXISTS (SELECT 1 FROM public.subscription_plans WHERE name = 'Premium');

-- Indexes (studio_id already indexed in prior migration)
CREATE INDEX IF NOT EXISTS idx_studio_subscriptions_status ON public.studio_subscriptions(status);
CREATE INDEX IF NOT EXISTS idx_studio_subscriptions_trial_ends_at ON public.studio_subscriptions(trial_ends_at);
CREATE INDEX IF NOT EXISTS idx_studio_subscriptions_grace_period_ends_at ON public.studio_subscriptions(grace_period_ends_at);
CREATE INDEX IF NOT EXISTS idx_studio_subscriptions_studio_status ON public.studio_subscriptions(studio_id, status);

CREATE INDEX IF NOT EXISTS idx_billing_invoices_status ON public.billing_invoices(status);
CREATE INDEX IF NOT EXISTS idx_billing_invoices_due_date ON public.billing_invoices(due_date);
CREATE INDEX IF NOT EXISTS idx_billing_invoices_studio_status ON public.billing_invoices(studio_id, status);

-- Treat NULL plan caps as unlimited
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
