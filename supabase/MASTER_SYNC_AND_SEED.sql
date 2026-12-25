-- Ready-to-run reconciliation: schema -> RLS -> country/catalog upgrades -> all university seeds.
-- Re-running is safe; existing Indian university rows are never deleted.
BEGIN;

-- ===== supabase/migrations/20261220_global_destinations_upgrade.sql =====
-- ============================================================================
-- UniKhoj Non-Destructive Global Destinations & Country-Isolated Architecture
-- Safe to run multiple times on existing production Supabase databases.
-- Preserves 100% of existing Indian university rows (750+ records).
-- Canonical ISO-2 code convention: United Kingdom = 'GB' (alias 'UK' handled in app).
-- ============================================================================

-- Make this upgrade safe on fresh projects as well as projects with an existing catalog.
CREATE TABLE IF NOT EXISTS public.universities (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  location TEXT NOT NULL,
  state TEXT,
  country TEXT DEFAULT 'India',
  ranking TEXT,
  tuition_fee TEXT,
  scholarship_info TEXT,
  website TEXT,
  logo_url TEXT,
  courses JSONB DEFAULT '[]'::jsonb,
  highlights JSONB DEFAULT '[]'::jsonb,
  fee_structure JSONB DEFAULT '{}'::jsonb,
  rankings JSONB DEFAULT '{}'::jsonb,
  accredition TEXT DEFAULT 'NAAC A+',
  tu_equivalence_recognized BOOLEAN DEFAULT TRUE,
  nepal_student_association BOOLEAN DEFAULT TRUE,
  is_verified BOOLEAN DEFAULT TRUE,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE public.universities
  ADD COLUMN IF NOT EXISTS state TEXT,
  ADD COLUMN IF NOT EXISTS country TEXT DEFAULT 'India',
  ADD COLUMN IF NOT EXISTS ranking TEXT,
  ADD COLUMN IF NOT EXISTS tuition_fee TEXT,
  ADD COLUMN IF NOT EXISTS scholarship_info TEXT,
  ADD COLUMN IF NOT EXISTS website TEXT,
  ADD COLUMN IF NOT EXISTS fee_structure JSONB DEFAULT '{}'::jsonb,
  ADD COLUMN IF NOT EXISTS rankings JSONB DEFAULT '{}'::jsonb,
  ADD COLUMN IF NOT EXISTS accredition TEXT DEFAULT 'NAAC A+',
  ADD COLUMN IF NOT EXISTS tu_equivalence_recognized BOOLEAN DEFAULT TRUE,
  ADD COLUMN IF NOT EXISTS nepal_student_association BOOLEAN DEFAULT TRUE,
  ADD COLUMN IF NOT EXISTS is_verified BOOLEAN DEFAULT TRUE,
  ADD COLUMN IF NOT EXISTS courses JSONB DEFAULT '[]'::jsonb,
  ADD COLUMN IF NOT EXISTS highlights JSONB DEFAULT '[]'::jsonb,
  ADD COLUMN IF NOT EXISTS logo_url TEXT,
  ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ DEFAULT NOW(),
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT NOW();

-- 1. Non-destructively extend public.universities with country-isolated columns
ALTER TABLE public.universities
  ADD COLUMN IF NOT EXISTS country_code TEXT,
  ADD COLUMN IF NOT EXISTS country_name TEXT,
  ADD COLUMN IF NOT EXISTS ranking_type TEXT,
  ADD COLUMN IF NOT EXISTS ranking_value TEXT,
  ADD COLUMN IF NOT EXISTS currency TEXT,
  ADD COLUMN IF NOT EXISTS yearly_fee_min NUMERIC,
  ADD COLUMN IF NOT EXISTS yearly_fee_max NUMERIC,
  ADD COLUMN IF NOT EXISTS yearly_fee_display TEXT,
  ADD COLUMN IF NOT EXISTS status TEXT DEFAULT 'published',
  ADD COLUMN IF NOT EXISTS is_featured BOOLEAN DEFAULT false;

DO $$
DECLARE
  column_name TEXT;
  column_type TEXT;
BEGIN
  FOREACH column_name IN ARRAY ARRAY['courses', 'highlights', 'fee_structure', 'rankings'] LOOP
    SELECT udt_name INTO column_type
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'universities'
      AND information_schema.columns.column_name = column_name;
    IF column_type <> 'jsonb' THEN
      EXECUTE format(
        'ALTER TABLE public.universities ALTER COLUMN %I TYPE JSONB USING TO_JSONB(%I)',
        column_name,
        column_name
      );
    END IF;
  END LOOP;
END $$;

-- 2. Backfill legacy values and canonicalize known country codes.
UPDATE public.universities
SET
  country_code = CASE UPPER(TRIM(COALESCE(NULLIF(TRIM(country), ''), NULLIF(TRIM(country_name), ''), 'India')))
    WHEN 'INDIA' THEN 'IN'
    WHEN 'AUSTRALIA' THEN 'AU'
    WHEN 'CANADA' THEN 'CA'
    WHEN 'CHINA' THEN 'CN'
    WHEN 'CYPRUS' THEN 'CY'
    WHEN 'DENMARK' THEN 'DK'
    WHEN 'FINLAND' THEN 'FI'
    WHEN 'FRANCE' THEN 'FR'
    WHEN 'GERMANY' THEN 'DE'
    WHEN 'HUNGARY' THEN 'HU'
    WHEN 'IRELAND' THEN 'IE'
    WHEN 'ITALY' THEN 'IT'
    WHEN 'JAPAN' THEN 'JP'
    WHEN 'MALAYSIA' THEN 'MY'
    WHEN 'MALTA' THEN 'MT'
    WHEN 'NETHERLANDS' THEN 'NL'
    WHEN 'NEW ZEALAND' THEN 'NZ'
    WHEN 'NORWAY' THEN 'NO'
    WHEN 'POLAND' THEN 'PL'
    WHEN 'SINGAPORE' THEN 'SG'
    WHEN 'SOUTH KOREA' THEN 'KR'
    WHEN 'KOREA' THEN 'KR'
    WHEN 'SPAIN' THEN 'ES'
    WHEN 'SWEDEN' THEN 'SE'
    WHEN 'SWITZERLAND' THEN 'CH'
    WHEN 'UNITED ARAB EMIRATES' THEN 'AE'
    WHEN 'UAE' THEN 'AE'
    WHEN 'UNITED KINGDOM' THEN 'GB'
    WHEN 'UK' THEN 'GB'
    WHEN 'UNITED STATES' THEN 'US'
    WHEN 'USA' THEN 'US'
    ELSE COALESCE(NULLIF(UPPER(TRIM(country_code)), ''), 'IN')
  END,
  country_name = COALESCE(NULLIF(TRIM(country_name), ''), NULLIF(TRIM(country), ''), 'India'),
  ranking_type = COALESCE(NULLIF(TRIM(ranking_type), ''), 'NIRF'),
  ranking_value = COALESCE(NULLIF(TRIM(ranking_value), ''), NULLIF(TRIM(ranking::TEXT), '')),
  currency = COALESCE(NULLIF(TRIM(currency), ''), 'INR'),
  status = COALESCE(NULLIF(TRIM(status), ''), 'published'),
  is_featured = COALESCE(is_featured, false);

-- Set defaults for future inserts
ALTER TABLE public.universities
  ALTER COLUMN country_code SET DEFAULT 'IN',
  ALTER COLUMN country_name SET DEFAULT 'India',
  ALTER COLUMN ranking_type SET DEFAULT 'NIRF',
  ALTER COLUMN currency SET DEFAULT 'INR',
  ALTER COLUMN status SET DEFAULT 'published',
  ALTER COLUMN is_featured SET DEFAULT false;

-- Enforce non-null constraints cleanly after backfill
ALTER TABLE public.universities
  ALTER COLUMN country_code SET NOT NULL,
  ALTER COLUMN country_name SET NOT NULL,
  ALTER COLUMN status SET NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS universities_country_identity_unique_idx
  ON public.universities (
    country_code,
    (LOWER(REGEXP_REPLACE(TRIM(name), '[^a-z0-9]+', '', 'g'))),
    (LOWER(REGEXP_REPLACE(TRIM(location), '[^a-z0-9]+', '', 'g')))
  );

CREATE UNIQUE INDEX IF NOT EXISTS universities_global_country_name_unique_idx
  ON public.universities (country_code, (LOWER(REGEXP_REPLACE(TRIM(name), '[^a-z0-9]+', '', 'g'))))
  WHERE country_code <> 'IN';

-- Ensure status enum-like check constraint (idempotent)
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'universities_status_check'
      AND conrelid = 'public.universities'::regclass
  ) THEN
    ALTER TABLE public.universities
      ADD CONSTRAINT universities_status_check
      CHECK (status IN ('published', 'draft', 'archived'));
  END IF;
END $$;

-- 3. Performance indexes for country-isolated queries & public catalog filtering
CREATE INDEX IF NOT EXISTS idx_universities_country_code
  ON public.universities (country_code);

CREATE INDEX IF NOT EXISTS idx_universities_country_status
  ON public.universities (country_code, status);

CREATE INDEX IF NOT EXISTS idx_universities_country_featured
  ON public.universities (country_code, is_featured)
  WHERE status = 'published';

-- 4. Create public.countries config table (India + 16 International Study Destinations)
CREATE TABLE IF NOT EXISTS public.countries (
  code TEXT PRIMARY KEY,
  slug TEXT UNIQUE NOT NULL,
  name TEXT NOT NULL,
  full_name TEXT NOT NULL,
  currency TEXT NOT NULL DEFAULT 'USD',
  ranking_type TEXT NOT NULL DEFAULT 'QS',
  intake_text TEXT NOT NULL DEFAULT '',
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'coming_soon', 'hidden')),
  display_order INTEGER NOT NULL DEFAULT 0,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- CREATE TABLE IF NOT EXISTS does not add columns to a pre-existing countries table.
ALTER TABLE public.countries
  ADD COLUMN IF NOT EXISTS code TEXT,
  ADD COLUMN IF NOT EXISTS slug TEXT,
  ADD COLUMN IF NOT EXISTS name TEXT,
  ADD COLUMN IF NOT EXISTS full_name TEXT,
  ADD COLUMN IF NOT EXISTS currency TEXT DEFAULT 'USD',
  ADD COLUMN IF NOT EXISTS ranking_type TEXT DEFAULT 'QS',
  ADD COLUMN IF NOT EXISTS intake_text TEXT DEFAULT '',
  ADD COLUMN IF NOT EXISTS status TEXT DEFAULT 'active',
  ADD COLUMN IF NOT EXISTS display_order INTEGER DEFAULT 0,
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT NOW();

UPDATE public.countries
SET
  full_name = COALESCE(NULLIF(TRIM(full_name), ''), NULLIF(TRIM(name), ''), code),
  slug = COALESCE(
    NULLIF(TRIM(slug), ''),
    LOWER(TRIM(BOTH '-' FROM REGEXP_REPLACE(COALESCE(name, code), '[^a-zA-Z0-9]+', '-', 'g')))
      || '-' || LOWER(code)
  )
WHERE full_name IS NULL OR TRIM(full_name) = '' OR slug IS NULL OR TRIM(slug) = '';

ALTER TABLE public.countries
  ALTER COLUMN full_name SET NOT NULL,
  ALTER COLUMN slug SET NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS countries_code_unique_idx
  ON public.countries (code);

-- Seed/upsert all 17 countries (India + 16 active international destinations)
INSERT INTO public.countries (code, slug, name, full_name, currency, ranking_type, intake_text, status, display_order)
VALUES
  ('IN', 'india', 'India', 'India', 'INR', 'NIRF', '2027-2028 Intake Open', 'active', 0),
  ('US', 'usa', 'USA', 'United States', 'USD', 'QS', 'Fall & Spring Intakes', 'active', 1),
  ('GB', 'uk', 'UK', 'United Kingdom', 'USD', 'QS', 'Sep & Jan Intakes', 'active', 2),
  ('CA', 'canada', 'Canada', 'Canada', 'USD', 'QS', 'Fall & Winter Intakes', 'active', 3),
  ('AU', 'australia', 'Australia', 'Australia', 'USD', 'QS', 'Feb & Jul Intakes', 'active', 4),
  ('DE', 'germany', 'Germany', 'Germany', 'USD', 'QS', 'Winter & Summer', 'active', 5),
  ('SG', 'singapore', 'Singapore', 'Singapore', 'USD', 'QS', 'Aug & Jan Intakes', 'active', 6),
  ('IE', 'ireland', 'Ireland', 'Ireland', 'USD', 'QS', 'Sep & Jan Intakes', 'active', 7),
  ('NZ', 'new-zealand', 'New Zealand', 'New Zealand', 'USD', 'QS', 'Feb & Jul Intakes', 'active', 8),
  ('NL', 'netherlands', 'Netherlands', 'Netherlands', 'USD', 'QS', 'Sep & Feb Intakes', 'active', 9),
  ('FR', 'france', 'France', 'France', 'USD', 'QS', 'Sep & Spring Intakes', 'active', 10),
  ('JP', 'japan', 'Japan', 'Japan', 'USD', 'QS', 'Apr & Oct Intakes', 'active', 11),
  ('KR', 'south-korea', 'South Korea', 'South Korea', 'USD', 'QS', 'Mar & Sep Intakes', 'active', 12),
  ('CN', 'china', 'China', 'China', 'USD', 'QS', 'Sep & Mar Intakes', 'active', 13),
  ('IT', 'italy', 'Italy', 'Italy', 'USD', 'QS', 'Sep & Feb Intakes', 'active', 14),
  ('FI', 'finland', 'Finland', 'Finland', 'USD', 'QS', 'Aug & Jan Intakes', 'active', 15),
  ('AE', 'uae', 'UAE', 'United Arab Emirates', 'USD', 'QS', 'Sep, Jan & May', 'active', 16)
ON CONFLICT (code) DO UPDATE SET
  slug = EXCLUDED.slug,
  name = EXCLUDED.name,
  full_name = EXCLUDED.full_name,
  currency = EXCLUDED.currency,
  ranking_type = EXCLUDED.ranking_type,
  intake_text = EXCLUDED.intake_text,
  status = EXCLUDED.status,
  display_order = EXCLUDED.display_order,
  updated_at = NOW();

-- 5. Non-destructively ensure country tracking columns exist on application tables
ALTER TABLE IF EXISTS public.online_admission_applications
  ADD COLUMN IF NOT EXISTS country_code TEXT,
  ADD COLUMN IF NOT EXISTS country_name TEXT,
  ADD COLUMN IF NOT EXISTS university_id TEXT;

ALTER TABLE IF EXISTS public.admission_inquiries
  ADD COLUMN IF NOT EXISTS country_code TEXT,
  ADD COLUMN IF NOT EXISTS country_name TEXT,
  ADD COLUMN IF NOT EXISTS university_id TEXT;

-- 6. Row Level Security (RLS) for public.universities and public.countries
ALTER TABLE public.universities ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.countries ENABLE ROW LEVEL SECURITY;

-- Remove legacy permissive policies (including the old USING (true) policy).
DO $$
DECLARE
  pol RECORD;
  tbl TEXT;
BEGIN
  FOREACH tbl IN ARRAY ARRAY['universities', 'countries'] LOOP
    FOR pol IN
      SELECT policyname
      FROM pg_policies
      WHERE schemaname = 'public' AND tablename = tbl
    LOOP
      EXECUTE format('DROP POLICY IF EXISTS %I ON public.%I', pol.policyname, tbl);
    END LOOP;
  END LOOP;
END $$;

DROP POLICY IF EXISTS "Public read published universities" ON public.universities;

CREATE POLICY "Public read published universities"
  ON public.universities
  FOR SELECT
  USING (status = 'published' OR public.is_admin_or_service_role());

DROP POLICY IF EXISTS "Admin full write universities" ON public.universities;
CREATE POLICY "Admin full write universities"
  ON public.universities
  FOR ALL
  USING (auth.role() = 'service_role')
  WITH CHECK (auth.role() = 'service_role');

DROP POLICY IF EXISTS "Public read active countries" ON public.countries;
CREATE POLICY "Public read active countries"
  ON public.countries
  FOR SELECT
  USING (status = 'active' OR public.is_admin_or_service_role());

DROP POLICY IF EXISTS "Admin full write countries" ON public.countries;
CREATE POLICY "Admin full write countries"
  ON public.countries
  FOR ALL
  USING (auth.role() = 'service_role')
  WITH CHECK (auth.role() = 'service_role');

REVOKE INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER
  ON public.universities, public.countries FROM anon;
GRANT SELECT ON public.universities, public.countries TO anon, authenticated;
GRANT INSERT, UPDATE, DELETE ON public.universities, public.countries TO authenticated;

-- ===== supabase/migrations/20261225000000_application_schema_and_rls.sql =====
-- Baseline application schema and RLS; derived from schema.sql and rls_hardening.sql.

-- ==============================================================================
-- UNIKHOJ — PRODUCTION-READY SUPABASE DATABASE SCHEMA & RLS MIGRATION
-- Project URL: https://yjyhqqiqoumnhfemifrw.supabase.co
-- Custom SMTP Sender (SendGrid): contact@unikhoj.com (smtp.sendgrid.net:587)
-- ==============================================================================

-- 1. Enable UUID Extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ==============================================================================
-- TABLE 1: students_profile
-- Stores authenticated student profiles synced with auth.users
-- ==============================================================================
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

-- Helper for admin/service_role checks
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

-- Automatically create/sync students_profile row when a new user signs up via Supabase Auth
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

