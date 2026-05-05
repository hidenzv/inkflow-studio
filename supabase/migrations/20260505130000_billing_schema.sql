-- Migration: billing schema for SaaS

-- subscription_plans
CREATE TABLE IF NOT EXISTS public.subscription_plans (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  monthly_price NUMERIC(10,2) NOT NULL DEFAULT 0,
  yearly_price NUMERIC(10,2) NOT NULL DEFAULT 0,
  max_artists INT NOT NULL DEFAULT 1,
  max_users INT NOT NULL DEFAULT 5,
  max_appointments_month INT NOT NULL DEFAULT 100,
  features JSONB NOT NULL DEFAULT '{}'::jsonb,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_subscription_plans_active ON public.subscription_plans(active);

ALTER TABLE public.subscription_plans ENABLE ROW LEVEL SECURITY;

CREATE POLICY "subscription_plans_select_all" ON public.subscription_plans FOR SELECT TO authenticated USING (true);

-- studio_subscriptions
CREATE TABLE IF NOT EXISTS public.studio_subscriptions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  studio_id UUID NOT NULL REFERENCES public.studios(id) ON DELETE CASCADE,
  plan_id UUID NOT NULL REFERENCES public.subscription_plans(id) ON DELETE RESTRICT,
  status TEXT NOT NULL DEFAULT 'active',
  billing_cycle TEXT NOT NULL DEFAULT 'monthly',
  started_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  expires_at TIMESTAMPTZ NULL,
  trial_ends_at TIMESTAMPTZ NULL,
  blocked_at TIMESTAMPTZ NULL,
  grace_period_ends_at TIMESTAMPTZ NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_studio_subscriptions_studio ON public.studio_subscriptions(studio_id);

ALTER TABLE public.studio_subscriptions ENABLE ROW LEVEL SECURITY;

CREATE POLICY "studio_subscriptions_select_member_or_super" ON public.studio_subscriptions FOR SELECT TO authenticated
USING (
  public.is_super_admin(auth.uid()) OR public.is_studio_member(auth.uid(), studio_id)
);

-- billing_invoices
CREATE TABLE IF NOT EXISTS public.billing_invoices (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  studio_id UUID NOT NULL REFERENCES public.studios(id) ON DELETE CASCADE,
  amount NUMERIC(12,2) NOT NULL,
  due_date DATE NOT NULL,
  paid_at TIMESTAMPTZ NULL,
  status TEXT NOT NULL DEFAULT 'pending',
  external_reference TEXT,
  created_by UUID REFERENCES auth.users(id),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_billing_invoices_studio ON public.billing_invoices(studio_id);

ALTER TABLE public.billing_invoices ENABLE ROW LEVEL SECURITY;

CREATE POLICY "billing_invoices_select_member_or_super" ON public.billing_invoices FOR SELECT TO authenticated
USING (
  public.is_super_admin(auth.uid()) OR public.is_studio_member(auth.uid(), studio_id)
);

-- billing_events
CREATE TABLE IF NOT EXISTS public.billing_events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  studio_id UUID NULL REFERENCES public.studios(id) ON DELETE CASCADE,
  invoice_id UUID NULL REFERENCES public.billing_invoices(id) ON DELETE SET NULL,
  event_type TEXT NOT NULL,
  gateway_name TEXT NULL,
  payload JSONB NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_billing_events_studio ON public.billing_events(studio_id);

ALTER TABLE public.billing_events ENABLE ROW LEVEL SECURITY;

CREATE POLICY "billing_events_select_super_or_owner" ON public.billing_events FOR SELECT TO authenticated
USING (
  public.is_super_admin(auth.uid()) OR (studio_id IS NOT NULL AND public.is_studio_member(auth.uid(), studio_id))
);

-- Populate default plans
INSERT INTO public.subscription_plans (id, name, monthly_price, yearly_price, max_artists, max_users, max_appointments_month, features, active)
SELECT gen_random_uuid(), 'Starter', 97.00, 997.00, 2, 5, 300, '{"basic_dashboard": true, "basic_clients": true, "basic_appointments": true}'::jsonb, true
WHERE NOT EXISTS (SELECT 1 FROM public.subscription_plans WHERE name = 'Starter');

INSERT INTO public.subscription_plans (id, name, monthly_price, yearly_price, max_artists, max_users, max_appointments_month, features, active)
SELECT gen_random_uuid(), 'Professional', 197.00, 1997.00, 5, 20, 2000, '{"finance_module": true, "notifications": true, "multiple_artists": true}'::jsonb, true
WHERE NOT EXISTS (SELECT 1 FROM public.subscription_plans WHERE name = 'Professional');

INSERT INTO public.subscription_plans (id, name, monthly_price, yearly_price, max_artists, max_users, max_appointments_month, features, active)
SELECT gen_random_uuid(), 'Premium', 397.00, 3997.00, 50, 200, 99999, '{"all_features": true, "white_label_ready": true, "advanced_reports": true, "future_marketing_module": true}'::jsonb, true
WHERE NOT EXISTS (SELECT 1 FROM public.subscription_plans WHERE name = 'Premium');
