-- ============ ENUMS ============
DO $$ BEGIN
  CREATE TYPE public.subscription_status AS ENUM ('trialing','active','past_due','canceled','expired');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE public.invoice_status AS ENUM ('draft','open','paid','overdue','void','refunded');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE public.invitation_status AS ENUM ('pending','accepted','revoked','expired');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

-- ============ PLANS ============
CREATE TABLE IF NOT EXISTS public.plans (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  code TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  description TEXT,
  price_cents INTEGER NOT NULL DEFAULT 0,
  currency TEXT NOT NULL DEFAULT 'BRL',
  interval TEXT NOT NULL DEFAULT 'month',
  max_artists INTEGER NOT NULL DEFAULT 1,
  max_users INTEGER NOT NULL DEFAULT 2,
  max_appointments_month INTEGER NOT NULL DEFAULT 50,
  features JSONB NOT NULL DEFAULT '[]'::jsonb,
  highlighted BOOLEAN NOT NULL DEFAULT false,
  sort_order INTEGER NOT NULL DEFAULT 0,
  active BOOLEAN NOT NULL DEFAULT true,
  external_price_id TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

GRANT SELECT ON public.plans TO anon;
GRANT SELECT ON public.plans TO authenticated;
GRANT ALL ON public.plans TO service_role;

ALTER TABLE public.plans ENABLE ROW LEVEL SECURITY;

CREATE POLICY plans_select_public ON public.plans
  FOR SELECT USING (active = true);

CREATE TRIGGER plans_updated_at BEFORE UPDATE ON public.plans
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

-- ============ SUBSCRIPTIONS ============
CREATE TABLE IF NOT EXISTS public.studio_subscriptions (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  studio_id UUID NOT NULL REFERENCES public.studios(id) ON DELETE CASCADE,
  plan_id UUID NOT NULL REFERENCES public.plans(id),
  status public.subscription_status NOT NULL DEFAULT 'trialing',
  trial_ends_at TIMESTAMPTZ,
  current_period_start TIMESTAMPTZ NOT NULL DEFAULT now(),
  current_period_end TIMESTAMPTZ,
  cancel_at_period_end BOOLEAN NOT NULL DEFAULT false,
  external_customer_id TEXT,
  external_subscription_id TEXT,
  started_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  canceled_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_subs_studio ON public.studio_subscriptions(studio_id);

GRANT SELECT, INSERT, UPDATE ON public.studio_subscriptions TO authenticated;
GRANT ALL ON public.studio_subscriptions TO service_role;

ALTER TABLE public.studio_subscriptions ENABLE ROW LEVEL SECURITY;

CREATE POLICY subs_select_members ON public.studio_subscriptions
  FOR SELECT TO authenticated
  USING (public.is_super_admin(auth.uid()) OR public.is_studio_member(auth.uid(), studio_id));

CREATE POLICY subs_insert_owner ON public.studio_subscriptions
  FOR INSERT TO authenticated
  WITH CHECK (public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin']::app_role[]));

CREATE POLICY subs_update_owner ON public.studio_subscriptions
  FOR UPDATE TO authenticated
  USING (public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin']::app_role[]))
  WITH CHECK (public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin']::app_role[]));

CREATE TRIGGER subs_updated_at BEFORE UPDATE ON public.studio_subscriptions
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

-- ============ INVOICES ============
CREATE TABLE IF NOT EXISTS public.billing_invoices (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  studio_id UUID NOT NULL REFERENCES public.studios(id) ON DELETE CASCADE,
  subscription_id UUID REFERENCES public.studio_subscriptions(id) ON DELETE SET NULL,
  amount_cents INTEGER NOT NULL DEFAULT 0,
  currency TEXT NOT NULL DEFAULT 'BRL',
  status public.invoice_status NOT NULL DEFAULT 'open',
  due_date DATE,
  paid_at TIMESTAMPTZ,
  hosted_invoice_url TEXT,
  external_invoice_id TEXT,
  description TEXT,
  created_by UUID,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_invoices_studio ON public.billing_invoices(studio_id);

GRANT SELECT ON public.billing_invoices TO authenticated;
GRANT ALL ON public.billing_invoices TO service_role;

ALTER TABLE public.billing_invoices ENABLE ROW LEVEL SECURITY;

CREATE POLICY invoices_select_members ON public.billing_invoices
  FOR SELECT TO authenticated
  USING (public.is_super_admin(auth.uid()) OR public.is_studio_member(auth.uid(), studio_id));

CREATE TRIGGER invoices_updated_at BEFORE UPDATE ON public.billing_invoices
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

-- ============ INVITATIONS ============
CREATE TABLE IF NOT EXISTS public.studio_invitations (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  studio_id UUID NOT NULL REFERENCES public.studios(id) ON DELETE CASCADE,
  email TEXT NOT NULL,
  role public.app_role NOT NULL DEFAULT 'artist',
  status public.invitation_status NOT NULL DEFAULT 'pending',
  token TEXT NOT NULL DEFAULT encode(gen_random_bytes(24), 'hex'),
  invited_by UUID,
  expires_at TIMESTAMPTZ NOT NULL DEFAULT (now() + interval '7 days'),
  accepted_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_invites_unique_pending
  ON public.studio_invitations(studio_id, lower(email))
  WHERE status = 'pending';

GRANT SELECT, INSERT, UPDATE ON public.studio_invitations TO authenticated;
GRANT ALL ON public.studio_invitations TO service_role;

ALTER TABLE public.studio_invitations ENABLE ROW LEVEL SECURITY;

CREATE POLICY invites_select_admins ON public.studio_invitations
  FOR SELECT TO authenticated
  USING (public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin']::app_role[]));

CREATE POLICY invites_insert_admins ON public.studio_invitations
  FOR INSERT TO authenticated
  WITH CHECK (public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin']::app_role[]));

CREATE POLICY invites_update_admins ON public.studio_invitations
  FOR UPDATE TO authenticated
  USING (public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin']::app_role[]))
  WITH CHECK (public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin']::app_role[]));

CREATE TRIGGER invites_updated_at BEFORE UPDATE ON public.studio_invitations
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

-- ============ SEED PLANS ============
INSERT INTO public.plans (code, name, description, price_cents, max_artists, max_users, max_appointments_month, features, highlighted, sort_order)
VALUES
  ('starter','Starter','Para tatuadores autônomos começando a organizar a agenda.', 9700, 1, 2, 80,
    '["Agenda inteligente","CRM de clientes","Orçamentos ilimitados","Financeiro básico"]'::jsonb, false, 1),
  ('pro','Pro','Para estúdios pequenos com equipe enxuta.', 19700, 4, 6, 400,
    '["Tudo do Starter","Gestão de tatuadores e comissões","Relatórios financeiros","Notificações internas"]'::jsonb, true, 2),
  ('studio','Studio','Para estúdios consolidados com múltiplos artistas.', 39700, 12, 20, 2000,
    '["Tudo do Pro","Múltiplos cargos e permissões","Metas e desempenho por artista","Suporte prioritário"]'::jsonb, false, 3),
  ('enterprise','Enterprise','Para redes e franquias de estúdios.', 99700, 999, 999, 999999,
    '["Tudo do Studio","Usuários e agendamentos ilimitados","Gerente de conta dedicado","Onboarding assistido"]'::jsonb, false, 4)
ON CONFLICT (code) DO NOTHING;

-- ============ AUTO TRIAL ON STUDIO CREATE ============
CREATE OR REPLACE FUNCTION public.handle_new_studio_subscription()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE _plan UUID;
BEGIN
  SELECT id INTO _plan FROM public.plans WHERE code = 'starter' LIMIT 1;
  IF _plan IS NOT NULL THEN
    INSERT INTO public.studio_subscriptions (studio_id, plan_id, status, trial_ends_at, current_period_end)
    VALUES (NEW.id, _plan, 'trialing', now() + interval '14 days', now() + interval '14 days');
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS studios_auto_subscription ON public.studios;
CREATE TRIGGER studios_auto_subscription AFTER INSERT ON public.studios
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_studio_subscription();

INSERT INTO public.studio_subscriptions (studio_id, plan_id, status, trial_ends_at, current_period_end)
SELECT s.id, p.id, 'trialing', now() + interval '14 days', now() + interval '14 days'
FROM public.studios s
CROSS JOIN (SELECT id FROM public.plans WHERE code='starter' LIMIT 1) p
WHERE NOT EXISTS (SELECT 1 FROM public.studio_subscriptions ss WHERE ss.studio_id = s.id);

-- ============ SUBSCRIPTION STATUS RPC ============
CREATE OR REPLACE FUNCTION public.get_subscription_status(_studio_id uuid)
RETURNS TABLE(
  subscription_id uuid, plan_code text, plan_name text, price_cents integer,
  status public.subscription_status, trial_ends_at timestamptz, current_period_end timestamptz,
  cancel_at_period_end boolean,
  max_artists integer, max_users integer, max_appointments_month integer,
  used_artists integer, used_users integer, used_appointments_month integer
)
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT (public.is_studio_member(auth.uid(), _studio_id) OR public.is_super_admin(auth.uid())) THEN
    RAISE EXCEPTION 'not authorized';
  END IF;

  RETURN QUERY
  SELECT ss.id, p.code, p.name, p.price_cents, ss.status, ss.trial_ends_at,
         ss.current_period_end, ss.cancel_at_period_end,
         p.max_artists, p.max_users, p.max_appointments_month,
         (SELECT count(*)::int FROM public.artists a WHERE a.studio_id = _studio_id AND a.active),
         (SELECT count(*)::int FROM public.studio_members m WHERE m.studio_id = _studio_id AND m.status = 'active'),
         (SELECT count(*)::int FROM public.appointments ap WHERE ap.studio_id = _studio_id
            AND ap.scheduled_start >= date_trunc('month', now()))
  FROM public.studio_subscriptions ss
  JOIN public.plans p ON p.id = ss.plan_id
  WHERE ss.studio_id = _studio_id
  ORDER BY ss.started_at DESC
  LIMIT 1;
END;
$$;

-- ============ PLAN LIMIT ENFORCEMENT ============
CREATE OR REPLACE FUNCTION public.plan_limit_for(_studio_id uuid, _kind text)
RETURNS integer
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = public
AS $$
  SELECT CASE _kind
    WHEN 'artists' THEN p.max_artists
    WHEN 'users' THEN p.max_users
    WHEN 'appointments' THEN p.max_appointments_month
    ELSE 0 END
  FROM public.studio_subscriptions ss
  JOIN public.plans p ON p.id = ss.plan_id
  WHERE ss.studio_id = _studio_id
  ORDER BY ss.started_at DESC LIMIT 1;
$$;

CREATE OR REPLACE FUNCTION public.enforce_artist_limit()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE _limit int; _used int;
BEGIN
  _limit := COALESCE(public.plan_limit_for(NEW.studio_id, 'artists'), 1);
  SELECT count(*) INTO _used FROM public.artists WHERE studio_id = NEW.studio_id AND active;
  IF _used >= _limit THEN
    RAISE EXCEPTION 'plan_limit_artists: limite de % tatuadores atingido no plano atual', _limit;
  END IF;
  RETURN NEW;
END; $$;

DROP TRIGGER IF EXISTS artists_plan_limit ON public.artists;
CREATE TRIGGER artists_plan_limit BEFORE INSERT ON public.artists
  FOR EACH ROW EXECUTE FUNCTION public.enforce_artist_limit();

CREATE OR REPLACE FUNCTION public.enforce_member_limit()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE _limit int; _used int;
BEGIN
  _limit := COALESCE(public.plan_limit_for(NEW.studio_id, 'users'), 2);
  SELECT count(*) INTO _used FROM public.studio_members WHERE studio_id = NEW.studio_id AND status = 'active';
  IF _used >= _limit THEN
    RAISE EXCEPTION 'plan_limit_users: limite de % usuarios atingido no plano atual', _limit;
  END IF;
  RETURN NEW;
END; $$;

DROP TRIGGER IF EXISTS members_plan_limit ON public.studio_members;
CREATE TRIGGER members_plan_limit BEFORE INSERT ON public.studio_members
  FOR EACH ROW EXECUTE FUNCTION public.enforce_member_limit();

CREATE OR REPLACE FUNCTION public.enforce_invite_limit()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE _limit int; _used int;
BEGIN
  _limit := COALESCE(public.plan_limit_for(NEW.studio_id, 'users'), 2);
  SELECT (SELECT count(*) FROM public.studio_members WHERE studio_id = NEW.studio_id AND status = 'active')
       + (SELECT count(*) FROM public.studio_invitations WHERE studio_id = NEW.studio_id AND status = 'pending')
    INTO _used;
  IF _used >= _limit THEN
    RAISE EXCEPTION 'plan_limit_users: limite de % usuarios (incluindo convites pendentes) atingido no plano atual', _limit;
  END IF;
  RETURN NEW;
END; $$;

DROP TRIGGER IF EXISTS invites_plan_limit ON public.studio_invitations;
CREATE TRIGGER invites_plan_limit BEFORE INSERT ON public.studio_invitations
  FOR EACH ROW EXECUTE FUNCTION public.enforce_invite_limit();

-- ============ MANUAL INVOICE ============
CREATE OR REPLACE FUNCTION public.create_invoice_manual(
  _studio_id uuid, _amount_cents integer, _due_date date, _description text DEFAULT NULL
)
RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE _id uuid; _sub uuid;
BEGIN
  IF NOT (public.studio_has_role(auth.uid(), _studio_id, ARRAY['studio_owner','studio_admin']::app_role[])
          OR public.is_super_admin(auth.uid())) THEN
    RAISE EXCEPTION 'not authorized';
  END IF;
  IF _amount_cents IS NULL OR _amount_cents <= 0 THEN
    RAISE EXCEPTION 'invalid amount';
  END IF;

  SELECT id INTO _sub FROM public.studio_subscriptions
  WHERE studio_id = _studio_id ORDER BY started_at DESC LIMIT 1;

  INSERT INTO public.billing_invoices (studio_id, subscription_id, amount_cents, status, due_date, description, created_by)
  VALUES (_studio_id, _sub, _amount_cents, 'open', _due_date, _description, auth.uid())
  RETURNING id INTO _id;

  RETURN _id;
END;
$$;

-- ============ CHANGE PLAN ============
CREATE OR REPLACE FUNCTION public.request_plan_change(_studio_id uuid, _plan_code text)
RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE _plan uuid; _sub uuid;
BEGIN
  IF NOT public.studio_has_role(auth.uid(), _studio_id, ARRAY['studio_owner','studio_admin']::app_role[]) THEN
    RAISE EXCEPTION 'not authorized';
  END IF;

  SELECT id INTO _plan FROM public.plans WHERE code = _plan_code AND active LIMIT 1;
  IF _plan IS NULL THEN RAISE EXCEPTION 'invalid plan'; END IF;

  SELECT id INTO _sub FROM public.studio_subscriptions
  WHERE studio_id = _studio_id ORDER BY started_at DESC LIMIT 1;

  IF _sub IS NULL THEN
    INSERT INTO public.studio_subscriptions (studio_id, plan_id, status, current_period_end)
    VALUES (_studio_id, _plan, 'active', now() + interval '30 days')
    RETURNING id INTO _sub;
  ELSE
    UPDATE public.studio_subscriptions
    SET plan_id = _plan, cancel_at_period_end = false, updated_at = now()
    WHERE id = _sub;
  END IF;

  INSERT INTO public.notifications (studio_id, type, title, body)
  VALUES (_studio_id, 'system', 'Plano alterado',
          'Seu plano foi atualizado para ' || _plan_code || '.');

  RETURN _sub;
END;
$$;

CREATE OR REPLACE FUNCTION public.cancel_subscription(_studio_id uuid, _cancel boolean DEFAULT true)
RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
BEGIN
  IF NOT public.studio_has_role(auth.uid(), _studio_id, ARRAY['studio_owner']::app_role[]) THEN
    RAISE EXCEPTION 'not authorized';
  END IF;
  UPDATE public.studio_subscriptions
  SET cancel_at_period_end = _cancel, canceled_at = CASE WHEN _cancel THEN now() ELSE NULL END
  WHERE studio_id = _studio_id;
END;
$$;

-- ============ SAAS OVERVIEW ============
CREATE OR REPLACE FUNCTION public.get_saas_overview()
RETURNS TABLE(
  total_studios integer, active_studios integer, trialing_studios integer,
  mrr_cents bigint, arr_cents bigint, total_active_users integer, invoices_overdue integer
)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public
AS $$
BEGIN
  IF NOT public.is_super_admin(auth.uid()) THEN
    RAISE EXCEPTION 'not authorized';
  END IF;

  RETURN QUERY
  SELECT
    (SELECT count(*)::int FROM public.studios),
    (SELECT count(*)::int FROM public.studio_subscriptions WHERE status = 'active'),
    (SELECT count(*)::int FROM public.studio_subscriptions WHERE status = 'trialing'),
    (SELECT COALESCE(sum(p.price_cents),0)::bigint FROM public.studio_subscriptions ss
       JOIN public.plans p ON p.id = ss.plan_id WHERE ss.status = 'active'),
    (SELECT COALESCE(sum(p.price_cents),0)::bigint * 12 FROM public.studio_subscriptions ss
       JOIN public.plans p ON p.id = ss.plan_id WHERE ss.status = 'active'),
    (SELECT count(*)::int FROM public.studio_members WHERE status = 'active'),
    (SELECT count(*)::int FROM public.billing_invoices WHERE status = 'overdue');
END;
$$;

-- ============ TEAM RPCS ============
CREATE OR REPLACE FUNCTION public.studio_team(_studio_id uuid)
RETURNS TABLE(member_id uuid, user_id uuid, full_name text, role public.app_role, status public.member_status, created_at timestamptz)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public
AS $$
BEGIN
  IF NOT public.is_studio_member(auth.uid(), _studio_id) THEN
    RAISE EXCEPTION 'not authorized';
  END IF;
  RETURN QUERY
  SELECT m.id, m.user_id, COALESCE(pr.full_name,'-'), m.role, m.status, m.created_at
  FROM public.studio_members m
  LEFT JOIN public.profiles pr ON pr.id = m.user_id
  WHERE m.studio_id = _studio_id
  ORDER BY m.created_at ASC;
END;
$$;

CREATE OR REPLACE FUNCTION public.accept_studio_invitation(_token text)
RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE _inv public.studio_invitations; _uid uuid := auth.uid(); _email text;
BEGIN
  IF _uid IS NULL THEN RAISE EXCEPTION 'not authenticated'; END IF;
  SELECT email INTO _email FROM auth.users WHERE id = _uid;

  SELECT * INTO _inv FROM public.studio_invitations
  WHERE token = _token AND status = 'pending' AND expires_at > now();

  IF _inv.id IS NULL THEN RAISE EXCEPTION 'convite invalido ou expirado'; END IF;
  IF lower(_inv.email) <> lower(_email) THEN RAISE EXCEPTION 'convite emitido para outro email'; END IF;

  INSERT INTO public.studio_members (studio_id, user_id, role, status, invited_by)
  VALUES (_inv.studio_id, _uid, _inv.role, 'active', _inv.invited_by)
  ON CONFLICT (studio_id, user_id) DO UPDATE SET status = 'active', role = _inv.role;

  UPDATE public.studio_invitations
  SET status = 'accepted', accepted_at = now() WHERE id = _inv.id;

  RETURN _inv.studio_id;
END;
$$;

-- ============ FUNCTION GRANTS ============
REVOKE ALL ON FUNCTION public.get_subscription_status(uuid) FROM anon;
REVOKE ALL ON FUNCTION public.create_invoice_manual(uuid, integer, date, text) FROM anon;
REVOKE ALL ON FUNCTION public.request_plan_change(uuid, text) FROM anon;
REVOKE ALL ON FUNCTION public.cancel_subscription(uuid, boolean) FROM anon;
REVOKE ALL ON FUNCTION public.get_saas_overview() FROM anon;
REVOKE ALL ON FUNCTION public.studio_team(uuid) FROM anon;
REVOKE ALL ON FUNCTION public.accept_studio_invitation(text) FROM anon;
REVOKE ALL ON FUNCTION public.plan_limit_for(uuid, text) FROM anon;

GRANT EXECUTE ON FUNCTION public.get_subscription_status(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.create_invoice_manual(uuid, integer, date, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.request_plan_change(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.cancel_subscription(uuid, boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_saas_overview() TO authenticated;
GRANT EXECUTE ON FUNCTION public.studio_team(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.accept_studio_invitation(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.plan_limit_for(uuid, text) TO authenticated;