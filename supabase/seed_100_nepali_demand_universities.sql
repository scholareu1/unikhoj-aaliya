-- ============================================================================
-- UniKhoj Unified & Idempotent Seed Script: 10 New Countries + 100 Universities
-- Countries: DK, SE, CH, MY, PL, MT, CY, ES, HU, NO (10 universities each)
-- Safe to re-run: Preserves 100% of India (IN) + existing 16 countries.
-- ============================================================================

-- 1. Schema prep for public.countries & public.universities
ALTER TABLE IF EXISTS public.countries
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

ALTER TABLE IF EXISTS public.countries ALTER COLUMN region SET DEFAULT 'Global';

ALTER TABLE IF EXISTS public.universities
  ADD COLUMN IF NOT EXISTS full_name TEXT,
  ADD COLUMN IF NOT EXISTS country TEXT DEFAULT 'India',
  ADD COLUMN IF NOT EXISTS country_code TEXT DEFAULT 'IN',
  ADD COLUMN IF NOT EXISTS country_name TEXT DEFAULT 'India',
  ADD COLUMN IF NOT EXISTS ranking TEXT,
  ADD COLUMN IF NOT EXISTS ranking_type TEXT DEFAULT 'NIRF',
  ADD COLUMN IF NOT EXISTS ranking_value TEXT,
  ADD COLUMN IF NOT EXISTS currency TEXT DEFAULT 'INR',
  ADD COLUMN IF NOT EXISTS yearly_fee_min NUMERIC,
  ADD COLUMN IF NOT EXISTS yearly_fee_max NUMERIC,
  ADD COLUMN IF NOT EXISTS yearly_fee_display TEXT,
  ADD COLUMN IF NOT EXISTS tuition_fee TEXT,
  ADD COLUMN IF NOT EXISTS scholarship_info TEXT,
  ADD COLUMN IF NOT EXISTS courses JSONB DEFAULT '[]'::jsonb,
  ADD COLUMN IF NOT EXISTS highlights JSONB DEFAULT '[]'::jsonb,
  ADD COLUMN IF NOT EXISTS logo_url TEXT,
  ADD COLUMN IF NOT EXISTS status TEXT DEFAULT 'published',
  ADD COLUMN IF NOT EXISTS is_featured BOOLEAN DEFAULT false;

-- 2. Register 10 new active countries (skips any already present)
INSERT INTO public.countries (code, slug, name, full_name, region, currency, ranking_type, intake_text, status, display_order)
SELECT v.code, v.slug, v.name, v.full_name, v.region, v.currency, v.ranking_type, v.intake_text, v.status, v.display_order
FROM (VALUES
  ('DK', 'denmark', 'Denmark', 'Denmark', 'Europe', 'USD', 'QS', 'Sep & Feb Intakes', 'active', 17),
  ('SE', 'sweden', 'Sweden', 'Sweden', 'Europe', 'USD', 'QS', 'Aug & Jan Intakes', 'active', 18),
  ('CH', 'switzerland', 'Switzerland', 'Switzerland', 'Europe', 'USD', 'QS', 'Sep & Feb Intakes', 'active', 19),
  ('MY', 'malaysia', 'Malaysia', 'Malaysia', 'Southeast Asia', 'USD', 'QS', 'Feb, Jul & Oct', 'active', 20),
  ('PL', 'poland', 'Poland', 'Poland', 'Europe', 'USD', 'QS', 'Oct & Feb Intakes', 'active', 21),
  ('MT', 'malta', 'Malta', 'Malta', 'Europe', 'USD', 'QS', 'Oct, Feb & May', 'active', 22),
  ('CY', 'cyprus', 'Cyprus', 'Cyprus', 'Europe', 'USD', 'QS', 'Sep & Feb Intakes', 'active', 23),
  ('ES', 'spain', 'Spain', 'Spain', 'Europe', 'USD', 'QS', 'Sep & Feb Intakes', 'active', 24),
  ('HU', 'hungary', 'Hungary', 'Hungary', 'Europe', 'USD', 'QS', 'Sep & Feb Intakes', 'active', 25),
  ('NO', 'norway', 'Norway', 'Norway', 'Europe', 'USD', 'QS', 'Aug & Jan Intakes', 'active', 26)
) AS v(code, slug, name, full_name, region, currency, ranking_type, intake_text, status, display_order)
WHERE NOT EXISTS (SELECT 1 FROM public.countries c WHERE c.code = v.code OR c.slug = v.slug);

