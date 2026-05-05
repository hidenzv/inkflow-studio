-- Migration: billing helper functions (hasPlanFeature, assert_studio_subscription_active, check_plan_limit, get_saas_overview, admin_set_studio_status)

-- Helper: check if studio has a plan feature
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

-- Function: get subscription status for UI (active|grace|blocked)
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

-- Function: assert subscription active for writes (throws on blocked)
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
    -- in this simple model, trial expired => require payment, treated as blocked
    RAISE EXCEPTION 'trial expired';
  END IF;
  IF s.grace_period_ends_at IS NOT NULL AND s.grace_period_ends_at < now_ts THEN
    RAISE EXCEPTION 'grace period expired';
  END IF;
  RETURN 'active';
END;
$$;

GRANT EXECUTE ON FUNCTION public.assert_studio_subscription_active(UUID) TO authenticated;

-- Function: check plan limits (artists, users, appointments)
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
  _res JSONB;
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
    RETURN jsonb_build_object('ok', _count < _plan.max_artists, 'limit', _plan.max_artists, 'current', _count);
  ELSIF _resource_type = 'users' THEN
    SELECT COUNT(1) INTO _count FROM public.studio_members WHERE studio_id = _studio_id AND status = 'active';
    RETURN jsonb_build_object('ok', _count < _plan.max_users, 'limit', _plan.max_users, 'current', _count);
  ELSIF _resource_type = 'appointments_month' THEN
    SELECT COUNT(1) INTO _count FROM public.appointments WHERE studio_id = _studio_id AND scheduled_start >= date_trunc('month', now()) AND scheduled_start < (date_trunc('month', now()) + interval '1 month');
    RETURN jsonb_build_object('ok', _count < _plan.max_appointments_month, 'limit', _plan.max_appointments_month, 'current', _count);
  ELSE
    RETURN jsonb_build_object('ok', true, 'limit', null, 'current', null);
  END IF;
END;
$$;

GRANT EXECUTE ON FUNCTION public.check_plan_limit(UUID, TEXT) TO authenticated;

-- Function: admin set studio status (block/unblock/suspend) - only super_admins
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

-- Function: get SaaS overview for super_admin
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
