-- Billing: tables, catalog seed, indexes (RLS in billing_policies)

CREATE TABLE IF NOT EXISTS public.subscription_plans (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  monthly_price NUMERIC(10,2) NOT NULL DEFAULT 0,
  yearly_price NUMERIC(10,2) NOT NULL DEFAULT 0,
  max_artists INT,
  max_users INT,
  max_appointments_month INT,
  features JSONB NOT NULL DEFAULT '{}'::jsonb,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_subscription_plans_active ON public.subscription_plans(active);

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
CREATE INDEX IF NOT EXISTS idx_studio_subscriptions_status ON public.studio_subscriptions(status);
CREATE INDEX IF NOT EXISTS idx_studio_subscriptions_trial_ends_at ON public.studio_subscriptions(trial_ends_at);
CREATE INDEX IF NOT EXISTS idx_studio_subscriptions_grace_period_ends_at ON public.studio_subscriptions(grace_period_ends_at);
CREATE INDEX IF NOT EXISTS idx_studio_subscriptions_studio_status ON public.studio_subscriptions(studio_id, status);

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
CREATE INDEX IF NOT EXISTS idx_billing_invoices_status ON public.billing_invoices(status);
CREATE INDEX IF NOT EXISTS idx_billing_invoices_due_date ON public.billing_invoices(due_date);
CREATE INDEX IF NOT EXISTS idx_billing_invoices_studio_status ON public.billing_invoices(studio_id, status);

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

INSERT INTO public.subscription_plans (name, monthly_price, yearly_price, max_artists, max_users, max_appointments_month, features, active)
SELECT 'Starter', 97.00, 970.00, 2, 3, 50, '{"basic_dashboard": true, "basic_clients": true, "basic_appointments": true}'::jsonb, TRUE
WHERE NOT EXISTS (SELECT 1 FROM public.subscription_plans WHERE name = 'Starter');

INSERT INTO public.subscription_plans (name, monthly_price, yearly_price, max_artists, max_users, max_appointments_month, features, active)
SELECT 'Professional', 197.00, 1970.00, 8, 10, 200, '{"finance_module": true, "notifications": true, "multiple_artists": true}'::jsonb, TRUE
WHERE NOT EXISTS (SELECT 1 FROM public.subscription_plans WHERE name = 'Professional');

INSERT INTO public.subscription_plans (name, monthly_price, yearly_price, max_artists, max_users, max_appointments_month, features, active)
SELECT 'Premium', 397.00, 3970.00, NULL, NULL, NULL, '{"all_features": true, "unlimited": true}'::jsonb, TRUE
WHERE NOT EXISTS (SELECT 1 FROM public.subscription_plans WHERE name = 'Premium');