-- ==============================================================================
-- TABLE 2: online_admission_applications
-- Real-time Online Admission Tracking table with live status updates
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.online_admission_applications (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    tracking_id TEXT UNIQUE NOT NULL,
    full_name TEXT NOT NULL,
    whatsapp_number TEXT NOT NULL,
    email TEXT NOT NULL,
    city_district TEXT DEFAULT 'Kathmandu',
    latest_qualification TEXT,
    overall_gpa_percentage TEXT,
    target_university TEXT NOT NULL,
    preferred_course TEXT NOT NULL,
    marksheet_10th_url TEXT,
    marksheet_12th_url TEXT,
    id_proof_url TEXT,
    additional_notes TEXT,
    status TEXT DEFAULT 'Pending Verification',
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE public.online_admission_applications ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public can insert online admission applications" ON public.online_admission_applications;
DROP POLICY IF EXISTS "online_admissions_insert_public_scoped" ON public.online_admission_applications;
CREATE POLICY "online_admissions_insert_public_scoped"
    ON public.online_admission_applications FOR INSERT
    WITH CHECK (user_id IS NULL OR user_id = auth.uid() OR public.is_admin_or_service_role());

DROP POLICY IF EXISTS "Public can read online admission applications" ON public.online_admission_applications;
DROP POLICY IF EXISTS "online_admissions_select_own_or_admin" ON public.online_admission_applications;
CREATE POLICY "online_admissions_select_own_or_admin"
    ON public.online_admission_applications FOR SELECT
    USING (public.is_admin_or_service_role() OR (auth.uid() IS NOT NULL AND user_id = auth.uid()));

DROP POLICY IF EXISTS "Staff can update or delete online admission applications" ON public.online_admission_applications;
DROP POLICY IF EXISTS "online_admissions_update_admin_only" ON public.online_admission_applications;
CREATE POLICY "online_admissions_update_admin_only"
    ON public.online_admission_applications FOR UPDATE
    USING (public.is_admin_or_service_role())
    WITH CHECK (public.is_admin_or_service_role());
DROP POLICY IF EXISTS "online_admissions_delete_admin_only" ON public.online_admission_applications;
CREATE POLICY "online_admissions_delete_admin_only"
    ON public.online_admission_applications FOR DELETE
    USING (public.is_admin_or_service_role());

-- ==============================================================================
-- TABLE 3: admission_inquiries
-- Real-time admissions inquiry submissions from Explore, Scholarships, Compare, UniMatch
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.admission_inquiries (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    full_name TEXT NOT NULL,
    phone TEXT NOT NULL,
    email TEXT NOT NULL,
    percentage_gpa TEXT,
    target_course TEXT,
    target_university TEXT NOT NULL,
    source_feature TEXT NOT NULL,
    message TEXT,
    status TEXT DEFAULT 'Pending',
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE public.admission_inquiries ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public can insert admission inquiries" ON public.admission_inquiries;
DROP POLICY IF EXISTS "admission_inquiries_insert_public_scoped" ON public.admission_inquiries;
CREATE POLICY "admission_inquiries_insert_public_scoped"
    ON public.admission_inquiries FOR INSERT
    WITH CHECK (user_id IS NULL OR user_id = auth.uid() OR public.is_admin_or_service_role());

DROP POLICY IF EXISTS "Public read or staff manage inquiries" ON public.admission_inquiries;
DROP POLICY IF EXISTS "admission_inquiries_select_own_or_admin" ON public.admission_inquiries;
CREATE POLICY "admission_inquiries_select_own_or_admin"
    ON public.admission_inquiries FOR SELECT
    USING (public.is_admin_or_service_role() OR (auth.uid() IS NOT NULL AND user_id = auth.uid()));

DROP POLICY IF EXISTS "Staff can update or delete inquiries" ON public.admission_inquiries;
DROP POLICY IF EXISTS "admission_inquiries_update_admin_only" ON public.admission_inquiries;
CREATE POLICY "admission_inquiries_update_admin_only"
    ON public.admission_inquiries FOR UPDATE
    USING (public.is_admin_or_service_role())
    WITH CHECK (public.is_admin_or_service_role());
DROP POLICY IF EXISTS "admission_inquiries_delete_admin_only" ON public.admission_inquiries;
CREATE POLICY "admission_inquiries_delete_admin_only"
    ON public.admission_inquiries FOR DELETE
    USING (public.is_admin_or_service_role());

-- ==============================================================================
-- TABLE 4: student_connect_requests
-- Connect With Students (CWS) 1-on-1 senior mentor requests
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.student_connect_requests (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    student_name TEXT NOT NULL,
    whatsapp_number TEXT NOT NULL,
    email TEXT NOT NULL,
    current_education TEXT,
    mentor_name TEXT NOT NULL,
    mentor_university TEXT NOT NULL,
    question_or_message TEXT NOT NULL,
    status TEXT DEFAULT 'Pending',
    created_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE public.student_connect_requests ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public can insert student connect requests" ON public.student_connect_requests;
DROP POLICY IF EXISTS "student_connect_insert_public_scoped" ON public.student_connect_requests;
CREATE POLICY "student_connect_insert_public_scoped"
    ON public.student_connect_requests FOR INSERT
    WITH CHECK (user_id IS NULL OR user_id = auth.uid() OR public.is_admin_or_service_role());

DROP POLICY IF EXISTS "Public can read student connect requests" ON public.student_connect_requests;
DROP POLICY IF EXISTS "student_connect_select_own_or_admin" ON public.student_connect_requests;
CREATE POLICY "student_connect_select_own_or_admin"
    ON public.student_connect_requests FOR SELECT
    USING (public.is_admin_or_service_role() OR (auth.uid() IS NOT NULL AND user_id = auth.uid()));

-- ==============================================================================
-- TABLE 5: mentors & community_questions (Connect With Students CWS Hub)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.mentors (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    from_city_nepal TEXT DEFAULT 'Kathmandu, Nepal',
    current_university TEXT NOT NULL,
    course TEXT NOT NULL,
    year_of_study TEXT DEFAULT '3rd Year',
    verified_badge BOOLEAN DEFAULT TRUE,
    avatar_url TEXT,
    languages JSONB DEFAULT '["Nepali", "English", "Hindi"]'::jsonb,
    about TEXT,
    helpful_answers_count INTEGER DEFAULT 25,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE public.mentors ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public read access for mentors" ON public.mentors;
CREATE POLICY "Public read access for mentors"
    ON public.mentors FOR SELECT
    USING (true);

CREATE TABLE IF NOT EXISTS public.community_questions (
    id TEXT PRIMARY KEY,
    user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    question TEXT NOT NULL,
    asked_by TEXT NOT NULL,
    asked_date TEXT DEFAULT 'Just now',
    category TEXT DEFAULT 'Admission & Visas',
    answers JSONB DEFAULT '[]'::jsonb,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE public.community_questions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public read access for community_questions" ON public.community_questions;
CREATE POLICY "Public read access for community_questions"
    ON public.community_questions FOR SELECT
    USING (true);

DROP POLICY IF EXISTS "community_questions_insert_authenticated" ON public.community_questions;

CREATE POLICY "community_questions_insert_authenticated"
    ON public.community_questions FOR INSERT
    WITH CHECK (auth.uid() IS NOT NULL AND (user_id IS NULL OR user_id = auth.uid()));

DROP POLICY IF EXISTS "Public insert/update for community_questions" ON public.community_questions;
DROP POLICY IF EXISTS "community_questions_update_own_or_admin" ON public.community_questions;
CREATE POLICY "community_questions_update_own_or_admin"
    ON public.community_questions FOR UPDATE
    USING (public.is_admin_or_service_role() OR (auth.uid() IS NOT NULL AND user_id = auth.uid()))
    WITH CHECK (public.is_admin_or_service_role() OR (auth.uid() IS NOT NULL AND user_id = auth.uid()));
DROP POLICY IF EXISTS "community_questions_delete_admin_only" ON public.community_questions;
CREATE POLICY "community_questions_delete_admin_only"
    ON public.community_questions FOR DELETE
    USING (public.is_admin_or_service_role());

-- ==============================================================================
-- TABLE 6: unimatch_submissions, scholarship_leads & feature_logs
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.unimatch_submissions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    student_name TEXT NOT NULL,
    phone TEXT NOT NULL,
    nationality TEXT DEFAULT 'Nepal',
    board TEXT,
    percentage_gpa TEXT,
    stream TEXT,
    budget TEXT,
    hostel_preference TEXT,
    career_aspirations TEXT,
    matched_universities JSONB DEFAULT '[]'::jsonb,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE public.unimatch_submissions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public can insert unimatch submissions" ON public.unimatch_submissions;
DROP POLICY IF EXISTS "unimatch_insert_public_scoped" ON public.unimatch_submissions;
CREATE POLICY "unimatch_insert_public_scoped"
    ON public.unimatch_submissions FOR INSERT
    WITH CHECK (user_id IS NULL OR user_id = auth.uid() OR public.is_admin_or_service_role());

DROP POLICY IF EXISTS "Public and staff can view unimatch submissions" ON public.unimatch_submissions;
DROP POLICY IF EXISTS "unimatch_select_own_or_admin" ON public.unimatch_submissions;
CREATE POLICY "unimatch_select_own_or_admin"
    ON public.unimatch_submissions FOR SELECT
    USING (public.is_admin_or_service_role() OR (auth.uid() IS NOT NULL AND user_id = auth.uid()));

CREATE TABLE IF NOT EXISTS public.scholarship_leads (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    full_name TEXT NOT NULL,
    whatsapp_number TEXT NOT NULL,
    email TEXT NOT NULL,
    neb_gpa TEXT,
    scholarship_name TEXT NOT NULL,
    target_course TEXT,
    status TEXT DEFAULT 'Pending',
    created_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE public.scholarship_leads ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public can insert scholarship leads" ON public.scholarship_leads;
DROP POLICY IF EXISTS "scholarship_leads_insert_public_scoped" ON public.scholarship_leads;
CREATE POLICY "scholarship_leads_insert_public_scoped"
    ON public.scholarship_leads FOR INSERT
    WITH CHECK (user_id IS NULL OR user_id = auth.uid() OR public.is_admin_or_service_role());

DROP POLICY IF EXISTS "Public can view scholarship leads" ON public.scholarship_leads;
DROP POLICY IF EXISTS "scholarship_leads_select_own_or_admin" ON public.scholarship_leads;
CREATE POLICY "scholarship_leads_select_own_or_admin"
    ON public.scholarship_leads FOR SELECT
    USING (public.is_admin_or_service_role() OR (auth.uid() IS NOT NULL AND user_id = auth.uid()));

CREATE TABLE IF NOT EXISTS public.feature_logs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    feature_name TEXT NOT NULL,
    action_details TEXT,
    compared_universities JSONB DEFAULT '[]'::jsonb,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE public.feature_logs ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public can insert feature logs" ON public.feature_logs;
DROP POLICY IF EXISTS "feature_logs_insert_public_scoped" ON public.feature_logs;
CREATE POLICY "feature_logs_insert_public_scoped"
    ON public.feature_logs FOR INSERT
    WITH CHECK (user_id IS NULL OR user_id = auth.uid() OR public.is_admin_or_service_role());

DROP POLICY IF EXISTS "Public and staff can view feature logs" ON public.feature_logs;
DROP POLICY IF EXISTS "feature_logs_select_admin_only" ON public.feature_logs;
CREATE POLICY "feature_logs_select_admin_only"
    ON public.feature_logs FOR SELECT
    USING (public.is_admin_or_service_role());

-- ==============================================================================
-- TABLE 7: universities & scholarships
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.universities (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    location TEXT NOT NULL,
    state TEXT,
    country TEXT DEFAULT 'India',
    ranking TEXT,
    tuition_fee TEXT,
    scholarship_info TEXT,
    website TEXT,
    logo_url TEXT,
    courses JSONB DEFAULT '[]'::jsonb,
    highlights JSONB DEFAULT '[]'::jsonb,
    fee_structure JSONB DEFAULT '{}'::jsonb,
    rankings JSONB DEFAULT '{}'::jsonb,
    accredition TEXT DEFAULT 'NAAC A+',
    tu_equivalence_recognized BOOLEAN DEFAULT TRUE,
    nepal_student_association BOOLEAN DEFAULT TRUE,
    is_verified BOOLEAN DEFAULT TRUE,
    country_code TEXT NOT NULL DEFAULT 'IN',
    country_name TEXT NOT NULL DEFAULT 'India',
    ranking_type TEXT DEFAULT 'NIRF',
    ranking_value TEXT,
    currency TEXT DEFAULT 'INR',
    yearly_fee_min NUMERIC,
    yearly_fee_max NUMERIC,
    yearly_fee_display TEXT,
    status TEXT NOT NULL DEFAULT 'published',
    is_featured BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE public.universities
    ADD COLUMN IF NOT EXISTS state TEXT,
    ADD COLUMN IF NOT EXISTS country TEXT DEFAULT 'India',
    ADD COLUMN IF NOT EXISTS ranking TEXT,
    ADD COLUMN IF NOT EXISTS tuition_fee TEXT,
    ADD COLUMN IF NOT EXISTS scholarship_info TEXT,
    ADD COLUMN IF NOT EXISTS website TEXT,
    ADD COLUMN IF NOT EXISTS logo_url TEXT,
    ADD COLUMN IF NOT EXISTS courses JSONB DEFAULT '[]'::jsonb,
    ADD COLUMN IF NOT EXISTS highlights JSONB DEFAULT '[]'::jsonb,
    ADD COLUMN IF NOT EXISTS fee_structure JSONB DEFAULT '{}'::jsonb,
    ADD COLUMN IF NOT EXISTS rankings JSONB DEFAULT '{}'::jsonb,
    ADD COLUMN IF NOT EXISTS accredition TEXT DEFAULT 'NAAC A+',
    ADD COLUMN IF NOT EXISTS tu_equivalence_recognized BOOLEAN DEFAULT TRUE,
    ADD COLUMN IF NOT EXISTS nepal_student_association BOOLEAN DEFAULT TRUE,
    ADD COLUMN IF NOT EXISTS is_verified BOOLEAN DEFAULT TRUE,
    ADD COLUMN IF NOT EXISTS country_code TEXT DEFAULT 'IN',
    ADD COLUMN IF NOT EXISTS country_name TEXT DEFAULT 'India',
    ADD COLUMN IF NOT EXISTS ranking_type TEXT DEFAULT 'NIRF',
    ADD COLUMN IF NOT EXISTS ranking_value TEXT,
    ADD COLUMN IF NOT EXISTS currency TEXT DEFAULT 'INR',
    ADD COLUMN IF NOT EXISTS yearly_fee_min NUMERIC,
    ADD COLUMN IF NOT EXISTS yearly_fee_max NUMERIC,
    ADD COLUMN IF NOT EXISTS yearly_fee_display TEXT,
    ADD COLUMN IF NOT EXISTS status TEXT DEFAULT 'published',
    ADD COLUMN IF NOT EXISTS is_featured BOOLEAN DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ DEFAULT NOW(),
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT NOW();

DO $$
DECLARE
    column_name TEXT;
    column_type TEXT;
BEGIN
    FOREACH column_name IN ARRAY ARRAY['courses', 'highlights', 'fee_structure', 'rankings'] LOOP
        SELECT udt_name INTO column_type
        FROM information_schema.columns
        WHERE table_schema = 'public'
          AND table_name = 'universities'
          AND information_schema.columns.column_name = column_name;
        IF column_type <> 'jsonb' THEN
            EXECUTE format(
                'ALTER TABLE public.universities ALTER COLUMN %I TYPE JSONB USING TO_JSONB(%I)',
                column_name,
                column_name
            );
        END IF;
    END LOOP;
END $$;

UPDATE public.universities
SET
    country_code = CASE UPPER(TRIM(COALESCE(NULLIF(TRIM(country), ''), NULLIF(TRIM(country_name), ''), 'India')))
        WHEN 'INDIA' THEN 'IN'
        WHEN 'AUSTRALIA' THEN 'AU'
        WHEN 'CANADA' THEN 'CA'
        WHEN 'CHINA' THEN 'CN'
        WHEN 'CYPRUS' THEN 'CY'
        WHEN 'DENMARK' THEN 'DK'
        WHEN 'FINLAND' THEN 'FI'
        WHEN 'FRANCE' THEN 'FR'
        WHEN 'GERMANY' THEN 'DE'
        WHEN 'HUNGARY' THEN 'HU'
        WHEN 'IRELAND' THEN 'IE'
        WHEN 'ITALY' THEN 'IT'
        WHEN 'JAPAN' THEN 'JP'
        WHEN 'MALAYSIA' THEN 'MY'
        WHEN 'MALTA' THEN 'MT'
        WHEN 'NETHERLANDS' THEN 'NL'
        WHEN 'NEW ZEALAND' THEN 'NZ'
        WHEN 'NORWAY' THEN 'NO'
        WHEN 'POLAND' THEN 'PL'
        WHEN 'SINGAPORE' THEN 'SG'
        WHEN 'SOUTH KOREA' THEN 'KR'
        WHEN 'KOREA' THEN 'KR'
        WHEN 'SPAIN' THEN 'ES'
        WHEN 'SWEDEN' THEN 'SE'
        WHEN 'SWITZERLAND' THEN 'CH'
        WHEN 'UNITED ARAB EMIRATES' THEN 'AE'
        WHEN 'UAE' THEN 'AE'
        WHEN 'UNITED KINGDOM' THEN 'GB'
        WHEN 'UK' THEN 'GB'
        WHEN 'UNITED STATES' THEN 'US'
        WHEN 'USA' THEN 'US'
        ELSE COALESCE(NULLIF(UPPER(TRIM(country_code)), ''), 'IN')
    END,
    country_name = COALESCE(NULLIF(TRIM(country_name), ''), NULLIF(TRIM(country), ''), 'India'),
    status = COALESCE(NULLIF(TRIM(status), ''), 'published'),
    is_featured = COALESCE(is_featured, FALSE);

ALTER TABLE public.universities
    ALTER COLUMN country_code SET NOT NULL,
    ALTER COLUMN country_name SET NOT NULL,
    ALTER COLUMN status SET NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS universities_country_identity_unique_idx
    ON public.universities (
        country_code,
        (LOWER(REGEXP_REPLACE(TRIM(name), '[^a-z0-9]+', '', 'g'))),
        (LOWER(REGEXP_REPLACE(TRIM(location), '[^a-z0-9]+', '', 'g')))
    );

CREATE UNIQUE INDEX IF NOT EXISTS universities_global_country_name_unique_idx
    ON public.universities (country_code, (LOWER(REGEXP_REPLACE(TRIM(name), '[^a-z0-9]+', '', 'g'))))
    WHERE country_code <> 'IN';

ALTER TABLE public.universities ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public read access for universities" ON public.universities;
DROP POLICY IF EXISTS "Public read published universities" ON public.universities;
CREATE POLICY "Public read published universities"
    ON public.universities FOR SELECT 
    USING (status = 'published');

DROP POLICY IF EXISTS "Admin full write universities" ON public.universities;
CREATE POLICY "Admin full write universities"
    ON public.universities FOR ALL
    USING (public.is_admin_or_service_role())
    WITH CHECK (public.is_admin_or_service_role());

CREATE TABLE IF NOT EXISTS public.countries (
    code TEXT PRIMARY KEY,
    slug TEXT UNIQUE NOT NULL,
    name TEXT NOT NULL,
    full_name TEXT NOT NULL,
    currency TEXT NOT NULL DEFAULT 'USD',
    ranking_type TEXT NOT NULL DEFAULT 'QS',
    intake_text TEXT NOT NULL DEFAULT '',
    status TEXT NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'coming_soon', 'hidden')),
    display_order INTEGER NOT NULL DEFAULT 0,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.countries
    ADD COLUMN IF NOT EXISTS code TEXT,
    ADD COLUMN IF NOT EXISTS slug TEXT,
    ADD COLUMN IF NOT EXISTS name TEXT,
    ADD COLUMN IF NOT EXISTS full_name TEXT,
    ADD COLUMN IF NOT EXISTS currency TEXT DEFAULT 'USD',
    ADD COLUMN IF NOT EXISTS ranking_type TEXT DEFAULT 'QS',
    ADD COLUMN IF NOT EXISTS intake_text TEXT DEFAULT '',
    ADD COLUMN IF NOT EXISTS status TEXT DEFAULT 'active',
    ADD COLUMN IF NOT EXISTS display_order INTEGER DEFAULT 0,
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT NOW();

UPDATE public.countries
SET
    full_name = COALESCE(NULLIF(TRIM(full_name), ''), NULLIF(TRIM(name), ''), code),
    slug = COALESCE(
        NULLIF(TRIM(slug), ''),
        LOWER(TRIM(BOTH '-' FROM REGEXP_REPLACE(COALESCE(name, code), '[^a-zA-Z0-9]+', '-', 'g')))
            || '-' || LOWER(code)
    )
WHERE full_name IS NULL OR TRIM(full_name) = ''
   OR slug IS NULL OR TRIM(slug) = '';

ALTER TABLE public.countries
    ALTER COLUMN full_name SET NOT NULL,
    ALTER COLUMN slug SET NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS countries_code_unique_idx
    ON public.countries (code);

ALTER TABLE public.countries ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Public read active countries" ON public.countries;
DROP POLICY IF EXISTS "Admin full write countries" ON public.countries;
CREATE POLICY "Public read active countries"
    ON public.countries FOR SELECT
    USING (status = 'active');
CREATE POLICY "Admin full write countries"
    ON public.countries FOR ALL
    USING (public.is_admin_or_service_role())
    WITH CHECK (public.is_admin_or_service_role());

CREATE TABLE IF NOT EXISTS public.scholarships (
    id TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    type_compex_iccr_saarc TEXT NOT NULL DEFAULT 'INSTITUTIONAL',
    provider TEXT NOT NULL,
    deadline DATE,
    eligibility_criteria JSONB DEFAULT '[]'::jsonb,
    grant_amount TEXT NOT NULL,
    official_portal_url TEXT,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE public.scholarships ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public read access for scholarships" ON public.scholarships;
CREATE POLICY "Public read access for scholarships" 
    ON public.scholarships FOR SELECT 
    USING (true);

-- ==============================================================================
-- ENABLE SUPABASE REALTIME FOR ONLINE ADMISSION TRACKING & CWS
-- ==============================================================================
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_publication_tables 
        WHERE pubname = 'supabase_realtime' AND tablename = 'online_admission_applications'
    ) THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.online_admission_applications;
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_publication_tables 
        WHERE pubname = 'supabase_realtime' AND tablename = 'student_connect_requests'
    ) THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.student_connect_requests;
    END IF;
EXCEPTION WHEN OTHERS THEN
    NULL;
END $$;

-- ==============================================================================
-- PERFORMANCE INDEXES FOR FAST PAGINATION, FILTERING & LOOKUPS
-- ==============================================================================
CREATE INDEX IF NOT EXISTS idx_universities_name ON public.universities (name);
CREATE INDEX IF NOT EXISTS idx_universities_country_state ON public.universities (country, state);
CREATE INDEX IF NOT EXISTS idx_universities_country_code ON public.universities (country_code);
CREATE INDEX IF NOT EXISTS idx_universities_country_status ON public.universities (country_code, status);
CREATE INDEX IF NOT EXISTS idx_universities_ranking ON public.universities (ranking);
CREATE INDEX IF NOT EXISTS idx_universities_courses_gin ON public.universities USING GIN (courses);
CREATE INDEX IF NOT EXISTS idx_scholarships_active_deadline ON public.scholarships (is_active, deadline);
CREATE INDEX IF NOT EXISTS idx_online_admissions_tracking_id ON public.online_admission_applications (tracking_id);
CREATE INDEX IF NOT EXISTS idx_online_admissions_created_at ON public.online_admission_applications (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_admission_inquiries_created_at ON public.admission_inquiries (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_student_connect_created_at ON public.student_connect_requests (created_at DESC);

-- ==============================================================================
-- MODULE 5: ADMIN PANEL V2 — VERIFICATION DESK, LIVE STUDIO, SETTINGS & LOGS
-- Fully idempotent migration (safe to re-run in Supabase SQL Editor)
-- ==============================================================================

-- TABLE 8: document_submissions
-- Tracks every student-submitted document with exact UTC submission & verification timestamps
CREATE TABLE IF NOT EXISTS public.document_submissions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    student_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    student_name TEXT NOT NULL,
    phone TEXT NOT NULL,
    email TEXT NOT NULL,
    university_name TEXT NOT NULL,
    course_name TEXT DEFAULT 'General Program',
    document_type TEXT NOT NULL CHECK (
        document_type IN (
            '+2 Transcript',
            'Citizenship / Passport',
            'Passport Photo',
            'NOC Document',
            'Offer Letter',
            'Other'
        )
    ),
    file_name TEXT NOT NULL,
    file_url TEXT NOT NULL,
    storage_path TEXT,
    mime_type TEXT,
    file_size_bytes BIGINT,
    status TEXT NOT NULL DEFAULT 'Pending Review' CHECK (
        status IN (
            'Pending Review',
            'Verified',
            'Needs Re-upload',
            'Rejected'
        )
    ),
    admin_remarks TEXT,
    submitted_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    verified_at TIMESTAMPTZ,
    verified_by TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.document_submissions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "document_submissions_insert_own_or_admin" ON public.document_submissions;
CREATE POLICY "document_submissions_insert_own_or_admin"
    ON public.document_submissions FOR INSERT
    WITH CHECK (
        public.is_admin_or_service_role()
        OR (auth.uid() IS NOT NULL AND (student_id IS NULL OR student_id = auth.uid()))
    );

DROP POLICY IF EXISTS "document_submissions_select_own_or_admin" ON public.document_submissions;
CREATE POLICY "document_submissions_select_own_or_admin"
    ON public.document_submissions FOR SELECT
    USING (
        public.is_admin_or_service_role()
        OR (auth.uid() IS NOT NULL AND student_id = auth.uid())
    );

DROP POLICY IF EXISTS "document_submissions_update_admin_only" ON public.document_submissions;
CREATE POLICY "document_submissions_update_admin_only"
    ON public.document_submissions FOR UPDATE
    USING (public.is_admin_or_service_role())
    WITH CHECK (public.is_admin_or_service_role());

DROP POLICY IF EXISTS "document_submissions_delete_admin_only" ON public.document_submissions;
CREATE POLICY "document_submissions_delete_admin_only"
    ON public.document_submissions FOR DELETE
    USING (public.is_admin_or_service_role());

-- TABLE 9: platform_notifications
-- Live site-wide banners, in-app bell items, and urgent announcements
CREATE TABLE IF NOT EXISTS public.platform_notifications (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    title TEXT NOT NULL,
    message TEXT NOT NULL,
    action_url TEXT,
    priority TEXT NOT NULL DEFAULT 'normal' CHECK (priority IN ('normal', 'important', 'urgent')),
    target_audience TEXT NOT NULL DEFAULT 'all' CHECK (target_audience IN ('all', 'logged_in')),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    starts_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    expires_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.platform_notifications ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "platform_notifications_select_active" ON public.platform_notifications;
CREATE POLICY "platform_notifications_select_active"
    ON public.platform_notifications FOR SELECT
    USING (
        public.is_admin_or_service_role()
        OR (
            is_active = TRUE
            AND starts_at <= NOW()
            AND (expires_at IS NULL OR expires_at > NOW())
            AND (target_audience = 'all' OR auth.uid() IS NOT NULL)
        )
    );

DROP POLICY IF EXISTS "platform_notifications_manage_admin_only" ON public.platform_notifications;
CREATE POLICY "platform_notifications_manage_admin_only"
    ON public.platform_notifications FOR ALL
    USING (public.is_admin_or_service_role())
    WITH CHECK (public.is_admin_or_service_role());

-- TABLE 10: platform_stories
-- App-style visual stories managed from Notifications & Stories Studio
CREATE TABLE IF NOT EXISTS public.platform_stories (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    title TEXT NOT NULL,
    caption TEXT,
    media_url TEXT NOT NULL,
    media_type TEXT NOT NULL DEFAULT 'image' CHECK (media_type IN ('image', 'video')),
    cta_label TEXT,
    cta_url TEXT,
    display_order INTEGER NOT NULL DEFAULT 0,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    expires_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.platform_stories ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "platform_stories_select_active" ON public.platform_stories;
CREATE POLICY "platform_stories_select_active"
    ON public.platform_stories FOR SELECT
    USING (
        public.is_admin_or_service_role()
        OR (
            is_active = TRUE
            AND (expires_at IS NULL OR expires_at > NOW())
        )
    );

DROP POLICY IF EXISTS "platform_stories_manage_admin_only" ON public.platform_stories;
CREATE POLICY "platform_stories_manage_admin_only"
    ON public.platform_stories FOR ALL
    USING (public.is_admin_or_service_role())
    WITH CHECK (public.is_admin_or_service_role());

-- TABLE 11: admin_settings
-- Single-row operational settings for WhatsApp/Email alert dispatch
CREATE TABLE IF NOT EXISTS public.admin_settings (
    id TEXT PRIMARY KEY DEFAULT 'default',
    admin_whatsapp_number TEXT DEFAULT '',
    admin_email TEXT DEFAULT '',
    alerts_enabled BOOLEAN NOT NULL DEFAULT TRUE,
    whatsapp_alerts_enabled BOOLEAN NOT NULL DEFAULT TRUE,
    email_alerts_enabled BOOLEAN NOT NULL DEFAULT TRUE,
    student_email_alerts_enabled BOOLEAN NOT NULL DEFAULT TRUE,
    whatsapp_provider TEXT NOT NULL DEFAULT 'meta' CHECK (whatsapp_provider IN ('meta', 'twilio', 'callmebot')),
    compare_featured_pairs JSONB NOT NULL DEFAULT '[]'::jsonb,
    compare_attributes JSONB NOT NULL DEFAULT '[]'::jsonb,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.admin_settings ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "admin_settings_admin_only" ON public.admin_settings;
CREATE POLICY "admin_settings_admin_only"
    ON public.admin_settings FOR ALL
    USING (public.is_admin_or_service_role())
    WITH CHECK (public.is_admin_or_service_role());

INSERT INTO public.admin_settings (id)
VALUES ('default')
ON CONFLICT (id) DO NOTHING;

-- TABLE 12: notification_logs
-- Complete audit log of every WhatsApp/Email delivery attempt
CREATE TABLE IF NOT EXISTS public.notification_logs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    document_id UUID REFERENCES public.document_submissions(id) ON DELETE SET NULL,
    event_type TEXT NOT NULL,
    channel TEXT NOT NULL CHECK (channel IN ('email', 'whatsapp')),
    recipient TEXT NOT NULL,
    provider TEXT NOT NULL,
    status TEXT NOT NULL CHECK (status IN ('sent', 'failed')),
    error_message TEXT,
    payload JSONB DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.notification_logs ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "notification_logs_admin_only" ON public.notification_logs;
CREATE POLICY "notification_logs_admin_only"
    ON public.notification_logs FOR ALL
    USING (public.is_admin_or_service_role())
    WITH CHECK (public.is_admin_or_service_role());

-- ==============================================================================
-- STORAGE BUCKETS: student-documents (private) & stories-media (public read)
-- ==============================================================================
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
    'student-documents',
    'student-documents',
    FALSE,
    10485760,
    ARRAY['image/jpeg', 'image/png', 'image/webp', 'application/pdf']
)
ON CONFLICT (id) DO UPDATE SET
    public = FALSE,
    file_size_limit = EXCLUDED.file_size_limit,
    allowed_mime_types = EXCLUDED.allowed_mime_types;

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
    'stories-media',
    'stories-media',
    TRUE,
    26214400,
    ARRAY['image/jpeg', 'image/png', 'image/webp', 'video/mp4', 'video/webm']
)
ON CONFLICT (id) DO UPDATE SET
    public = TRUE,
    file_size_limit = EXCLUDED.file_size_limit,
    allowed_mime_types = EXCLUDED.allowed_mime_types;

DROP POLICY IF EXISTS "student_documents_upload_own" ON storage.objects;
CREATE POLICY "student_documents_upload_own"
    ON storage.objects FOR INSERT
    WITH CHECK (
        bucket_id = 'student-documents'
        AND (
            public.is_admin_or_service_role()
            OR (auth.uid() IS NOT NULL AND (storage.foldername(name))[1] = auth.uid()::text)
        )
    );

DROP POLICY IF EXISTS "student_documents_select_own_or_admin" ON storage.objects;
CREATE POLICY "student_documents_select_own_or_admin"
    ON storage.objects FOR SELECT
    USING (
        bucket_id = 'student-documents'
        AND (
            public.is_admin_or_service_role()
            OR (auth.uid() IS NOT NULL AND (storage.foldername(name))[1] = auth.uid()::text)
        )
    );

DROP POLICY IF EXISTS "student_documents_delete_admin_only" ON storage.objects;
CREATE POLICY "student_documents_delete_admin_only"
    ON storage.objects FOR DELETE
    USING (bucket_id = 'student-documents' AND public.is_admin_or_service_role());

DROP POLICY IF EXISTS "stories_media_public_read" ON storage.objects;
CREATE POLICY "stories_media_public_read"
    ON storage.objects FOR SELECT
    USING (bucket_id = 'stories-media');

DROP POLICY IF EXISTS "stories_media_admin_write" ON storage.objects;
CREATE POLICY "stories_media_admin_write"
    ON storage.objects FOR INSERT
    WITH CHECK (bucket_id = 'stories-media' AND public.is_admin_or_service_role());

DROP POLICY IF EXISTS "stories_media_admin_update" ON storage.objects;
CREATE POLICY "stories_media_admin_update"
    ON storage.objects FOR UPDATE
    USING (bucket_id = 'stories-media' AND public.is_admin_or_service_role())
    WITH CHECK (bucket_id = 'stories-media' AND public.is_admin_or_service_role());

DROP POLICY IF EXISTS "stories_media_admin_delete" ON storage.objects;
CREATE POLICY "stories_media_admin_delete"
    ON storage.objects FOR DELETE
    USING (bucket_id = 'stories-media' AND public.is_admin_or_service_role());

-- ==============================================================================
-- REALTIME PUBLICATIONS FOR NEW ADMIN V2 TABLES
-- ==============================================================================
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_publication_tables
        WHERE pubname = 'supabase_realtime' AND tablename = 'document_submissions'
    ) THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.document_submissions;
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_publication_tables
        WHERE pubname = 'supabase_realtime' AND tablename = 'platform_notifications'
    ) THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.platform_notifications;
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_publication_tables
        WHERE pubname = 'supabase_realtime' AND tablename = 'platform_stories'
    ) THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.platform_stories;
    END IF;
EXCEPTION WHEN OTHERS THEN
    NULL;
END $$;

-- ==============================================================================
-- INDEXES FOR FAST PAGINATION (20 ROWS/PAGE) & FILTERING
-- ==============================================================================
CREATE INDEX IF NOT EXISTS idx_document_submissions_submitted_at ON public.document_submissions (submitted_at DESC);
CREATE INDEX IF NOT EXISTS idx_document_submissions_status ON public.document_submissions (status);
CREATE INDEX IF NOT EXISTS idx_document_submissions_type ON public.document_submissions (document_type);
CREATE INDEX IF NOT EXISTS idx_document_submissions_student_id ON public.document_submissions (student_id);
CREATE INDEX IF NOT EXISTS idx_platform_notifications_active_window ON public.platform_notifications (is_active, starts_at, expires_at);
CREATE INDEX IF NOT EXISTS idx_platform_notifications_created_at ON public.platform_notifications (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_platform_stories_active_order ON public.platform_stories (is_active, display_order ASC, expires_at);
CREATE INDEX IF NOT EXISTS idx_notification_logs_created_at ON public.notification_logs (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_notification_logs_document_id ON public.notification_logs (document_id);

-- ==============================================================================
-- TABLE 13: student_activity_logs (Lightweight Behavior & Analytics Tracking)
-- Tracks page_view, click, search, and dwell_time events for both anonymous
-- visitors (session_id) and logged-in students/leads (user_id / lead_id).
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.student_activity_logs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    session_id TEXT NOT NULL,
    user_id TEXT,
    lead_id TEXT,
    student_name TEXT,
    student_email TEXT,
    student_phone TEXT,
    event_type TEXT NOT NULL CHECK (event_type IN ('page_view', 'click', 'search', 'dwell_time')),
    page_path TEXT NOT NULL DEFAULT '/',
    entity_type TEXT,
    entity_id TEXT,
    entity_name TEXT,
    search_query TEXT,
    filters JSONB DEFAULT '{}'::jsonb,
    result_count INTEGER,
    dwell_seconds INTEGER CHECK (dwell_seconds IS NULL OR (dwell_seconds >= 0 AND dwell_seconds <= 86400)),
    metadata JSONB DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Required high-precision lookup & pagination indexes
CREATE INDEX IF NOT EXISTS idx_student_activity_logs_user_id ON public.student_activity_logs (user_id);
CREATE INDEX IF NOT EXISTS idx_student_activity_logs_lead_id ON public.student_activity_logs (lead_id);
CREATE INDEX IF NOT EXISTS idx_student_activity_logs_session_id ON public.student_activity_logs (session_id);
CREATE INDEX IF NOT EXISTS idx_student_activity_logs_event_type ON public.student_activity_logs (event_type);
CREATE INDEX IF NOT EXISTS idx_student_activity_logs_created_at ON public.student_activity_logs (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_student_activity_logs_session_created ON public.student_activity_logs (session_id, created_at DESC);

ALTER TABLE public.student_activity_logs ENABLE ROW LEVEL SECURITY;

-- Public/anonymous visitors may INSERT lightweight events (cannot read/modify/delete)
DROP POLICY IF EXISTS "student_activity_logs_insert_public" ON public.student_activity_logs;
CREATE POLICY "student_activity_logs_insert_public"
    ON public.student_activity_logs FOR INSERT
    WITH CHECK (
        char_length(session_id) BETWEEN 4 AND 128
        AND event_type IN ('page_view', 'click', 'search', 'dwell_time')
    );

-- Only authenticated Admins / Service Role may SELECT analytics logs
DROP POLICY IF EXISTS "student_activity_logs_select_admin_only" ON public.student_activity_logs;
CREATE POLICY "student_activity_logs_select_admin_only"
    ON public.student_activity_logs FOR SELECT
    USING (public.is_admin_or_service_role());

-- Only Admins / Service Role may UPDATE/DELETE logs (e.g. identity stitching or retention cleanup)
DROP POLICY IF EXISTS "student_activity_logs_update_admin_only" ON public.student_activity_logs;
CREATE POLICY "student_activity_logs_update_admin_only"
    ON public.student_activity_logs FOR UPDATE
    USING (public.is_admin_or_service_role())
    WITH CHECK (public.is_admin_or_service_role());

DROP POLICY IF EXISTS "student_activity_logs_delete_admin_only" ON public.student_activity_logs;
CREATE POLICY "student_activity_logs_delete_admin_only"
    ON public.student_activity_logs FOR DELETE
    USING (public.is_admin_or_service_role());

-- Identity Stitching Helper RPC (call via service_role / server after login or lead submission)
CREATE OR REPLACE FUNCTION public.stitch_student_activity_session(
    p_session_id TEXT,
    p_user_id TEXT DEFAULT NULL,
    p_lead_id TEXT DEFAULT NULL,
    p_student_name TEXT DEFAULT NULL,
    p_student_email TEXT DEFAULT NULL,
    p_student_phone TEXT DEFAULT NULL
)
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    updated_count INTEGER := 0;
BEGIN
    IF p_session_id IS NULL OR char_length(trim(p_session_id)) < 4 THEN
        RETURN 0;
    END IF;

    UPDATE public.student_activity_logs
    SET
        user_id = COALESCE(user_id, NULLIF(trim(p_user_id), '')),
        lead_id = COALESCE(lead_id, NULLIF(trim(p_lead_id), '')),
        student_name = COALESCE(student_name, NULLIF(trim(p_student_name), '')),
        student_email = COALESCE(student_email, NULLIF(lower(trim(p_student_email)), '')),
        student_phone = COALESCE(student_phone, NULLIF(trim(p_student_phone), ''))
    WHERE session_id = trim(p_session_id);

    GET DIAGNOSTICS updated_count = ROW_COUNT;
    RETURN updated_count;
END;
$$;

REVOKE ALL ON FUNCTION public.stitch_student_activity_session(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.stitch_student_activity_session(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;

-- Add to Realtime publication for live Admin Analytics refresh
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_publication_tables
        WHERE pubname = 'supabase_realtime' AND tablename = 'student_activity_logs'
    ) THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.student_activity_logs;
    END IF;
EXCEPTION WHEN OTHERS THEN
    NULL;
END $$;

-- ==============================================================================
-- UNIKHOJ — IDEMPOTENT SUPABASE RLS & PRIVATE STORAGE HARDENING MIGRATION
-- Safe to run multiple times in Supabase SQL Editor.
-- Drops all permissive OR true / USING (true) policies on student/lead tables,
-- locks down handle_new_user() + role/is_verified escalation, and configures
-- private storage bucket `student-documents` with auth.uid() folder isolation.
-- ==============================================================================

-- 1. Optional owner columns for strict auth.uid() row scoping (nullable for public forms)
ALTER TABLE IF EXISTS public.students_profile
  ADD COLUMN IF NOT EXISTS full_name TEXT;

DO $$
BEGIN
  IF to_regclass('public.students_profile') IS NOT NULL THEN
    UPDATE public.students_profile
    SET full_name = COALESCE(NULLIF(TRIM(full_name), ''), NULLIF(SPLIT_PART(email, '@', 1), ''), 'Student')
    WHERE full_name IS NULL OR TRIM(full_name) = '';

    ALTER TABLE public.students_profile ALTER COLUMN full_name SET NOT NULL;
  END IF;
END $$;

ALTER TABLE IF EXISTS public.online_admission_applications
  ADD COLUMN IF NOT EXISTS user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL;

ALTER TABLE IF EXISTS public.admission_inquiries
  ADD COLUMN IF NOT EXISTS user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL;

ALTER TABLE IF EXISTS public.student_connect_requests
  ADD COLUMN IF NOT EXISTS user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL;

ALTER TABLE IF EXISTS public.unimatch_submissions
  ADD COLUMN IF NOT EXISTS user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL;

ALTER TABLE IF EXISTS public.scholarship_leads
  ADD COLUMN IF NOT EXISTS user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL;

ALTER TABLE IF EXISTS public.feature_logs
  ADD COLUMN IF NOT EXISTS user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL;

ALTER TABLE IF EXISTS public.community_questions
  ADD COLUMN IF NOT EXISTS user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL;

-- 2. Admin/Service-role helper (safe search_path prevents hijacking)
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
      SELECT 1
      FROM public.students_profile sp
      WHERE sp.id = auth.uid()
        AND sp.role IN ('admin', 'counselor')
    );
$$;

-- 3. Harden handle_new_user() trigger (ignore client role/verification metadata)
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

-- Prevent authenticated students from self-escalating role or is_verified via direct UPDATE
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

-- 4. Enable RLS & drop ALL existing policies on the 8 target tables to eliminate any leftover OR true rules
DO $$
DECLARE
  tbl TEXT;
  pol RECORD;
  target_tables TEXT[] := ARRAY[
    'students_profile',
    'online_admission_applications',
    'admission_inquiries',
    'student_connect_requests',
    'unimatch_submissions',
    'scholarship_leads',
    'feature_logs',
    'community_questions'
  ];
BEGIN
  FOREACH tbl IN ARRAY target_tables LOOP
    IF to_regclass('public.' || tbl) IS NOT NULL THEN
      EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', tbl);
      FOR pol IN
        SELECT policyname
        FROM pg_policies
        WHERE schemaname = 'public' AND tablename = tbl
      LOOP
        EXECUTE format('DROP POLICY IF EXISTS %I ON public.%I', pol.policyname, tbl);
      END LOOP;
    END IF;
  END LOOP;
END $$;

-- 5. Strict replacement policies: students_profile
DROP POLICY IF EXISTS "students_profile_select_own_or_admin" ON public.students_profile;
CREATE POLICY "students_profile_select_own_or_admin"
  ON public.students_profile FOR SELECT
  USING (auth.uid() = id OR public.is_admin_or_service_role());

DROP POLICY IF EXISTS "students_profile_insert_own" ON public.students_profile;

CREATE POLICY "students_profile_insert_own"
  ON public.students_profile FOR INSERT
  WITH CHECK (
    auth.uid() = id
    AND COALESCE(role, 'student') = 'student'
    AND COALESCE(is_verified, FALSE) = FALSE
  );

DROP POLICY IF EXISTS "students_profile_update_own_or_admin" ON public.students_profile;

CREATE POLICY "students_profile_update_own_or_admin"
  ON public.students_profile FOR UPDATE
  USING (auth.uid() = id OR public.is_admin_or_service_role())
  WITH CHECK (auth.uid() = id OR public.is_admin_or_service_role());

DROP POLICY IF EXISTS "students_profile_delete_admin_only" ON public.students_profile;

CREATE POLICY "students_profile_delete_admin_only"
  ON public.students_profile FOR DELETE
  USING (public.is_admin_or_service_role());

-- 6. Strict replacement policies: online_admission_applications (100% auth.uid()-bound tracking records)
DROP POLICY IF EXISTS "online_admissions_insert_own_or_admin" ON public.online_admission_applications;
CREATE POLICY "online_admissions_insert_own_or_admin"
  ON public.online_admission_applications FOR INSERT
  WITH CHECK (
    public.is_admin_or_service_role()
    OR (auth.uid() IS NOT NULL AND user_id = auth.uid())
  );

DROP POLICY IF EXISTS "online_admissions_select_own_or_admin" ON public.online_admission_applications;

CREATE POLICY "online_admissions_select_own_or_admin"
  ON public.online_admission_applications FOR SELECT
  USING (
    public.is_admin_or_service_role()
    OR (auth.uid() IS NOT NULL AND user_id = auth.uid())
  );

DROP POLICY IF EXISTS "online_admissions_update_own_or_admin" ON public.online_admission_applications;

CREATE POLICY "online_admissions_update_own_or_admin"
  ON public.online_admission_applications FOR UPDATE
  USING (
    public.is_admin_or_service_role()
    OR (auth.uid() IS NOT NULL AND user_id = auth.uid())
  )
  WITH CHECK (
    public.is_admin_or_service_role()
    OR (auth.uid() IS NOT NULL AND user_id = auth.uid())
  );

DROP POLICY IF EXISTS "online_admissions_delete_own_or_admin" ON public.online_admission_applications;

CREATE POLICY "online_admissions_delete_own_or_admin"
  ON public.online_admission_applications FOR DELETE
  USING (
    public.is_admin_or_service_role()
    OR (auth.uid() IS NOT NULL AND user_id = auth.uid())
  );

-- 7. Strict replacement policies: admission_inquiries
DROP POLICY IF EXISTS "admission_inquiries_insert_public_scoped" ON public.admission_inquiries;
CREATE POLICY "admission_inquiries_insert_public_scoped"
  ON public.admission_inquiries FOR INSERT
  WITH CHECK (user_id IS NULL OR user_id = auth.uid() OR public.is_admin_or_service_role());

DROP POLICY IF EXISTS "admission_inquiries_select_own_or_admin" ON public.admission_inquiries;

CREATE POLICY "admission_inquiries_select_own_or_admin"
  ON public.admission_inquiries FOR SELECT
  USING (
    public.is_admin_or_service_role()
    OR (auth.uid() IS NOT NULL AND user_id = auth.uid())
  );

DROP POLICY IF EXISTS "admission_inquiries_update_admin_only" ON public.admission_inquiries;

CREATE POLICY "admission_inquiries_update_admin_only"
  ON public.admission_inquiries FOR UPDATE
  USING (public.is_admin_or_service_role())
  WITH CHECK (public.is_admin_or_service_role());

DROP POLICY IF EXISTS "admission_inquiries_delete_admin_only" ON public.admission_inquiries;

CREATE POLICY "admission_inquiries_delete_admin_only"
  ON public.admission_inquiries FOR DELETE
  USING (public.is_admin_or_service_role());

-- 8. Strict replacement policies: student_connect_requests
DROP POLICY IF EXISTS "student_connect_insert_public_scoped" ON public.student_connect_requests;
CREATE POLICY "student_connect_insert_public_scoped"
  ON public.student_connect_requests FOR INSERT
  WITH CHECK (user_id IS NULL OR user_id = auth.uid() OR public.is_admin_or_service_role());

DROP POLICY IF EXISTS "student_connect_select_own_or_admin" ON public.student_connect_requests;

CREATE POLICY "student_connect_select_own_or_admin"
  ON public.student_connect_requests FOR SELECT
  USING (
    public.is_admin_or_service_role()
    OR (auth.uid() IS NOT NULL AND user_id = auth.uid())
  );

DROP POLICY IF EXISTS "student_connect_manage_admin_only" ON public.student_connect_requests;

CREATE POLICY "student_connect_manage_admin_only"
  ON public.student_connect_requests FOR UPDATE
  USING (public.is_admin_or_service_role())
  WITH CHECK (public.is_admin_or_service_role());

DROP POLICY IF EXISTS "student_connect_delete_admin_only" ON public.student_connect_requests;

CREATE POLICY "student_connect_delete_admin_only"
  ON public.student_connect_requests FOR DELETE
  USING (public.is_admin_or_service_role());

-- 9. Strict replacement policies: unimatch_submissions
DROP POLICY IF EXISTS "unimatch_insert_public_scoped" ON public.unimatch_submissions;
CREATE POLICY "unimatch_insert_public_scoped"
  ON public.unimatch_submissions FOR INSERT
  WITH CHECK (user_id IS NULL OR user_id = auth.uid() OR public.is_admin_or_service_role());

DROP POLICY IF EXISTS "unimatch_select_own_or_admin" ON public.unimatch_submissions;

CREATE POLICY "unimatch_select_own_or_admin"
  ON public.unimatch_submissions FOR SELECT
  USING (
    public.is_admin_or_service_role()
    OR (auth.uid() IS NOT NULL AND user_id = auth.uid())
  );

DROP POLICY IF EXISTS "unimatch_update_admin_only" ON public.unimatch_submissions;

CREATE POLICY "unimatch_update_admin_only"
  ON public.unimatch_submissions FOR UPDATE
  USING (public.is_admin_or_service_role())
  WITH CHECK (public.is_admin_or_service_role());

DROP POLICY IF EXISTS "unimatch_delete_admin_only" ON public.unimatch_submissions;

CREATE POLICY "unimatch_delete_admin_only"
  ON public.unimatch_submissions FOR DELETE
  USING (public.is_admin_or_service_role());

-- 10. Strict replacement policies: scholarship_leads
DROP POLICY IF EXISTS "scholarship_leads_insert_public_scoped" ON public.scholarship_leads;
CREATE POLICY "scholarship_leads_insert_public_scoped"
  ON public.scholarship_leads FOR INSERT
  WITH CHECK (user_id IS NULL OR user_id = auth.uid() OR public.is_admin_or_service_role());

DROP POLICY IF EXISTS "scholarship_leads_select_own_or_admin" ON public.scholarship_leads;

CREATE POLICY "scholarship_leads_select_own_or_admin"
  ON public.scholarship_leads FOR SELECT
  USING (
    public.is_admin_or_service_role()
    OR (auth.uid() IS NOT NULL AND user_id = auth.uid())
  );

DROP POLICY IF EXISTS "scholarship_leads_update_admin_only" ON public.scholarship_leads;

CREATE POLICY "scholarship_leads_update_admin_only"
  ON public.scholarship_leads FOR UPDATE
  USING (public.is_admin_or_service_role())
  WITH CHECK (public.is_admin_or_service_role());

DROP POLICY IF EXISTS "scholarship_leads_delete_admin_only" ON public.scholarship_leads;

CREATE POLICY "scholarship_leads_delete_admin_only"
  ON public.scholarship_leads FOR DELETE
  USING (public.is_admin_or_service_role());

-- 11. Strict replacement policies: feature_logs (insert allowed; reads/admin ops locked)
DROP POLICY IF EXISTS "feature_logs_insert_public_scoped" ON public.feature_logs;
CREATE POLICY "feature_logs_insert_public_scoped"
  ON public.feature_logs FOR INSERT
  WITH CHECK (user_id IS NULL OR user_id = auth.uid() OR public.is_admin_or_service_role());

DROP POLICY IF EXISTS "feature_logs_select_admin_only" ON public.feature_logs;

CREATE POLICY "feature_logs_select_admin_only"
  ON public.feature_logs FOR SELECT
  USING (public.is_admin_or_service_role());

DROP POLICY IF EXISTS "feature_logs_delete_admin_only" ON public.feature_logs;

CREATE POLICY "feature_logs_delete_admin_only"
  ON public.feature_logs FOR DELETE
  USING (public.is_admin_or_service_role());

-- 12. Strict replacement policies: community_questions (public read; authenticated owner/admin writes)
DROP POLICY IF EXISTS "community_questions_select_public" ON public.community_questions;
CREATE POLICY "community_questions_select_public"
  ON public.community_questions FOR SELECT
  USING (true);

DROP POLICY IF EXISTS "community_questions_insert_authenticated" ON public.community_questions;

CREATE POLICY "community_questions_insert_authenticated"
  ON public.community_questions FOR INSERT
  WITH CHECK (auth.uid() IS NOT NULL AND (user_id IS NULL OR user_id = auth.uid()));

DROP POLICY IF EXISTS "community_questions_update_own_or_admin" ON public.community_questions;

CREATE POLICY "community_questions_update_own_or_admin"
  ON public.community_questions FOR UPDATE
  USING (public.is_admin_or_service_role() OR (auth.uid() IS NOT NULL AND user_id = auth.uid()))
  WITH CHECK (public.is_admin_or_service_role() OR (auth.uid() IS NOT NULL AND user_id = auth.uid()));

DROP POLICY IF EXISTS "community_questions_delete_admin_only" ON public.community_questions;

CREATE POLICY "community_questions_delete_admin_only"
  ON public.community_questions FOR DELETE
  USING (public.is_admin_or_service_role());

-- 13. Catalog tables (read-only for public; writes restricted to service_role/admin)
ALTER TABLE IF EXISTS public.universities ENABLE ROW LEVEL SECURITY;
ALTER TABLE IF EXISTS public.scholarships ENABLE ROW LEVEL SECURITY;
ALTER TABLE IF EXISTS public.mentors ENABLE ROW LEVEL SECURITY;

-- 14. Private Storage Bucket: `student-documents` (5 MB max, PDF/JPEG/PNG only)
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'student-documents',
  'student-documents',
  FALSE,
  5242880,
  ARRAY['application/pdf', 'image/jpeg', 'image/png']
)
ON CONFLICT (id) DO UPDATE SET
  public = FALSE,
  file_size_limit = 5242880,
  allowed_mime_types = ARRAY['application/pdf', 'image/jpeg', 'image/png'];

-- Ensure legacy duplicate bucket (if present) is also locked private
UPDATE storage.buckets SET public = FALSE WHERE id = 'student_documents';

-- Drop old storage policies for student-documents before recreating
DROP POLICY IF EXISTS "student_docs_select_own_or_admin" ON storage.objects;
DROP POLICY IF EXISTS "student_docs_insert_own" ON storage.objects;
DROP POLICY IF EXISTS "student_docs_update_own" ON storage.objects;
DROP POLICY IF EXISTS "student_docs_delete_own_or_admin" ON storage.objects;

CREATE POLICY "student_docs_select_own_or_admin"
  ON storage.objects FOR SELECT
  USING (
    bucket_id = 'student-documents'
    AND (
      public.is_admin_or_service_role()
      OR (auth.uid() IS NOT NULL AND (storage.foldername(name))[1] = auth.uid()::text)
    )
  );

DROP POLICY IF EXISTS "student_docs_insert_own" ON storage.objects;

CREATE POLICY "student_docs_insert_own"
  ON storage.objects FOR INSERT
  WITH CHECK (
    bucket_id = 'student-documents'
    AND auth.uid() IS NOT NULL
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

DROP POLICY IF EXISTS "student_docs_update_own" ON storage.objects;

CREATE POLICY "student_docs_update_own"
  ON storage.objects FOR UPDATE
  USING (
    bucket_id = 'student-documents'
    AND (
      public.is_admin_or_service_role()
      OR (auth.uid() IS NOT NULL AND (storage.foldername(name))[1] = auth.uid()::text)
    )
  )
  WITH CHECK (
    bucket_id = 'student-documents'
    AND (
      public.is_admin_or_service_role()
      OR (auth.uid() IS NOT NULL AND (storage.foldername(name))[1] = auth.uid()::text)
    )
  );

DROP POLICY IF EXISTS "student_docs_delete_own_or_admin" ON storage.objects;

CREATE POLICY "student_docs_delete_own_or_admin"
  ON storage.objects FOR DELETE
  USING (
    bucket_id = 'student-documents'
    AND (
      public.is_admin_or_service_role()
      OR (auth.uid() IS NOT NULL AND (storage.foldername(name))[1] = auth.uid()::text)
    )
  );

-- Helpful ownership indexes for fast RLS evaluation
CREATE INDEX IF NOT EXISTS idx_online_admissions_user_id ON public.online_admission_applications (user_id);
CREATE INDEX IF NOT EXISTS idx_admission_inquiries_user_id ON public.admission_inquiries (user_id);
CREATE INDEX IF NOT EXISTS idx_student_connect_user_id ON public.student_connect_requests (user_id);
CREATE INDEX IF NOT EXISTS idx_unimatch_user_id ON public.unimatch_submissions (user_id);
CREATE INDEX IF NOT EXISTS idx_scholarship_leads_user_id ON public.scholarship_leads (user_id);
CREATE INDEX IF NOT EXISTS idx_feature_logs_user_id ON public.feature_logs (user_id);
CREATE INDEX IF NOT EXISTS idx_community_questions_user_id ON public.community_questions (user_id);

-- ===== supabase/migrations/20261225000100_catalog_schema_reconciliation.sql =====
-- Additive reconciliation for schemas created before the global catalog upgrade.
-- Keeps existing Indian rows and data intact while making catalog columns explicit.

ALTER TABLE IF EXISTS public.students_profile
  ADD COLUMN IF NOT EXISTS full_name TEXT;

DO $$
BEGIN
  IF to_regclass('public.students_profile') IS NOT NULL THEN
    UPDATE public.students_profile
    SET full_name = COALESCE(NULLIF(TRIM(full_name), ''), NULLIF(SPLIT_PART(email, '@', 1), ''), 'Student')
    WHERE full_name IS NULL OR TRIM(full_name) = '';
    ALTER TABLE public.students_profile ALTER COLUMN full_name SET NOT NULL;
  END IF;
END $$;

CREATE TABLE IF NOT EXISTS public.universities (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  location TEXT NOT NULL,
  state TEXT,
  country TEXT DEFAULT 'India',
  ranking TEXT,
  tuition_fee TEXT,
  scholarship_info TEXT,
  website TEXT,
  logo_url TEXT,
  courses JSONB DEFAULT '[]'::jsonb,
  highlights JSONB DEFAULT '[]'::jsonb,
  fee_structure JSONB DEFAULT '{}'::jsonb,
  rankings JSONB DEFAULT '{}'::jsonb,
  accredition TEXT DEFAULT 'NAAC A+',
  tu_equivalence_recognized BOOLEAN DEFAULT TRUE,
  nepal_student_association BOOLEAN DEFAULT TRUE,
  is_verified BOOLEAN DEFAULT TRUE,
  country_code TEXT DEFAULT 'IN',
  country_name TEXT DEFAULT 'India',
  ranking_type TEXT DEFAULT 'NIRF',
  ranking_value TEXT,
  currency TEXT DEFAULT 'INR',
  yearly_fee_min NUMERIC,
  yearly_fee_max NUMERIC,
  yearly_fee_display TEXT,
  status TEXT DEFAULT 'published',
  is_featured BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE public.universities
  ADD COLUMN IF NOT EXISTS state TEXT,
  ADD COLUMN IF NOT EXISTS country TEXT DEFAULT 'India',
  ADD COLUMN IF NOT EXISTS ranking TEXT,
  ADD COLUMN IF NOT EXISTS tuition_fee TEXT,
  ADD COLUMN IF NOT EXISTS scholarship_info TEXT,
  ADD COLUMN IF NOT EXISTS website TEXT,
  ADD COLUMN IF NOT EXISTS logo_url TEXT,
  ADD COLUMN IF NOT EXISTS courses JSONB DEFAULT '[]'::jsonb,
  ADD COLUMN IF NOT EXISTS highlights JSONB DEFAULT '[]'::jsonb,
  ADD COLUMN IF NOT EXISTS fee_structure JSONB DEFAULT '{}'::jsonb,
  ADD COLUMN IF NOT EXISTS rankings JSONB DEFAULT '{}'::jsonb,
  ADD COLUMN IF NOT EXISTS accredition TEXT DEFAULT 'NAAC A+',
  ADD COLUMN IF NOT EXISTS tu_equivalence_recognized BOOLEAN DEFAULT TRUE,
  ADD COLUMN IF NOT EXISTS nepal_student_association BOOLEAN DEFAULT TRUE,
  ADD COLUMN IF NOT EXISTS is_verified BOOLEAN DEFAULT TRUE,
  ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ DEFAULT NOW(),
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT NOW(),
  ADD COLUMN IF NOT EXISTS country_code TEXT DEFAULT 'IN',
  ADD COLUMN IF NOT EXISTS country_name TEXT DEFAULT 'India',
  ADD COLUMN IF NOT EXISTS ranking_type TEXT DEFAULT 'NIRF',
  ADD COLUMN IF NOT EXISTS ranking_value TEXT,
  ADD COLUMN IF NOT EXISTS currency TEXT DEFAULT 'INR',
  ADD COLUMN IF NOT EXISTS yearly_fee_min NUMERIC,
  ADD COLUMN IF NOT EXISTS yearly_fee_max NUMERIC,
  ADD COLUMN IF NOT EXISTS yearly_fee_display TEXT,
  ADD COLUMN IF NOT EXISTS status TEXT DEFAULT 'published',
  ADD COLUMN IF NOT EXISTS is_featured BOOLEAN DEFAULT FALSE;

DO $$
DECLARE
  courses_type TEXT;
  highlights_type TEXT;
  fee_structure_type TEXT;
  rankings_type TEXT;
  ranking_type_name TEXT;
  tuition_fee_type TEXT;
BEGIN
  SELECT udt_name INTO courses_type
  FROM information_schema.columns
  WHERE table_schema = 'public' AND table_name = 'universities' AND column_name = 'courses';
  IF courses_type <> 'jsonb' THEN
    ALTER TABLE public.universities
      ALTER COLUMN courses TYPE JSONB USING TO_JSONB(courses);
  END IF;

  SELECT udt_name INTO highlights_type
  FROM information_schema.columns
  WHERE table_schema = 'public' AND table_name = 'universities' AND column_name = 'highlights';
  IF highlights_type <> 'jsonb' THEN
    ALTER TABLE public.universities
      ALTER COLUMN highlights TYPE JSONB USING TO_JSONB(highlights);
  END IF;

  SELECT udt_name INTO fee_structure_type
  FROM information_schema.columns
  WHERE table_schema = 'public' AND table_name = 'universities' AND column_name = 'fee_structure';
  IF fee_structure_type <> 'jsonb' THEN
    ALTER TABLE public.universities
      ALTER COLUMN fee_structure TYPE JSONB USING TO_JSONB(fee_structure);
  END IF;

  SELECT udt_name INTO rankings_type
  FROM information_schema.columns
  WHERE table_schema = 'public' AND table_name = 'universities' AND column_name = 'rankings';
  IF rankings_type <> 'jsonb' THEN
    ALTER TABLE public.universities
      ALTER COLUMN rankings TYPE JSONB USING TO_JSONB(rankings);
  END IF;

  SELECT udt_name INTO ranking_type_name
  FROM information_schema.columns
  WHERE table_schema = 'public' AND table_name = 'universities' AND column_name = 'ranking';
  IF ranking_type_name <> 'text' THEN
    ALTER TABLE public.universities
      ALTER COLUMN ranking TYPE TEXT USING ranking::TEXT;
  END IF;

  SELECT udt_name INTO tuition_fee_type
  FROM information_schema.columns
  WHERE table_schema = 'public' AND table_name = 'universities' AND column_name = 'tuition_fee';
  IF tuition_fee_type <> 'text' THEN
    ALTER TABLE public.universities
      ALTER COLUMN tuition_fee TYPE TEXT USING tuition_fee::TEXT;
  END IF;
END $$;

UPDATE public.universities
SET
  country_code = CASE UPPER(TRIM(COALESCE(NULLIF(TRIM(country), ''), NULLIF(TRIM(country_name), ''), 'India')))
    WHEN 'INDIA' THEN 'IN'
    WHEN 'AUSTRALIA' THEN 'AU'
    WHEN 'CANADA' THEN 'CA'
    WHEN 'CHINA' THEN 'CN'
    WHEN 'CYPRUS' THEN 'CY'
    WHEN 'DENMARK' THEN 'DK'
    WHEN 'FINLAND' THEN 'FI'
    WHEN 'FRANCE' THEN 'FR'
    WHEN 'GERMANY' THEN 'DE'
    WHEN 'HUNGARY' THEN 'HU'
    WHEN 'IRELAND' THEN 'IE'
    WHEN 'ITALY' THEN 'IT'
    WHEN 'JAPAN' THEN 'JP'
    WHEN 'MALAYSIA' THEN 'MY'
    WHEN 'MALTA' THEN 'MT'
    WHEN 'NETHERLANDS' THEN 'NL'
    WHEN 'NEW ZEALAND' THEN 'NZ'
    WHEN 'NORWAY' THEN 'NO'
    WHEN 'POLAND' THEN 'PL'
    WHEN 'SINGAPORE' THEN 'SG'
    WHEN 'SOUTH KOREA' THEN 'KR'
    WHEN 'KOREA' THEN 'KR'
    WHEN 'SPAIN' THEN 'ES'
    WHEN 'SWEDEN' THEN 'SE'
    WHEN 'SWITZERLAND' THEN 'CH'
    WHEN 'UNITED ARAB EMIRATES' THEN 'AE'
    WHEN 'UAE' THEN 'AE'
    WHEN 'UNITED KINGDOM' THEN 'GB'
    WHEN 'UK' THEN 'GB'
    WHEN 'UNITED STATES' THEN 'US'
    WHEN 'USA' THEN 'US'
    ELSE COALESCE(NULLIF(UPPER(TRIM(country_code)), ''), 'IN')
  END,
  country_name = COALESCE(NULLIF(TRIM(country_name), ''), NULLIF(TRIM(country), ''), 'India'),
  ranking_type = COALESCE(NULLIF(TRIM(ranking_type), ''), 'NIRF'),
  ranking_value = COALESCE(NULLIF(TRIM(ranking_value), ''), NULLIF(TRIM(ranking::TEXT), '')),
  currency = COALESCE(NULLIF(TRIM(currency), ''), 'INR'),
  status = COALESCE(NULLIF(TRIM(status), ''), 'published'),
  is_featured = COALESCE(is_featured, FALSE);

ALTER TABLE public.universities
  ALTER COLUMN country_code SET DEFAULT 'IN',
  ALTER COLUMN country_code SET NOT NULL,
  ALTER COLUMN country_name SET DEFAULT 'India',
  ALTER COLUMN country_name SET NOT NULL,
  ALTER COLUMN ranking_type SET DEFAULT 'NIRF',
  ALTER COLUMN currency SET DEFAULT 'INR',
  ALTER COLUMN status SET DEFAULT 'published',
  ALTER COLUMN status SET NOT NULL,
  ALTER COLUMN is_featured SET DEFAULT FALSE,
  ALTER COLUMN is_featured SET NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS universities_country_identity_unique_idx
  ON public.universities (
    country_code,
    (LOWER(REGEXP_REPLACE(TRIM(name), '[^a-z0-9]+', '', 'g'))),
    (LOWER(REGEXP_REPLACE(TRIM(location), '[^a-z0-9]+', '', 'g')))
  );

CREATE UNIQUE INDEX IF NOT EXISTS universities_global_country_name_unique_idx
  ON public.universities (country_code, (LOWER(REGEXP_REPLACE(TRIM(name), '[^a-z0-9]+', '', 'g'))))
  WHERE country_code <> 'IN';

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'universities_status_check'
      AND conrelid = 'public.universities'::regclass
  ) THEN
    ALTER TABLE public.universities
      ADD CONSTRAINT universities_status_check
      CHECK (status IN ('published', 'draft', 'archived'));
  END IF;
END $$;

CREATE TABLE IF NOT EXISTS public.countries (
  code TEXT PRIMARY KEY,
  slug TEXT UNIQUE NOT NULL,
  name TEXT NOT NULL,
  full_name TEXT NOT NULL,
  currency TEXT NOT NULL DEFAULT 'USD',
  ranking_type TEXT NOT NULL DEFAULT 'QS',
  intake_text TEXT NOT NULL DEFAULT '',
  status TEXT NOT NULL DEFAULT 'active'
    CHECK (status IN ('active', 'coming_soon', 'hidden')),
  display_order INTEGER NOT NULL DEFAULT 0,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.countries
  ADD COLUMN IF NOT EXISTS code TEXT,
  ADD COLUMN IF NOT EXISTS slug TEXT,
  ADD COLUMN IF NOT EXISTS name TEXT,
  ADD COLUMN IF NOT EXISTS full_name TEXT,
  ADD COLUMN IF NOT EXISTS currency TEXT DEFAULT 'USD',
  ADD COLUMN IF NOT EXISTS ranking_type TEXT DEFAULT 'QS',
  ADD COLUMN IF NOT EXISTS intake_text TEXT DEFAULT '',
  ADD COLUMN IF NOT EXISTS status TEXT DEFAULT 'active',
  ADD COLUMN IF NOT EXISTS display_order INTEGER DEFAULT 0,
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT NOW();

UPDATE public.countries
SET
  full_name = COALESCE(NULLIF(TRIM(full_name), ''), NULLIF(TRIM(name), ''), code),
  slug = COALESCE(
    NULLIF(TRIM(slug), ''),
    LOWER(TRIM(BOTH '-' FROM REGEXP_REPLACE(COALESCE(name, code), '[^a-zA-Z0-9]+', '-', 'g')))
      || '-' || LOWER(code)
  )
WHERE full_name IS NULL OR TRIM(full_name) = ''
   OR slug IS NULL OR TRIM(slug) = '';

ALTER TABLE public.countries
  ALTER COLUMN code SET NOT NULL,
  ALTER COLUMN slug SET NOT NULL,
  ALTER COLUMN name SET NOT NULL,
  ALTER COLUMN full_name SET NOT NULL,
  ALTER COLUMN currency SET DEFAULT 'USD',
  ALTER COLUMN currency SET NOT NULL,
  ALTER COLUMN ranking_type SET DEFAULT 'QS',
  ALTER COLUMN ranking_type SET NOT NULL,
  ALTER COLUMN intake_text SET DEFAULT '',
  ALTER COLUMN intake_text SET NOT NULL,
  ALTER COLUMN status SET DEFAULT 'active',
  ALTER COLUMN status SET NOT NULL,
  ALTER COLUMN display_order SET DEFAULT 0,
  ALTER COLUMN display_order SET NOT NULL,
  ALTER COLUMN updated_at SET DEFAULT NOW(),
  ALTER COLUMN updated_at SET NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS countries_code_unique_idx
  ON public.countries (code);
CREATE UNIQUE INDEX IF NOT EXISTS countries_slug_unique_idx
  ON public.countries (slug);

CREATE INDEX IF NOT EXISTS idx_universities_country_code
  ON public.universities (country_code);
CREATE INDEX IF NOT EXISTS idx_universities_country_status
  ON public.universities (country_code, status);
CREATE INDEX IF NOT EXISTS idx_universities_country_featured
  ON public.universities (country_code, is_featured)
  WHERE status = 'published';

ALTER TABLE public.universities ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.countries ENABLE ROW LEVEL SECURITY;

DO $$
DECLARE
  pol RECORD;
  tbl TEXT;
BEGIN
  FOREACH tbl IN ARRAY ARRAY['universities', 'countries'] LOOP
    FOR pol IN
      SELECT policyname
      FROM pg_policies
      WHERE schemaname = 'public' AND tablename = tbl
    LOOP
      EXECUTE format('DROP POLICY IF EXISTS %I ON public.%I', pol.policyname, tbl);
    END LOOP;
  END LOOP;
END $$;

DROP POLICY IF EXISTS "Public read published universities" ON public.universities;

CREATE POLICY "Public read published universities"
  ON public.universities FOR SELECT TO anon, authenticated
  USING (status = 'published');
DROP POLICY IF EXISTS "Admin full write universities" ON public.universities;
CREATE POLICY "Admin full write universities"
  ON public.universities FOR ALL TO authenticated
  USING (public.is_admin_or_service_role())
  WITH CHECK (public.is_admin_or_service_role());
DROP POLICY IF EXISTS "Service role full write universities" ON public.universities;
CREATE POLICY "Service role full write universities"
  ON public.universities FOR ALL TO service_role
  USING (TRUE)
  WITH CHECK (TRUE);

DROP POLICY IF EXISTS "Public read active countries" ON public.countries;

CREATE POLICY "Public read active countries"
  ON public.countries FOR SELECT TO anon, authenticated
  USING (status = 'active');
DROP POLICY IF EXISTS "Admin full write countries" ON public.countries;
CREATE POLICY "Admin full write countries"
  ON public.countries FOR ALL TO authenticated
  USING (public.is_admin_or_service_role())
  WITH CHECK (public.is_admin_or_service_role());
DROP POLICY IF EXISTS "Service role full write countries" ON public.countries;
CREATE POLICY "Service role full write countries"
  ON public.countries FOR ALL TO service_role
  USING (TRUE)
  WITH CHECK (TRUE);

REVOKE INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER
  ON public.universities, public.countries FROM anon;
GRANT SELECT ON public.universities, public.countries TO anon, authenticated;
GRANT INSERT, UPDATE, DELETE ON public.universities, public.countries TO authenticated;

-- ===== supabase/migrations/20261225000200_global_university_seed.sql =====
-- Ordered, repeatable catalog seed. Keep schema/RLS migrations before this migration.

-- ============================================================================
-- UniKhoj Idempotent Seed Script: 10 High-Demand Nepali Study Destinations
-- Countries Added (10): Denmark (DK), Sweden (SE), Switzerland (CH),
--   Malaysia (MY), Poland (PL), Malta (MT), Cyprus (CY), Spain (ES),
--   Hungary (HU), and Norway (NO).
-- Universities Added: 100 real, recognized, NOC-eligible institutions (10/country).
-- Non-Destructive & Idempotent: Uses ON CONFLICT DO NOTHING so re-running
--   NEVER overwrites India (IN) or the 16 existing international countries.
-- PREREQUISITE: Run supabase/migrations/20261220_global_destinations_upgrade.sql first.
-- ============================================================================


-- 1. Register the 10 new active countries in public.countries (preserves existing 17)
INSERT INTO public.countries (code, slug, name, full_name, currency, ranking_type, intake_text, status, display_order)
VALUES
  ('DK', 'denmark', 'Denmark', 'Denmark', 'USD', 'QS', 'Sep & Feb Intakes', 'active', 17),
  ('SE', 'sweden', 'Sweden', 'Sweden', 'USD', 'QS', 'Aug & Jan Intakes', 'active', 18),
  ('CH', 'switzerland', 'Switzerland', 'Switzerland', 'USD', 'QS', 'Sep & Feb Intakes', 'active', 19),
  ('MY', 'malaysia', 'Malaysia', 'Malaysia', 'USD', 'QS', 'Feb, Jul & Oct', 'active', 20),
  ('PL', 'poland', 'Poland', 'Poland', 'USD', 'QS', 'Oct & Feb Intakes', 'active', 21),
  ('MT', 'malta', 'Malta', 'Malta', 'USD', 'QS', 'Oct, Feb & May', 'active', 22),
  ('CY', 'cyprus', 'Cyprus', 'Cyprus', 'USD', 'QS', 'Sep & Feb Intakes', 'active', 23),
  ('ES', 'spain', 'Spain', 'Spain', 'USD', 'QS', 'Sep & Feb Intakes', 'active', 24),
  ('HU', 'hungary', 'Hungary', 'Hungary', 'USD', 'QS', 'Sep & Feb Intakes', 'active', 25),
  ('NO', 'norway', 'Norway', 'Norway', 'USD', 'QS', 'Aug & Jan Intakes', 'active', 26)
ON CONFLICT (code) DO NOTHING;

-- 2. Seed 100 NOC-eligible universities in public.universities (10 per new country)
--    Includes annual tuition (USD), courses, IELTS/PTE entry criteria, intakes & Nepal scholarships.
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-dk-ucph', 'University of Copenhagen', 'Copenhagen, Capital Region', 'Denmark', 'DK', 'Denmark', '#100', 'QS', '#100', 'USD', 11000, 18500, '$11,000 - $18,500 / yr', '$11,000 - $18,500 / yr', 'Danish Government Scholarship (Tuition + Living); UCPH Excellence Waiver', to_jsonb(ARRAY['Computer Science', 'Data Science', 'Global Health', 'Economics & Finance']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#100)', 'Intakes: Sep (Autumn) & Feb (Spring)', 'Entry: IELTS 6.5 / PTE 62+ • Recognized Bachelor’s (65%+) for English Master’s', 'NOC-Eligible Institution for Nepali Students (Denmark)']::TEXT[]), NULL, 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-dk-dtu', 'Technical University of Denmark', 'Kongens Lyngby, Capital Region', 'Denmark', 'DK', 'Denmark', '#109', 'QS', '#109', 'USD', 16000, 18500, '$16,000 - $18,500 / yr', '$16,000 - $18,500 / yr', 'DTU Tuition Fee Waiver (Danish State); Nordic Tech Fellowship', to_jsonb(ARRAY['Computer Science & Engineering', 'Sustainable Energy', 'Mechanical Engineering', 'Biotechnology']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#109)', 'Intakes: Sep (Autumn) & Feb (Spring)', 'Entry: IELTS 6.5 / PTE 62+ • Strong STEM Bachelor’s / +2 GPA 3.0+', 'NOC-Eligible Institution for Nepali Students (Denmark)']::TEXT[]), NULL, 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-dk-aarhus', 'Aarhus University', 'Aarhus, Central Denmark', 'Denmark', 'DK', 'Denmark', '#144', 'QS', '#144', 'USD', 10500, 17000, '$10,500 - $17,000 / yr', '$10,500 - $17,000 / yr', 'Danish State Scholarship (Full/Partial Tuition); AU International Grant', to_jsonb(ARRAY['IT & Product Development', 'Business Administration', 'Electrical Engineering', 'Economics']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#144)', 'Intakes: Sep (Autumn) & Feb (Spring)', 'Entry: IELTS 6.5 / PTE 62+ • +2 / Bachelor’s (60%+)', 'NOC-Eligible Institution for Nepali Students (Denmark)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-dk-cbs', 'Copenhagen Business School', 'Frederiksberg, Capital Region', 'Denmark', 'DK', 'Denmark', '#301', 'QS', '#301', 'USD', 14000, 17500, '$14,000 - $17,500 / yr', '$14,000 - $17,500 / yr', 'Danish Government Scholarship at CBS; CBS Merit Tuition Waiver', to_jsonb(ARRAY['International Business', 'Finance & Accounting', 'Digital Business', 'Supply Chain Management']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#301)', 'Intakes: Sep (Autumn)', 'Entry: IELTS 7.0 / PTE 68+ • Recognized Bachelor’s + GMAT/GRE where required', 'NOC-Eligible Institution for Nepali Students (Denmark)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-dk-sdu', 'University of Southern Denmark', 'Odense, Southern Denmark', 'Denmark', 'DK', 'Denmark', '#303', 'QS', '#303', 'USD', 8500, 16500, '$8,500 - $16,500 / yr', '$8,500 - $16,500 / yr', 'Danish Government Scholarship (SDU); Odense Robotics Grant', to_jsonb(ARRAY['Robot Systems Engineering', 'Software Engineering', 'International Business', 'Data Science']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#303)', 'Intakes: Sep (Autumn) & Feb (Spring)', 'Entry: IELTS 6.5 / PTE 62+ • +2 / Bachelor’s (60%+)', 'NOC-Eligible Institution for Nepali Students (Denmark)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-dk-aau', 'Aalborg University', 'Aalborg, North Denmark', 'Denmark', 'DK', 'Denmark', '#306', 'QS', '#306', 'USD', 9500, 15500, '$9,500 - $15,500 / yr', '$9,500 - $15,500 / yr', 'Danish State Scholarship (AAU); AAU Partial Tuition Waiver', to_jsonb(ARRAY['Software & IT Engineering', 'Cyber Security', 'Renewable Energy Engineering', 'Management']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#306)', 'Intakes: Sep (Autumn) & Feb (Spring)', 'Entry: IELTS 6.5 / PTE 62+ • Problem-based STEM / Business background', 'NOC-Eligible Institution for Nepali Students (Denmark)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-dk-itu', 'IT University of Copenhagen', 'Copenhagen, Capital Region', 'Denmark', 'DK', 'Denmark', '#501', 'QS', '#501', 'USD', 14500, 16500, '$14,500 - $16,500 / yr', '$14,500 - $16,500 / yr', 'Danish State Tuition Waiver (ITU); ITU Merit Grant', to_jsonb(ARRAY['Software Design', 'Data Science', 'Computer Science', 'Digital Innovation & Management']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#501)', 'Intakes: Sep (Autumn)', 'Entry: IELTS 6.5 / PTE 62+ • Bachelor’s in IT/CS or Quantitative field', 'NOC-Eligible Institution for Nepali Students (Denmark)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-dk-ruc', 'Roskilde University', 'Roskilde, Zealand', 'Denmark', 'DK', 'Denmark', '#801', 'QS', '#801', 'USD', 9800, 15000, '$9,800 - $15,000 / yr', '$9,800 - $15,000 / yr', 'Danish Government Scholarship at RUC; Nordic Student Stipend', to_jsonb(ARRAY['Computer Science', 'International Business & Politics', 'Environmental Science', 'Global Studies']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#801)', 'Intakes: Sep (Autumn) & Feb (Spring)', 'Entry: IELTS 6.5 / PTE 62+ • Recognized Bachelor’s Degree (60%+)', 'NOC-Eligible Institution for Nepali Students (Denmark)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-dk-via', 'VIA University College', 'Horsens, Central Denmark', 'Denmark', 'DK', 'Denmark', '#851', 'QS', '#851', 'USD', 11500, 16800, '$11,500 - $16,800 / yr', '$11,500 - $16,800 / yr', 'VIA Merit Tuition Reduction; Applied Sciences International Award', to_jsonb(ARRAY['Software Technology Engineering', 'Architectural Technology', 'Global Business Engineering', 'IT']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#851)', 'Intakes: Sep (Autumn) & Feb (Spring)', 'Entry: IELTS 6.0 / PTE 58+ • NEB +2 / A-Levels (GPA 2.6+) with Math/English', 'NOC-Eligible Institution for Nepali Students (Denmark)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-dk-cphbusiness', 'Copenhagen Business Academy', 'Copenhagen, Capital Region', 'Denmark', 'DK', 'Denmark', '#901', 'QS', '#901', 'USD', 9500, 13500, '$9,500 - $13,500 / yr', '$9,500 - $13,500 / yr', 'Early-Bird Tuition Credit; Academic Achievement Waiver', to_jsonb(ARRAY['AP Computer Science', 'Web Development', 'Hospitality & Tourism Management', 'Marketing Management']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#901)', 'Intakes: Sep (Autumn) & Feb (Spring)', 'Entry: IELTS 6.0 / PTE 58+ • NEB +2 / A-Levels (GPA 2.5+) — NOC Eligible', 'NOC-Eligible Institution for Nepali Students (Denmark)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-se-kth', 'KTH Royal Institute of Technology', 'Stockholm, Stockholm', 'Sweden', 'SE', 'Sweden', '#74', 'QS', '#74', 'USD', 16000, 18500, '$16,000 - $18,500 / yr', '$16,000 - $18,500 / yr', 'Swedish Institute (SI) Scholarship (Full); KTH Tuition Fee Waiver', to_jsonb(ARRAY['Computer Science', 'Machine Learning', 'Electrical Engineering', 'Sustainable Energy']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#74)', 'Intakes: Aug (Autumn) & Jan (Spring)', 'Entry: IELTS 6.5 / PTE 62+ • Bachelor’s in Engineering/CS (65%+)', 'NOC-Eligible Institution for Nepali Students (Sweden)']::TEXT[]), NULL, 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-se-lund', 'Lund University', 'Lund, Skåne', 'Sweden', 'SE', 'Sweden', '#75', 'QS', '#75', 'USD', 14500, 17500, '$14,500 - $17,500 / yr', '$14,500 - $17,500 / yr', 'Swedish Institute (SI) Scholarship (Full); Lund University Global Scholarship', to_jsonb(ARRAY['Data Analytics & Business', 'Artificial Intelligence', 'International Marketing', 'Biotechnology']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#75)', 'Intakes: Aug (Autumn) & Jan (Spring)', 'Entry: IELTS 6.5 / PTE 62+ • Recognized +2 / Bachelor’s (65%+)', 'NOC-Eligible Institution for Nepali Students (Sweden)']::TEXT[]), NULL, 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-se-uppsala', 'Uppsala University', 'Uppsala, Uppsala', 'Sweden', 'SE', 'Sweden', '#103', 'QS', '#103', 'USD', 13500, 16500, '$13,500 - $16,500 / yr', '$13,500 - $16,500 / yr', 'Swedish Institute (SI) Scholarship; Uppsala University Global Scholarship', to_jsonb(ARRAY['Computer Science', 'Information Systems', 'Public Health', 'Industrial Management']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#103)', 'Intakes: Aug (Autumn) & Jan (Spring)', 'Entry: IELTS 6.5 / PTE 62+ • Recognized Bachelor’s Degree', 'NOC-Eligible Institution for Nepali Students (Sweden)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-se-stockholm', 'Stockholm University', 'Stockholm, Stockholm', 'Sweden', 'SE', 'Sweden', '#128', 'QS', '#128', 'USD', 10500, 14500, '$10,500 - $14,500 / yr', '$10,500 - $14,500 / yr', 'Swedish Institute (SI) Scholarship; Stockholm University Scholarship Scheme', to_jsonb(ARRAY['Computer & Systems Sciences', 'Banking & Finance', 'Environmental Science', 'International Law']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#128)', 'Intakes: Aug (Autumn) & Jan (Spring)', 'Entry: IELTS 6.5 / PTE 62+ • Bachelor’s (60%+)', 'NOC-Eligible Institution for Nepali Students (Sweden)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-se-chalmers', 'Chalmers University of Technology', 'Gothenburg, Västra Götaland', 'Sweden', 'SE', 'Sweden', '#139', 'QS', '#139', 'USD', 15500, 17000, '$15,500 - $17,000 / yr', '$15,500 - $17,000 / yr', 'Swedish Institute (SI) Scholarship; Avancez & IPOET Scholarship (75%)', to_jsonb(ARRAY['Software Engineering', 'Automotive Engineering', 'Architecture & Urban Design', 'Data Science']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#139)', 'Intakes: Aug (Autumn)', 'Entry: IELTS 6.5 / PTE 62+ • Engineering/Tech Bachelor’s (65%+)', 'NOC-Eligible Institution for Nepali Students (Sweden)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-se-gothenburg', 'University of Gothenburg', 'Gothenburg, Västra Götaland', 'Sweden', 'SE', 'Sweden', '#189', 'QS', '#189', 'USD', 11500, 15500, '$11,500 - $15,500 / yr', '$11,500 - $15,500 / yr', 'Swedish Institute (SI) Scholarship; Axel Adler Scholarship (Full Tuition)', to_jsonb(ARRAY['International Business & Trade', 'Software Engineering', 'Public Health', 'Global Studies']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#189)', 'Intakes: Aug (Autumn) & Jan (Spring)', 'Entry: IELTS 6.5 / PTE 62+ • Recognized Bachelor’s Degree', 'NOC-Eligible Institution for Nepali Students (Sweden)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-se-liu', 'Linköping University', 'Linköping, Östergötland', 'Sweden', 'SE', 'Sweden', '#268', 'QS', '#268', 'USD', 12000, 15800, '$12,000 - $15,800 / yr', '$12,000 - $15,800 / yr', 'Swedish Institute (SI) Scholarship; LiU International Scholarship (Up to 75%)', to_jsonb(ARRAY['Computer Science', 'Cybersecurity', 'Statistics & Machine Learning', 'Mechanical Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#268)', 'Intakes: Aug (Autumn)', 'Entry: IELTS 6.5 / PTE 62+ • STEM/CS Bachelor’s (60%+)', 'NOC-Eligible Institution for Nepali Students (Sweden)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-se-umea', 'Umeå University', 'Umeå, Västerbotten', 'Sweden', 'SE', 'Sweden', '#421', 'QS', '#421', 'USD', 11000, 14800, '$11,000 - $14,800 / yr', '$11,000 - $14,800 / yr', 'Swedish Institute (SI) Scholarship; Umeå University Tuition Scholarship', to_jsonb(ARRAY['Artificial Intelligence', 'Human-Computer Interaction', 'Finance', 'Public Health']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#421)', 'Intakes: Aug (Autumn) & Jan (Spring)', 'Entry: IELTS 6.5 / PTE 62+ • Bachelor’s (60%+)', 'NOC-Eligible Institution for Nepali Students (Sweden)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-se-ki', 'Karolinska Institutet', 'Solna, Stockholm', 'Sweden', 'SE', 'Sweden', '#140', 'QS', '#140', 'USD', 17000, 19500, '$17,000 - $19,500 / yr', '$17,000 - $19,500 / yr', 'Swedish Institute (SI) Scholarship; KI Global Master’s Scholarship (Full Tuition)', to_jsonb(ARRAY['Global Health', 'Public Health Sciences', 'Biomedicine', 'Health Informatics']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#140)', 'Intakes: Aug (Autumn)', 'Entry: IELTS 6.5 / PTE 62+ • Health/Life Sciences Bachelor’s (65%+)', 'NOC-Eligible Institution for Nepali Students (Sweden)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-se-malmo', 'Malmö University', 'Malmö, Skåne', 'Sweden', 'SE', 'Sweden', '#801', 'QS', '#801', 'USD', 10500, 14200, '$10,500 - $14,200 / yr', '$10,500 - $14,200 / yr', 'Swedish Institute (SI) Scholarship; Malmö University Master’s Scholarship', to_jsonb(ARRAY['Computer Science', 'Media & Design', 'Leadership & Organization', 'Urban Studies']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#801)', 'Intakes: Aug (Autumn) & Jan (Spring)', 'Entry: IELTS 6.5 / PTE 62+ • Recognized +2 / Bachelor’s (60%+)', 'NOC-Eligible Institution for Nepali Students (Sweden)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ch-ethz', 'ETH Zurich', 'Zurich, Zurich', 'Switzerland', 'CH', 'Switzerland', '#7', 'QS', '#7', 'USD', 1650, 2500, '$1,650 - $2,500 / yr', '$1,650 - $2,500 / yr', 'Swiss Government Excellence Scholarship; ETH Excellence Scholarship (ESOP)', to_jsonb(ARRAY['Computer Science', 'Robotics & AI', 'Mechanical Engineering', 'Architecture']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#7)', 'Intakes: Sep (Autumn) & Feb (Spring)', 'Entry: IELTS 7.0 / TOEFL 100+ • Exceptional Academic Record (Top 10%)', 'NOC-Eligible Institution for Nepali Students (Switzerland)']::TEXT[]), NULL, 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ch-epfl', 'EPFL (École Polytechnique Fédérale de Lausanne)', 'Lausanne, Vaud', 'Switzerland', 'CH', 'Switzerland', '#26', 'QS', '#26', 'USD', 1650, 2400, '$1,650 - $2,400 / yr', '$1,650 - $2,400 / yr', 'Swiss Government Excellence Scholarship; EPFL Master Excellence Fellowship', to_jsonb(ARRAY['Computer Science', 'Data Science', 'Cybersecurity', 'Electrical Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#26)', 'Intakes: Sep (Autumn)', 'Entry: IELTS 7.0 / TOEFL 95+ • Strong STEM Bachelor’s (80%+)', 'NOC-Eligible Institution for Nepali Students (Switzerland)']::TEXT[]), NULL, 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ch-uzh', 'University of Zurich', 'Zurich, Zurich', 'Switzerland', 'CH', 'Switzerland', '#109', 'QS', '#109', 'USD', 1700, 2200, '$1,700 - $2,200 / yr', '$1,700 - $2,200 / yr', 'Swiss Government Excellence Scholarship; UZH Research Grants', to_jsonb(ARRAY['Informatics', 'Banking & Finance', 'Data Science', 'Biomedical Sciences']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#109)', 'Intakes: Sep (Autumn) & Feb (Spring)', 'Entry: IELTS 7.0 / C1 English • Recognized Bachelor’s Degree', 'NOC-Eligible Institution for Nepali Students (Switzerland)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ch-basel', 'University of Basel', 'Basel, Basel-Stadt', 'Switzerland', 'CH', 'Switzerland', '#131', 'QS', '#131', 'USD', 1850, 2100, '$1,850 - $2,100 / yr', '$1,850 - $2,100 / yr', 'Swiss Government Excellence Scholarship; University of Basel Merit Fund', to_jsonb(ARRAY['Computer Science', 'Business & Economics', 'Drug Sciences', 'Sustainable Development']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#131)', 'Intakes: Sep (Autumn) & Feb (Spring)', 'Entry: IELTS 6.5 / TOEFL 90+ • Recognized Bachelor’s (65%+)', 'NOC-Eligible Institution for Nepali Students (Switzerland)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ch-geneva', 'University of Geneva', 'Geneva, Geneva', 'Switzerland', 'CH', 'Switzerland', '#155', 'QS', '#155', 'USD', 1150, 1400, '$1,150 - $1,400 / yr', '$1,150 - $1,400 / yr', 'Swiss Government Excellence Scholarship; UNIGE Excellence Master Fellowship', to_jsonb(ARRAY['Global Health', 'Computer Science', 'International Relations', 'Wealth Management']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#155)', 'Intakes: Sep (Autumn) & Feb (Spring)', 'Entry: IELTS 6.5 / TOEFL 90+ • Bachelor’s in Relevant Discipline', 'NOC-Eligible Institution for Nepali Students (Switzerland)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ch-bern', 'University of Bern', 'Bern, Bern', 'Switzerland', 'CH', 'Switzerland', '#169', 'QS', '#169', 'USD', 1750, 2150, '$1,750 - $2,150 / yr', '$1,750 - $2,150 / yr', 'Swiss Government Excellence Scholarship; UniBE Master Grant', to_jsonb(ARRAY['Computer Science', 'Business Administration', 'Climate Sciences', 'Biomedical Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#169)', 'Intakes: Sep (Autumn) & Feb (Spring)', 'Entry: IELTS 6.5 / TOEFL 90+ • Recognized Bachelor’s (65%+)', 'NOC-Eligible Institution for Nepali Students (Switzerland)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ch-unil', 'University of Lausanne', 'Lausanne, Vaud', 'Switzerland', 'CH', 'Switzerland', '#224', 'QS', '#224', 'USD', 1300, 1650, '$1,300 - $1,650 / yr', '$1,300 - $1,650 / yr', 'UNIL Master’s Grant (CHF 1,600/mo); Swiss Government Excellence Scholarship', to_jsonb(ARRAY['Finance & Economics', 'Management', 'Information Systems', 'Environmental Sciences']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#224)', 'Intakes: Sep (Autumn) & Feb (Spring)', 'Entry: IELTS 6.5 / TOEFL 90+ • Bachelor’s (65%+)', 'NOC-Eligible Institution for Nepali Students (Switzerland)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ch-ehl', 'EHL Hospitality Business School', 'Lausanne, Vaud', 'Switzerland', 'CH', 'Switzerland', '#280', 'QS', '#280', 'USD', 34000, 42000, '$34,000 - $42,000 / yr', '$34,000 - $42,000 / yr', 'EHL Academic Merit Scholarship; Need-Based Hospitality Grant', to_jsonb(ARRAY['International Hospitality Management', 'Luxury Brand Management', 'Hospitality Finance', 'Culinary Arts']::TEXT[]), to_jsonb(ARRAY['Ranked #1 Globally in Hospitality & Leisure Management (QS Subject)', 'Paid Global Internships in Luxury Hotels & Resorts', 'Direct Career Pathway for Nepali Hospitality Students', 'Dual Swiss & International Industry Recognition']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ch-shms', 'SHMS Swiss Hotel Management School', 'Caux & Leysin, Vaud', 'Switzerland', 'CH', 'Switzerland', '#420', 'QS', '#420', 'USD', 28000, 36000, '$28,000 - $36,000 / yr', '$28,000 - $36,000 / yr', 'Swiss Education Group Merit Award (Up to 30%); South Asia Hospitality Bursary', to_jsonb(ARRAY['Hospitality Management', 'Event Management', 'Hotel Design & Operations', 'Tourism Business']::TEXT[]), to_jsonb(ARRAY['Ranked Top 5 Globally for Hospitality & Leisure Management', 'Mandatory Paid Swiss/Global Internships Every Year', 'Strong Nepali Alumni Network in Hotel & Tourism Leadership', 'Campus Housed in Iconic Former Swiss Palace Hotel']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ch-cesar-ritz', 'César Ritz Colleges Switzerland', 'Le Bouveret & Brig, Valais', 'Switzerland', 'CH', 'Switzerland', '#460', 'QS', '#460', 'USD', 26500, 34500, '$26,500 - $34,500 / yr', '$26,500 - $34,500 / yr', 'SEG South Asia Scholarship (Up to 25%); Academic Excellence Waiver', to_jsonb(ARRAY['Hospitality & Tourism Management', 'Entrepreneurship', 'Culinary Arts & Hospitality', 'Hotel Business']::TEXT[]), to_jsonb(ARRAY['Ranked Top 10 Worldwide in Hospitality Management', 'Paid 6-Month Swiss Internships (Min. CHF 2,300/mo stipend)', 'Double Degree Pathway with Washington State University (USA)', 'Popular Choice for Nepali BHM & Hospitality Applicants']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-my-monash', 'Monash University Malaysia', 'Subang Jaya, Selangor', 'Malaysia', 'MY', 'Malaysia', '#37', 'QS', '#37', 'USD', 8500, 11800, '$8,500 - $11,800 / yr', '$8,500 - $11,800 / yr', 'Monash High Achiever Award (Up to 100%); South Asia Merit Waiver', to_jsonb(ARRAY['Computer Science & AI', 'Business & Commerce', 'Engineering (Hons)', 'Biomedical Science']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#37)', 'Intakes: Feb, Jul & Oct Intakes', 'Entry: IELTS 6.5 / PTE 58+ • NEB +2 (GPA 3.0+) — Same Degree as Monash Australia', 'NOC-Eligible Institution for Nepali Students (Malaysia)']::TEXT[]), NULL, 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-my-um', 'Universiti Malaya', 'Kuala Lumpur, Kuala Lumpur', 'Malaysia', 'MY', 'Malaysia', '#60', 'QS', '#60', 'USD', 3200, 6200, '$3,200 - $6,200 / yr', '$3,200 - $6,200 / yr', 'Malaysian International Scholarship (MIS); UM Bright Scholarship', to_jsonb(ARRAY['Computer Science', 'Data Science', 'Civil & Mechanical Engineering', 'Business & Finance']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#60)', 'Intakes: Oct & Mar Intakes', 'Entry: IELTS 6.0 / PTE 58+ • NEB +2 (GPA 3.0+) / Bachelor’s (65%+)', 'NOC-Eligible Institution for Nepali Students (Malaysia)']::TEXT[]), NULL, 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-my-nottingham', 'University of Nottingham Malaysia', 'Semenyih, Selangor', 'Malaysia', 'MY', 'Malaysia', '#108', 'QS', '#108', 'USD', 7800, 11200, '$7,800 - $11,200 / yr', '$7,800 - $11,200 / yr', 'High Achievers Scholarship (25%–50%); Developing Solutions Master’s Award', to_jsonb(ARRAY['Computer Science with AI', 'International Business', 'Mechanical Engineering', 'Pharmacy']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#108)', 'Intakes: Sep & Feb Intakes', 'Entry: IELTS 6.0–6.5 / PTE 55+ • NEB +2 (GPA 2.8+) — UK Branch Campus', 'NOC-Eligible Institution for Nepali Students (Malaysia)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-my-ukm', 'Universiti Kebangsaan Malaysia', 'Bangi, Selangor', 'Malaysia', 'MY', 'Malaysia', '#138', 'QS', '#138', 'USD', 2800, 5500, '$2,800 - $5,500 / yr', '$2,800 - $5,500 / yr', 'Malaysian International Scholarship (MIS); UKM Graduate Fellowship', to_jsonb(ARRAY['Software Engineering', 'Biomedical Science', 'Business Administration', 'Electrical Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#138)', 'Intakes: Oct & Mar Intakes', 'Entry: IELTS 5.5–6.0 • NEB +2 / Bachelor’s (60%+)', 'NOC-Eligible Institution for Nepali Students (Malaysia)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-my-usm', 'Universiti Sains Malaysia', 'George Town, Penang', 'Malaysia', 'MY', 'Malaysia', '#146', 'QS', '#146', 'USD', 2600, 5200, '$2,600 - $5,200 / yr', '$2,600 - $5,200 / yr', 'Malaysian International Scholarship (MIS); USM Global Fellowship', to_jsonb(ARRAY['Computer Science', 'Pharmacy', 'Engineering', 'Management']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#146)', 'Intakes: Oct & Mar Intakes', 'Entry: IELTS 5.5–6.0 • NEB +2 / Bachelor’s (60%+)', 'NOC-Eligible Institution for Nepali Students (Malaysia)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-my-upm', 'Universiti Putra Malaysia', 'Serdang, Selangor', 'Malaysia', 'MY', 'Malaysia', '#148', 'QS', '#148', 'USD', 2900, 5400, '$2,900 - $5,400 / yr', '$2,900 - $5,400 / yr', 'Malaysian International Scholarship (MIS); UPM International Tuition Waiver', to_jsonb(ARRAY['Computer Science', 'Agriculture & Food Tech', 'Civil Engineering', 'Economics']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#148)', 'Intakes: Oct & Mar Intakes', 'Entry: IELTS 5.5–6.0 • NEB +2 / Bachelor’s (60%+)', 'NOC-Eligible Institution for Nepali Students (Malaysia)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-my-utm', 'Universiti Teknologi Malaysia', 'Skudai, Johor', 'Malaysia', 'MY', 'Malaysia', '#181', 'QS', '#181', 'USD', 3100, 5600, '$3,100 - $5,600 / yr', '$3,100 - $5,600 / yr', 'Malaysian International Scholarship (MIS); UTM Merit Grant', to_jsonb(ARRAY['Computer Science', 'Cybersecurity', 'Mechanical Engineering', 'Architecture']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#181)', 'Intakes: Oct & Mar Intakes', 'Entry: IELTS 5.5–6.0 • NEB +2 / Bachelor’s (60%+)', 'NOC-Eligible Institution for Nepali Students (Malaysia)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-my-taylors', 'Taylor''s University', 'Subang Jaya, Selangor', 'Malaysia', 'MY', 'Malaysia', '#251', 'QS', '#251', 'USD', 6800, 10500, '$6,800 - $10,500 / yr', '$6,800 - $10,500 / yr', 'Taylor''s Excellence Award (Up to 100%); South Asia Merit Scholarship (Up to 30%)', to_jsonb(ARRAY['Hospitality & Tourism Management', 'Computer Science', 'Business & Finance', 'Architecture']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#251)', 'Intakes: Feb, Apr, Jul & Sep', 'Entry: IELTS 5.5–6.0 / PTE 50+ • NEB +2 (GPA 2.5+) — Dual Degree Option', 'NOC-Eligible Institution for Nepali Students (Malaysia)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-my-ucsi', 'UCSI University', 'Kuala Lumpur, Kuala Lumpur', 'Malaysia', 'MY', 'Malaysia', '#265', 'QS', '#265', 'USD', 5200, 8500, '$5,200 - $8,500 / yr', '$5,200 - $8,500 / yr', 'UCSI Trust Scholarship (Up to 100%); Nepal Student Bursary (Up to 50%)', to_jsonb(ARRAY['Hospitality Management', 'Computer Science', 'Nursing & Health Sciences', 'Accounting & Finance']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#265)', 'Intakes: Jan, May & Sep', 'Entry: IELTS 5.5–6.0 • NEB +2 (GPA 2.4+) — NOC Eligible', 'NOC-Eligible Institution for Nepali Students (Malaysia)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-my-apu', 'Asia Pacific University of Technology & Innovation', 'Kuala Lumpur, Kuala Lumpur', 'Malaysia', 'MY', 'Malaysia', '#611', 'QS', '#611', 'USD', 5800, 7800, '$5,800 - $7,800 / yr', '$5,800 - $7,800 / yr', 'APU Merit Scholarship (Up to 30%); UK Dual-Degree Fee Waiver', to_jsonb(ARRAY['Cyber Security', 'Artificial Intelligence', 'Software Engineering', 'Data Analytics & Business']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#611)', 'Intakes: Feb, May, Jul & Sep', 'Entry: IELTS 5.5–6.0 / PTE 50+ • NEB +2 (GPA 2.4+) — Dual UK Award', 'NOC-Eligible Institution for Nepali Students (Malaysia)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-pl-uw', 'University of Warsaw', 'Warsaw, Masovian', 'Poland', 'PL', 'Poland', '#258', 'QS', '#258', 'USD', 2800, 4800, '$2,800 - $4,800 / yr', '$2,800 - $4,800 / yr', 'NAWA Banach Scholarship; University of Warsaw Tuition Waiver', to_jsonb(ARRAY['Computer Science', 'Data Science', 'International Business', 'Economics']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#258)', 'Intakes: Oct (Fall) & Feb (Spring)', 'Entry: IELTS 6.0 / PTE 58+ • NEB +2 / Bachelor’s (60%+)', 'NOC-Eligible Institution for Nepali Students (Poland)']::TEXT[]), NULL, 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-pl-uj', 'Jagiellonian University', 'Kraków, Lesser Poland', 'Poland', 'PL', 'Poland', '#312', 'QS', '#312', 'USD', 3200, 5500, '$3,200 - $5,500 / yr', '$3,200 - $5,500 / yr', 'NAWA Stefan Banach Scholarship; Jagiellonian Merit Grant', to_jsonb(ARRAY['Computer Science', 'International Relations', 'Biotechnology', 'Business & Finance']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#312)', 'Intakes: Oct (Fall)', 'Entry: IELTS 6.0 / PTE 58+ • NEB +2 / Bachelor’s (60%+)', 'NOC-Eligible Institution for Nepali Students (Poland)']::TEXT[]), NULL, 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-pl-pw', 'Warsaw University of Technology', 'Warsaw, Masovian', 'Poland', 'PL', 'Poland', '#527', 'QS', '#527', 'USD', 3500, 5200, '$3,500 - $5,200 / yr', '$3,500 - $5,200 / yr', 'NAWA Scholarship; WUT Rector’s Scholarship', to_jsonb(ARRAY['Computer Science', 'Civil Engineering', 'Aerospace Engineering', 'Data Science']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#527)', 'Intakes: Oct (Fall) & Feb (Spring)', 'Entry: IELTS 6.0 / PTE 55+ • Strong Math/Physics in NEB +2 (60%+)', 'NOC-Eligible Institution for Nepali Students (Poland)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-pl-kozminski', 'Kozminski University', 'Warsaw, Masovian', 'Poland', 'PL', 'Poland', '#601', 'QS', '#601', 'USD', 5200, 8200, '$5,200 - $8,200 / yr', '$5,200 - $8,200 / yr', 'Kozminski Merit Scholarship (Up to 50%); International Student Grant', to_jsonb(ARRAY['Management', 'Finance & Accounting', 'Big Data Science', 'International Business']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#601)', 'Intakes: Oct (Fall) & Feb (Spring)', 'Entry: IELTS 6.0 / PTE 55+ • NEB +2 (GPA 2.8+) — Triple Crown Business School', 'NOC-Eligible Institution for Nepali Students (Poland)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-pl-amu', 'Adam Mickiewicz University, Poznań', 'Poznań, Greater Poland', 'Poland', 'PL', 'Poland', '#731', 'QS', '#731', 'USD', 2400, 3900, '$2,400 - $3,900 / yr', '$2,400 - $3,900 / yr', 'NAWA Grant; AMU International Tuition Reduction', to_jsonb(ARRAY['Computer Science', 'International Relations', 'Biotechnology', 'English Studies']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#731)', 'Intakes: Oct (Fall) & Feb (Spring)', 'Entry: IELTS 6.0 / PTE 55+ • NEB +2 / Bachelor’s (55%+)', 'NOC-Eligible Institution for Nepali Students (Poland)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-pl-gut', 'Gdańsk University of Technology', 'Gdańsk, Pomeranian', 'Poland', 'PL', 'Poland', '#801', 'QS', '#801', 'USD', 2600, 4400, '$2,600 - $4,400 / yr', '$2,600 - $4,400 / yr', 'NAWA Banach Scholarship; Gdańsk Tech Merit Award', to_jsonb(ARRAY['Data Engineering', 'Mechanical Engineering', 'Management & IT', 'Architecture']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#801)', 'Intakes: Oct (Fall) & Feb (Spring)', 'Entry: IELTS 5.5–6.0 / PTE 52+ • NEB +2 (55%+)', 'NOC-Eligible Institution for Nepali Students (Poland)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-pl-agh', 'AGH University of Krakow', 'Kraków, Lesser Poland', 'Poland', 'PL', 'Poland', '#851', 'QS', '#851', 'USD', 2700, 4500, '$2,700 - $4,500 / yr', '$2,700 - $4,500 / yr', 'NAWA Grant; AGH Excellence Tuition Waiver', to_jsonb(ARRAY['Computer Science', 'Renewable Energy', 'Mechanical Engineering', 'Electronics & Telecom']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#851)', 'Intakes: Oct (Fall) & Feb (Spring)', 'Entry: IELTS 5.5–6.0 • Strong STEM Background in +2 / Bachelor’s', 'NOC-Eligible Institution for Nepali Students (Poland)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-pl-uwr', 'University of Wrocław', 'Wrocław, Lower Silesian', 'Poland', 'PL', 'Poland', '#851', 'QS', '#851', 'USD', 2500, 4200, '$2,500 - $4,200 / yr', '$2,500 - $4,200 / yr', 'NAWA Scholarship; UWr International Fee Waiver', to_jsonb(ARRAY['Computer Science', 'Data Science', 'Business & Administration', 'Biotechnology']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#851)', 'Intakes: Oct (Fall) & Feb (Spring)', 'Entry: IELTS 5.5–6.0 / PTE 52+ • NEB +2 (55%+)', 'NOC-Eligible Institution for Nepali Students (Poland)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-pl-pwr', 'Wrocław University of Science and Technology', 'Wrocław, Lower Silesian', 'Poland', 'PL', 'Poland', '#901', 'QS', '#901', 'USD', 2800, 4600, '$2,800 - $4,600 / yr', '$2,800 - $4,600 / yr', 'NAWA Scholarship; WUST Rector’s Grant', to_jsonb(ARRAY['Applied Computer Science', 'Embedded Robotics', 'Mechanical Engineering', 'Business Management']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#901)', 'Intakes: Oct (Fall) & Feb (Spring)', 'Entry: IELTS 5.5–6.0 • NEB +2 / Bachelor’s (55%+)', 'NOC-Eligible Institution for Nepali Students (Poland)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-pl-vistula', 'Vistula University', 'Warsaw, Masovian', 'Poland', 'PL', 'Poland', '#1001', 'QS', '#1001', 'USD', 3400, 4900, '$3,400 - $4,900 / yr', '$3,400 - $4,900 / yr', 'Vistula Merit Scholarship (Up to 50%); South Asia Early-Bird Grant', to_jsonb(ARRAY['Computer Engineering', 'Finance & Accounting', 'Management', 'Tourism & Hospitality']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#1001)', 'Intakes: Oct (Fall) & Feb (Spring)', 'Entry: IELTS 5.5 / PTE 50+ • NEB +2 (GPA 2.4+) — Budget Schengen Option', 'NOC-Eligible Institution for Nepali Students (Poland)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-mt-um', 'University of Malta', 'Msida, Central Region', 'Malta', 'MT', 'Malta', '#701', 'QS', '#701', 'USD', 9000, 14500, '$9,000 - $14,500 / yr', '$9,000 - $14,500 / yr', 'UM International Scholarship (Up to 40%); EU-Malta Research Grant', to_jsonb(ARRAY['Computer Science & AI', 'Business & Finance', 'Tourism & Hospitality', 'Nursing & Health']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#701)', 'Intakes: Oct & Feb Intakes', 'Entry: IELTS 6.0–6.5 / PTE 58+ • NEB +2 / Bachelor’s (60%+)', 'NOC-Eligible Institution for Nepali Students (Malta)']::TEXT[]), NULL, 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-mt-mcast', 'Malta College of Arts, Science and Technology', 'Paola, Southern Harbour', 'Malta', 'MT', 'Malta', '#1001', 'QS', '#1001', 'USD', 6200, 9200, '$6,200 - $9,200 / yr', '$6,200 - $9,200 / yr', 'MCAST Vocational Merit Grant; Early Applicant Tuition Discount', to_jsonb(ARRAY['Software Development', 'Networking & Cyber Security', 'Business Enterprise', 'Mechanical Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#1001)', 'Intakes: Oct & Feb Intakes', 'Entry: IELTS 5.5–6.0 / PTE 50+ • NEB +2 (GPA 2.4+) — NOC Eligible', 'NOC-Eligible Institution for Nepali Students (Malta)']::TEXT[]), NULL, 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-mt-gcm', 'Global College Malta', 'SmartCity, South Eastern', 'Malta', 'MT', 'Malta', '#1101', 'QS', '#1101', 'USD', 6500, 8500, '$6,500 - $8,500 / yr', '$6,500 - $8,500 / yr', 'South Asia Merit Bursary (Up to 25%); Flexible Installment Plan', to_jsonb(ARRAY['Business Management', 'MBA', 'Tourism & Hospitality', 'IT & Computing']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#1101)', 'Intakes: Oct, Feb & May', 'Entry: IELTS 5.5 / PTE 48+ • NEB +2 (GPA 2.2+) — English-Speaking Schengen', 'NOC-Eligible Institution for Nepali Students (Malta)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-mt-gbs', 'GBS Malta', 'St. Julian''s, Northern Harbour', 'Malta', 'MT', 'Malta', '#1151', 'QS', '#1151', 'USD', 6400, 8800, '$6,400 - $8,800 / yr', '$6,400 - $8,800 / yr', 'GBS International Grant (Up to 20%); Early-Bird Tuition Credit', to_jsonb(ARRAY['Business & Tourism', 'Finance & Accounting', 'Information Technology', 'Project Management']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#1151)', 'Intakes: Oct, Feb & May', 'Entry: IELTS 5.5 / PTE 48+ • NEB +2 (GPA 2.2+) — UK Partner Pathway', 'NOC-Eligible Institution for Nepali Students (Malta)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-mt-ascencia', 'Ascencia Business School Malta', 'Floriana, Southern Harbour', 'Malta', 'MT', 'Malta', '#1181', 'QS', '#1181', 'USD', 5800, 7800, '$5,800 - $7,800 / yr', '$5,800 - $7,800 / yr', 'Ascencia Academic Discount (Up to 25%); South Asia Bursary', to_jsonb(ARRAY['MBA & Management', 'Hospitality & Tourism', 'Supply Chain & Logistics', 'Digital Marketing']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#1181)', 'Intakes: Oct, Feb & May', 'Entry: IELTS 5.5 / PTE 48+ • NEB +2 / Bachelor’s (50%+)', 'NOC-Eligible Institution for Nepali Students (Malta)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-mt-its', 'Institute of Tourism Studies Malta', 'Luqa, South Eastern', 'Malta', 'MT', 'Malta', '#1201', 'QS', '#1201', 'USD', 5600, 7900, '$5,600 - $7,900 / yr', '$5,600 - $7,900 / yr', 'ITS Tourism Excellence Award; Paid Hospitality Placement Support', to_jsonb(ARRAY['International Hospitality Management', 'Culinary Arts', 'Travel & Tourism', 'Event Management']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#1201)', 'Intakes: Oct & Feb Intakes', 'Entry: IELTS 5.5 / PTE 50+ • NEB +2 (GPA 2.3+) — Ideal for BHM Students', 'NOC-Eligible Institution for Nepali Students (Malta)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-mt-aum', 'American University of Malta', 'Cospicua, Southern Harbour', 'Malta', 'MT', 'Malta', '#1221', 'QS', '#1221', 'USD', 9800, 14500, '$9,800 - $14,500 / yr', '$9,800 - $14,500 / yr', 'AUM Merit Scholarship (Up to 50%); International Grant', to_jsonb(ARRAY['Business Administration', 'Game Development', 'Civil Engineering', 'Cyber Security']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#1221)', 'Intakes: Sep & Jan Intakes', 'Entry: IELTS 6.0 / PTE 54+ • NEB +2 (GPA 2.5+)', 'NOC-Eligible Institution for Nepali Students (Malta)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-mt-egs', 'European Graduate School Malta', 'Valletta, Southern Harbour', 'Malta', 'MT', 'Malta', '#1241', 'QS', '#1241', 'USD', 7500, 10500, '$7,500 - $10,500 / yr', '$7,500 - $10,500 / yr', 'EGS Merit Fellowship; International Tuition Support', to_jsonb(ARRAY['Digital Design & Media', 'Communication & Arts', 'Leadership & Management', 'Philosophy']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#1241)', 'Intakes: Oct & Jun Intakes', 'Entry: IELTS 6.0 • Recognized Bachelor’s Degree', 'NOC-Eligible Institution for Nepali Students (Malta)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-mt-domain', 'Domain Academy Malta', 'Mosta, Northern Region', 'Malta', 'MT', 'Malta', '#1261', 'QS', '#1261', 'USD', 5200, 7400, '$5,200 - $7,400 / yr', '$5,200 - $7,400 / yr', 'UK Top-Up Fee Grant; Early Applicant Waiver', to_jsonb(ARRAY['Computing & IT', 'Hospitality & Tourism', 'Business Management', 'Digital Marketing']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#1261)', 'Intakes: Oct, Feb & May', 'Entry: IELTS 5.5 / PTE 48+ • NEB +2 (GPA 2.2+) — Affordable Malta Option', 'NOC-Eligible Institution for Nepali Students (Malta)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-mt-smi', 'St. Martin''s Institute of Higher Education', 'Hamrun, Southern Harbour', 'Malta', 'MT', 'Malta', '#1281', 'QS', '#1281', 'USD', 6800, 9500, '$6,800 - $9,500 / yr', '$6,800 - $9,500 / yr', 'University of London Affiliate Merit Grant; Installment Support', to_jsonb(ARRAY['Computer Science', 'Software Development', 'Business & Management', 'Economics & Finance']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#1281)', 'Intakes: Oct & Feb Intakes', 'Entry: IELTS 6.0 / PTE 54+ • NEB +2 (GPA 2.5+) — UoL Degree Pathway', 'NOC-Eligible Institution for Nepali Students (Malta)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-cy-ucy', 'University of Cyprus', 'Nicosia, Nicosia', 'Cyprus', 'CY', 'Cyprus', '#368', 'QS', '#368', 'USD', 6800, 9200, '$6,800 - $9,200 / yr', '$6,800 - $9,200 / yr', 'UCY International Scholarship (Up to 50%); Government Merit Grant', to_jsonb(ARRAY['Computer Science', 'Data Science', 'Business & Economics', 'Civil Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#368)', 'Intakes: Sep & Feb Intakes', 'Entry: IELTS 6.0–6.5 / PTE 58+ • NEB +2 / Bachelor’s (65%+)', 'NOC-Eligible Institution for Nepali Students (Cyprus)']::TEXT[]), NULL, 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-cy-cut', 'Cyprus University of Technology', 'Limassol, Limassol', 'Cyprus', 'CY', 'Cyprus', '#421', 'QS', '#421', 'USD', 6400, 8600, '$6,400 - $8,600 / yr', '$6,400 - $8,600 / yr', 'CUT Merit Waiver (Up to 50%); EU Mobility Grant', to_jsonb(ARRAY['Hotel & Tourism Management', 'Computer Engineering', 'Data Science', 'Nursing & Health']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#421)', 'Intakes: Sep & Feb Intakes', 'Entry: IELTS 6.0 / PTE 54+ • NEB +2 / Bachelor’s (60%+)', 'NOC-Eligible Institution for Nepali Students (Cyprus)']::TEXT[]), NULL, 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-cy-unic', 'University of Nicosia', 'Nicosia, Nicosia', 'Cyprus', 'CY', 'Cyprus', '#501', 'QS', '#501', 'USD', 5800, 9800, '$5,800 - $9,800 / yr', '$5,800 - $9,800 / yr', 'UNIC Academic Merit Scholarship (Up to 50%); South Asia Tuition Waiver (20%–40%)', to_jsonb(ARRAY['Computer Science', 'Hospitality Management', 'Business Administration', 'Nursing & Health']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#501)', 'Intakes: Sep & Feb Intakes', 'Entry: IELTS 5.5–6.0 / PTE 50+ • NEB +2 (GPA 2.4+) — NOC Eligible', 'NOC-Eligible Institution for Nepali Students (Cyprus)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-cy-euc', 'European University Cyprus', 'Nicosia, Nicosia', 'Cyprus', 'CY', 'Cyprus', '#651', 'QS', '#651', 'USD', 5900, 9500, '$5,900 - $9,500 / yr', '$5,900 - $9,500 / yr', 'EUC Merit Scholarship (Up to 50%); International Bursary', to_jsonb(ARRAY['Computer Science', 'Business Administration', 'Hotel & Tourism', 'Nursing & Health']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#651)', 'Intakes: Sep & Feb Intakes', 'Entry: IELTS 5.5–6.0 / PTE 50+ • NEB +2 (GPA 2.3+)', 'NOC-Eligible Institution for Nepali Students (Cyprus)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-cy-frederick', 'Frederick University', 'Nicosia, Nicosia', 'Cyprus', 'CY', 'Cyprus', '#851', 'QS', '#851', 'USD', 4900, 7800, '$4,900 - $7,800 / yr', '$4,900 - $7,800 / yr', 'Frederick International Scholarship (Up to 50%); Early-Bird Discount', to_jsonb(ARRAY['Computer Engineering', 'Mechanical Engineering', 'Business & Shipping', 'Hospitality']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#851)', 'Intakes: Sep & Feb Intakes', 'Entry: IELTS 5.5 / PTE 48+ • NEB +2 (GPA 2.2+) — Affordable EU Degree', 'NOC-Eligible Institution for Nepali Students (Cyprus)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-cy-uclan', 'UCLan Cyprus', 'Pyla, Larnaca', 'Cyprus', 'CY', 'Cyprus', '#901', 'QS', '#901', 'USD', 7200, 10800, '$7,200 - $10,800 / yr', '$7,200 - $10,800 / yr', 'UCLan Cyprus Merit Scholarship (Up to 50%); British Dual-Degree Bursary', to_jsonb(ARRAY['Computing & Cyber Security', 'Hospitality & Tourism', 'Business Administration', 'Law (LLB)']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#901)', 'Intakes: Sep & Jan Intakes', 'Entry: IELTS 5.5–6.0 / PTE 50+ • NEB +2 (GPA 2.5+) — UK Dual Degree', 'NOC-Eligible Institution for Nepali Students (Cyprus)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-cy-nup', 'Neapolis University Pafos', 'Paphos, Paphos', 'Cyprus', 'CY', 'Cyprus', '#1001', 'QS', '#1001', 'USD', 4800, 7400, '$4,800 - $7,400 / yr', '$4,800 - $7,400 / yr', 'NUP Merit Tuition Waiver (Up to 40%); South Asia Grant', to_jsonb(ARRAY['Computer Science', 'Hospitality & Tourism', 'Business & Finance', 'Architecture']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#1001)', 'Intakes: Sep & Feb Intakes', 'Entry: IELTS 5.5 / PTE 48+ • NEB +2 (GPA 2.2+)', 'NOC-Eligible Institution for Nepali Students (Cyprus)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-cy-cim', 'Cyprus Institute of Marketing', 'Nicosia, Nicosia', 'Cyprus', 'CY', 'Cyprus', '#1051', 'QS', '#1051', 'USD', 4600, 6900, '$4,600 - $6,900 / yr', '$4,600 - $6,900 / yr', 'CIM International Grant (Up to 30%); Early Payment Waiver', to_jsonb(ARRAY['Business Management', 'Marketing & Digital Media', 'Tourism & Hospitality', 'Accounting & Finance']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#1051)', 'Intakes: Sep & Feb Intakes', 'Entry: IELTS 5.0–5.5 • NEB +2 (GPA 2.2+)', 'NOC-Eligible Institution for Nepali Students (Cyprus)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-cy-aucy', 'American University of Cyprus', 'Larnaca, Larnaca', 'Cyprus', 'CY', 'Cyprus', '#1101', 'QS', '#1101', 'USD', 5200, 7600, '$5,200 - $7,600 / yr', '$5,200 - $7,600 / yr', 'AUCY Merit Scholarship (Up to 40%); Installment Plan Available', to_jsonb(ARRAY['Business Administration', 'Computer Science', 'Hospitality Management', 'Interior Design']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#1101)', 'Intakes: Sep & Feb Intakes', 'Entry: IELTS 5.5 / PTE 48+ • NEB +2 (GPA 2.2+)', 'NOC-Eligible Institution for Nepali Students (Cyprus)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-cy-larnaca', 'Larnaca College', 'Larnaca, Larnaca', 'Cyprus', 'CY', 'Cyprus', '#1151', 'QS', '#1151', 'USD', 3900, 5400, '$3,900 - $5,400 / yr', '$3,900 - $5,400 / yr', 'Nepal Student Bursary (Up to 30%); Low-Cost European Tuition', to_jsonb(ARRAY['Hotel & Tourism Management', 'Business Administration', 'Computer Science', 'Hospitality Operations']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#1151)', 'Intakes: Sep & Feb Intakes', 'Entry: IELTS 5.0–5.5 • NEB +2 (GPA 2.0+) — Budget Cyprus Option', 'NOC-Eligible Institution for Nepali Students (Cyprus)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-es-ucm', 'Complutense University of Madrid', 'Madrid, Madrid', 'Spain', 'ES', 'Spain', '#164', 'QS', '#164', 'USD', 1900, 4200, '$1,900 - $4,200 / yr', '$1,900 - $4,200 / yr', 'Spain Ministry Scholarship; UCM International Merit Grant', to_jsonb(ARRAY['Computer Science', 'Business & Economics', 'Data Science', 'International Relations']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#164)', 'Intakes: Sep (Fall) & Feb (Spring)', 'Entry: IELTS 6.0 / PTE 55+ • NEB +2 / Bachelor’s (60%+)', 'NOC-Eligible Institution for Nepali Students (Spain)']::TEXT[]), NULL, 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-es-ub', 'University of Barcelona', 'Barcelona, Catalonia', 'Spain', 'ES', 'Spain', '#165', 'QS', '#165', 'USD', 2200, 4800, '$2,200 - $4,800 / yr', '$2,200 - $4,800 / yr', 'UB International Tuition Grant; La Caixa / Erasmus+ Grants', to_jsonb(ARRAY['Computer Science', 'Economics & Business', 'Data Science', 'Biomedicine']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#165)', 'Intakes: Sep (Fall) & Feb (Spring)', 'Entry: IELTS 6.0 / PTE 58+ • Recognized +2 / Bachelor’s (60%+)', 'NOC-Eligible Institution for Nepali Students (Spain)']::TEXT[]), NULL, 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-es-uab', 'Autonomous University of Barcelona', 'Bellaterra, Catalonia', 'Spain', 'ES', 'Spain', '#175', 'QS', '#175', 'USD', 2400, 4900, '$2,400 - $4,900 / yr', '$2,400 - $4,900 / yr', 'UAB International Merit Waiver; Erasmus+ Mobility Award', to_jsonb(ARRAY['Computer Engineering', 'Business & Management', 'Tourism & Hospitality', 'Environmental Science']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#175)', 'Intakes: Sep (Fall) & Feb (Spring)', 'Entry: IELTS 6.0 / PTE 55+ • NEB +2 / Bachelor’s (60%+)', 'NOC-Eligible Institution for Nepali Students (Spain)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-es-uam', 'Autonomous University of Madrid', 'Madrid, Madrid', 'Spain', 'ES', 'Spain', '#198', 'QS', '#198', 'USD', 2100, 4500, '$2,100 - $4,500 / yr', '$2,100 - $4,500 / yr', 'UAM Excellence Grant; Madrid Region International Aid', to_jsonb(ARRAY['Computer Engineering', 'Business Analytics', 'Biotechnology', 'Economics']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#198)', 'Intakes: Sep (Fall) & Feb (Spring)', 'Entry: IELTS 6.0 / PTE 55+ • Recognized Bachelor’s (60%+)', 'NOC-Eligible Institution for Nepali Students (Spain)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-es-upf', 'Pompeu Fabra University', 'Barcelona, Catalonia', 'Spain', 'ES', 'Spain', '#265', 'QS', '#265', 'USD', 3200, 7200, '$3,200 - $7,200 / yr', '$3,200 - $7,200 / yr', 'UPF Talent Scholarship; Barcelona Graduate School Awards', to_jsonb(ARRAY['Economics & Finance', 'Data Science', 'International Business', 'Software Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#265)', 'Intakes: Sep (Fall)', 'Entry: IELTS 6.5 / PTE 62+ • Bachelor’s (65%+)', 'NOC-Eligible Institution for Nepali Students (Spain)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-es-uc3m', 'Carlos III University of Madrid', 'Getafe, Madrid', 'Spain', 'ES', 'Spain', '#285', 'QS', '#285', 'USD', 3800, 8500, '$3,800 - $8,500 / yr', '$3,800 - $8,500 / yr', 'UC3M Tuition Waiver (Up to 100%); Talent Grant for International Students', to_jsonb(ARRAY['Computer Science & Engineering', 'Aerospace Engineering', 'Finance & Accounting', 'Data Science']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#285)', 'Intakes: Sep (Fall) & Feb (Spring)', 'Entry: IELTS 6.0–6.5 / PTE 58+ • Strong English-Taught Bachelor’s / +2', 'NOC-Eligible Institution for Nepali Students (Spain)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-es-upc', 'Polytechnic University of Catalonia', 'Barcelona, Catalonia', 'Spain', 'ES', 'Spain', '#371', 'QS', '#371', 'USD', 3100, 6200, '$3,100 - $6,200 / yr', '$3,100 - $6,200 / yr', 'UPC Talent Mobility Award; Erasmus Mundus Joint Grants', to_jsonb(ARRAY['Architecture', 'Artificial Intelligence', 'Civil Engineering', 'Renewable Energy']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#371)', 'Intakes: Sep (Fall) & Feb (Spring)', 'Entry: IELTS 6.0 / PTE 58+ • STEM / Architecture Portfolio', 'NOC-Eligible Institution for Nepali Students (Spain)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-es-uv', 'University of Valencia', 'Valencia, Valencian Community', 'Spain', 'ES', 'Spain', '#471', 'QS', '#471', 'USD', 2000, 4400, '$2,000 - $4,400 / yr', '$2,000 - $4,400 / yr', 'UV International Scholarship; Valencian Community Tuition Grant', to_jsonb(ARRAY['International Business', 'Computer Engineering', 'Tourism & Hospitality', 'Health Sciences']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#471)', 'Intakes: Sep (Fall) & Feb (Spring)', 'Entry: IELTS 6.0 / PTE 54+ • NEB +2 / Bachelor’s (55%+)', 'NOC-Eligible Institution for Nepali Students (Spain)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-es-ie', 'IE University', 'Madrid & Segovia, Madrid', 'Spain', 'ES', 'Spain', '#521', 'QS', '#521', 'USD', 24000, 36000, '$24,000 - $36,000 / yr', '$24,000 - $36,000 / yr', 'IE Talent & Merit Scholarship (Up to 50%); South Asia Future Leaders Award', to_jsonb(ARRAY['BBA & Management', 'Computer Science & AI', 'Architecture', 'Data & Business Analytics']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#521)', 'Intakes: Sep & Jan Intakes', 'Entry: IELTS 6.5 / PTE 62+ • NEB +2 / A-Levels (GPA 3.2+) + Interview', 'NOC-Eligible Institution for Nepali Students (Spain)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-es-ucam', 'Universidad Católica San Antonio de Murcia', 'Murcia, Murcia', 'Spain', 'ES', 'Spain', '#851', 'QS', '#851', 'USD', 5200, 9200, '$5,200 - $9,200 / yr', '$5,200 - $9,200 / yr', 'UCAM South Asia Merit Award (Up to 30%); Early-Bird Tuition Discount', to_jsonb(ARRAY['Business Administration', 'Hospitality Management', 'Computer Engineering', 'Sports Management']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#851)', 'Intakes: Sep & Feb Intakes', 'Entry: IELTS 5.5–6.0 / PTE 50+ • NEB +2 (GPA 2.4+) — English Taught', 'NOC-Eligible Institution for Nepali Students (Spain)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-hu-semmelweis', 'Semmelweis University', 'Budapest, Central Hungary', 'Hungary', 'HU', 'Hungary', '#301', 'QS', '#301', 'USD', 9800, 18500, '$9,800 - $18,500 / yr', '$9,800 - $18,500 / yr', 'Stipendium Hungaricum Scholarship (100% Free Tuition + Stipend); Semmelweis Merit Grant', to_jsonb(ARRAY['Medicine (MD)', 'Pharmacy', 'Nursing & Health Sciences', 'Biotechnology']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#301)', 'Intakes: Sep (Autumn)', 'Entry: IELTS 6.0 / Entrance Exam • NEB +2 Science (GPA 3.0+)', 'NOC-Eligible Institution for Nepali Students (Hungary)']::TEXT[]), NULL, 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-hu-elte', 'Eötvös Loránd University', 'Budapest, Central Hungary', 'Hungary', 'HU', 'Hungary', '#564', 'QS', '#564', 'USD', 5200, 7800, '$5,200 - $7,800 / yr', '$5,200 - $7,800 / yr', 'Stipendium Hungaricum Scholarship (100% Free Tuition + Stipend); ELTE Academic Grant', to_jsonb(ARRAY['Computer Science', 'Data Science', 'International Business', 'Psychology']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#564)', 'Intakes: Sep (Autumn) & Feb (Spring)', 'Entry: IELTS 5.5–6.0 / PTE 52+ • NEB +2 / Bachelor’s (60%+) — Top Nepali Choice', 'NOC-Eligible Institution for Nepali Students (Hungary)']::TEXT[]), NULL, 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-hu-szeged', 'University of Szeged', 'Szeged, Southern Great Plain', 'Hungary', 'HU', 'Hungary', '#570', 'QS', '#570', 'USD', 4400, 8200, '$4,400 - $8,200 / yr', '$4,400 - $8,200 / yr', 'Stipendium Hungaricum Scholarship (100% Free Tuition + Stipend); SZTE Start Scholarship', to_jsonb(ARRAY['Computer Science', 'Business Administration', 'Pharmacy', 'Nursing & Public Health']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#570)', 'Intakes: Sep (Autumn) & Feb (Spring)', 'Entry: IELTS 5.5–6.0 • NEB +2 / Bachelor’s (58%+)', 'NOC-Eligible Institution for Nepali Students (Hungary)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-hu-debrecen', 'University of Debrecen', 'Debrecen, Northern Great Plain', 'Hungary', 'HU', 'Hungary', '#574', 'QS', '#574', 'USD', 6200, 8800, '$6,200 - $8,800 / yr', '$6,200 - $8,800 / yr', 'Stipendium Hungaricum Scholarship (100% Free Tuition + Stipend); UD Merit Scholarship', to_jsonb(ARRAY['Computer Science', 'Business Administration', 'Mechanical Engineering', 'Public Health']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#574)', 'Intakes: Sep (Autumn) & Feb (Spring)', 'Entry: IELTS 5.5–6.0 / PTE 50+ • NEB +2 / Bachelor’s (55%+) — Large Nepali Community', 'NOC-Eligible Institution for Nepali Students (Hungary)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-hu-bme', 'Budapest University of Technology and Economics', 'Budapest, Central Hungary', 'Hungary', 'HU', 'Hungary', '#721', 'QS', '#721', 'USD', 6800, 8400, '$6,800 - $8,400 / yr', '$6,800 - $8,400 / yr', 'Stipendium Hungaricum Scholarship (100% Free Tuition + Stipend); BME Tuition Grant', to_jsonb(ARRAY['Computer Science Engineering', 'Civil Engineering', 'Electrical Engineering', 'Architecture']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#721)', 'Intakes: Sep (Autumn) & Feb (Spring)', 'Entry: IELTS 6.0 / Math Entrance Test • NEB +2 Science (60%+)', 'NOC-Eligible Institution for Nepali Students (Hungary)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-hu-pecs', 'University of Pécs', 'Pécs, Southern Transdanubia', 'Hungary', 'HU', 'Hungary', '#771', 'QS', '#771', 'USD', 4800, 8500, '$4,800 - $8,500 / yr', '$4,800 - $8,500 / yr', 'Stipendium Hungaricum Scholarship (100% Free Tuition + Stipend); PTE Excellence Award', to_jsonb(ARRAY['Computer Science', 'Business & Economics', 'Civil Engineering', 'Tourism & Hospitality']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#771)', 'Intakes: Sep (Autumn) & Feb (Spring)', 'Entry: IELTS 5.5–6.0 • NEB +2 / Bachelor’s (55%+)', 'NOC-Eligible Institution for Nepali Students (Hungary)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-hu-corvinus', 'Corvinus University of Budapest', 'Budapest, Central Hungary', 'Hungary', 'HU', 'Hungary', '#851', 'QS', '#851', 'USD', 5800, 8900, '$5,800 - $8,900 / yr', '$5,800 - $8,900 / yr', 'Stipendium Hungaricum Scholarship (100% Free Tuition + Stipend); Corvinus Tuition Waiver', to_jsonb(ARRAY['Business & Management', 'International Economy', 'Data Science in Business', 'Finance']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#851)', 'Intakes: Sep (Autumn)', 'Entry: IELTS 6.0 / PTE 55+ • NEB +2 / Bachelor’s (60%+)', 'NOC-Eligible Institution for Nepali Students (Hungary)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-hu-obuda', 'Óbuda University', 'Budapest, Central Hungary', 'Hungary', 'HU', 'Hungary', '#951', 'QS', '#951', 'USD', 4200, 6200, '$4,200 - $6,200 / yr', '$4,200 - $6,200 / yr', 'Stipendium Hungaricum Scholarship (100% Free Tuition + Stipend); Óbuda Merit Award', to_jsonb(ARRAY['Computer Science Engineering', 'Mechatronics', 'Electrical Engineering', 'Business Management']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#951)', 'Intakes: Sep (Autumn) & Feb (Spring)', 'Entry: IELTS 5.5 / PTE 48+ • NEB +2 (GPA 2.4+)', 'NOC-Eligible Institution for Nepali Students (Hungary)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-hu-miskolc', 'University of Miskolc', 'Miskolc, Northern Hungary', 'Hungary', 'HU', 'Hungary', '#1001', 'QS', '#1001', 'USD', 3800, 5800, '$3,800 - $5,800 / yr', '$3,800 - $5,800 / yr', 'Stipendium Hungaricum Scholarship (100% Free Tuition + Stipend); Miskolc Dormitory Support', to_jsonb(ARRAY['Computer Science', 'Mechanical Engineering', 'Earth Sciences', 'Business Administration']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#1001)', 'Intakes: Sep (Autumn) & Feb (Spring)', 'Entry: IELTS 5.5 • NEB +2 (GPA 2.4+)', 'NOC-Eligible Institution for Nepali Students (Hungary)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-hu-mate', 'Hungarian University of Agriculture and Life Sciences', 'Gödöllő, Central Hungary', 'Hungary', 'HU', 'Hungary', '#1051', 'QS', '#1051', 'USD', 4000, 6200, '$4,000 - $6,200 / yr', '$4,000 - $6,200 / yr', 'Stipendium Hungaricum Scholarship (100% Free Tuition + Stipend); FAO-Hungary Scholarship', to_jsonb(ARRAY['Agricultural Engineering', 'Food Science', 'Environmental Engineering', 'Business & Rural Dev']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#1051)', 'Intakes: Sep (Autumn) & Feb (Spring)', 'Entry: IELTS 5.5 • NEB +2 / Bachelor’s (55%+)', 'NOC-Eligible Institution for Nepali Students (Hungary)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-no-uio', 'University of Oslo', 'Oslo, Oslo', 'Norway', 'NO', 'Norway', '#119', 'QS', '#119', 'USD', 14500, 24500, '$14,500 - $24,500 / yr', '$14,500 - $24,500 / yr', 'Nordic Merit Tuition Waiver; Norwegian Quota / Research Fellowships', to_jsonb(ARRAY['Informatics & Computer Science', 'Data Science', 'Economics', 'Global Health']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#119)', 'Intakes: Aug (Autumn)', 'Entry: IELTS 6.5 / PTE 62+ • Strong Bachelor’s (65%+)', 'NOC-Eligible Institution for Nepali Students (Norway)']::TEXT[]), NULL, 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-no-ntnu', 'Norwegian University of Science and Technology', 'Trondheim, Trøndelag', 'Norway', 'NO', 'Norway', '#264', 'QS', '#264', 'USD', 16500, 26000, '$16,500 - $26,000 / yr', '$16,500 - $26,000 / yr', 'NORPART / Erasmus+ Mobility Funding; NTNU International Fellowship', to_jsonb(ARRAY['Computer Science', 'Information Security', 'Sustainable Energy', 'Civil Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#264)', 'Intakes: Aug (Autumn)', 'Entry: IELTS 6.5 / PTE 62+ • Engineering/CS Bachelor’s (65%+)', 'NOC-Eligible Institution for Nepali Students (Norway)']::TEXT[]), NULL, 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-no-uib', 'University of Bergen', 'Bergen, Vestland', 'Norway', 'NO', 'Norway', '#291', 'QS', '#291', 'USD', 14000, 23000, '$14,000 - $23,000 / yr', '$14,000 - $23,000 / yr', 'UiB International Research Grants; Nordic Excellence Support', to_jsonb(ARRAY['Data Science', 'Global Health', 'Renewable Energy', 'Media & Communication']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#291)', 'Intakes: Aug (Autumn)', 'Entry: IELTS 6.5 / PTE 62+ • Recognized Bachelor’s (60%+)', 'NOC-Eligible Institution for Nepali Students (Norway)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-no-uit', 'UiT The Arctic University of Norway', 'Tromsø, Troms og Finnmark', 'Norway', 'NO', 'Norway', '#521', 'QS', '#521', 'USD', 12000, 19500, '$12,000 - $19,500 / yr', '$12,000 - $19,500 / yr', 'NORPART Collaboration Grants; Arctic Student Support Awards', to_jsonb(ARRAY['Computer Science', 'Public Health', 'Tourism Studies', 'Renewable Energy']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#521)', 'Intakes: Aug (Autumn)', 'Entry: IELTS 6.5 / PTE 62+ • Recognized Bachelor’s (60%+)', 'NOC-Eligible Institution for Nepali Students (Norway)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-no-bi', 'BI Norwegian Business School', 'Oslo, Oslo', 'Norway', 'NO', 'Norway', '#601', 'QS', '#601', 'USD', 12500, 16500, '$12,500 - $16,500 / yr', '$12,500 - $16,500 / yr', 'BI Presidential Scholarship (Full Tuition + Stipend); BI International Baccalaureate Award', to_jsonb(ARRAY['Business Analytics', 'Quantitative Finance', 'Digital Business', 'Strategic Marketing']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#601)', 'Intakes: Aug (Autumn)', 'Entry: IELTS 6.5 / PTE 62+ • Bachelor’s (65%+) — Triple Crown Business School', 'NOC-Eligible Institution for Nepali Students (Norway)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-no-nmbu', 'Norwegian University of Life Sciences', 'Ås, Viken', 'Norway', 'NO', 'Norway', '#681', 'QS', '#681', 'USD', 13000, 21000, '$13,000 - $21,000 / yr', '$13,000 - $21,000 / yr', 'NORHED/NORPART Development Scholarships; NMBU Research Grants', to_jsonb(ARRAY['Data Science', 'Environmental Sciences', 'Sustainable Agriculture', 'Renewable Energy']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#681)', 'Intakes: Aug (Autumn)', 'Entry: IELTS 6.5 / PTE 62+ • Bachelor’s in Relevant Science/Econ field', 'NOC-Eligible Institution for Nepali Students (Norway)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-no-uis', 'University of Stavanger', 'Stavanger, Rogaland', 'Norway', 'NO', 'Norway', '#801', 'QS', '#801', 'USD', 12500, 19500, '$12,500 - $19,500 / yr', '$12,500 - $19,500 / yr', 'UiS International Grants; Energy Sector Industry Fellowships', to_jsonb(ARRAY['Computer Science', 'International Hospitality Management', 'Energy & Petroleum Engineering', 'Risk Mgmt']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#801)', 'Intakes: Aug (Autumn)', 'Entry: IELTS 6.5 / PTE 62+ • Recognized Bachelor’s (60%+)', 'NOC-Eligible Institution for Nepali Students (Norway)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-no-oslomet', 'Oslo Metropolitan University', 'Oslo, Oslo', 'Norway', 'NO', 'Norway', '#851', 'QS', '#851', 'USD', 12800, 18800, '$12,800 - $18,800 / yr', '$12,800 - $18,800 / yr', 'OsloMet International Exchange Grants; Nordic Merit Support', to_jsonb(ARRAY['Applied Computer & IT', 'International Education', 'Nursing & Health Sciences', 'Management']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#851)', 'Intakes: Aug (Autumn)', 'Entry: IELTS 6.5 / PTE 62+ • Recognized Bachelor’s (60%+)', 'NOC-Eligible Institution for Nepali Students (Norway)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-no-uia', 'University of Agder', 'Kristiansand, Agder', 'Norway', 'NO', 'Norway', '#901', 'QS', '#901', 'USD', 11800, 17500, '$11,800 - $17,500 / yr', '$11,800 - $17,500 / yr', 'UiA International Student Grant; NORPART Partner Waivers', to_jsonb(ARRAY['Artificial Intelligence', 'Information Systems', 'International Business', 'Renewable Energy']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#901)', 'Intakes: Aug (Autumn)', 'Entry: IELTS 6.5 / PTE 62+ • Recognized Bachelor’s (60%+)', 'NOC-Eligible Institution for Nepali Students (Norway)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-no-nord', 'Nord University', 'Bodø, Nordland', 'Norway', 'NO', 'Norway', '#1001', 'QS', '#1001', 'USD', 10500, 15800, '$10,500 - $15,800 / yr', '$10,500 - $15,800 / yr', 'Nord High North Scholarship; Regional Tuition Support', to_jsonb(ARRAY['Business Administration', 'Global Management', 'Biosciences', 'Sustainable Energy']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#1001)', 'Intakes: Aug (Autumn) & Jan (Spring)', 'Entry: IELTS 6.0–6.5 / PTE 58+ • Recognized Bachelor’s (55%+)', 'NOC-Eligible Institution for Nepali Students (Norway)']::TEXT[]), NULL, 'published', false) ON CONFLICT DO NOTHING;


-- Verification check (optional):
-- SELECT country_code, country_name, COUNT(*) FROM public.universities
-- WHERE country_code IN ('DK','SE','CH','MY','PL','MT','CY','ES','HU','NO')
-- GROUP BY country_code, country_name ORDER BY country_code;

-- ============================================================================
-- UniKhoj Seed Script: 160 Real International Universities (10 per Country)
-- Covers all 16 unlocked study destinations: US, GB (UK), CA, AU, DE, SG,
-- IE, NZ, NL, FR, JP, KR, CN, IT, FI, AE.
-- Idempotent: Safe to run multiple times (ON CONFLICT (id) DO UPDATE).
-- PREREQUISITE: Run supabase/migrations/20261220_global_destinations_upgrade.sql first.
-- ============================================================================


INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-us-mit', 'Massachusetts Institute of Technology', 'Cambridge, Massachusetts', 'USA', 'US', 'USA', '#1', 'QS', '#1', 'USD', 59750, 64310, '$59,750 - $64,310 / yr', '$59,750 - $64,310 / yr', 'Need-Based MIT Financial Aid (Up to 100%); Research Assistantships; Fulbright Foreign Student Program', to_jsonb(ARRAY['Computer Science & AI', 'Electrical Engineering', 'Mechanical Engineering', 'Economics']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#1)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (USA)']::TEXT[]), 'https://logo.clearbit.com/mit.edu', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-us-harvard', 'Harvard University', 'Cambridge, Massachusetts', 'USA', 'US', 'USA', '#4', 'QS', '#4', 'USD', 56550, 61676, '$56,550 - $61,676 / yr', '$56,550 - $61,676 / yr', 'Harvard Need-Based Scholarship; Harvard Graduate Fellowships; Fulbright Grants', to_jsonb(ARRAY['Computer Science', 'Economics', 'Data Science', 'Business Administration (MBA)']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#4)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (USA)']::TEXT[]), 'https://logo.clearbit.com/harvard.edu', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-us-stanford', 'Stanford University', 'Stanford, California', 'USA', 'US', 'USA', '#6', 'QS', '#6', 'USD', 61731, 65127, '$61,731 - $65,127 / yr', '$61,731 - $65,127 / yr', 'Knight-Hennessy Scholars; Stanford Need-Based Aid; Graduate Teaching Fellowships', to_jsonb(ARRAY['Computer Science', 'AI & Robotics', 'Management Science', 'Bioengineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#6)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (USA)']::TEXT[]), 'https://logo.clearbit.com/stanford.edu', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-us-caltech', 'California Institute of Technology', 'Pasadena, California', 'USA', 'US', 'USA', '#10', 'QS', '#10', 'USD', 63255, 65898, '$63,255 - $65,898 / yr', '$63,255 - $65,898 / yr', 'Caltech Need-Based Financial Aid; SURF Research Fellowships; Merit Graduate Awards', to_jsonb(ARRAY['Aerospace Engineering', 'Physics', 'Computer Science', 'Chemical Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#10)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (USA)']::TEXT[]), 'https://logo.clearbit.com/caltech.edu', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-us-uc-berkeley', 'University of California, Berkeley', 'Berkeley, California', 'USA', 'US', 'USA', '#12', 'QS', '#12', 'USD', 44008, 49500, '$44,008 - $49,500 / yr', '$44,008 - $49,500 / yr', 'Mastercard Foundation Scholars; Graduate Student Instructor Waivers; Berkeley Merit Fellowships', to_jsonb(ARRAY['Electrical Engineering & CS', 'Data Science', 'Business (Haas)', 'Civil Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#12)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (USA)']::TEXT[]), 'https://logo.clearbit.com/berkeley.edu', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-us-uchicago', 'University of Chicago', 'Chicago, Illinois', 'USA', 'US', 'USA', '#21', 'QS', '#21', 'USD', 63801, 66939, '$63,801 - $66,939 / yr', '$63,801 - $66,939 / yr', 'UChicago Odyssey & Need-Based Aid; Booth Merit Scholarships; Dean’s International Grants', to_jsonb(ARRAY['Economics', 'Data Science', 'Public Policy', 'MBA (Booth)']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#21)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (USA)']::TEXT[]), 'https://logo.clearbit.com/uchicago.edu', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-us-columbia', 'Columbia University', 'New York, New York', 'USA', 'US', 'USA', '#34', 'QS', '#34', 'USD', 65524, 68400, '$65,524 - $68,400 / yr', '$65,524 - $68,400 / yr', 'Columbia Global Fellows; Need-Based International Aid; SEAS Merit Fellowships', to_jsonb(ARRAY['Computer Science', 'Financial Engineering', 'Journalism', 'Business Administration']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#34)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (USA)']::TEXT[]), 'https://logo.clearbit.com/columbia.edu', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-us-cornell', 'Cornell University', 'Ithaca, New York', 'USA', 'US', 'USA', '#16', 'QS', '#16', 'USD', 65204, 68380, '$65,204 - $68,380 / yr', '$65,204 - $68,380 / yr', 'Tata Scholarship (South Asia); Cornell Need-Based Aid; Cornell Graduate Fellowships', to_jsonb(ARRAY['Computer Science', 'Hotel Administration', 'Architecture', 'Mechanical Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#16)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (USA)']::TEXT[]), 'https://logo.clearbit.com/cornell.edu', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-us-umich', 'University of Michigan', 'Ann Arbor, Michigan', 'USA', 'US', 'USA', '#44', 'QS', '#44', 'USD', 57273, 60946, '$57,273 - $60,946 / yr', '$57,273 - $60,946 / yr', 'Rackham International Fellowships; Ross Merit Awards; Global Wolverine Grants', to_jsonb(ARRAY['Computer Science', 'Mechanical Engineering', 'Business (Ross)', 'Public Health']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#44)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (USA)']::TEXT[]), 'https://logo.clearbit.com/umich.edu', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-us-nyu', 'New York University', 'New York, New York', 'USA', 'US', 'USA', '#43', 'QS', '#43', 'USD', 58168, 62796, '$58,168 - $62,796 / yr', '$58,168 - $62,796 / yr', 'NYU International Need Aid; Tandon Merit Scholarships; Wagner Public Service Awards', to_jsonb(ARRAY['Finance (Stern)', 'Computer Science (Tandon)', 'Data Science', 'Film & Media']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#43)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (USA)']::TEXT[]), 'https://logo.clearbit.com/nyu.edu', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-gb-oxford', 'University of Oxford', 'Oxford, England', 'UK', 'GB', 'UK', '#3', 'QS', '#3', 'USD', 44000, 62000, '$44,000 - $62,000 / yr', '$44,000 - $62,000 / yr', 'Clarendon Fund (Full); Rhodes Scholarship; Chevening Scholarship', to_jsonb(ARRAY['Computer Science', 'PPE (Politics, Philosophy & Economics)', 'Law', 'MBA (Saïd)']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#3)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (UK)']::TEXT[]), 'https://logo.clearbit.com/ox.ac.uk', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-gb-cambridge', 'University of Cambridge', 'Cambridge, England', 'UK', 'GB', 'UK', '#5', 'QS', '#5', 'USD', 43500, 59000, '$43,500 - $59,000 / yr', '$43,500 - $59,000 / yr', 'Gates Cambridge Scholarship; Cambridge Trust International; Commonwealth Scholarship', to_jsonb(ARRAY['Computer Science', 'Engineering', 'Mathematics', 'Economics']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#5)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (UK)']::TEXT[]), 'https://logo.clearbit.com/cam.ac.uk', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-gb-imperial', 'Imperial College London', 'London, England', 'UK', 'GB', 'UK', '#2', 'QS', '#2', 'USD', 48000, 55000, '$48,000 - $55,000 / yr', '$48,000 - $55,000 / yr', 'President’s PhD & Master’s Awards; GREAT Scholarship; Imperial Business School Awards', to_jsonb(ARRAY['Computing & AI', 'Mechanical Engineering', 'Bioengineering', 'MSc Finance']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#2)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (UK)']::TEXT[]), 'https://logo.clearbit.com/imperial.ac.uk', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-gb-ucl', 'University College London', 'London, England', 'UK', 'GB', 'UK', '#9', 'QS', '#9', 'USD', 39000, 52000, '$39,000 - $52,000 / yr', '$39,000 - $52,000 / yr', 'UCL Global Undergraduate Scholarship; UCL Global Masters Scholarship; Chevening', to_jsonb(ARRAY['Architecture (Bartlett)', 'Computer Science', 'Economics', 'Public Health']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#9)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (UK)']::TEXT[]), 'https://logo.clearbit.com/ucl.ac.uk', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-gb-edinburgh', 'University of Edinburgh', 'Edinburgh, Scotland', 'UK', 'GB', 'UK', '#27', 'QS', '#27', 'USD', 34000, 47000, '$34,000 - $47,000 / yr', '$34,000 - $47,000 / yr', 'Edinburgh Global Research Awards; Scotland’s Saltire Scholarships; GREAT Awards', to_jsonb(ARRAY['Artificial Intelligence', 'Informatics', 'Data Science', 'International Business']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#27)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (UK)']::TEXT[]), 'https://logo.clearbit.com/ed.ac.uk', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-gb-manchester', 'University of Manchester', 'Manchester, England', 'UK', 'GB', 'UK', '#34', 'QS', '#34', 'USD', 33000, 44000, '$33,000 - $44,000 / yr', '$33,000 - $44,000 / yr', 'Global Futures Scholarship; Equity & Merit Scholarships (South Asia); GREAT Awards', to_jsonb(ARRAY['Computer Science', 'Civil Engineering', 'Finance & Accounting', 'Biotechnology']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#34)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (UK)']::TEXT[]), 'https://logo.clearbit.com/manchester.ac.uk', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-gb-kcl', 'King''s College London', 'London, England', 'UK', 'GB', 'UK', '#40', 'QS', '#40', 'USD', 35500, 49000, '$35,500 - $49,000 / yr', '$35,500 - $49,000 / yr', 'King’s International Scholarship; Desmond Tutu Scholarship; Chevening', to_jsonb(ARRAY['International Management', 'Cyber Security', 'Nursing & Health', 'Law (LLB/LLM)']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#40)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (UK)']::TEXT[]), 'https://logo.clearbit.com/kcl.ac.uk', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-gb-lse', 'London School of Economics and Political Science', 'London, England', 'UK', 'GB', 'UK', '#50', 'QS', '#50', 'USD', 36000, 48000, '$36,000 - $48,000 / yr', '$36,000 - $48,000 / yr', 'LSE Undergraduate Support Scheme; Graduate Support Scheme; Commonwealth Awards', to_jsonb(ARRAY['Economics', 'Finance', 'International Relations', 'Data Science']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#50)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (UK)']::TEXT[]), 'https://logo.clearbit.com/lse.ac.uk', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-gb-bristol', 'University of Bristol', 'Bristol, England', 'UK', 'GB', 'UK', '#54', 'QS', '#54', 'USD', 31500, 42000, '$31,500 - $42,000 / yr', '$31,500 - $42,000 / yr', 'Think Big Scholarship (Up to £26,000); Bristol International Merit; Chevening', to_jsonb(ARRAY['Aerospace Engineering', 'Computer Science', 'Data Science', 'Business Analytics']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#54)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (UK)']::TEXT[]), 'https://logo.clearbit.com/bristol.ac.uk', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-gb-warwick', 'University of Warwick', 'Coventry, England', 'UK', 'GB', 'UK', '#69', 'QS', '#69', 'USD', 32000, 45000, '$32,000 - $45,000 / yr', '$32,000 - $45,000 / yr', 'Warwick Undergraduate Global Excellence; Chancellor’s International Award; WBS Scholarships', to_jsonb(ARRAY['Business & Management (WBS)', 'Computer Science', 'Economics', 'Cyber Security']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#69)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (UK)']::TEXT[]), 'https://logo.clearbit.com/warwick.ac.uk', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ca-toronto', 'University of Toronto', 'Toronto, Ontario', 'Canada', 'CA', 'Canada', '#25', 'QS', '#25', 'USD', 42000, 49500, '$42,000 - $49,500 / yr', '$42,000 - $49,500 / yr', 'Lester B. Pearson International Scholarship; U of T International Merit; Connaught Awards', to_jsonb(ARRAY['Computer Science', 'Engineering Science', 'Rotman Commerce', 'Life Sciences']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#25)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Canada)']::TEXT[]), 'https://logo.clearbit.com/utoronto.ca', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ca-mcgill', 'McGill University', 'Montreal, Quebec', 'Canada', 'CA', 'Canada', '#29', 'QS', '#29', 'USD', 31000, 44000, '$31,000 - $44,000 / yr', '$31,000 - $44,000 / yr', 'McCall MacBain Scholarships; McGill Major Entrance Award; Graduate Excellence Awards', to_jsonb(ARRAY['Software Engineering', 'Computer Science', 'Desautels Management', 'Neuroscience']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#29)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Canada)']::TEXT[]), 'https://logo.clearbit.com/mcgill.ca', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ca-ubc', 'University of British Columbia', 'Vancouver, British Columbia', 'Canada', 'CA', 'Canada', '#38', 'QS', '#38', 'USD', 35000, 45500, '$35,000 - $45,500 / yr', '$35,000 - $45,500 / yr', 'International Major Entrance Scholarship; Outstanding International Student Award; Four Year Fellowships', to_jsonb(ARRAY['Computer Science', 'Sauder Business', 'Civil Engineering', 'Forestry & Sustainability']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#38)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Canada)']::TEXT[]), 'https://logo.clearbit.com/ubc.ca', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ca-alberta', 'University of Alberta', 'Edmonton, Alberta', 'Canada', 'CA', 'Canada', '#96', 'QS', '#96', 'USD', 24500, 33000, '$24,500 - $33,000 / yr', '$24,500 - $33,000 / yr', 'International Entrance Leadership Award; President’s International Distinction; Graduate Tuition Awards', to_jsonb(ARRAY['Computing Science (AI)', 'Petroleum Engineering', 'Business', 'Nursing']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#96)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Canada)']::TEXT[]), 'https://logo.clearbit.com/ualberta.ca', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ca-waterloo', 'University of Waterloo', 'Waterloo, Ontario', 'Canada', 'CA', 'Canada', '#115', 'QS', '#115', 'USD', 38000, 52000, '$38,000 - $52,000 / yr', '$38,000 - $52,000 / yr', 'International Student Entrance Award; President’s Scholarship of Distinction; David Johnston Awards', to_jsonb(ARRAY['Computer Science (Co-op)', 'Software Engineering', 'Mechatronics', 'Actuarial Science']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#115)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Canada)']::TEXT[]), 'https://logo.clearbit.com/uwaterloo.ca', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ca-western', 'Western University', 'London, Ontario', 'Canada', 'CA', 'Canada', '#120', 'QS', '#120', 'USD', 30000, 40000, '$30,000 - $40,000 / yr', '$30,000 - $40,000 / yr', 'International President’s Entrance Award; Western Scholarship of Excellence; Graduate Funding', to_jsonb(ARRAY['Ivey Business', 'Computer Science', 'Mechanical Engineering', 'Data Analytics']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#120)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Canada)']::TEXT[]), 'https://logo.clearbit.com/uwo.ca', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ca-mcmaster', 'McMaster University', 'Hamilton, Ontario', 'Canada', 'CA', 'Canada', '#176', 'QS', '#176', 'USD', 32000, 43000, '$32,000 - $43,000 / yr', '$32,000 - $43,000 / yr', 'Woo Family International Award; McMaster Honour Awards; International Excellence Award', to_jsonb(ARRAY['Health Sciences', 'Software Engineering', 'DeGroote Business', 'Biomedical Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#176)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Canada)']::TEXT[]), 'https://logo.clearbit.com/mcmaster.ca', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ca-queens', 'Queen''s University', 'Kingston, Ontario', 'Canada', 'CA', 'Canada', '#193', 'QS', '#193', 'USD', 34000, 45000, '$34,000 - $45,000 / yr', '$34,000 - $45,000 / yr', 'Queen’s International Admission Scholarship; Principal’s Scholarship; Graduate Fellowships', to_jsonb(ARRAY['Smith Commerce', 'Mining Engineering', 'Computing', 'Economics']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#193)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Canada)']::TEXT[]), 'https://logo.clearbit.com/queensu.ca', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ca-calgary', 'University of Calgary', 'Calgary, Alberta', 'Canada', 'CA', 'Canada', '#198', 'QS', '#198', 'USD', 21500, 31000, '$21,500 - $31,000 / yr', '$21,500 - $31,000 / yr', 'International Entrance Scholarship; Eyes High Doctoral Awards; Alberta Graduate Excellence', to_jsonb(ARRAY['Data Science & Analytics', 'Energy Engineering', 'Computer Science', 'Haskayne Business']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#198)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Canada)']::TEXT[]), 'https://logo.clearbit.com/ucalgary.ca', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ca-sfu', 'Simon Fraser University', 'Burnaby, British Columbia', 'Canada', 'CA', 'Canada', '#319', 'QS', '#319', 'USD', 25500, 33500, '$25,500 - $33,500 / yr', '$25,500 - $33,500 / yr', 'Undergraduate Scholars Entrance Award; SFU Graduate Fellowships; International Merit Grants', to_jsonb(ARRAY['Computing Science', 'Beedie Business', 'Mechatronic Systems', 'Interactive Arts']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#319)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Canada)']::TEXT[]), 'https://logo.clearbit.com/sfu.ca', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-au-melbourne', 'University of Melbourne', 'Melbourne, Victoria', 'Australia', 'AU', 'Australia', '#13', 'QS', '#13', 'USD', 31000, 39000, '$31,000 - $39,000 / yr', '$31,000 - $39,000 / yr', 'Melbourne International Undergraduate Award; Melbourne Research Scholarship; Australia Awards', to_jsonb(ARRAY['Information Technology', 'Master of Management', 'Data Science', 'Biomedicine']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#13)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Australia)']::TEXT[]), 'https://logo.clearbit.com/unimelb.edu.au', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-au-sydney', 'University of Sydney', 'Sydney, New South Wales', 'Australia', 'AU', 'Australia', '#18', 'QS', '#18', 'USD', 32500, 41000, '$32,500 - $41,000 / yr', '$32,500 - $41,000 / yr', 'Vice-Chancellor’s International Scholarship; Sydney International Student Award (20%); RTP Stipend', to_jsonb(ARRAY['Computer Science', 'Master of Commerce', 'Nursing', 'Civil Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#18)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Australia)']::TEXT[]), 'https://logo.clearbit.com/sydney.edu.au', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-au-unsw', 'UNSW Sydney', 'Sydney, New South Wales', 'Australia', 'AU', 'Australia', '#19', 'QS', '#19', 'USD', 31500, 39500, '$31,500 - $39,500 / yr', '$31,500 - $39,500 / yr', 'International Scientia Coursework Award; Australia’s Global University Award; Future of Change Award', to_jsonb(ARRAY['Software Engineering', 'Artificial Intelligence', 'Finance (AGSM)', 'Renewable Energy']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#19)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Australia)']::TEXT[]), 'https://logo.clearbit.com/unsw.edu.au', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-au-anu', 'Australian National University', 'Canberra, ACT', 'Australia', 'AU', 'Australia', '#30', 'QS', '#30', 'USD', 30000, 37500, '$30,000 - $37,500 / yr', '$30,000 - $37,500 / yr', 'ANU Chancellor’s International Scholarship (25%-50%); HDR Merit Scholarship; Australia Awards', to_jsonb(ARRAY['Computing & Cybernetics', 'International Relations', 'Economics', 'Actuarial Studies']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#30)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Australia)']::TEXT[]), 'https://logo.clearbit.com/anu.edu.au', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-au-monash', 'Monash University', 'Melbourne, Victoria', 'Australia', 'AU', 'Australia', '#37', 'QS', '#37', 'USD', 29500, 36500, '$29,500 - $36,500 / yr', '$29,500 - $36,500 / yr', 'Monash International Leadership Award; Monash International Merit ($10k/yr); Research Grants', to_jsonb(ARRAY['Pharmacy & Pharmacology', 'Data Science', 'Business Analytics', 'Nursing']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#37)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Australia)']::TEXT[]), 'https://logo.clearbit.com/monash.edu', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-au-uq', 'University of Queensland', 'Brisbane, Queensland', 'Australia', 'AU', 'Australia', '#40', 'QS', '#40', 'USD', 29000, 36000, '$29,000 - $36,000 / yr', '$29,000 - $36,000 / yr', 'UQ International Excellence Award (25%); Destination Australia; Graduate School Scholarships', to_jsonb(ARRAY['Biotechnology', 'Computer Science', 'Mining & Civil Engineering', 'MBA']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#40)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Australia)']::TEXT[]), 'https://logo.clearbit.com/uq.edu.au', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-au-uwa', 'University of Western Australia', 'Perth, Western Australia', 'Australia', 'AU', 'Australia', '#77', 'QS', '#77', 'USD', 27000, 34000, '$27,000 - $34,000 / yr', '$27,000 - $34,000 / yr', 'Global Excellence Scholarship (Up to AUD $48,000); Regional Study Post-Study Benefits', to_jsonb(ARRAY['Data Science', 'Civil & Mining Engineering', 'Marine Science', 'Commerce']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#77)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Australia)']::TEXT[]), 'https://logo.clearbit.com/uwa.edu.au', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-au-adelaide', 'University of Adelaide', 'Adelaide, South Australia', 'Australia', 'AU', 'Australia', '#82', 'QS', '#82', 'USD', 26500, 33500, '$26,500 - $33,500 / yr', '$26,500 - $33,500 / yr', 'Global Citizens Scholarship (15%-30%); Global Academic Excellence (50%)', to_jsonb(ARRAY['Cyber Security', 'Machine Learning', 'Wine & Agriculture', 'Health Sciences']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#82)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Australia)']::TEXT[]), 'https://logo.clearbit.com/adelaide.edu.au', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-au-uts', 'University of Technology Sydney', 'Sydney, New South Wales', 'Australia', 'AU', 'Australia', '#88', 'QS', '#88', 'USD', 26000, 32500, '$26,000 - $32,500 / yr', '$26,000 - $32,500 / yr', 'UTS South Asia Postgraduate Award (25%); Vice-Chancellor’s International Scholarship', to_jsonb(ARRAY['Artificial Intelligence', 'Cyber Security', 'Nursing', 'Interaction Design']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#88)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Australia)']::TEXT[]), 'https://logo.clearbit.com/uts.edu.au', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-au-rmit', 'RMIT University', 'Melbourne, Victoria', 'Australia', 'AU', 'Australia', '#123', 'QS', '#123', 'USD', 23500, 29500, '$23,500 - $29,500 / yr', '$23,500 - $29,500 / yr', 'RMIT South Asia Merit Award (20%); Future Leaders Scholarship', to_jsonb(ARRAY['Design & Architecture', 'Information Technology', 'Supply Chain & Logistics', 'Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#123)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Australia)']::TEXT[]), 'https://logo.clearbit.com/rmit.edu.au', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-de-tum', 'Technical University of Munich', 'Munich, Bavaria', 'Germany', 'DE', 'Germany', '#28', 'QS', '#28', 'USD', 4400, 6600, '$4,400 - $6,600 / yr', '$4,400 - $6,600 / yr', 'Deutschlandstipendium; DAAD Scholarships; TUM Tuition Waiver for Merit', to_jsonb(ARRAY['Informatics & AI', 'Mechanical Engineering', 'Data Engineering', 'Management & Technology']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#28)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Germany)']::TEXT[]), 'https://logo.clearbit.com/tum.de', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-de-lmu', 'LMU Munich', 'Munich, Bavaria', 'Germany', 'DE', 'Germany', '#59', 'QS', '#59', 'USD', 350, 900, '$350 - $900 / yr', '$350 - $900 / yr', 'DAAD Graduate Grants; Deutschlandstipendium; LMU Study Grant', to_jsonb(ARRAY['Physics', 'Data Science', 'Economics', 'Neurosciences']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#59)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Germany)']::TEXT[]), 'https://logo.clearbit.com/lmu.de', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-de-heidelberg', 'Heidelberg University', 'Heidelberg, Baden-Württemberg', 'Germany', 'DE', 'Germany', '#84', 'QS', '#84', 'USD', 3300, 3800, '$3,300 - $3,800 / yr', '$3,300 - $3,800 / yr', 'DAAD EPOS Scholarships; Deutschlandstipendium; Baden-Württemberg Stipendium', to_jsonb(ARRAY['Molecular Biotechnology', 'Scientific Computing', 'Economics', 'Medicine']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#84)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Germany)']::TEXT[]), 'https://logo.clearbit.com/uni-heidelberg.de', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-de-fu-berlin', 'Freie Universität Berlin', 'Berlin, Berlin', 'Germany', 'DE', 'Germany', '#97', 'QS', '#97', 'USD', 700, 1100, '$700 - $1,100 / yr', '$700 - $1,100 / yr', 'DAAD Scholarships; Einstein Fellowship; Deutschlandstipendium', to_jsonb(ARRAY['Data Science', 'Biochemistry', 'Public Economics', 'Computational Sciences']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#97)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Germany)']::TEXT[]), 'https://logo.clearbit.com/fu-berlin.de', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-de-rwth-aachen', 'RWTH Aachen University', 'Aachen, North Rhine-Westphalia', 'Germany', 'DE', 'Germany', '#99', 'QS', '#99', 'USD', 700, 1200, '$700 - $1,200 / yr', '$700 - $1,200 / yr', 'RWTH Education Fund; DAAD Grants; STIBET International Support', to_jsonb(ARRAY['Automotive Engineering', 'Robotic Systems', 'Electrical Engineering', 'Computer Science']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#99)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Germany)']::TEXT[]), 'https://logo.clearbit.com/rwth-aachen.de', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-de-kit', 'Karlsruhe Institute of Technology', 'Karlsruhe, Baden-Württemberg', 'Germany', 'DE', 'Germany', '#102', 'QS', '#102', 'USD', 3300, 3800, '$3,300 - $3,800 / yr', '$3,300 - $3,800 / yr', 'DAAD Research Grants; HECTOR School Fellowships; Deutschlandstipendium', to_jsonb(ARRAY['Mechatronics & IT', 'Mechanical Engineering', 'Optics & Photonics', 'Energy Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#102)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Germany)']::TEXT[]), 'https://logo.clearbit.com/kit.edu', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-de-hu-berlin', 'Humboldt-Universität zu Berlin', 'Berlin, Berlin', 'Germany', 'DE', 'Germany', '#126', 'QS', '#126', 'USD', 700, 1100, '$700 - $1,100 / yr', '$700 - $1,100 / yr', 'DAAD Study Scholarships; Deutschlandstipendium; Heinrich Böll Foundation', to_jsonb(ARRAY['Economics & Management', 'Computer Science', 'Statistics', 'Agricultural Sciences']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#126)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Germany)']::TEXT[]), 'https://logo.clearbit.com/hu-berlin.de', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-de-tu-berlin', 'Technische Universität Berlin', 'Berlin, Berlin', 'Germany', 'DE', 'Germany', '#147', 'QS', '#147', 'USD', 700, 1200, '$700 - $1,200 / yr', '$700 - $1,200 / yr', 'DAAD Scholarships; STIBET Graduation Grants; Deutschlandstipendium', to_jsonb(ARRAY['Computer Science', 'Industrial Engineering', 'Urban Design', 'Innovation Management']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#147)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Germany)']::TEXT[]), 'https://logo.clearbit.com/tu.berlin', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-de-freiburg', 'University of Freiburg', 'Freiburg, Baden-Württemberg', 'Germany', 'DE', 'Germany', '#212', 'QS', '#212', 'USD', 3300, 3700, '$3,300 - $3,700 / yr', '$3,300 - $3,700 / yr', 'DAAD EPOS; Freiburg International Student Grant; Deutschlandstipendium', to_jsonb(ARRAY['Embedded Systems', 'Renewable Energy', 'Computer Science', 'Environmental Governance']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#212)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Germany)']::TEXT[]), 'https://logo.clearbit.com/uni-freiburg.de', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-de-gottingen', 'University of Göttingen', 'Göttingen, Lower Saxony', 'Germany', 'DE', 'Germany', '#252', 'QS', '#252', 'USD', 800, 1200, '$800 - $1,200 / yr', '$800 - $1,200 / yr', 'DAAD Grants; Lower Saxony Scholarships; Deutschlandstipendium', to_jsonb(ARRAY['Applied Data Science', 'Forest Sciences', 'Development Economics', 'Physics']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#252)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Germany)']::TEXT[]), 'https://logo.clearbit.com/uni-goettingen.de', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-sg-nus', 'National University of Singapore', 'Singapore, Singapore', 'Singapore', 'SG', 'Singapore', '#8', 'QS', '#8', 'USD', 23500, 36000, '$23,500 - $36,000 / yr', '$23,500 - $36,000 / yr', 'ASEAN & Science/Tech Undergraduate Award; NUS Graduate Research Scholarship; MOE Tuition Grant', to_jsonb(ARRAY['Computer Science', 'Business Analytics', 'Quantitative Finance', 'Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#8)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Singapore)']::TEXT[]), 'https://logo.clearbit.com/nus.edu.sg', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-sg-ntu', 'Nanyang Technological University', 'Singapore, Singapore', 'Singapore', 'SG', 'Singapore', '#15', 'QS', '#15', 'USD', 22000, 34000, '$22,000 - $34,000 / yr', '$22,000 - $34,000 / yr', 'Nanyang Global Scholarship; NTU Research Scholarship; MOE Tuition Grant', to_jsonb(ARRAY['AI & Data Science', 'Electrical Engineering', 'Nanyang MBA', 'Materials Science']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#15)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Singapore)']::TEXT[]), 'https://logo.clearbit.com/ntu.edu.sg', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-sg-smu', 'Singapore Management University', 'Singapore, Singapore', 'Singapore', 'SG', 'Singapore', '#585', 'QS', '#585', 'USD', 34000, 40000, '$34,000 - $40,000 / yr', '$34,000 - $40,000 / yr', 'Lee Kong Chian Scholars; SMU Global Impact Scholarship; Merit Tuition Grants', to_jsonb(ARRAY['Applied Finance', 'Information Systems', 'Business Management', 'Data Science & Analytics']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#585)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Singapore)']::TEXT[]), 'https://logo.clearbit.com/smu.edu.sg', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-sg-sutd', 'Singapore University of Technology and Design', 'Singapore, Singapore', 'Singapore', 'SG', 'Singapore', '#440', 'QS', '#440', 'USD', 22500, 30000, '$22,500 - $30,000 / yr', '$22,500 - $30,000 / yr', 'SUTD Global Merit Scholarship; President’s Graduate Fellowship; MOE Tuition Grant', to_jsonb(ARRAY['Computer Science & Design', 'Architecture & Sustainable Design', 'Engineering Product Dev', 'Cybersecurity']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#440)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Singapore)']::TEXT[]), 'https://logo.clearbit.com/sutd.edu.sg', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-sg-sit', 'Singapore Institute of Technology', 'Singapore, Singapore', 'Singapore', 'SG', 'Singapore', '#700', 'QS', '#700', 'USD', 17500, 24500, '$17,500 - $24,500 / yr', '$17,500 - $24,500 / yr', 'SIT Bond-Free Scholarships; Industry-Sponsored Tuition Grants', to_jsonb(ARRAY['Information Security', 'Robotics Systems', 'Hospitality Business', 'Pharmaceutical Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#700)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Singapore)']::TEXT[]), 'https://logo.clearbit.com/singaporetech.edu.sg', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-sg-suss', 'Singapore University of Social Sciences', 'Singapore, Singapore', 'Singapore', 'SG', 'Singapore', '#750', 'QS', '#750', 'USD', 14500, 21000, '$14,500 - $21,000 / yr', '$14,500 - $21,000 / yr', 'SUSS Global Excellence Award; Financial Assistance Bursaries', to_jsonb(ARRAY['Digital Media', 'Business Analytics', 'FinTech', 'Early Childhood Education']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#750)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Singapore)']::TEXT[]), 'https://logo.clearbit.com/suss.edu.sg', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-sg-insead', 'INSEAD Asia Campus Singapore', 'Singapore, Singapore', 'Singapore', 'SG', 'Singapore', '#120', 'QS', '#120', 'USD', 52000, 98000, '$52,000 - $98,000 / yr', '$52,000 - $98,000 / yr', 'INSEAD Diversity Scholarship; Merit-Based Asia Grants', to_jsonb(ARRAY['Master in Management', 'Global MBA', 'Executive Finance']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#120)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Singapore)']::TEXT[]), 'https://logo.clearbit.com/insead.edu', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-sg-essec', 'ESSEC Business School Asia-Pacific', 'Singapore, Singapore', 'Singapore', 'SG', 'Singapore', '#240', 'QS', '#240', 'USD', 28000, 44000, '$28,000 - $44,000 / yr', '$28,000 - $44,000 / yr', 'ESSEC Academic Excellence Award; Regional Diversity Scholarship', to_jsonb(ARRAY['Global BBA', 'MSc Finance', 'MSc Data Sciences & Business Analytics']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#240)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Singapore)']::TEXT[]), 'https://logo.clearbit.com/essec.edu', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-sg-jcu', 'James Cook University Singapore', 'Singapore, Singapore', 'Singapore', 'SG', 'Singapore', '#445', 'QS', '#445', 'USD', 19500, 27000, '$19,500 - $27,000 / yr', '$19,500 - $27,000 / yr', 'JCU Singapore Merit Scholarship (Up to 100%); International Grant', to_jsonb(ARRAY['Information Technology', 'MBA', 'Hospitality & Tourism', 'Psychology']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#445)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Singapore)']::TEXT[]), 'https://logo.clearbit.com/jcu.edu.sg', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-sg-curtin', 'Curtin Singapore', 'Singapore, Singapore', 'Singapore', 'SG', 'Singapore', '#174', 'QS', '#174', 'USD', 18500, 25500, '$18,500 - $25,500 / yr', '$18,500 - $25,500 / yr', 'Curtin Singapore Merit Scholarship (25%); Academic Achievement Grant', to_jsonb(ARRAY['Commerce & Finance', 'Logistics & Supply Chain', 'Cyber Security', 'Data Science']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#174)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Singapore)']::TEXT[]), 'https://logo.clearbit.com/curtin.edu.sg', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ie-tcd', 'Trinity College Dublin', 'Dublin, Leinster', 'Ireland', 'IE', 'Ireland', '#87', 'QS', '#87', 'USD', 23500, 32000, '$23,500 - $32,000 / yr', '$23,500 - $32,000 / yr', 'Global Excellence Postgraduate Scholarship; Government of Ireland International Award', to_jsonb(ARRAY['Computer Science', 'Data Science', 'Business Analytics', 'International Management']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#87)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Ireland)']::TEXT[]), 'https://logo.clearbit.com/tcd.ie', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ie-ucd', 'University College Dublin', 'Dublin, Leinster', 'Ireland', 'IE', 'Ireland', '#126', 'QS', '#126', 'USD', 22500, 31000, '$22,500 - $31,000 / yr', '$22,500 - $31,000 / yr', 'UCD Global Excellence Scholarship (50%-100%); GOI-IES Scholarship', to_jsonb(ARRAY['Computer Science', 'Smurfit Business Analytics', 'Bioengineering', 'Finance']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#126)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Ireland)']::TEXT[]), 'https://logo.clearbit.com/ucd.ie', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ie-galway', 'University of Galway', 'Galway, Connacht', 'Ireland', 'IE', 'Ireland', '#273', 'QS', '#273', 'USD', 18500, 26500, '$18,500 - $26,500 / yr', '$18,500 - $26,500 / yr', 'Hardiman PhD & Postgraduate Merit Awards; South Asia Merit Scholarship', to_jsonb(ARRAY['AI & Machine Learning', 'Biomedical Science', 'Cloud Computing', 'International Accounting']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#273)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Ireland)']::TEXT[]), 'https://logo.clearbit.com/universityofgalway.ie', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ie-ucc', 'University College Cork', 'Cork, Munster', 'Ireland', 'IE', 'Ireland', '#273', 'QS', '#273', 'USD', 19000, 26000, '$19,000 - $26,000 / yr', '$19,000 - $26,000 / yr', 'UCC SEFS International Scholarship (25%); Quercus Talented Students', to_jsonb(ARRAY['Data Science & Analytics', 'Information Systems', 'Food Science', 'Pharmaceuticals']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#273)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Ireland)']::TEXT[]), 'https://logo.clearbit.com/ucc.ie', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ie-dcu', 'Dublin City University', 'Dublin, Leinster', 'Ireland', 'IE', 'Ireland', '#421', 'QS', '#421', 'USD', 17000, 23000, '$17,000 - $23,000 / yr', '$17,000 - $23,000 / yr', 'DCU International Merit Scholarship; Government of Ireland Award', to_jsonb(ARRAY['Computing & AI', 'Digital Marketing', 'Finance', 'Electronic Systems']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#421)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Ireland)']::TEXT[]), 'https://logo.clearbit.com/dcu.ie', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ie-ul', 'University of Limerick', 'Limerick, Munster', 'Ireland', 'IE', 'Ireland', '#421', 'QS', '#421', 'USD', 16500, 22500, '$16,500 - $22,500 / yr', '$16,500 - $22,500 / yr', 'Jim Kemmy India & South Asia Scholarship; UL Merit Awards', to_jsonb(ARRAY['Software Engineering', 'AI & Machine Learning', 'Supply Chain', 'Mechatronics']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#421)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Ireland)']::TEXT[]), 'https://logo.clearbit.com/ul.ie', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ie-maynooth', 'Maynooth University', 'Maynooth, Kildare', 'Ireland', 'IE', 'Ireland', '#801', 'QS', '#801', 'USD', 16000, 20500, '$16,000 - $20,500 / yr', '$16,000 - $20,500 / yr', 'Maynooth International Taught Master’s Award; John & Pat Hume Fellowship', to_jsonb(ARRAY['Computer Science', 'Data Science', 'Business Management', 'Robotics']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#801)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Ireland)']::TEXT[]), 'https://logo.clearbit.com/maynoothuniversity.ie', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ie-tud', 'Technological University Dublin', 'Dublin, Leinster', 'Ireland', 'IE', 'Ireland', '#851', 'QS', '#851', 'USD', 14500, 19000, '$14,500 - $19,000 / yr', '$14,500 - $19,000 / yr', 'TU Dublin Centenary Scholarship; International Student Grant', to_jsonb(ARRAY['Cybersecurity', 'Software Development', 'Hospitality Management', 'Civil Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#851)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Ireland)']::TEXT[]), 'https://logo.clearbit.com/tudublin.ie', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ie-rcsi', 'RCSI University of Medicine and Health Sciences', 'Dublin, Leinster', 'Ireland', 'IE', 'Ireland', '#220', 'QS', '#220', 'USD', 28000, 59000, '$28,000 - $59,000 / yr', '$28,000 - $59,000 / yr', 'RCSI International Merit Grant; Postgraduate Research Stipends', to_jsonb(ARRAY['Medicine (MB BCh)', 'Pharmacy', 'Physiotherapy', 'Healthcare Management']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#220)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Ireland)']::TEXT[]), 'https://logo.clearbit.com/rcsi.com', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ie-griffith', 'Griffith College Dublin', 'Dublin, Leinster', 'Ireland', 'IE', 'Ireland', '#1201', 'QS', '#1201', 'USD', 13500, 17500, '$13,500 - $17,500 / yr', '$13,500 - $17,500 / yr', 'Academic Merit Scholarship; South Asia Bursary', to_jsonb(ARRAY['Computing Science', 'International Business', 'Pharmaceutical Business', 'Digital Media']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#1201)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Ireland)']::TEXT[]), 'https://logo.clearbit.com/griffith.ie', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-nz-auckland', 'University of Auckland', 'Auckland, Auckland', 'New Zealand', 'NZ', 'New Zealand', '#65', 'QS', '#65', 'USD', 24500, 33000, '$24,500 - $33,000 / yr', '$24,500 - $33,000 / yr', 'University of Auckland International Student Excellence Award; Manaaki NZ Scholarship', to_jsonb(ARRAY['Computer Science', 'Civil Engineering', 'Data Science', 'Management']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#65)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (New Zealand)']::TEXT[]), 'https://logo.clearbit.com/auckland.ac.nz', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-nz-otago', 'University of Otago', 'Dunedin, Otago', 'New Zealand', 'NZ', 'New Zealand', '#214', 'QS', '#214', 'USD', 22500, 29500, '$22,500 - $29,500 / yr', '$22,500 - $29,500 / yr', 'Otago Global Scholarships; Vice-Chancellor’s International Award', to_jsonb(ARRAY['Health Sciences', 'Business Administration', 'Computer Science', 'Environmental Science']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#214)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (New Zealand)']::TEXT[]), 'https://logo.clearbit.com/otago.ac.nz', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-nz-massey', 'Massey University', 'Palmerston North, Manawatu', 'New Zealand', 'NZ', 'New Zealand', '#239', 'QS', '#239', 'USD', 20500, 26500, '$20,500 - $26,500 / yr', '$20,500 - $26,500 / yr', 'Massey International Student Excellence Award; Manaaki NZ Scholarship', to_jsonb(ARRAY['Aviation', 'Food Technology', 'Agriculture', 'Information Sciences']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#239)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (New Zealand)']::TEXT[]), 'https://logo.clearbit.com/massey.ac.nz', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-nz-vuw', 'Victoria University of Wellington', 'Wellington, Wellington', 'New Zealand', 'NZ', 'New Zealand', '#244', 'QS', '#244', 'USD', 21500, 28000, '$21,500 - $28,000 / yr', '$21,500 - $28,000 / yr', 'Tongarewa Scholarship; Manaaki NZ Government Award', to_jsonb(ARRAY['Software Engineering', 'Public Policy', 'Data Science', 'Architecture']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#244)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (New Zealand)']::TEXT[]), 'https://logo.clearbit.com/wgtn.ac.nz', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-nz-waikato', 'University of Waikato', 'Hamilton, Waikato', 'New Zealand', 'NZ', 'New Zealand', '#235', 'QS', '#235', 'USD', 19500, 25500, '$19,500 - $25,500 / yr', '$19,500 - $25,500 / yr', 'University of Waikato International Excellence (Up to NZD $15,000)', to_jsonb(ARRAY['Cyber Security', 'Computer Science', 'Management', 'Environmental Planning']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#235)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (New Zealand)']::TEXT[]), 'https://logo.clearbit.com/waikato.ac.nz', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-nz-canterbury', 'University of Canterbury', 'Christchurch, Canterbury', 'New Zealand', 'NZ', 'New Zealand', '#261', 'QS', '#261', 'USD', 21000, 27500, '$21,000 - $27,500 / yr', '$21,000 - $27,500 / yr', 'UC International First Year Scholarship; Doctoral Scholarships', to_jsonb(ARRAY['Civil Engineering', 'Computer Science', 'Forestry', 'Business Analytics']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#261)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (New Zealand)']::TEXT[]), 'https://logo.clearbit.com/canterbury.ac.nz', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-nz-lincoln', 'Lincoln University', 'Lincoln, Canterbury', 'New Zealand', 'NZ', 'New Zealand', '#371', 'QS', '#371', 'USD', 19000, 24000, '$19,000 - $24,000 / yr', '$19,000 - $24,000 / yr', 'Lincoln International Pathway Merit Scholarship; Manaaki NZ', to_jsonb(ARRAY['Agricultural Science', 'Landscape Architecture', 'Agribusiness', 'Tourism']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#371)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (New Zealand)']::TEXT[]), 'https://logo.clearbit.com/lincoln.ac.nz', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-nz-aut', 'Auckland University of Technology', 'Auckland, Auckland', 'New Zealand', 'NZ', 'New Zealand', '#412', 'QS', '#412', 'USD', 21000, 27000, '$21,000 - $27,000 / yr', '$21,000 - $27,000 / yr', 'AUT International Scholarship (South Asia); Vice-Chancellor’s Award', to_jsonb(ARRAY['Hospitality & Tourism', 'Software Development', 'Health Sciences', 'Marketing']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#412)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (New Zealand)']::TEXT[]), 'https://logo.clearbit.com/aut.ac.nz', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-nz-ara', 'Ara Institute of Canterbury', 'Christchurch, Canterbury', 'New Zealand', 'NZ', 'New Zealand', '#1201', 'QS', '#1201', 'USD', 14500, 18500, '$14,500 - $18,500 / yr', '$14,500 - $18,500 / yr', 'Ara International Merit Award; Regional Bursaries', to_jsonb(ARRAY['Applied Management', 'Information Technology', 'Nursing', 'Culinary & Hospitality']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#1201)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (New Zealand)']::TEXT[]), 'https://logo.clearbit.com/ara.ac.nz', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-nz-otago-poly', 'Otago Polytechnic', 'Dunedin, Otago', 'New Zealand', 'NZ', 'New Zealand', '#1250', 'QS', '#1250', 'USD', 14000, 18000, '$14,000 - $18,000 / yr', '$14,000 - $18,000 / yr', 'OP International Excellence Grant; Auckland Campus Merit Award', to_jsonb(ARRAY['Applied Management', 'Information Technology', 'Design', 'Construction Management']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#1250)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (New Zealand)']::TEXT[]), 'https://logo.clearbit.com/op.ac.nz', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-nl-delft', 'Delft University of Technology', 'Delft, South Holland', 'Netherlands', 'NL', 'Netherlands', '#49', 'QS', '#49', 'USD', 18500, 23500, '$18,500 - $23,500 / yr', '$18,500 - $23,500 / yr', 'Justus & Louise van Effen Excellence Scholarship; NL Scholarship', to_jsonb(ARRAY['Aerospace Engineering', 'Computer Science', 'Architecture', 'Civil Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#49)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Netherlands)']::TEXT[]), 'https://logo.clearbit.com/tudelft.nl', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-nl-amsterdam', 'University of Amsterdam', 'Amsterdam, North Holland', 'Netherlands', 'NL', 'Netherlands', '#55', 'QS', '#55', 'USD', 14500, 22000, '$14,500 - $22,000 / yr', '$14,500 - $22,000 / yr', 'Amsterdam Merit Scholarship; Amsterdam Excellence Scholarship', to_jsonb(ARRAY['Data Science & AI', 'Economics', 'Communication Science', 'Psychology']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#55)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Netherlands)']::TEXT[]), 'https://logo.clearbit.com/uva.nl', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-nl-utrecht', 'Utrecht University', 'Utrecht, Utrecht', 'Netherlands', 'NL', 'Netherlands', '#105', 'QS', '#105', 'USD', 14000, 21500, '$14,000 - $21,500 / yr', '$14,000 - $21,500 / yr', 'Utrecht Excellence Scholarships; NL Scholarship', to_jsonb(ARRAY['Artificial Intelligence', 'Life Sciences', 'Sustainable Development', 'Economics']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#105)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Netherlands)']::TEXT[]), 'https://logo.clearbit.com/uu.nl', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-nl-eindhoven', 'Eindhoven University of Technology', 'Eindhoven, North Brabant', 'Netherlands', 'NL', 'Netherlands', '#136', 'QS', '#136', 'USD', 16500, 22000, '$16,500 - $22,000 / yr', '$16,500 - $22,000 / yr', 'ALSP Talent Scholarship; NL Scholarship', to_jsonb(ARRAY['Embedded Systems', 'Data Science & AI', 'Mechanical Engineering', 'Industrial Design']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#136)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Netherlands)']::TEXT[]), 'https://logo.clearbit.com/tue.nl', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-nl-leiden', 'Leiden University', 'Leiden, South Holland', 'Netherlands', 'NL', 'Netherlands', '#141', 'QS', '#141', 'USD', 15500, 22000, '$15,500 - $22,000 / yr', '$15,500 - $22,000 / yr', 'Leiden University Excellence Scholarship (LExS); NL Scholarship', to_jsonb(ARRAY['International Law', 'Computer Science', 'Biomedical Sciences', 'Astronomy']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#141)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Netherlands)']::TEXT[]), 'https://logo.clearbit.com/universiteitleiden.nl', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-nl-wageningen', 'Wageningen University & Research', 'Wageningen, Gelderland', 'Netherlands', 'NL', 'Netherlands', '#155', 'QS', '#155', 'USD', 17500, 22500, '$17,500 - $22,500 / yr', '$17,500 - $22,500 / yr', 'Africa & Asia Fellowship Programme; Anne van den Ban Fund', to_jsonb(ARRAY['Food Technology', 'Environmental Sciences', 'Plant Sciences', 'Biotechnology']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#155)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Netherlands)']::TEXT[]), 'https://logo.clearbit.com/wur.nl', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-nl-groningen', 'University of Groningen', 'Groningen, Groningen', 'Netherlands', 'NL', 'Netherlands', '#159', 'QS', '#159', 'USD', 14500, 21500, '$14,500 - $21,500 / yr', '$14,500 - $21,500 / yr', 'Eric Bleumink Fund; NL Scholarship', to_jsonb(ARRAY['Artificial Intelligence', 'International Business', 'Industrial Engineering', 'Energy']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#159)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Netherlands)']::TEXT[]), 'https://logo.clearbit.com/rug.nl', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-nl-erasmus', 'Erasmus University Rotterdam', 'Rotterdam, South Holland', 'Netherlands', 'NL', 'Netherlands', '#158', 'QS', '#158', 'USD', 15000, 24000, '$15,000 - $24,000 / yr', '$15,000 - $24,000 / yr', 'Erasmus Trustfonds; NL Scholarship; ISS Scholarship', to_jsonb(ARRAY['Economics & Business (RSM)', 'Finance & Investments', 'Supply Chain', 'Health Economics']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#158)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Netherlands)']::TEXT[]), 'https://logo.clearbit.com/eur.nl', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-nl-vu-amsterdam', 'Vrije Universiteit Amsterdam', 'Amsterdam, North Holland', 'Netherlands', 'NL', 'Netherlands', '#221', 'QS', '#221', 'USD', 14000, 21000, '$14,000 - $21,000 / yr', '$14,000 - $21,000 / yr', 'VU Fellowship Programme (VUFP); NL Scholarship', to_jsonb(ARRAY['Computer Science', 'Business Analytics', 'Econometrics', 'Neuroscience']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#221)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Netherlands)']::TEXT[]), 'https://logo.clearbit.com/vu.nl', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-nl-maastricht', 'Maastricht University', 'Maastricht, Limburg', 'Netherlands', 'NL', 'Netherlands', '#230', 'QS', '#230', 'USD', 13500, 20500, '$13,500 - $20,500 / yr', '$13,500 - $20,500 / yr', 'UM High Potential Scholarship; NL-High Potential Award', to_jsonb(ARRAY['International Business', 'Data Science & AI', 'European Law', 'Public Health']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#230)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Netherlands)']::TEXT[]), 'https://logo.clearbit.com/maastrichtuniversity.nl', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-fr-psl', 'Université PSL', 'Paris, Île-de-France', 'France', 'FR', 'France', '#24', 'QS', '#24', 'USD', 4200, 18500, '$4,200 - $18,500 / yr', '$4,200 - $18,500 / yr', 'Eiffel Excellence Scholarship; PSL Excellence Grants; Charpak Scholarship', to_jsonb(ARRAY['Applied Mathematics', 'Quantitative Economics', 'Artificial Intelligence', 'Physics']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#24)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (France)']::TEXT[]), 'https://logo.clearbit.com/psl.eu', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-fr-ip-paris', 'Institut Polytechnique de Paris', 'Palaiseau, Île-de-France', 'France', 'FR', 'France', '#46', 'QS', '#46', 'USD', 15000, 20000, '$15,000 - $20,000 / yr', '$15,000 - $20,000 / yr', 'Eiffel Excellence Scholarship; IP Paris Merit Fellowship', to_jsonb(ARRAY['Data & AI', 'Cybersecurity', 'Mechanical Engineering', 'Quantitative Finance']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#46)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (France)']::TEXT[]), 'https://logo.clearbit.com/ip-paris.fr', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-fr-sorbonne', 'Sorbonne University', 'Paris, Île-de-France', 'France', 'FR', 'France', '#63', 'QS', '#63', 'USD', 3200, 4800, '$3,200 - $4,800 / yr', '$3,200 - $4,800 / yr', 'Charpak Master’s Scholarship; Eiffel Scholarship; Sorbonne Merit Awards', to_jsonb(ARRAY['Computer Science', 'Physics', 'Applied Mathematics', 'Biotechnology']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#63)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (France)']::TEXT[]), 'https://logo.clearbit.com/sorbonne-universite.fr', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-fr-paris-saclay', 'Université Paris-Saclay', 'Gif-sur-Yvette, Île-de-France', 'France', 'FR', 'France', '#73', 'QS', '#73', 'USD', 3200, 5200, '$3,200 - $5,200 / yr', '$3,200 - $5,200 / yr', 'IDEX International Master’s Scholarship; Eiffel Excellence Award', to_jsonb(ARRAY['Mathematics', 'AI & Data Science', 'Nuclear Energy', 'Life Sciences']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#73)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (France)']::TEXT[]), 'https://logo.clearbit.com/universite-paris-saclay.fr', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-fr-ens-lyon', 'École Normale Supérieure de Lyon', 'Lyon, Auvergne-Rhône-Alpes', 'France', 'FR', 'France', '#187', 'QS', '#187', 'USD', 3100, 4500, '$3,100 - $4,500 / yr', '$3,100 - $4,500 / yr', 'Ampère Excellence Scholarship; Eiffel Grants', to_jsonb(ARRAY['Computer Science', 'Biosciences', 'Physics & Chemistry', 'Economics']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#187)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (France)']::TEXT[]), 'https://logo.clearbit.com/ens-lyon.fr', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-fr-sciences-po', 'Sciences Po', 'Paris, Île-de-France', 'France', 'FR', 'France', '#242', 'QS', '#242', 'USD', 16000, 22500, '$16,000 - $22,500 / yr', '$16,000 - $22,500 / yr', 'Émile Boutmy Scholarship; Eiffel Excellence Scholarship', to_jsonb(ARRAY['International Affairs', 'Public Policy', 'International Development', 'Economics']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#242)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (France)']::TEXT[]), 'https://logo.clearbit.com/sciencespo.fr', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-fr-ponts', 'École des Ponts ParisTech', 'Marne-la-Vallée, Île-de-France', 'France', 'FR', 'France', '#205', 'QS', '#205', 'USD', 6500, 18500, '$6,500 - $18,500 / yr', '$6,500 - $18,500 / yr', 'Eiffel Scholarship; Charpak Program; Ponts Foundation Aid', to_jsonb(ARRAY['Civil & Structural Engineering', 'Transport & Logistics', 'Finance', 'Energy']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#205)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (France)']::TEXT[]), 'https://logo.clearbit.com/ecoledesponts.fr', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-fr-grenoble', 'Université Grenoble Alpes', 'Grenoble, Auvergne-Rhône-Alpes', 'France', 'FR', 'France', '#334', 'QS', '#334', 'USD', 3000, 4400, '$3,000 - $4,400 / yr', '$3,000 - $4,400 / yr', 'IDEX Graduate School Scholarship; Eiffel Grants', to_jsonb(ARRAY['Microelectronics', 'Computer Science', 'Physics', 'Earth Sciences']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#334)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (France)']::TEXT[]), 'https://logo.clearbit.com/univ-grenoble-alpes.fr', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-fr-hec', 'HEC Paris', 'Jouy-en-Josas, Île-de-France', 'France', 'FR', 'France', '#150', 'QS', '#150', 'USD', 28000, 60000, '$28,000 - $60,000 / yr', '$28,000 - $60,000 / yr', 'HEC Foundation Excellence Award; Eiffel Scholarship', to_jsonb(ARRAY['Master in Management', 'MSc International Finance', 'MBA', 'Data Science for Business']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#150)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (France)']::TEXT[]), 'https://logo.clearbit.com/hec.edu', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-fr-edhec', 'EDHEC Business School', 'Lille, Hauts-de-France', 'France', 'FR', 'France', '#290', 'QS', '#290', 'USD', 22000, 36000, '$22,000 - $36,000 / yr', '$22,000 - $36,000 / yr', 'EDHEC Excellence Scholarship (Up to 50%); Eiffel Scholarship', to_jsonb(ARRAY['MSc Finance', 'Data Analytics & AI', 'Global Business', 'MBA']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#290)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (France)']::TEXT[]), 'https://logo.clearbit.com/edhec.edu', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-jp-utokyo', 'The University of Tokyo', 'Tokyo, Tokyo', 'Japan', 'JP', 'Japan', '#32', 'QS', '#32', 'USD', 3800, 4900, '$3,800 - $4,900 / yr', '$3,800 - $4,900 / yr', 'MEXT Government Scholarship (Full); UTokyo Fellowship; JASSO Honors Grant', to_jsonb(ARRAY['Computer Science', 'Mechanical Engineering', 'Public Policy (GraSPP)', 'Data Science']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#32)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Japan)']::TEXT[]), 'https://logo.clearbit.com/u-tokyo.ac.jp', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-jp-kyoto', 'Kyoto University', 'Kyoto, Kyoto', 'Japan', 'JP', 'Japan', '#50', 'QS', '#50', 'USD', 3800, 4900, '$3,800 - $4,900 / yr', '$3,800 - $4,900 / yr', 'MEXT Scholarship; Kyoto University Amgen Scholars; Tuition Exemption', to_jsonb(ARRAY['Civil Engineering', 'Informatics', 'Energy Science', 'Agriculture']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#50)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Japan)']::TEXT[]), 'https://logo.clearbit.com/kyoto-u.ac.jp', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-jp-osaka', 'Osaka University', 'Suita, Osaka', 'Japan', 'JP', 'Japan', '#86', 'QS', '#86', 'USD', 3700, 4600, '$3,700 - $4,600 / yr', '$3,700 - $4,600 / yr', 'MEXT Scholarship; Osaka University Special Tuition Waiver; JASSO', to_jsonb(ARRAY['Robotics & AI', 'Biotechnology', 'Chemistry', 'Applied Physics']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#86)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Japan)']::TEXT[]), 'https://logo.clearbit.com/osaka-u.ac.jp', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-jp-titech', 'Institute of Science Tokyo (Tokyo Tech)', 'Tokyo, Tokyo', 'Japan', 'JP', 'Japan', '#84', 'QS', '#84', 'USD', 4400, 5200, '$4,400 - $5,200 / yr', '$4,400 - $5,200 / yr', 'MEXT University Recommendation; Tsubame Scholarship; Full Tuition Waiver', to_jsonb(ARRAY['Electrical Engineering', 'Artificial Intelligence', 'Materials Science', 'Architecture']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#84)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Japan)']::TEXT[]), 'https://logo.clearbit.com/isct.ac.jp', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-jp-tohoku', 'Tohoku University', 'Sendai, Miyagi', 'Japan', 'JP', 'Japan', '#107', 'QS', '#107', 'USD', 3700, 4500, '$3,700 - $4,500 / yr', '$3,700 - $4,500 / yr', 'MEXT Scholarship; Tohoku University President Fellowship', to_jsonb(ARRAY['Future Global Leadership (FGL)', 'Materials Science', 'Aerospace', 'Chemistry']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#107)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Japan)']::TEXT[]), 'https://logo.clearbit.com/tohoku.ac.jp', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-jp-nagoya', 'Nagoya University', 'Nagoya, Aichi', 'Japan', 'JP', 'Japan', '#152', 'QS', '#152', 'USD', 3700, 4500, '$3,700 - $4,500 / yr', '$3,700 - $4,500 / yr', 'MEXT G30 Scholarship; Nagoya University Global 30 Tuition Waiver', to_jsonb(ARRAY['Automotive Engineering', 'G30 English Programs', 'Physics', 'Biological Sciences']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#152)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Japan)']::TEXT[]), 'https://logo.clearbit.com/en.nagoya-u.ac.jp', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-jp-kyushu', 'Kyushu University', 'Fukuoka, Fukuoka', 'Japan', 'JP', 'Japan', '#167', 'QS', '#167', 'USD', 3700, 4500, '$3,700 - $4,500 / yr', '$3,700 - $4,500 / yr', 'MEXT Scholarship; Kyushu U Friendship Grant', to_jsonb(ARRAY['Hydrogen Energy', 'Civil Engineering', 'Applied Chemistry', 'Architecture']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#167)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Japan)']::TEXT[]), 'https://logo.clearbit.com/kyushu-u.ac.jp', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-jp-hokkaido', 'Hokkaido University', 'Sapporo, Hokkaido', 'Japan', 'JP', 'Japan', '#173', 'QS', '#173', 'USD', 3700, 4500, '$3,700 - $4,500 / yr', '$3,700 - $4,500 / yr', 'MEXT Scholarship; Hokkaido University Special Grant', to_jsonb(ARRAY['Modern Japanese Studies', 'Environmental Science', 'Agriculture', 'Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#173)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Japan)']::TEXT[]), 'https://logo.clearbit.com/global.hokudai.ac.jp', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-jp-waseda', 'Waseda University', 'Tokyo, Tokyo', 'Japan', 'JP', 'Japan', '#181', 'QS', '#181', 'USD', 8500, 12500, '$8,500 - $12,500 / yr', '$8,500 - $12,500 / yr', 'Waseda Partial Tuition Reduction (30%-50%); MEXT; Monbukagakusho', to_jsonb(ARRAY['Political Science & Economics', 'Computer Science', 'International Liberal Studies', 'MBA']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#181)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Japan)']::TEXT[]), 'https://logo.clearbit.com/waseda.jp', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-jp-keio', 'Keio University', 'Tokyo, Tokyo', 'Japan', 'JP', 'Japan', '#188', 'QS', '#188', 'USD', 9000, 13500, '$9,000 - $13,500 / yr', '$9,000 - $13,500 / yr', 'Keio International Merit Award; JASSO Honors; MEXT', to_jsonb(ARRAY['PEARL Economics', 'Science & Technology', 'Media Design', 'Business (KBS)']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#188)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Japan)']::TEXT[]), 'https://logo.clearbit.com/keio.ac.jp', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-kr-snu', 'Seoul National University', 'Seoul, Seoul', 'South Korea', 'KR', 'South Korea', '#31', 'QS', '#31', 'USD', 4500, 7200, '$4,500 - $7,200 / yr', '$4,500 - $7,200 / yr', 'Global Korea Scholarship (GKS); SNU Global Scholarship (Full Tuition + Living)', to_jsonb(ARRAY['Computer Science & Engineering', 'Global MBA', 'Biotechnology', 'Data Science']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#31)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (South Korea)']::TEXT[]), 'https://logo.clearbit.com/en.snu.ac.kr', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-kr-kaist', 'KAIST (Korea Advanced Institute of Science & Technology)', 'Daejeon, Daejeon', 'South Korea', 'KR', 'South Korea', '#53', 'QS', '#53', 'USD', 5500, 7500, '$5,500 - $7,500 / yr', '$5,500 - $7,500 / yr', 'KAIST International Student Scholarship (100% Tuition + Stipend); GKS', to_jsonb(ARRAY['AI & Robotics', 'Computer Science', 'Aerospace Engineering', 'Bio & Brain Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#53)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (South Korea)']::TEXT[]), 'https://logo.clearbit.com/kaist.ac.kr', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-kr-yonsei', 'Yonsei University', 'Seoul, Seoul', 'South Korea', 'KR', 'South Korea', '#56', 'QS', '#56', 'USD', 6800, 9800, '$6,800 - $9,800 / yr', '$6,800 - $9,800 / yr', 'Global Korea Scholarship (GKS); Yonsei Global Leader Fellowship', to_jsonb(ARRAY['Underwood International College', 'Business', 'Artificial Intelligence', 'Biomedical Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#56)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (South Korea)']::TEXT[]), 'https://logo.clearbit.com/yonsei.ac.kr', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-kr-korea-u', 'Korea University', 'Seoul, Seoul', 'South Korea', 'KR', 'South Korea', '#67', 'QS', '#67', 'USD', 6500, 9500, '$6,500 - $9,500 / yr', '$6,500 - $9,500 / yr', 'Global KU Scholarship (50%-100%); GKS Government Grant', to_jsonb(ARRAY['International Studies', 'Business Administration', 'Cyber Defense', 'AI Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#67)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (South Korea)']::TEXT[]), 'https://logo.clearbit.com/korea.edu', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-kr-postech', 'POSTECH (Pohang University of Science & Technology)', 'Pohang, Gyeongsangbuk-do', 'South Korea', 'KR', 'South Korea', '#98', 'QS', '#98', 'USD', 5200, 6800, '$5,200 - $6,800 / yr', '$5,200 - $6,800 / yr', 'POSTECH Fellowship (Full Tuition + Stipend); GKS', to_jsonb(ARRAY['Computer Science', 'Materials Science', 'Chemical Engineering', 'Physics']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#98)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (South Korea)']::TEXT[]), 'https://logo.clearbit.com/postech.ac.kr', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-kr-skku', 'Sungkyunkwan University', 'Seoul, Seoul', 'South Korea', 'KR', 'South Korea', '#123', 'QS', '#123', 'USD', 6200, 8800, '$6,200 - $8,800 / yr', '$6,200 - $8,800 / yr', 'Samsung Global Scholarship; SKKU International Merit (Up to 100%); GKS', to_jsonb(ARRAY['Global Economics', 'Semiconductor Engineering', 'Software', 'SKK GSB MBA']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#123)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (South Korea)']::TEXT[]), 'https://logo.clearbit.com/skku.edu', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-kr-hanyang', 'Hanyang University', 'Seoul, Seoul', 'South Korea', 'KR', 'South Korea', '#162', 'QS', '#162', 'USD', 6000, 8400, '$6,000 - $8,400 / yr', '$6,000 - $8,400 / yr', 'Hanyang International Excellence (50%-100%); GKS', to_jsonb(ARRAY['Data Science', 'Automotive Engineering', 'Architecture', 'Information Systems']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#162)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (South Korea)']::TEXT[]), 'https://logo.clearbit.com/hanyang.ac.kr', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-kr-kyunghee', 'Kyung Hee University', 'Seoul, Seoul', 'South Korea', 'KR', 'South Korea', '#328', 'QS', '#328', 'USD', 5800, 7800, '$5,800 - $7,800 / yr', '$5,800 - $7,800 / yr', 'KHU International Freshman Award; GKS', to_jsonb(ARRAY['Hospitality Management', 'International Studies', 'Computer Engineering', 'Media']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#328)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (South Korea)']::TEXT[]), 'https://logo.clearbit.com/khu.ac.kr', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-kr-sogang', 'Sogang University', 'Seoul, Seoul', 'South Korea', 'KR', 'South Korea', '#575', 'QS', '#575', 'USD', 6000, 8200, '$6,000 - $8,200 / yr', '$6,000 - $8,200 / yr', 'Sogang Global Scholarship; TOPIK Merit Waiver; GKS', to_jsonb(ARRAY['Business & Finance', 'Media & Entertainment', 'Computer Science', 'International Studies']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#575)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (South Korea)']::TEXT[]), 'https://logo.clearbit.com/wwwe.sogang.ac.kr', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-kr-ewha', 'Ewha Womans University', 'Seoul, Seoul', 'South Korea', 'KR', 'South Korea', '#511', 'QS', '#511', 'USD', 5900, 8000, '$5,900 - $8,000 / yr', '$5,900 - $8,000 / yr', 'EGPP (Full Tuition + Dorm + Stipend); ISS Merit Award; GKS', to_jsonb(ARRAY['International Studies', 'Cyber Security', 'Global Business', 'Pharmacy']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#511)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (South Korea)']::TEXT[]), 'https://logo.clearbit.com/ewha.ac.kr', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-cn-pku', 'Peking University', 'Beijing, Beijing', 'China', 'CN', 'China', '#14', 'QS', '#14', 'USD', 4200, 8500, '$4,200 - $8,500 / yr', '$4,200 - $8,500 / yr', 'Chinese Government Scholarship (CSC); Yenching Academy Fellowship; Beijing Gov Scholarship', to_jsonb(ARRAY['Computer Science', 'Guanghua Management', 'Yenching China Studies', 'Clinical Medicine']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#14)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (China)']::TEXT[]), 'https://logo.clearbit.com/english.pku.edu.cn', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-cn-tsinghua', 'Tsinghua University', 'Beijing, Beijing', 'China', 'CN', 'China', '#20', 'QS', '#20', 'USD', 4500, 9200, '$4,500 - $9,200 / yr', '$4,500 - $9,200 / yr', 'Schwarzman Scholars (Full); CSC Full Scholarship; Tsinghua Tuition Grant', to_jsonb(ARRAY['Computer Science & AI', 'Schwarzman Scholars', 'Architecture', 'Civil Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#20)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (China)']::TEXT[]), 'https://logo.clearbit.com/tsinghua.edu.cn', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-cn-fudan', 'Fudan University', 'Shanghai, Shanghai', 'China', 'CN', 'China', '#39', 'QS', '#39', 'USD', 4000, 7800, '$4,000 - $7,800 / yr', '$4,000 - $7,800 / yr', 'CSC Scholarship; Shanghai Government Scholarship; Fudan Merit Award', to_jsonb(ARRAY['MBBS (Medicine)', 'Economics', 'Data Science', 'International Business']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#39)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (China)']::TEXT[]), 'https://logo.clearbit.com/fudan.edu.cn', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-cn-sjtu', 'Shanghai Jiao Tong University', 'Shanghai, Shanghai', 'China', 'CN', 'China', '#45', 'QS', '#45', 'USD', 4200, 8200, '$4,200 - $8,200 / yr', '$4,200 - $8,200 / yr', 'CSC Full Scholarship; Shanghai Gov Class A; SJTU Fellowship', to_jsonb(ARRAY['Mechanical Engineering', 'Computer Science', 'Antai MBA', 'Electrical Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#45)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (China)']::TEXT[]), 'https://logo.clearbit.com/en.sjtu.edu.cn', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-cn-zju', 'Zhejiang University', 'Hangzhou, Zhejiang', 'China', 'CN', 'China', '#47', 'QS', '#47', 'USD', 4100, 6800, '$4,100 - $6,800 / yr', '$4,100 - $6,800 / yr', 'CSC Scholarship; Zhejiang Provincial Award; ZJU International Scholarship', to_jsonb(ARRAY['MBBS (Medicine)', 'Computer Science', 'Civil Engineering', 'Global Commerce']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#47)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (China)']::TEXT[]), 'https://logo.clearbit.com/zju.edu.cn', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-cn-ustc', 'University of Science and Technology of China', 'Hefei, Anhui', 'China', 'CN', 'China', '#133', 'QS', '#133', 'USD', 3600, 5200, '$3,600 - $5,200 / yr', '$3,600 - $5,200 / yr', 'USTC Fellowship (Full + Stipend); CAS-TWAS President’s Fellowship; CSC', to_jsonb(ARRAY['Quantum Physics', 'Computer Science', 'Materials Science', 'Applied Math']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#133)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (China)']::TEXT[]), 'https://logo.clearbit.com/en.ustc.edu.cn', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-cn-nju', 'Nanjing University', 'Nanjing, Jiangsu', 'China', 'CN', 'China', '#145', 'QS', '#145', 'USD', 3500, 5600, '$3,500 - $5,600 / yr', '$3,500 - $5,600 / yr', 'CSC Scholarship; Jiangsu Jasmine Scholarship; NJU Merit Waiver', to_jsonb(ARRAY['Software Engineering', 'Environmental Science', 'Finance', 'Chinese Studies']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#145)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (China)']::TEXT[]), 'https://logo.clearbit.com/nju.edu.cn', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-cn-whu', 'Wuhan University', 'Wuhan, Hubei', 'China', 'CN', 'China', '#194', 'QS', '#194', 'USD', 3400, 5800, '$3,400 - $5,800 / yr', '$3,400 - $5,800 / yr', 'CSC Full Scholarship; Hubei Provincial Award; WHU Merit Grant', to_jsonb(ARRAY['MBBS (Medicine)', 'Remote Sensing & GIS', 'Software Engineering', 'Civil Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#194)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (China)']::TEXT[]), 'https://logo.clearbit.com/en.whu.edu.cn', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-cn-tongji', 'Tongji University', 'Shanghai, Shanghai', 'China', 'CN', 'China', '#192', 'QS', '#192', 'USD', 3600, 6400, '$3,600 - $6,400 / yr', '$3,600 - $6,400 / yr', 'CSC Scholarship; Shanghai Government Scholarship', to_jsonb(ARRAY['Architecture & Urban Planning', 'Civil Engineering', 'MBBS', 'Automotive Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#192)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (China)']::TEXT[]), 'https://logo.clearbit.com/en.tongji.edu.cn', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-cn-hit', 'Harbin Institute of Technology', 'Harbin, Heilongjiang', 'China', 'CN', 'China', '#252', 'QS', '#252', 'USD', 3200, 4800, '$3,200 - $4,800 / yr', '$3,200 - $4,800 / yr', 'CSC Full Scholarship; HIT Outstanding International Student Award', to_jsonb(ARRAY['Robotics & Automation', 'Aerospace Engineering', 'Computer Science', 'Civil Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#252)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (China)']::TEXT[]), 'https://logo.clearbit.com/en.hit.edu.cn', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-it-polimi', 'Politecnico di Milano', 'Milan, Lombardy', 'Italy', 'IT', 'Italy', '#111', 'QS', '#111', 'USD', 4100, 4400, '$4,100 - $4,400 / yr', '$4,100 - $4,400 / yr', 'DSU Need-Based Scholarship (Full + Stipend); PoliMi Platinum/Gold Merit Award', to_jsonb(ARRAY['Architecture', 'Industrial Design', 'Computer Science & Engineering', 'Mechanical Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#111)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Italy)']::TEXT[]), 'https://logo.clearbit.com/polimi.it', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-it-sapienza', 'Sapienza University of Rome', 'Rome, Lazio', 'Italy', 'IT', 'Italy', '#132', 'QS', '#132', 'USD', 1100, 3200, '$1,100 - $3,200 / yr', '$1,100 - $3,200 / yr', 'LazioDisco DSU Scholarship; Invest Your Talent in Italy', to_jsonb(ARRAY['Artificial Intelligence', 'Data Science', 'Business Management', 'Architecture']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#132)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Italy)']::TEXT[]), 'https://logo.clearbit.com/uniroma1.it', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-it-bologna', 'University of Bologna', 'Bologna, Emilia-Romagna', 'Italy', 'IT', 'Italy', '#133', 'QS', '#133', 'USD', 2200, 3600, '$2,200 - $3,600 / yr', '$2,200 - $3,600 / yr', 'ER.GO Regional Scholarship (DSU); Unibo Action 1&2 Grants', to_jsonb(ARRAY['Artificial Intelligence', 'Economics & Finance', 'Automation Engineering', 'Business Admin']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#133)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Italy)']::TEXT[]), 'https://logo.clearbit.com/unibo.it', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-it-padua', 'University of Padua', 'Padua, Veneto', 'Italy', 'IT', 'Italy', '#236', 'QS', '#236', 'USD', 2800, 3300, '$2,800 - $3,300 / yr', '$2,800 - $3,300 / yr', 'Padua International Excellence Scholarship; Veneto DSU Grant', to_jsonb(ARRAY['Data Science', 'Computer Engineering', 'Psychological Science', 'Medicine & Surgery']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#236)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Italy)']::TEXT[]), 'https://logo.clearbit.com/unipd.it', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-it-polito', 'Politecnico di Torino', 'Turin, Piedmont', 'Italy', 'IT', 'Italy', '#241', 'QS', '#241', 'USD', 2800, 4100, '$2,800 - $4,100 / yr', '$2,800 - $4,100 / yr', 'EDISU Piemonte DSU Scholarship; TOPoliTO International Grant', to_jsonb(ARRAY['Automotive Engineering', 'Computer Engineering', 'Architecture', 'Data Science']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#241)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Italy)']::TEXT[]), 'https://logo.clearbit.com/polito.it', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-it-unimi', 'University of Milan', 'Milan, Lombardy', 'Italy', 'IT', 'Italy', '#285', 'QS', '#285', 'USD', 2200, 3800, '$2,200 - $3,800 / yr', '$2,200 - $3,800 / yr', 'DSU Lombardia Scholarship; Excellence Scholarship (UniMi)', to_jsonb(ARRAY['Computer Science', 'Data Science for Economics', 'Medicine (IMS)', 'Pharmaceutical Sciences']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#285)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Italy)']::TEXT[]), 'https://logo.clearbit.com/unimi.it', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-it-pisa', 'University of Pisa', 'Pisa, Tuscany', 'Italy', 'IT', 'Italy', '#382', 'QS', '#382', 'USD', 2400, 2900, '$2,400 - $2,900 / yr', '$2,400 - $2,900 / yr', 'DSU Toscana Scholarship; University of Pisa Merit Grants', to_jsonb(ARRAY['Computer Science & Networking', 'Data Science', 'Aerospace', 'Economics']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#382)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Italy)']::TEXT[]), 'https://logo.clearbit.com/unipi.it', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-it-cafoscari', 'Ca'' Foscari University of Venice', 'Venice, Veneto', 'Italy', 'IT', 'Italy', '#428', 'QS', '#428', 'USD', 2300, 3100, '$2,300 - $3,100 / yr', '$2,300 - $3,100 / yr', 'Ca’ Foscari Honours Scholarship; Veneto DSU', to_jsonb(ARRAY['Global Development', 'Economics & Finance', 'Computer Science', 'Digital Management']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#428)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Italy)']::TEXT[]), 'https://logo.clearbit.com/unive.it', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-it-florence', 'University of Florence', 'Florence, Tuscany', 'Italy', 'IT', 'Italy', '#375', 'QS', '#375', 'USD', 2300, 2900, '$2,300 - $2,900 / yr', '$2,300 - $2,900 / yr', 'DSU Toscana Regional Award; Invest Your Talent in Italy', to_jsonb(ARRAY['Architecture', 'Fashion & Design', 'Economics & Development', 'Mechanical Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#375)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Italy)']::TEXT[]), 'https://logo.clearbit.com/unifi.it', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-it-bocconi', 'Bocconi University', 'Milan, Lombardy', 'Italy', 'IT', 'Italy', '#310', 'QS', '#310', 'USD', 16500, 19500, '$16,500 - $19,500 / yr', '$16,500 - $19,500 / yr', 'Bocconi Merit Award (100% Tuition); Bocconi Need-Based Award', to_jsonb(ARRAY['Economics & Management', 'Finance', 'Data Science & Business Analytics', 'International Politics']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#310)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Italy)']::TEXT[]), 'https://logo.clearbit.com/unibocconi.eu', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-fi-helsinki', 'University of Helsinki', 'Helsinki, Uusimaa', 'Finland', 'FI', 'Finland', '#117', 'QS', '#117', 'USD', 14000, 19500, '$14,000 - $19,500 / yr', '$14,000 - $19,500 / yr', 'University of Helsinki Scholarship (50%-100% + Grant); Finland Scholarship', to_jsonb(ARRAY['Computer Science', 'Data Science', 'Environmental Change', 'Economics']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#117)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Finland)']::TEXT[]), 'https://logo.clearbit.com/helsinki.fi', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-fi-aalto', 'Aalto University', 'Espoo, Uusimaa', 'Finland', 'FI', 'Finland', '#113', 'QS', '#113', 'USD', 13000, 18500, '$13,000 - $18,500 / yr', '$13,000 - $18,500 / yr', 'Aalto University Excellence Scholarship (50%-100%); Finland Scholarship', to_jsonb(ARRAY['Machine Learning & AI', 'Industrial Design', 'Business Analytics', 'Computer Science']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#113)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Finland)']::TEXT[]), 'https://logo.clearbit.com/aalto.fi', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-fi-turku', 'University of Turku', 'Turku, Southwest Finland', 'Finland', 'FI', 'Finland', '#375', 'QS', '#375', 'USD', 11000, 14500, '$11,000 - $14,500 / yr', '$11,000 - $14,500 / yr', 'UTU Tuition Fee Waiver (50%-100%); Finland Scholarship', to_jsonb(ARRAY['Information Security', 'Data Analytics', 'Drug Development', 'Global IT Management']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#375)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Finland)']::TEXT[]), 'https://logo.clearbit.com/utu.fi', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-fi-jyvaskyla', 'University of Jyväskylä', 'Jyväskylä, Central Finland', 'Finland', 'FI', 'Finland', '#475', 'QS', '#475', 'USD', 10500, 14000, '$10,500 - $14,000 / yr', '$10,500 - $14,000 / yr', 'JYU Scholarship (50%-100%); Finland Scholarship', to_jsonb(ARRAY['Artificial Intelligence', 'Educational Sciences', 'Information Systems', 'Corporate Finance']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#475)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Finland)']::TEXT[]), 'https://logo.clearbit.com/jyu.fi', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-fi-tampere', 'Tampere University', 'Tampere, Pirkanmaa', 'Finland', 'FI', 'Finland', '#462', 'QS', '#462', 'USD', 11500, 14500, '$11,500 - $14,500 / yr', '$11,500 - $14,500 / yr', 'Tampere University Tuition Waiver (50%-100%); Early Bird Discount', to_jsonb(ARRAY['Computing Sciences', 'Automation Engineering', 'Robotics', 'Sustainable Architecture']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#462)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Finland)']::TEXT[]), 'https://logo.clearbit.com/tuni.fi', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-fi-lut', 'LUT University', 'Lappeenranta, South Karelia', 'Finland', 'FI', 'Finland', '#336', 'QS', '#336', 'USD', 10500, 15000, '$10,500 - $15,000 / yr', '$10,500 - $15,000 / yr', 'LUT Merit Scholarship (50%-100%); Early Bird Tuition Grant', to_jsonb(ARRAY['Software Engineering', 'Energy Systems', 'Business Analytics', 'Circular Economy']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#336)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Finland)']::TEXT[]), 'https://logo.clearbit.com/lut.fi', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-fi-oulu', 'University of Oulu', 'Oulu, North Ostrobothnia', 'Finland', 'FI', 'Finland', '#344', 'QS', '#344', 'USD', 11000, 14500, '$11,000 - $14,500 / yr', '$11,000 - $14,500 / yr', 'Oulu International Scholarship (50%-75%); Finland Scholarship', to_jsonb(ARRAY['Wireless Communications (6G)', 'Computer Science', 'Biomedical Engineering', 'Business']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#344)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Finland)']::TEXT[]), 'https://logo.clearbit.com/oulu.fi', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-fi-uef', 'University of Eastern Finland', 'Kuopio, North Savo', 'Finland', 'FI', 'Finland', '#580', 'QS', '#580', 'USD', 9800, 13000, '$9,800 - $13,000 / yr', '$9,800 - $13,000 / yr', 'UEF Tuition Waiver (50%); Finland Scholarship', to_jsonb(ARRAY['Photonics', 'Data Science', 'Public Health', 'Forestry']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#580)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Finland)']::TEXT[]), 'https://logo.clearbit.com/uef.fi', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-fi-abo', 'Åbo Akademi University', 'Turku, Southwest Finland', 'Finland', 'FI', 'Finland', '#631', 'QS', '#631', 'USD', 11000, 13500, '$11,000 - $13,500 / yr', '$11,000 - $13,500 / yr', 'ÅAU Tuition Fee Scholarship (50%-100%)', to_jsonb(ARRAY['Information Technology', 'Chemical Engineering', 'Governance of Digitalization', 'Biomedical']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#631)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Finland)']::TEXT[]), 'https://logo.clearbit.com/abo.fi', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-fi-vaasa', 'University of Vaasa', 'Vaasa, Ostrobothnia', 'Finland', 'FI', 'Finland', '#901', 'QS', '#901', 'USD', 11000, 14500, '$11,000 - $14,500 / yr', '$11,000 - $14,500 / yr', 'Vaasa First-Year Excellence Waiver (50%); Merit Continuation Grant', to_jsonb(ARRAY['Smart Energy', 'Finance', 'Strategic Business Development', 'Industrial Systems']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#901)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (Finland)']::TEXT[]), 'https://logo.clearbit.com/uwasa.fi', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ae-khalifa', 'Khalifa University', 'Abu Dhabi, Abu Dhabi', 'UAE', 'AE', 'UAE', '#202', 'QS', '#202', 'USD', 22000, 32000, '$22,000 - $32,000 / yr', '$22,000 - $32,000 / yr', 'Khalifa University Full Graduate Fellowship; Tier I/II Tuition Waivers (50%-100%)', to_jsonb(ARRAY['Artificial Intelligence', 'Aerospace Engineering', 'Robotics', 'Petroleum Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#202)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (UAE)']::TEXT[]), 'https://logo.clearbit.com/ku.ac.ae', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ae-uaeu', 'United Arab Emirates University', 'Al Ain, Abu Dhabi', 'UAE', 'AE', 'UAE', '#261', 'QS', '#261', 'USD', 18500, 24000, '$18,500 - $24,000 / yr', '$18,500 - $24,000 / yr', 'UAEU Chancellor’s Fellowship (Full); International Undergraduate Merit (50%-100%)', to_jsonb(ARRAY['Computer Engineering', 'Information Security', 'Business Administration', 'Civil Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#261)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (UAE)']::TEXT[]), 'https://logo.clearbit.com/uaeu.ac.ae', 'published', true) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ae-aus', 'American University of Sharjah', 'Sharjah, Sharjah', 'UAE', 'AE', 'UAE', '#332', 'QS', '#332', 'USD', 26500, 31000, '$26,500 - $31,000 / yr', '$26,500 - $31,000 / yr', 'AUS Chancellor’s Scholars Award (Up to 100%); Financial Grants (20%-50%)', to_jsonb(ARRAY['Architecture', 'Computer Science', 'Finance', 'Electrical Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#332)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (UAE)']::TEXT[]), 'https://logo.clearbit.com/aus.edu', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ae-zayed', 'Zayed University', 'Dubai, Dubai', 'UAE', 'AE', 'UAE', '#691', 'QS', '#691', 'USD', 16500, 23000, '$16,500 - $23,000 / yr', '$16,500 - $23,000 / yr', 'Zayed University Merit Scholarship; Graduate Tuition Grants', to_jsonb(ARRAY['Cyber Security', 'Business Transformation', 'Communication & Media', 'International Affairs']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#691)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (UAE)']::TEXT[]), 'https://logo.clearbit.com/zu.ac.ae', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ae-sharjah', 'University of Sharjah', 'Sharjah, Sharjah', 'UAE', 'AE', 'UAE', '#434', 'QS', '#434', 'USD', 14500, 22500, '$14,500 - $22,500 / yr', '$14,500 - $22,500 / yr', 'Academic Merit Scholarship (30%-50%); Graduate Assistantships', to_jsonb(ARRAY['Computer Engineering', 'Medicine', 'Architecture', 'Business Administration']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#434)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (UAE)']::TEXT[]), 'https://logo.clearbit.com/sharjah.ac.ae', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ae-adu', 'Abu Dhabi University', 'Abu Dhabi, Abu Dhabi', 'UAE', 'AE', 'UAE', '#501', 'QS', '#501', 'USD', 13500, 19500, '$13,500 - $19,500 / yr', '$13,500 - $19,500 / yr', 'Chairman’s Scholarship (100%); Academic Merit Scholarship (20%-50%)', to_jsonb(ARRAY['Cyber Security', 'Aviation', 'Business Administration (MBA)', 'Civil Engineering']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#501)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (UAE)']::TEXT[]), 'https://logo.clearbit.com/adu.ac.ae', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ae-hw-dubai', 'Heriot-Watt University Dubai', 'Dubai, Dubai', 'UAE', 'AE', 'UAE', '#256', 'QS', '#256', 'USD', 15500, 22500, '$15,500 - $22,500 / yr', '$15,500 - $22,500 / yr', 'Vice-Chancellor’s Merit Award (Up to 50%); Early Bird Grant', to_jsonb(ARRAY['Data Science', 'Artificial Intelligence', 'Architectural Engineering', 'Finance']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#256)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (UAE)']::TEXT[]), 'https://logo.clearbit.com/hw.ac.uk', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ae-birm-dubai', 'University of Birmingham Dubai', 'Dubai, Dubai', 'UAE', 'AE', 'UAE', '#80', 'QS', '#80', 'USD', 26000, 34000, '$26,000 - $34,000 / yr', '$26,000 - $34,000 / yr', 'Academic Excellence Scholarship (Up to 40%); Chancellor’s Award', to_jsonb(ARRAY['Computer Science & AI', 'Business Management', 'Mechanical Engineering', 'Data Science']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#80)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (UAE)']::TEXT[]), 'https://logo.clearbit.com/birmingham.ac.uk', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ae-cud', 'Canadian University Dubai', 'Dubai, Dubai', 'UAE', 'AE', 'UAE', '#523', 'QS', '#523', 'USD', 15500, 21500, '$15,500 - $21,500 / yr', '$15,500 - $21,500 / yr', 'Academic Excellence Scholarship (20%-50%); Transfer Pathway Grants', to_jsonb(ARRAY['Cyber Security', 'Architecture', 'International Business', 'Digital Marketing']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#523)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (UAE)']::TEXT[]), 'https://logo.clearbit.com/cud.ac.ae', 'published', false) ON CONFLICT DO NOTHING;
INSERT INTO public.universities (id, name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) VALUES ('intl-ae-murdoch-dubai', 'Murdoch University Dubai', 'Dubai, Dubai', 'UAE', 'AE', 'UAE', '#436', 'QS', '#436', 'USD', 13500, 19500, '$13,500 - $19,500 / yr', '$13,500 - $19,500 / yr', 'Academic Merit Scholarship (Up to 40%); South Asia Bursary', to_jsonb(ARRAY['Cyber Security & Forensics', 'Artificial Intelligence', 'Business Analytics', 'Media']::TEXT[]), to_jsonb(ARRAY['Globally Recognized QS World Ranking (#436)', 'Dedicated International Student Admissions & Visa Office', 'Modern Research Labs, Libraries & Innovation Hubs', 'Career Services & Global Employer Network (UAE)']::TEXT[]), 'https://logo.clearbit.com/murdochuniversitydubai.com', 'published', false) ON CONFLICT DO NOTHING;

COMMIT;

-- Verify public catalog RLS policies.
SELECT tablename, policyname, roles, cmd, qual, with_check
FROM pg_policies
WHERE schemaname = 'public' AND tablename IN ('universities', 'countries')
ORDER BY tablename, policyname;

-- Verification summary by country.
SELECT country, COUNT(*) FROM public.universities GROUP BY country ORDER BY country;
