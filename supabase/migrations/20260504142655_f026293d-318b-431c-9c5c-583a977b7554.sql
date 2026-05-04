
-- ============================================================
-- ENUMS
-- ============================================================
CREATE TYPE public.app_role AS ENUM (
  'super_admin',
  'studio_owner',
  'studio_admin',
  'artist',
  'receptionist'
);

CREATE TYPE public.studio_status AS ENUM ('active', 'suspended', 'trial', 'cancelled');
CREATE TYPE public.studio_plan AS ENUM ('trial', 'starter', 'pro', 'enterprise');
CREATE TYPE public.member_status AS ENUM ('active', 'invited', 'suspended');

-- ============================================================
-- UPDATED_AT TRIGGER FUNCTION
-- ============================================================
CREATE OR REPLACE FUNCTION public.update_updated_at_column()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

-- ============================================================
-- PROFILES (1:1 with auth.users)
-- ============================================================
CREATE TABLE public.profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name TEXT,
  phone TEXT,
  avatar_url TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

CREATE TRIGGER trg_profiles_updated_at
BEFORE UPDATE ON public.profiles
FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

-- Auto-create profile on signup
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (id, full_name, phone)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data->>'full_name', NEW.raw_user_meta_data->>'name', ''),
    COALESCE(NEW.raw_user_meta_data->>'phone', '')
  );
  RETURN NEW;
END;
$$;