-- 3. Temporary type-safe seed helper
CREATE OR REPLACE FUNCTION public.unikhoj_seed_uni(
  p_id TEXT, p_name TEXT, p_location TEXT, p_country TEXT, p_code TEXT,
  p_rank TEXT, p_min INTEGER, p_max INTEGER, p_fee TEXT, p_sch TEXT,
  p_courses TEXT[], p_intake TEXT, p_entry TEXT, p_feat BOOLEAN
) RETURNS VOID LANGUAGE plpgsql AS $$
DECLARE
  v_id_type TEXT; v_rank_type TEXT; v_courses_type TEXT; v_highlights_type TEXT;
  v_id_col TEXT; v_id_val TEXT; v_rank_expr TEXT; v_courses_expr TEXT; v_highlights_expr TEXT;
  v_highlights TEXT[]; v_sql TEXT;
BEGIN
  IF EXISTS (
    SELECT 1 FROM public.universities
    WHERE country_code::TEXT = p_code
      AND LOWER(REGEXP_REPLACE(TRIM(name::TEXT), '[^a-z0-9]+', '', 'g'))
        = LOWER(REGEXP_REPLACE(TRIM(p_name), '[^a-z0-9]+', '', 'g'))
  ) THEN RETURN; END IF;

  SELECT udt_name INTO v_id_type FROM information_schema.columns WHERE table_schema='public' AND table_name='universities' AND column_name='id';
  IF v_id_type IN ('text','varchar') AND EXISTS (SELECT 1 FROM public.universities WHERE id::TEXT = p_id) THEN RETURN; END IF;
  IF v_id_type = 'uuid' AND EXISTS (SELECT 1 FROM public.universities WHERE id::TEXT = md5(p_id)::uuid::TEXT) THEN RETURN; END IF;

  SELECT udt_name INTO v_rank_type FROM information_schema.columns WHERE table_schema='public' AND table_name='universities' AND column_name='ranking';
  SELECT udt_name INTO v_courses_type FROM information_schema.columns WHERE table_schema='public' AND table_name='universities' AND column_name='courses';
  SELECT udt_name INTO v_highlights_type FROM information_schema.columns WHERE table_schema='public' AND table_name='universities' AND column_name='highlights';

  v_id_col := CASE WHEN v_id_type IN ('text','varchar','uuid') THEN 'id, ' ELSE '' END;
  v_id_val := CASE WHEN v_id_type IN ('text','varchar') THEN '$1, ' WHEN v_id_type = 'uuid' THEN 'md5($1)::uuid, ' ELSE '' END;
  v_rank_expr := CASE
    WHEN v_rank_type IN ('int2','int4','int8') THEN 'NULLIF(REGEXP_REPLACE($6, ''[^0-9]'', '''', ''g''), '''')::INTEGER'
    WHEN v_rank_type IN ('numeric','float4','float8') THEN 'NULLIF(REGEXP_REPLACE($6, ''[^0-9]'', '''', ''g''), '''')::NUMERIC'
    WHEN v_rank_type = 'jsonb' THEN 'jsonb_build_object(''qs'', $6)'
    ELSE '$6'
  END;
  v_courses_expr := CASE WHEN v_courses_type='jsonb' THEN 'to_jsonb($11)' WHEN v_courses_type='json' THEN 'to_json($11)' WHEN v_courses_type='_text' THEN '$11' ELSE 'array_to_string($11, '', '')' END;
  v_highlights_expr := CASE WHEN v_highlights_type='jsonb' THEN 'to_jsonb($12)' WHEN v_highlights_type='json' THEN 'to_json($12)' WHEN v_highlights_type='_text' THEN '$12' ELSE 'array_to_string($12, '' | '')' END;

  v_highlights := ARRAY[
    'QS World Ranking (' || p_rank || ')',
    'Intakes: ' || p_intake,
    'Entry: ' || p_entry,
    'NOC-Eligible for Nepali Students (' || p_country || ')'
  ];

  v_sql := 'INSERT INTO public.universities (' || v_id_col ||
    'name, full_name, location, country, country_code, country_name, ranking, ranking_type, ranking_value, currency, ' ||
    'yearly_fee_min, yearly_fee_max, yearly_fee_display, tuition_fee, scholarship_info, courses, highlights, logo_url, status, is_featured) ' ||
    'VALUES (' || v_id_val || '$2, $2, $3, $4, $5, $4, ' || v_rank_expr || ', ''QS'', $6, ''USD'', ' ||
    '$7, $8, $9, $9, $10, ' || v_courses_expr || ', ' || v_highlights_expr || ', NULL, ''published'', $13)';

  EXECUTE v_sql USING p_id, p_name, p_location, p_country, p_code, p_rank, p_min, p_max, p_fee, p_sch, p_courses, v_highlights, p_feat;
