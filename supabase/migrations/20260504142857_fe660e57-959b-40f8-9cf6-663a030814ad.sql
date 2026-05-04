
-- ============================================================
-- ENUMS
-- ============================================================
CREATE TYPE public.appointment_status AS ENUM (
  'scheduled','confirmed','in_progress','completed','cancelled','no_show'
);

CREATE TYPE public.budget_status AS ENUM (
  'draft','sent','approved','rejected','expired'
);

CREATE TYPE public.payment_status AS ENUM (
  'pending','paid','refunded','failed'
);

CREATE TYPE public.payment_method AS ENUM (
  'cash','pix','credit_card','debit_card','bank_transfer','other'
);

CREATE TYPE public.notification_type AS ENUM (
  'appointment','payment','budget','system','client'
);

-- ============================================================
-- ARTISTS
-- ============================================================
CREATE TABLE public.artists (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  studio_id UUID NOT NULL REFERENCES public.studios(id) ON DELETE CASCADE,
  user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  display_name TEXT NOT NULL,
  bio TEXT,
  specialties TEXT[] DEFAULT '{}',
  instagram TEXT,
  phone TEXT,
  email TEXT,
  commission_percent NUMERIC(5,2) DEFAULT 0,
  active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_artists_studio ON public.artists(studio_id);
CREATE INDEX idx_artists_user ON public.artists(user_id);
ALTER TABLE public.artists ENABLE ROW LEVEL SECURITY;
CREATE TRIGGER trg_artists_updated_at BEFORE UPDATE ON public.artists
FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

CREATE POLICY "artists_select_members" ON public.artists FOR SELECT TO authenticated
USING (public.is_studio_member(auth.uid(), studio_id));

CREATE POLICY "artists_write_admins" ON public.artists FOR INSERT TO authenticated
WITH CHECK (public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin']::public.app_role[]));

CREATE POLICY "artists_update_admins" ON public.artists FOR UPDATE TO authenticated
USING (public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin']::public.app_role[]))
WITH CHECK (public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin']::public.app_role[]));

CREATE POLICY "artists_delete_admins" ON public.artists FOR DELETE TO authenticated
USING (public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin']::public.app_role[]));

-- ============================================================
-- SERVICES
-- ============================================================
CREATE TABLE public.services (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  studio_id UUID NOT NULL REFERENCES public.studios(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  description TEXT,
  category TEXT,
  duration_minutes INTEGER NOT NULL DEFAULT 60,
  base_price NUMERIC(12,2) NOT NULL DEFAULT 0,
  active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_services_studio ON public.services(studio_id);
ALTER TABLE public.services ENABLE ROW LEVEL SECURITY;
CREATE TRIGGER trg_services_updated_at BEFORE UPDATE ON public.services
FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

CREATE POLICY "services_select_members" ON public.services FOR SELECT TO authenticated
USING (public.is_studio_member(auth.uid(), studio_id));

CREATE POLICY "services_insert_admins" ON public.services FOR INSERT TO authenticated
WITH CHECK (public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin']::public.app_role[]));

CREATE POLICY "services_update_admins" ON public.services FOR UPDATE TO authenticated
USING (public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin']::public.app_role[]))
WITH CHECK (public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin']::public.app_role[]));

CREATE POLICY "services_delete_admins" ON public.services FOR DELETE TO authenticated
USING (public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin']::public.app_role[]));

-- ============================================================
-- APPOINTMENTS
-- ============================================================
CREATE TABLE public.appointments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  studio_id UUID NOT NULL REFERENCES public.studios(id) ON DELETE CASCADE,
  client_id UUID REFERENCES public.clients(id) ON DELETE SET NULL,
  artist_id UUID REFERENCES public.artists(id) ON DELETE SET NULL,
  service_id UUID REFERENCES public.services(id) ON DELETE SET NULL,
  scheduled_start TIMESTAMPTZ NOT NULL,
  scheduled_end TIMESTAMPTZ NOT NULL,
  status public.appointment_status NOT NULL DEFAULT 'scheduled',
  price NUMERIC(12,2) NOT NULL DEFAULT 0,
  notes TEXT,
  created_by UUID REFERENCES auth.users(id),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT chk_appointment_time CHECK (scheduled_end > scheduled_start)
);
CREATE INDEX idx_appointments_studio ON public.appointments(studio_id);
CREATE INDEX idx_appointments_artist ON public.appointments(artist_id);
CREATE INDEX idx_appointments_client ON public.appointments(client_id);
CREATE INDEX idx_appointments_start ON public.appointments(studio_id, scheduled_start);
ALTER TABLE public.appointments ENABLE ROW LEVEL SECURITY;
CREATE TRIGGER trg_appointments_updated_at BEFORE UPDATE ON public.appointments
FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

CREATE POLICY "appt_select_members" ON public.appointments FOR SELECT TO authenticated
USING (public.is_studio_member(auth.uid(), studio_id));

CREATE POLICY "appt_insert_staff" ON public.appointments FOR INSERT TO authenticated
WITH CHECK (public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin','artist','receptionist']::public.app_role[]));

CREATE POLICY "appt_update_staff" ON public.appointments FOR UPDATE TO authenticated
USING (public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin','artist','receptionist']::public.app_role[]))
WITH CHECK (public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin','artist','receptionist']::public.app_role[]));

CREATE POLICY "appt_delete_admins" ON public.appointments FOR DELETE TO authenticated
USING (public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin']::public.app_role[]));

-- ============================================================
-- BUDGETS
-- ============================================================
CREATE TABLE public.budgets (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  studio_id UUID NOT NULL REFERENCES public.studios(id) ON DELETE CASCADE,
  client_id UUID REFERENCES public.clients(id) ON DELETE SET NULL,
  artist_id UUID REFERENCES public.artists(id) ON DELETE SET NULL,
  title TEXT NOT NULL,
  description TEXT,
  estimated_price NUMERIC(12,2) NOT NULL DEFAULT 0,
  valid_until DATE,
  status public.budget_status NOT NULL DEFAULT 'draft',
  created_by UUID REFERENCES auth.users(id),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_budgets_studio ON public.budgets(studio_id);
ALTER TABLE public.budgets ENABLE ROW LEVEL SECURITY;
CREATE TRIGGER trg_budgets_updated_at BEFORE UPDATE ON public.budgets
FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

CREATE POLICY "budgets_select_members" ON public.budgets FOR SELECT TO authenticated
USING (public.is_studio_member(auth.uid(), studio_id));

CREATE POLICY "budgets_insert_staff" ON public.budgets FOR INSERT TO authenticated
WITH CHECK (public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin','artist','receptionist']::public.app_role[]));

CREATE POLICY "budgets_update_staff" ON public.budgets FOR UPDATE TO authenticated
USING (public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin','artist','receptionist']::public.app_role[]))
WITH CHECK (public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin','artist','receptionist']::public.app_role[]));

CREATE POLICY "budgets_delete_admins" ON public.budgets FOR DELETE TO authenticated
USING (public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin']::public.app_role[]));

-- ============================================================
-- PAYMENTS
-- ============================================================
CREATE TABLE public.payments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  studio_id UUID NOT NULL REFERENCES public.studios(id) ON DELETE CASCADE,
  appointment_id UUID REFERENCES public.appointments(id) ON DELETE SET NULL,
  budget_id UUID REFERENCES public.budgets(id) ON DELETE SET NULL,
  client_id UUID REFERENCES public.clients(id) ON DELETE SET NULL,
  amount NUMERIC(12,2) NOT NULL,
  method public.payment_method NOT NULL DEFAULT 'cash',
  status public.payment_status NOT NULL DEFAULT 'pending',
  paid_at TIMESTAMPTZ,
  notes TEXT,
  created_by UUID REFERENCES auth.users(id),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_payments_studio ON public.payments(studio_id);
CREATE INDEX idx_payments_appt ON public.payments(appointment_id);
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;
CREATE TRIGGER trg_payments_updated_at BEFORE UPDATE ON public.payments
FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

CREATE POLICY "payments_select_members" ON public.payments FOR SELECT TO authenticated
USING (public.is_studio_member(auth.uid(), studio_id));

CREATE POLICY "payments_insert_staff" ON public.payments FOR INSERT TO authenticated
WITH CHECK (public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin','artist','receptionist']::public.app_role[]));

CREATE POLICY "payments_update_admins" ON public.payments FOR UPDATE TO authenticated
USING (public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin']::public.app_role[]))
WITH CHECK (public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin']::public.app_role[]));

CREATE POLICY "payments_delete_admins" ON public.payments FOR DELETE TO authenticated
USING (public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin']::public.app_role[]));

-- ============================================================
-- NOTIFICATIONS
-- ============================================================
CREATE TABLE public.notifications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  studio_id UUID NOT NULL REFERENCES public.studios(id) ON DELETE CASCADE,
  target_user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  type public.notification_type NOT NULL DEFAULT 'system',
  title TEXT NOT NULL,
  body TEXT,
  link TEXT,
  read_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_notifs_studio ON public.notifications(studio_id);
CREATE INDEX idx_notifs_target ON public.notifications(target_user_id);
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;

-- Each user sees notifs targeted to them in studios they are member of,
-- OR studio-wide notifs (target_user_id IS NULL) of their studios.
CREATE POLICY "notifs_select_self_or_studio" ON public.notifications FOR SELECT TO authenticated
USING (
  public.is_studio_member(auth.uid(), studio_id)
  AND (target_user_id IS NULL OR target_user_id = auth.uid())
);

CREATE POLICY "notifs_insert_admins" ON public.notifications FOR INSERT TO authenticated
WITH CHECK (public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin']::public.app_role[]));

-- Mark-as-read: user can update read_at on their own notif rows.
CREATE POLICY "notifs_update_own" ON public.notifications FOR UPDATE TO authenticated
USING (target_user_id = auth.uid() AND public.is_studio_member(auth.uid(), studio_id))
WITH CHECK (target_user_id = auth.uid() AND public.is_studio_member(auth.uid(), studio_id));

CREATE POLICY "notifs_delete_admins" ON public.notifications FOR DELETE TO authenticated
USING (public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin']::public.app_role[]));
