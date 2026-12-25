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