EXCEPTION WHEN unique_violation THEN NULL;
END;
$$;

-- 4. Seed Batch 1: Denmark, Sweden, Switzerland, Malaysia, Poland (50 Universities)
SELECT COUNT(public.unikhoj_seed_uni(id, name, loc, ctry, code, rk, fmin, fmax, fdisp, sch, crs, intk, ent, feat)) AS seeded_batch_1
FROM (VALUES
  -- Denmark (10)
  ('intl-dk-ucph','University of Copenhagen','Copenhagen, Capital Region','Denmark','DK','#100',11000::INT,18500::INT,'$11,000 - $18,500 / yr','Danish Government Scholarship; UCPH Waiver',ARRAY['Computer Science','Data Science','Global Health','Economics & Finance']::TEXT[],'Sep & Feb','IELTS 6.5 / PTE 62+',true::BOOLEAN),
  ('intl-dk-dtu','Technical University of Denmark','Kongens Lyngby, Capital Region','Denmark','DK','#109',16000,18500,'$16,000 - $18,500 / yr','DTU Tuition Fee Waiver; Nordic Tech Fellowship',ARRAY['Computer Science & Engineering','Sustainable Energy','Mechanical Engineering','Biotechnology'],'Sep & Feb','IELTS 6.5 / PTE 62+',true),
  ('intl-dk-aarhus','Aarhus University','Aarhus, Central Denmark','Denmark','DK','#144',10500,17000,'$10,500 - $17,000 / yr','Danish State Scholarship; AU International Grant',ARRAY['IT & Product Development','Business Administration','Electrical Engineering','Economics'],'Sep & Feb','IELTS 6.5 / PTE 62+',false),
  ('intl-dk-cbs','Copenhagen Business School','Frederiksberg, Capital Region','Denmark','DK','#301',14000,17500,'$14,000 - $17,500 / yr','Danish Government Scholarship at CBS; Merit Waiver',ARRAY['International Business','Finance & Accounting','Digital Business','Supply Chain Management'],'Sep','IELTS 7.0 / PTE 68+',false),
  ('intl-dk-sdu','University of Southern Denmark','Odense, Southern Denmark','Denmark','DK','#303',8500,16500,'$8,500 - $16,500 / yr','Danish Government Scholarship (SDU); Robotics Grant',ARRAY['Robot Systems Engineering','Software Engineering','International Business','Data Science'],'Sep & Feb','IELTS 6.5 / PTE 62+',false),
  ('intl-dk-aau','Aalborg University','Aalborg, North Denmark','Denmark','DK','#306',9500,15500,'$9,500 - $15,500 / yr','Danish State Scholarship (AAU); Partial Waiver',ARRAY['Software & IT Engineering','Cyber Security','Renewable Energy Engineering','Management'],'Sep & Feb','IELTS 6.5 / PTE 62+',false),
  ('intl-dk-itu','IT University of Copenhagen','Copenhagen, Capital Region','Denmark','DK','#501',14500,16500,'$14,500 - $16,500 / yr','Danish State Tuition Waiver (ITU); Merit Grant',ARRAY['Software Design','Data Science','Computer Science','Digital Innovation & Management'],'Sep','IELTS 6.5 / PTE 62+',false),
  ('intl-dk-ruc','Roskilde University','Roskilde, Zealand','Denmark','DK','#801',9800,15000,'$9,800 - $15,000 / yr','Danish Government Scholarship at RUC; Nordic Stipend',ARRAY['Computer Science','International Business & Politics','Environmental Science','Global Studies'],'Sep & Feb','IELTS 6.5 / PTE 62+',false),
  ('intl-dk-via','VIA University College','Horsens, Central Denmark','Denmark','DK','#851',11500,16800,'$11,500 - $16,800 / yr','VIA Merit Tuition Reduction; Applied Sciences Award',ARRAY['Software Technology Engineering','Architectural Technology','Global Business Engineering','IT'],'Sep & Feb','IELTS 6.0 / PTE 58+ (+2 GPA 2.6+)',false),
  ('intl-dk-cphbusiness','Copenhagen Business Academy','Copenhagen, Capital Region','Denmark','DK','#901',9500,13500,'$9,500 - $13,500 / yr','Early-Bird Tuition Credit; Academic Achievement Waiver',ARRAY['AP Computer Science','Web Development','Hospitality & Tourism','Marketing Management'],'Sep & Feb','IELTS 6.0 / PTE 58+ (+2 GPA 2.5+)',false),

  -- Sweden (10)
  ('intl-se-kth','KTH Royal Institute of Technology','Stockholm, Stockholm','Sweden','SE','#74',16000,18500,'$16,000 - $18,500 / yr','Swedish Institute (SI) Scholarship; KTH Waiver',ARRAY['Computer Science','Machine Learning','Electrical Engineering','Sustainable Energy'],'Aug & Jan','IELTS 6.5 / PTE 62+',true),
  ('intl-se-lund','Lund University','Lund, Skane','Sweden','SE','#75',14500,17500,'$14,500 - $17,500 / yr','Swedish Institute (SI) Scholarship; Lund Global',ARRAY['Data Analytics & Business','Artificial Intelligence','International Marketing','Biotechnology'],'Aug & Jan','IELTS 6.5 / PTE 62+',true),
  ('intl-se-uppsala','Uppsala University','Uppsala, Uppsala','Sweden','SE','#103',13500,16500,'$13,500 - $16,500 / yr','Swedish Institute (SI) Scholarship; Uppsala Global',ARRAY['Computer Science','Information Systems','Public Health','Industrial Management'],'Aug & Jan','IELTS 6.5 / PTE 62+',false),
  ('intl-se-stockholm','Stockholm University','Stockholm, Stockholm','Sweden','SE','#128',10500,14500,'$10,500 - $14,500 / yr','Swedish Institute (SI) Scholarship; SU Scheme',ARRAY['Computer & Systems Sciences','Banking & Finance','Environmental Science','International Law'],'Aug & Jan','IELTS 6.5 / PTE 62+',false),
  ('intl-se-chalmers','Chalmers University of Technology','Gothenburg, Vastra Gotaland','Sweden','SE','#139',15500,17000,'$15,500 - $17,000 / yr','Swedish Institute (SI); Avancez & IPOET (75%)',ARRAY['Software Engineering','Automotive Engineering','Architecture & Urban Design','Data Science'],'Aug','IELTS 6.5 / PTE 62+',false),
  ('intl-se-gothenburg','University of Gothenburg','Gothenburg, Vastra Gotaland','Sweden','SE','#189',11500,15500,'$11,500 - $15,500 / yr','Swedish Institute (SI); Axel Adler Scholarship',ARRAY['International Business & Trade','Software Engineering','Public Health','Global Studies'],'Aug & Jan','IELTS 6.5 / PTE 62+',false),
  ('intl-se-liu','Linkoping University','Linkoping, Ostergotland','Sweden','SE','#268',12000,15800,'$12,000 - $15,800 / yr','Swedish Institute (SI); LiU International (75%)',ARRAY['Computer Science','Cybersecurity','Statistics & Machine Learning','Mechanical Engineering'],'Aug','IELTS 6.5 / PTE 62+',false),
  ('intl-se-umea','Umea University','Umea, Vasterbotten','Sweden','SE','#421',11000,14800,'$11,000 - $14,800 / yr','Swedish Institute (SI); Umea Tuition Scholarship',ARRAY['Artificial Intelligence','Human-Computer Interaction','Finance','Public Health'],'Aug & Jan','IELTS 6.5 / PTE 62+',false),
  ('intl-se-ki','Karolinska Institutet','Solna, Stockholm','Sweden','SE','#140',17000,19500,'$17,000 - $19,500 / yr','Swedish Institute (SI); KI Global Masters',ARRAY['Global Health','Public Health Sciences','Biomedicine','Health Informatics'],'Aug','IELTS 6.5 / PTE 62+',false),
  ('intl-se-ju','Jonkoping University','Jonkoping, Smaland','Sweden','SE','#701',11500,14500,'$11,500 - $14,500 / yr','JU Scholarship (30% Reduction); SI Scholarship',ARRAY['International Management','Software Development','AI Engineering','Supply Chain Management'],'Aug & Jan','IELTS 6.5 / PTE 62+',false),

  -- Switzerland (10)
  ('intl-ch-ethz','ETH Zurich','Zurich, Zurich','Switzerland','CH','#7',1600,4800,'$1,600 - $4,800 / yr','ETH Excellence Scholarship (ESOP)',ARRAY['Computer Science','Data Science','Mechanical Engineering','Robotics & Control'],'Sep','IELTS 7.0 / TOEFL 100+',true),
  ('intl-ch-epfl','EPFL','Lausanne, Vaud','Switzerland','CH','#26',1600,4800,'$1,600 - $4,800 / yr','EPFL Excellence Fellowships; Swiss State',ARRAY['Computer Science','Cybersecurity','Electrical Engineering','Life Sciences Engineering'],'Sep','IELTS 7.0 / TOEFL 95+',true),
  ('intl-ch-uzh','University of Zurich','Zurich, Zurich','Switzerland','CH','#109',1600,2600,'$1,600 - $2,600 / yr','Swiss Government Excellence Scholarship',ARRAY['Banking & Finance','Data Science','Biomedicine','Economics'],'Sep & Feb','IELTS 6.5 - 7.0',false),
  ('intl-ch-basel','University of Basel','Basel, Basel-Stadt','Switzerland','CH','#131',1800,2200,'$1,800 - $2,200 / yr','Swiss Government Excellence; Basel Merit Grant',ARRAY['Computer Science','Business & Economics','Molecular Biology','Public Health'],'Sep & Feb','IELTS 6.5 / PTE 62+',false),
  ('intl-ch-unige','University of Geneva','Geneva, Geneva','Switzerland','CH','#155',1100,1500,'$1,100 - $1,500 / yr','UNIGE Excellence Masters Fellowships',ARRAY['International Relations','Computer Science','Wealth Management','Global Health'],'Sep','IELTS 6.5 / TOEFL 90+',false),
  ('intl-ch-unibe','University of Bern','Bern, Bern','Switzerland','CH','#169',1700,2100,'$1,700 - $2,100 / yr','Swiss Government Excellence; Bern Grant',ARRAY['Computer Science','Climate Sciences','Business Administration','Biomedical Sciences'],'Sep & Feb','IELTS 6.5 / PTE 62+',false),
  ('intl-ch-unil','University of Lausanne','Lausanne, Vaud','Switzerland','CH','#224',1300,1700,'$1,300 - $1,700 / yr','UNIL Masters Grants (CHF 1,600/month)',ARRAY['Information Systems','Management','Economics','Environmental Geosciences'],'Sep','IELTS 6.5 / TOEFL 90+',false),
  ('intl-ch-hsg','University of St. Gallen','St. Gallen, St. Gallen','Switzerland','CH','#465',3600,7500,'$3,600 - $7,500 / yr','HSG Starr International Foundation Scholarship',ARRAY['Strategy & International Management','Banking & Finance','Computer Science','Economics'],'Sep','IELTS 7.0 + GMAT/GRE',false),
  ('intl-ch-usi','Universita della Svizzera italiana','Lugano, Ticino','Switzerland','CH','#373',4400,8800,'$4,400 - $8,800 / yr','USI Study Grants for Foreign Students',ARRAY['Artificial Intelligence','Software & Data Engineering','Finance','International Tourism'],'Sep & Feb','IELTS 6.5 / PTE 62+',false),
  ('intl-ch-ehl','EHL Hospitality Business School','Lausanne, Vaud','Switzerland','CH','#1 Hospitality',28000,38000,'$28,000 - $38,000 / yr','EHL Financial Aid & Merit Scholarship Fund',ARRAY['International Hospitality Management','Global Hospitality Business','Culinary Arts','Luxury Brand Management'],'Sep & Feb','IELTS 6.5 (+2 GPA 2.8+)',false),

  -- Malaysia (10)
  ('intl-my-um','Universiti Malaya','Kuala Lumpur, Federal Territory','Malaysia','MY','#60',3500,6500,'$3,500 - $6,500 / yr','Malaysian International Scholarship (MIS)',ARRAY['Computer Science','Software Engineering','Business Administration','Mechanical Engineering'],'Oct & Mar','IELTS 6.0 / PTE 58+',true),
  ('intl-my-ukm','Universiti Kebangsaan Malaysia','Bangi, Selangor','Malaysia','MY','#138',3200,5800,'$3,200 - $5,800 / yr','MIS Scholarship; UKM International Award',ARRAY['Information Technology','Data Science','Civil Engineering','Finance & Accounting'],'Oct & Mar','IELTS 6.0 / PTE 55+',true),
  ('intl-my-usm','Universiti Sains Malaysia','George Town, Penang','Malaysia','MY','#146',3000,5500,'$3,000 - $5,500 / yr','MIS Scholarship; USM Fellowship Scheme',ARRAY['Computer Science','Electrical Engineering','Management','Biotechnology'],'Oct & Mar','IELTS 5.5 - 6.0',false),
  ('intl-my-upm','Universiti Putra Malaysia','Serdang, Selangor','Malaysia','MY','#148',3200,5600,'$3,200 - $5,600 / yr','MIS Scholarship; UPM Graduate Fellowship',ARRAY['Computer Science','Agriculture & Food Science','Economics','Aerospace Engineering'],'Oct & Mar','IELTS 6.0 / PTE 55+',false),
  ('intl-my-utm','Universiti Teknologi Malaysia','Johor Bahru, Johor','Malaysia','MY','#181',3400,6000,'$3,400 - $6,000 / yr','MIS Scholarship; UTM Research Fellowship',ARRAY['Software Engineering','Cyber Security','Mechanical Engineering','Architecture'],'Oct & Mar','IELTS 5.5 - 6.0',false),
  ('intl-my-taylors','Taylors University','Subang Jaya, Selangor','Malaysia','MY','#251',6500,9500,'$6,500 - $9,500 / yr','Taylors Excellence Award (Up to 50%)',ARRAY['Hospitality & Tourism','Computer Science','Business & Finance','Architecture'],'Feb, Apr & Sep','IELTS 5.5 - 6.0 (+2 GPA 2.4+)',false),
  ('intl-my-ucsi','UCSI University','Kuala Lumpur, Federal Territory','Malaysia','MY','#265',5500,8500,'$5,500 - $8,500 / yr','UCSI Trust Scholarship (Up to 100%)',ARRAY['Computer Science','Hospitality Management','Pharmacy','Accounting & Finance'],'Jan, May & Sep','IELTS 5.5 - 6.0 (+2 GPA 2.4+)',false),
  ('intl-my-utp','Universiti Teknologi PETRONAS','Seri Iskandar, Perak','Malaysia','MY','#269',5000,7500,'$5,000 - $7,500 / yr','UTP International Tuition Grant',ARRAY['Petroleum Engineering','Computer Engineering','Information Systems','Chemical Engineering'],'Jan, May & Sep','IELTS 5.5 - 6.0',false),
  ('intl-my-sunway','Sunway University','Subang Jaya, Selangor','Malaysia','MY','#539',6000,9000,'$6,000 - $9,000 / yr','Jeffrey Cheah Entrance Scholarship',ARRAY['Computer Science','Accounting & Finance','Culinary Management','Psychology'],'Jan, Apr & Aug','IELTS 6.0 (+2 GPA 2.5+)',false),
  ('intl-my-apu','Asia Pacific University of Technology & Innovation','Kuala Lumpur, Federal Territory','Malaysia','MY','#611',5500,8200,'$5,500 - $8,200 / yr','APU Merit Scholarship (Up to 30%)',ARRAY['Cyber Security','Artificial Intelligence','Software Engineering','International Business'],'Feb, Jul & Nov','IELTS 5.5 - 6.0 (+2 GPA 2.4+)',false),

  -- Poland (10)
  ('intl-pl-uw','University of Warsaw','Warsaw, Masovian','Poland','PL','#258',3200,5800