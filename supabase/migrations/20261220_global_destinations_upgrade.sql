-- ============================================================================
-- UniKhoj Non-Destructive Global Destinations & Country-Isolated Architecture
-- Final Fixed Version (includes region fix + legacy NOT NULL safeguards)
-- Preserves 100% of existing Indian university rows.
-- ============================================================================

-- 0. Ensure public.universities exists (safe on both fresh & existing DBs)
CREATE TABLE IF NOT EXISTS public.universities (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  full_name TEXT,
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

-- 1. Non-destructively add all missing legacy + international columns
ALTER TABLE public.universities
  ADD COLUMN IF NOT EXISTS full_name TEXT,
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
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT NOW(),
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

-- Convert JSON columns safely without variable ambiguity
DO $$
DECLARE
  v_col_name TEXT;
  v_col_type TEXT;
  v_default TEXT;
BEGIN
  FOREACH v_col_name IN ARRAY ARRAY['courses', 'highlights', 'fee_structure', 'rankings'] LOOP
    SELECT c.udt_name INTO v_col_type
    FROM information_schema.columns AS c
    WHERE c.table_schema = 'public'
      AND c.table_name = 'universities'
      AND c.column_name = v_col_name;

    IF v_col_type IS NOT NULL AND v_col_type <> 'jsonb' THEN
      v_default := CASE
        WHEN v_col_name IN ('courses', 'highlights') THEN '''[]''::jsonb'
        ELSE '''{}''::jsonb'
      END;

      EXECUTE format('ALTER TABLE public.universities ALTER COLUMN %I DROP DEFAULT', v_col_name);
      EXECUTE format(
        'ALTER TABLE public.universities ALTER COLUMN %I TYPE JSONB USING TO_JSONB(%I)',
        v_col_name,
        v_col_name
      );
      EXECUTE format(
        'ALTER TABLE public.universities ALTER COLUMN %I SET DEFAULT %s',
        v_col_name,
        v_default
      );
    END IF;
  END LOOP;
END $$;

-- 2. Backfill legacy values, sync name <-> full_name, and canonicalize country codes
UPDATE public.universities
SET
  full_name = COALESCE(NULLIF(TRIM(full_name), ''), name),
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
  status = CASE
    WHEN LOWER(TRIM(COALESCE(status, ''))) IN ('published', 'draft', 'archived') THEN LOWER(TRIM(status))
    ELSE 'published'
  END,
  is_featured = COALESCE(is_featured, false);

-- Auto-sync trigger to keep name and full_name always in sync
CREATE OR REPLACE FUNCTION public.sync_university_name_columns()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    IF NULLIF(TRIM(NEW.name), '') IS NULL AND NULLIF(TRIM(NEW.full_name), '') IS NOT NULL THEN
      NEW.name := TRIM(NEW.full_name);
    END IF;
    IF NULLIF(TRIM(NEW.full_name), '') IS NULL AND NULLIF(TRIM(NEW.name), '') IS NOT NULL THEN
      NEW.full_name := TRIM(NEW.name);
    END IF;
  ELSIF TG_OP = 'UPDATE' THEN
    IF NEW.full_name IS DISTINCT FROM OLD.full_name AND NEW.name IS NOT DISTINCT FROM OLD.name THEN
      NEW.name := COALESCE(NULLIF(TRIM(NEW.full_name), ''), NEW.name);
    ELSIF NEW.name IS DISTINCT FROM OLD.name AND NEW.full_name IS NOT DISTINCT FROM OLD.full_name THEN
      NEW.full_name := COALESCE(NULLIF(TRIM(NEW.name), ''), NEW.full_name);
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_sync_university_name_columns ON public.universities;
CREATE TRIGGER trg_sync_university_name_columns
  BEFORE INSERT OR UPDATE ON public.universities
  FOR EACH ROW
  EXECUTE FUNCTION public.sync_university_name_columns();

-- Set defaults & non-null constraints after backfill
ALTER TABLE public.universities
  ALTER COLUMN country_code SET DEFAULT 'IN',
  ALTER COLUMN country_name SET DEFAULT 'India',
  ALTER COLUMN ranking_type SET DEFAULT 'NIRF',
  ALTER COLUMN currency SET DEFAULT 'INR',
  ALTER COLUMN status SET DEFAULT 'published',
  ALTER COLUMN is_featured SET DEFAULT false;

ALTER TABLE public.universities
  ALTER COLUMN country_code SET NOT NULL,
  ALTER COLUMN country_name SET NOT NULL,
  ALTER COLUMN status SET NOT NULL;

-- Safe unique indexes (will not crash if legacy rows contain duplicates)
DO $$
BEGIN
  CREATE UNIQUE INDEX IF NOT EXISTS universities_country_identity_unique_idx
    ON public.universities (
      country_code,
      (LOWER(REGEXP_REPLACE(TRIM(name), '[^a-z0-9]+', '', 'g'))),
      (LOWER(REGEXP_REPLACE(TRIM(location), '[^a-z0-9]+', '', 'g')))
    );
EXCEPTION WHEN unique_violation THEN
  RAISE NOTICE 'Skipped universities_country_identity_unique_idx due to existing duplicate legacy rows.';
END $$;

DO $$
BEGIN
  CREATE UNIQUE INDEX IF NOT EXISTS universities_global_country_name_unique_idx
    ON public.universities (country_code, (LOWER(REGEXP_REPLACE(TRIM(name), '[^a-z0-9]+', '', 'g'))))
    WHERE country_code <> 'IN';
EXCEPTION WHEN unique_violation THEN
  RAISE NOTICE 'Skipped universities_global_country_name_unique_idx due to existing duplicate rows.';
END $$;

-- Ensure status check constraint (idempotent)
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

-- 4. Create/upgrade public.countries table (with region fix)
CREATE TABLE IF NOT EXISTS public.countries (
  code TEXT PRIMARY KEY,
  slug TEXT UNIQUE NOT NULL,
  name TEXT NOT NULL,
  full_name TEXT NOT NULL,
  region TEXT NOT NULL DEFAULT 'Global',
  currency TEXT NOT NULL DEFAULT 'USD',
  ranking_type TEXT NOT NULL DEFAULT 'QS',
  intake_text TEXT NOT NULL DEFAULT '',
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'coming_soon', 'hidden')),
  display_order INTEGER NOT NULL DEFAULT 0,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.countries
  ADD COLUMN IF NOT EXISTS code TEXT,
  ADD COLUMN IF NOT EXISTS slug TEXT,
  ADD COLUMN IF NOT EXISTS name TEXT,
  ADD COLUMN IF NOT EXISTS full_name TEXT,
  ADD COLUMN IF NOT EXISTS region TEXT DEFAULT 'Global',
  ADD COLUMN IF NOT EXISTS currency TEXT DEFAULT 'USD',
  ADD COLUMN IF NOT EXISTS ranking_type TEXT DEFAULT 'QS',
  ADD COLUMN IF NOT EXISTS intake_text TEXT DEFAULT '',
  ADD COLUMN IF NOT EXISTS status TEXT DEFAULT 'active',
  ADD COLUMN IF NOT EXISTS display_order INTEGER DEFAULT 0,
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT NOW();