CREATE TRIGGER on_auth_user_created
AFTER INSERT ON auth.users
FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- ============================================================
-- SUPER ADMINS (platform owners)
-- ============================================================
CREATE TABLE public.super_admins (
  user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE public.super_admins ENABLE ROW LEVEL SECURITY;

-- SECURITY DEFINER helper: is the current user a super admin?
CREATE OR REPLACE FUNCTION public.is_super_admin(_user_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (SELECT 1 FROM public.super_admins WHERE user_id = _user_id);
$$;

-- ============================================================
-- STUDIOS (the tenant root)
-- ============================================================
CREATE TABLE public.studios (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  slug TEXT NOT NULL UNIQUE,
  cnpj TEXT,
  phone TEXT,
  email TEXT,
  address TEXT,
  city TEXT,
  state TEXT,
  country TEXT DEFAULT 'BR',
  logo_url TEXT,
  status public.studio_status NOT NULL DEFAULT 'trial',
  plan public.studio_plan NOT NULL DEFAULT 'trial',
  owner_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_studios_owner ON public.studios(owner_id);
CREATE INDEX idx_studios_status ON public.studios(status);

ALTER TABLE public.studios ENABLE ROW LEVEL SECURITY;

CREATE TRIGGER trg_studios_updated_at
BEFORE UPDATE ON public.studios
FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

-- ============================================================
-- STUDIO MEMBERS (user <-> studio with role)
-- ============================================================
CREATE TABLE public.studio_members (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  studio_id UUID NOT NULL REFERENCES public.studios(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  role public.app_role NOT NULL,
  status public.member_status NOT NULL DEFAULT 'active',
  invited_by UUID REFERENCES auth.users(id),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (studio_id, user_id)
);

CREATE INDEX idx_studio_members_user ON public.studio_members(user_id);
CREATE INDEX idx_studio_members_studio ON public.studio_members(studio_id);

ALTER TABLE public.studio_members ENABLE ROW LEVEL SECURITY;

CREATE TRIGGER trg_studio_members_updated_at
BEFORE UPDATE ON public.studio_members
FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

-- ============================================================
-- TENANT-SCOPING SECURITY DEFINER HELPERS
-- These bypass RLS to avoid recursion when used inside policies.
-- ============================================================

-- Is the user an active member of the given studio?
CREATE OR REPLACE FUNCTION public.is_studio_member(_user_id UUID, _studio_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.studio_members
    WHERE user_id = _user_id
      AND studio_id = _studio_id
      AND status = 'active'
  );
$$;

-- Returns the user's role in a studio (NULL if not a member)
CREATE OR REPLACE FUNCTION public.studio_member_role(_user_id UUID, _studio_id UUID)
RETURNS public.app_role
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT role FROM public.studio_members
  WHERE user_id = _user_id
    AND studio_id = _studio_id
    AND status = 'active'
  LIMIT 1;
$$;

-- Does the user have ANY of the given roles in the studio?
CREATE OR REPLACE FUNCTION public.studio_has_role(_user_id UUID, _studio_id UUID, _roles public.app_role[])
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.studio_members
    WHERE user_id = _user_id
      AND studio_id = _studio_id
      AND status = 'active'
      AND role = ANY(_roles)
  );
$$;

-- ============================================================
-- RLS POLICIES — PROFILES
-- ============================================================
CREATE POLICY "profiles_select_own_or_super"
ON public.profiles FOR SELECT
TO authenticated
USING (id = auth.uid() OR public.is_super_admin(auth.uid()));

CREATE POLICY "profiles_update_own"
ON public.profiles FOR UPDATE
TO authenticated
USING (id = auth.uid())
WITH CHECK (id = auth.uid());

CREATE POLICY "profiles_insert_own"
ON public.profiles FOR INSERT
TO authenticated
WITH CHECK (id = auth.uid());

-- ============================================================
-- RLS POLICIES — SUPER_ADMINS (read-only via function; no client writes)
-- ============================================================
CREATE POLICY "super_admins_select_self"
ON public.super_admins FOR SELECT
TO authenticated
USING (user_id = auth.uid());

-- ============================================================
-- RLS POLICIES — STUDIOS
-- ============================================================
-- A user sees a studio only if they are a member of it (or super admin).
CREATE POLICY "studios_select_member_or_super"
ON public.studios FOR SELECT
TO authenticated
USING (
  public.is_super_admin(auth.uid())
  OR public.is_studio_member(auth.uid(), id)
);

-- Studios are NOT created via direct insert from clients — only via RPC.
-- We still allow the owner_id = auth.uid() case as a safety net.
CREATE POLICY "studios_insert_self_owner"
ON public.studios FOR INSERT
TO authenticated
WITH CHECK (owner_id = auth.uid());

-- Only owner / studio_admin can update studio settings.
CREATE POLICY "studios_update_admins"
ON public.studios FOR UPDATE
TO authenticated
USING (
  public.is_super_admin(auth.uid())
  OR public.studio_has_role(auth.uid(), id, ARRAY['studio_owner','studio_admin']::public.app_role[])
)
WITH CHECK (
  public.is_super_admin(auth.uid())
  OR public.studio_has_role(auth.uid(), id, ARRAY['studio_owner','studio_admin']::public.app_role[])
);

-- Only super admin can hard-delete a studio.
CREATE POLICY "studios_delete_super"
ON public.studios FOR DELETE
TO authenticated
USING (public.is_super_admin(auth.uid()));

-- ============================================================
-- RLS POLICIES — STUDIO_MEMBERS
-- ============================================================
-- Members see other members of studios they belong to.
CREATE POLICY "members_select_same_studio"
ON public.studio_members FOR SELECT
TO authenticated
USING (
  public.is_super_admin(auth.uid())
  OR user_id = auth.uid()
  OR public.is_studio_member(auth.uid(), studio_id)
);

-- A user can be inserted as a member only by an owner/admin of that studio,
-- OR they can insert themselves as the FIRST owner during onboarding
-- (the RPC handles that path with SECURITY DEFINER, bypassing this policy).
CREATE POLICY "members_insert_admins"
ON public.studio_members FOR INSERT
TO authenticated
WITH CHECK (
  public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin']::public.app_role[])
);

CREATE POLICY "members_update_admins"
ON public.studio_members FOR UPDATE
TO authenticated
USING (
  public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin']::public.app_role[])
)
WITH CHECK (
  public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin']::public.app_role[])
);

CREATE POLICY "members_delete_admins"
ON public.studio_members FOR DELETE
TO authenticated
USING (
  public.studio_has_role(auth.uid(), studio_id, ARRAY['studio_owner','studio_admin']::public.app_role[])
);

-- ============================================================
-- CLIENTS (tenant-scoped example table)
-- ============================================================
CREATE TABLE public.clients (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  studio_id UUID NOT NULL REFERENCES public.studios(id) ON DELETE CASCADE,
  full_name TEXT NOT NULL,
  phone TEXT,
  email TEXT,
  birthdate DATE,
  notes TEXT,
  created_by UUID REFERENCES auth.users(id),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_clients_studio ON public.clients(studio_id);

ALTER TABLE public.clients ENABLE ROW LEVEL SECURITY;

CREATE TRIGGER trg_clients_updated_at
BEFORE UPDATE ON public.clients
FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

CREATE POLICY "clients_select_studio_members"
ON public.clients FOR SELECT
TO authenticated
USING (public.is_studio_member(auth.uid(), studio_id));

CREATE POLICY "clients_insert_admin_or_artist"
ON public.clients FOR INSERT
TO authenticated
WITH CHECK (
  public.studio_has_role(
    auth.uid(),
    studio_id,
    ARRAY['studio_owner','studio_admin','artist','receptionist']::public.app_role[]
  )
);

CREATE POLICY "clients_update_admin_or_artist"
ON public.clients FOR UPDATE
TO authenticated
USING (
  public.studio_has_role(
    auth.uid(),
    studio_id,
    ARRAY['studio_owner','studio_admin','artist','receptionist']::public.app_role[]
  )
)
WITH CHECK (
  public.studio_has_role(
    auth.uid(),
    studio_id,
    ARRAY['studio_owner','studio_admin','artist','receptionist']::public.app_role[]
  )
);

CREATE POLICY "clients_delete_admins"
ON public.clients FOR DELETE
TO authenticated
USING (
  public.studio_has_role(
    auth.uid(),
    studio_id,
    ARRAY['studio_owner','studio_admin']::public.app_role[]
  )
);

-- ============================================================
-- ONBOARDING RPC: creates studio + owner membership in one tx
-- ============================================================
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
BEGIN
  IF _uid IS NULL THEN
    RAISE EXCEPTION 'not authenticated';
  END IF;

  IF _name IS NULL OR length(trim(_name)) < 2 THEN
    RAISE EXCEPTION 'invalid studio name';
  END IF;

  -- Normalize slug
  _normalized_slug := lower(regexp_replace(coalesce(_slug, _name), '[^a-zA-Z0-9]+', '-', 'g'));
  _normalized_slug := trim(both '-' from _normalized_slug);

  IF length(_normalized_slug) < 3 THEN
    RAISE EXCEPTION 'invalid slug';
  END IF;

  -- Ensure slug uniqueness with a suffix if needed
  IF EXISTS (SELECT 1 FROM public.studios WHERE slug = _normalized_slug) THEN
    _normalized_slug := _normalized_slug || '-' || substr(gen_random_uuid()::text, 1, 6);
  END IF;

  INSERT INTO public.studios (name, slug, cnpj, phone, email, address, city, state, owner_id, status, plan)
  VALUES (trim(_name), _normalized_slug, _cnpj, _phone, _email, _address, _city, _state, _uid, 'trial', 'trial')
  RETURNING id INTO _studio_id;

  INSERT INTO public.studio_members (studio_id, user_id, role, status)
  VALUES (_studio_id, _uid, 'studio_owner', 'active');

  RETURN _studio_id;
END;
$$;

REVOKE ALL ON FUNCTION public.create_studio_workspace(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) FROM public;
GRANT EXECUTE ON FUNCTION public.create_studio_workspace(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) TO authenticated;

-- ============================================================
-- HELPER RPC: list studios the current user belongs to with role
-- ============================================================
CREATE OR REPLACE FUNCTION public.my_studios()
RETURNS TABLE (
  studio_id UUID,
  name TEXT,
  slug TEXT,
  role public.app_role,
  status public.studio_status,
  plan public.studio_plan
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT s.id, s.name, s.slug, m.role, s.status, s.plan
  FROM public.studio_members m
  JOIN public.studios s ON s.id = m.studio_id
  WHERE m.user_id = auth.uid()
    AND m.status = 'active'
  ORDER BY s.created_at ASC;
$$;

GRANT EXECUTE ON FUNCTION public.my_studios() TO authenticated;
