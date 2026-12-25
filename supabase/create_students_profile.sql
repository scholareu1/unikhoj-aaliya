-- ==============================================================================
-- UNIKHOJ — STANDALONE IDEMPOTENT students_profile TABLE & RLS SETUP
-- Run this in Supabase Dashboard -> SQL Editor to resolve PGRST205 schema errors.
-- Safe to re-run (uses IF NOT EXISTS and DROP/CREATE for policies & triggers).
-- ==============================================================================

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

CREATE TABLE IF NOT EXISTS public.students_profile (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    full_name TEXT NOT NULL,
    email TEXT UNIQUE NOT NULL,
    phone TEXT,
    country TEXT DEFAULT 'Nepal',
    city_in_nepal TEXT DEFAULT 'Kathmandu',
    address TEXT DEFAULT 'Kathmandu, Nepal',
    qualification TEXT DEFAULT 'Class 12 / +2',
    course_interest TEXT DEFAULT 'Undergraduate Program',
    stream TEXT DEFAULT 'Engineering',
    marks_percentage NUMERIC(5, 2),
    budget NUMERIC(12, 2),
    target_degree TEXT,
    hostel_required BOOLEAN DEFAULT TRUE,
    role TEXT DEFAULT 'student' CHECK (role IN ('student', 'counselor', 'admin')),
    is_verified BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE public.students_profile
    ADD COLUMN IF NOT EXISTS full_name TEXT;

UPDATE public.students_profile
SET full_name = COALESCE(NULLIF(TRIM(full_name), ''), NULLIF(SPLIT_PART(email, '@', 1), ''), 'Student')
WHERE full_name IS NULL OR TRIM(full_name) = '';

ALTER TABLE public.students_profile
    ALTER COLUMN full_name SET NOT NULL;

ALTER TABLE public.students_profile ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Students can view own profile" ON public.students_profile;
DROP POLICY IF EXISTS "students_profile_select_own_or_admin" ON public.students_profile;
CREATE POLICY "students_profile_select_own_or_admin"
    ON public.students_profile FOR SELECT
    USING (auth.uid() = id OR auth.role() = 'service_role');

DROP POLICY IF EXISTS "Students can insert own profile" ON public.students_profile;
DROP POLICY IF EXISTS "students_profile_insert_own" ON public.students_profile;
CREATE POLICY "students_profile_insert_own"
    ON public.students_profile FOR INSERT
    WITH CHECK (
        auth.uid() = id
        AND COALESCE(role, 'student') = 'student'
        AND COALESCE(is_verified, FALSE) = FALSE
    );

DROP POLICY IF EXISTS "Students can update own profile" ON public.students_profile;
DROP POLICY IF EXISTS "students_profile_update_own_or_admin" ON public.students_profile;
CREATE POLICY "students_profile_update_own_or_admin"
    ON public.students_profile FOR UPDATE
    USING (auth.uid() = id OR auth.role() = 'service_role')
    WITH CHECK (auth.uid() = id OR auth.role() = 'service_role');

CREATE OR REPLACE FUNCTION public.is_admin_or_service_role()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT
        auth.role() = 'service_role'
        OR EXISTS (
            SELECT 1 FROM public.students_profile sp
            WHERE sp.id = auth.uid() AND sp.role IN ('admin', 'counselor')
        );
$$;

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    INSERT INTO public.students_profile (
        id,
        full_name,
        email,
        phone,
        city_in_nepal,
        address,
        qualification,
        course_interest,
        role,
        is_verified
    )
    VALUES (
        NEW.id,
        COALESCE(NULLIF(trim(NEW.raw_user_meta_data->>'full_name'), ''), split_part(NEW.email, '@', 1)),
        NEW.email,
        COALESCE(NEW.raw_user_meta_data->>'phone', ''),
        COALESCE(NEW.raw_user_meta_data->>'city_in_nepal', 'Kathmandu'),
        COALESCE(NEW.raw_user_meta_data->>'address', 'Kathmandu, Nepal'),
        COALESCE(NEW.raw_user_meta_data->>'qualification', 'NEB +2 Science'),
        COALESCE(NEW.raw_user_meta_data->>'course_interest', 'B.Tech CSE'),
        'student',
        (NEW.email_confirmed_at IS NOT NULL)
    )
    ON CONFLICT (id) DO UPDATE SET
        full_name = COALESCE(EXCLUDED.full_name, public.students_profile.full_name),
        phone = COALESCE(EXCLUDED.phone, public.students_profile.phone),
        is_verified = (NEW.email_confirmed_at IS NOT NULL),
        updated_at = NOW();
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
    AFTER INSERT OR UPDATE ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

CREATE OR REPLACE FUNCTION public.prevent_profile_privilege_escalation()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    IF auth.role() <> 'service_role' AND NOT public.is_admin_or_service_role() THEN
        NEW.role := OLD.role;
        NEW.is_verified := OLD.is_verified;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_prevent_profile_privilege_escalation ON public.students_profile;
CREATE TRIGGER trg_prevent_profile_privilege_escalation
    BEFORE UPDATE ON public.students_profile
    FOR EACH ROW EXECUTE FUNCTION public.prevent_profile_privilege_escalation();

-- Refresh PostgREST schema cache immediately
NOTIFY pgrst, 'reload schema';