ALTER TABLE public.countries
  ALTER COLUMN region SET DEFAULT 'Global';

UPDATE public.countries
SET
  region = COALESCE(NULLIF(TRIM(region), ''), 'Global'),
  full_name = COALESCE(NULLIF(TRIM(full_name), ''), NULLIF(TRIM(name), ''), code),
  slug = COALESCE(
    NULLIF(TRIM(slug), ''),
    LOWER(TRIM(BOTH '-' FROM REGEXP_REPLACE(COALESCE(name, code), '[^a-zA-Z0-9]+', '-', 'g')))
      || '-' || LOWER(code)
  )
WHERE region IS NULL OR TRIM(region) = ''
   OR full_name IS NULL OR TRIM(full_name) = ''
   OR slug IS NULL OR TRIM(slug) = '';

-- Safeguard: relax any other legacy NOT NULL columns without defaults on public.countries
DO $$
DECLARE
  v_col RECORD;
BEGIN
  FOR v_col IN
    SELECT c.column_name
    FROM information_schema.columns AS c
    WHERE c.table_schema = 'public'
      AND c.table_name = 'countries'
      AND c.is_nullable = 'NO'
      AND c.column_default IS NULL
      AND c.column_name NOT IN (
        'id', 'code', 'slug', 'name', 'full_name', 'region',
        'currency', 'ranking_type', 'intake_text', 'status',
        'display_order', 'updated_at'
      )
  LOOP
    EXECUTE format('ALTER TABLE public.countries ALTER COLUMN %I DROP NOT NULL', v_col.column_name);
  END LOOP;
END $$;

ALTER TABLE public.countries
  ALTER COLUMN full_name SET NOT NULL,
  ALTER COLUMN slug SET NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS countries_code_unique_idx
  ON public.countries (code);

-- Seed/upsert all 17 countries (India + 16 active international destinations)
INSERT INTO public.countries (code, slug, name, full_name, region, currency, ranking_type, intake_text, status, display_order)
VALUES
  ('IN', 'india', 'India', 'India', 'South Asia', 'INR', 'NIRF', '2027-2028 Intake Open', 'active', 0),
  ('US', 'usa', 'USA', 'United States', 'North America', 'USD', 'QS', 'Fall & Spring Intakes', 'active', 1),
  ('GB', 'uk', 'UK', 'United Kingdom', 'Europe', 'USD', 'QS', 'Sep & Jan Intakes', 'active', 2),
  ('CA', 'canada', 'Canada', 'Canada', 'North America', 'USD', 'QS', 'Fall & Winter Intakes', 'active', 3),
  ('AU', 'australia', 'Australia', 'Australia', 'Oceania', 'USD', 'QS', 'Feb & Jul Intakes', 'active', 4),
  ('DE', 'germany', 'Germany', 'Germany', 'Europe', 'USD', 'QS', 'Winter & Summer', 'active', 5),
  ('SG', 'singapore', 'Singapore', 'Singapore', 'Southeast Asia', 'USD', 'QS', 'Aug & Jan Intakes', 'active', 6),
  ('IE', 'ireland', 'Ireland', 'Ireland', 'Europe', 'USD', 'QS', 'Sep & Jan Intakes', 'active', 7),
  ('NZ', 'new-zealand', 'New Zealand', 'New Zealand', 'Oceania', 'USD', 'QS', 'Feb & Jul Intakes', 'active', 8),
  ('NL', 'netherlands', 'Netherlands', 'Netherlands', 'Europe', 'USD', 'QS', 'Sep & Feb Intakes', 'active', 9),
  ('FR', 'france', 'France', 'France', 'Europe', 'USD', 'QS', 'Sep & Spring Intakes', 'active', 10),
  ('JP', 'japan', 'Japan', 'Japan', 'East Asia', 'USD', 'QS', 'Apr & Oct Intakes', 'active', 11),
  ('KR', 'south-korea', 'South Korea', 'South Korea', 'East Asia', 'USD', 'QS', 'Mar & Sep Intakes', 'active', 12),
  ('CN', 'china', 'China', 'China', 'East Asia', 'USD', 'QS', 'Sep & Mar Intakes', 'active', 13),
  ('IT', 'italy', 'Italy', 'Italy', 'Europe', 'USD', 'QS', 'Sep & Feb Intakes', 'active', 14),
  ('FI', 'finland', 'Finland', 'Finland', 'Europe', 'USD', 'QS', 'Aug & Jan Intakes', 'active', 15),
  ('AE', 'uae', 'UAE', 'United Arab Emirates', 'Middle East', 'USD', 'QS', 'Sep, Jan & May', 'active', 16)
ON CONFLICT (code) DO UPDATE SET
  slug = EXCLUDED.slug,
  name = EXCLUDED.name,
  full_name = EXCLUDED.full_name,
  region = EXCLUDED.region,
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

-- 6. Safely create helper function ONLY if it does not already exist
DO $$
BEGIN
  IF to_regprocedure('public.is_admin_or_service_role()') IS NULL THEN
    EXECUTE $fn$
      CREATE FUNCTION public.is_admin_or_service_role()
      RETURNS BOOLEAN
      LANGUAGE sql
      STABLE
      SECURITY DEFINER
      AS $body$
        SELECT
          auth.role() = 'service_role'
          OR COALESCE((auth.jwt() -> 'app_metadata' ->> 'role') IN ('admin', 'super_admin'), false)
          OR COALESCE((auth.jwt() -> 'user_metadata' ->> 'role') IN ('admin', 'super_admin'), false);
      $body$;
    $fn$;
  END IF;
END $$;

-- 7. Row Level Security (RLS) for public.universities and public.countries
ALTER TABLE public.universities ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.countries ENABLE ROW LEVEL SECURITY;

DO $$
DECLARE
  v_pol RECORD;
  v_tbl TEXT;
BEGIN
  FOREACH v_tbl IN ARRAY ARRAY['universities', 'countries'] LOOP
    FOR v_pol IN
      SELECT policyname
      FROM pg_policies
      WHERE schemaname = 'public' AND tablename = v_tbl
    LOOP
      EXECUTE format('DROP POLICY IF EXISTS %I ON public.%I', v_pol.policyname, v_tbl);
    END LOOP;
  END LOOP;
END $$;

CREATE POLICY "Public read published universities"
  ON public.universities
  FOR SELECT
  USING (status = 'published' OR public.is_admin_or_service_role());

CREATE POLICY "Admin full write universities"
  ON public.universities
  FOR ALL
  USING (auth.role() = 'service_role' OR public.is_admin_or_service_role())
  WITH CHECK (auth.role() = 'service_role' OR public.is_admin_or_service_role());

CREATE POLICY "Public read active countries"
  ON public.countries
  FOR SELECT
  USING (status = 'active' OR public.is_admin_or_service_role());

CREATE POLICY "Admin full write countries"
  ON public.countries
  FOR ALL
  USING (auth.role() = 'service_role' OR public.is_admin_or_service_role())
  WITH CHECK (auth.role() = 'service_role' OR public.is_admin_or_service_role());

REVOKE INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER
  ON public.universities, public.countries FROM anon;
GRANT SELECT ON public.universities, public.countries TO anon, authenticated;
GRANT INSERT, UPDATE, DELETE ON public.universities, public.countries TO authenticated;

-- 8. Enable Realtime safely (skip if already added)
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
    IF NOT EXISTS (
      SELECT 1 FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'universities'
    ) THEN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.universities;
    END IF;

    IF NOT EXISTS (
      SELECT 1 FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'countries'
    ) THEN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.countries;
    END IF;
  END IF;
END $$;

-- 9. Reload PostgREST schema cache immediately
NOTIFY pgrst, 'reload schema';