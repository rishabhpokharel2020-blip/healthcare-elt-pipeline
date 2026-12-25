-- Clear existing rows cleanly so this script can be re-run safely anytime
TRUNCATE TABLE fact_claims, dim_patients, dim_providers, dim_diagnoses, dim_dates;

-- Lock the random seed so your generated numbers stay consistent across runs
SELECT setseed(0.42);

-- ============================================================
-- 1. Populate dim_dates (3 full years: 2024-01-01 to 2026-12-31)
-- ============================================================
INSERT INTO dim_dates (
    date_id, full_date, year, quarter, month, month_name, day_of_week, is_weekend
)
SELECT
    TO_CHAR(d, 'YYYYMMDD')::INTEGER AS date_id,
    d::DATE AS full_date,
    EXTRACT(YEAR FROM d)::INTEGER AS year,
    EXTRACT(QUARTER FROM d)::INTEGER AS quarter,
    EXTRACT(MONTH FROM d)::INTEGER AS month,
    TRIM(TO_CHAR(d, 'Month')) AS month_name,
    TRIM(TO_CHAR(d, 'Day')) AS day_of_week,
    EXTRACT(ISODOW FROM d) IN (6, 7) AS is_weekend
FROM generate_series('2024-01-01'::date, '2026-12-31'::date, '1 day'::interval) AS d;

-- ============================================================
-- 2. Populate dim_diagnoses (16 realistic ICD-10 codes)
-- ============================================================
INSERT INTO dim_diagnoses (diagnosis_code, description, category) VALUES
    ('E11.9',  'Type 2 diabetes mellitus without complications', 'Endocrine'),
    ('E03.9',  'Hypothyroidism, unspecified',                    'Endocrine'),
    ('E78.5',  'Hyperlipidemia, unspecified',                    'Endocrine'),
    ('I10',    'Essential (primary) hypertension',               'Cardiovascular'),
    ('I25.10', 'Atherosclerotic heart disease',                  'Cardiovascular'),
    ('I48.91', 'Unspecified atrial fibrillation',                'Cardiovascular'),
    ('I50.9',  'Heart failure, unspecified',                     'Cardiovascular'),
    ('J45.909','Unspecified asthma, uncomplicated',              'Respiratory'),
    ('J18.9',  'Pneumonia, unspecified organism',                'Respiratory'),
    ('J44.9',  'Chronic obstructive pulmonary disease',          'Respiratory'),
    ('M17.11', 'Primary osteoarthritis, right knee',             'Musculoskeletal'),
    ('M54.5',  'Low back pain',                                  'Musculoskeletal'),
    ('S52.509','Unspecified fracture of lower end of radius',    'Musculoskeletal'),
    ('C50.919','Malignant neoplasm of breast',                   'Oncology'),
    ('C34.90', 'Malignant neoplasm of bronchus or lung',         'Oncology'),
    ('G43.909','Migraine, unspecified, not intractable',         'Neurology');

-- ============================================================
-- 3. Populate dim_providers (200 hospitals across 8 specialties)
-- ============================================================
WITH lookup AS (
    SELECT
        ARRAY['Austin','Houston','Dallas','New York','Chicago','Seattle','Boston','Denver','Miami','Atlanta'] AS cities,
        ARRAY['TX',    'TX',     'TX',    'NY',      'IL',     'WA',     'MA',    'CO',    'FL',   'GA'] AS states,
        ARRAY['Cardiology','Orthopedics','Oncology','Pediatrics','Neurology','Internal Medicine','Emergency Medicine','Dermatology'] AS specialties,
        ARRAY['General Hospital','Medical Center','Health Clinic','Regional Hospital','Specialty Care'] AS suffixes
),
gen AS MATERIALIZED (
    SELECT
        gs AS provider_id,
        1 + floor(random() * 10)::int AS loc_idx,
        1 + floor(random() * 8)::int AS spec_idx,
        1 + floor(random() * 5)::int AS suf_idx
    FROM generate_series(1, 200) AS gs
)
INSERT INTO dim_providers (provider_id, hospital_name, specialty, city, state)
SELECT
    g.provider_id,
    l.cities[g.loc_idx] || ' ' || l.suffixes[g.suf_idx] || ' #' || g.provider_id,
    l.specialties[g.spec_idx],
    l.cities[g.loc_idx],
    l.states[g.loc_idx]
FROM gen g
CROSS JOIN lookup l;

-- ============================================================
-- 4. Populate dim_patients (10,000 patients)
-- ============================================================
WITH lookup AS (
    SELECT
        ARRAY['Aarav','Liam','Noah','Olivia','Emma','Sophia','Maya','Ethan','Lucas','Priya','Daniel','Chloe','Rohan','Hannah','Mateo','Zoe'] AS first_names,
        ARRAY['Sharma','Smith','Johnson','Patel','Garcia','Miller','Davis','Brown','Wilson','Kim','Nguyen','Martinez','Anderson','Thomas','Lee','Clark'] AS last_names,
        ARRAY['TX','CA','NY','FL','IL','WA','MA','CO','GA','NC'] AS states,
        ARRAY['Medicare','Medicaid','Private Gold','Private Basic'] AS plans
),
gen AS MATERIALIZED (
    SELECT
        gs AS patient_id,
        1 + floor(random() * 16)::int AS fn_idx,
        1 + floor(random() * 16)::int AS ln_idx,
        ('1945-01-01'::date + floor(random() * 25000)::int) AS dob,
        random() AS gender_roll,
        1 + floor(random() * 10)::int AS state_idx,
        1 + floor(random() * 4)::int AS plan_idx
    FROM generate_series(1, 10000) AS gs
)
INSERT INTO dim_patients (patient_id, full_name, date_of_birth, gender, state, insurance_plan)
SELECT
    g.patient_id,
    l.first_names[g.fn_idx] || ' ' || l.last_names[g.ln_idx],
    g.dob,
    CASE
        WHEN g.gender_roll < 0.49 THEN 'Female'
        WHEN g.gender_roll < 0.98 THEN 'Male'
        ELSE 'Other'
    END,
    l.states[g.state_idx],
    l.plans[g.plan_idx]
FROM gen g
CROSS JOIN lookup l;

-- ============================================================
-- 5. Populate fact_claims (150,000 claims)
-- ============================================================
WITH lookups AS MATERIALIZED (
    SELECT
        (SELECT ARRAY_AGG(diagnosis_code) FROM dim_diagnoses) AS diag_codes,
        (SELECT ARRAY_AGG(date_id) FROM dim_dates) AS date_ids,
        (SELECT COUNT(*)::int FROM dim_diagnoses) AS diag_cnt,
        (SELECT COUNT(*)::int FROM dim_dates) AS date_cnt
),
raw_claims AS MATERIALIZED (
    SELECT
        gs AS claim_id,
        1 + floor(random() * 10000)::int AS patient_id,
        1 + floor(random() * 200)::int AS provider_id,
        l.diag_codes[1 + floor(random() * l.diag_cnt)::int] AS diagnosis_code,
        l.date_ids[1 + floor(random() * l.date_cnt)::int] AS service_date_id,
        ROUND((150 + random() * 14850)::numeric, 2) AS billed_amount,
        random() AS status_roll,
        (0.60 + random() * 0.35) AS pay_ratio
    FROM generate_series(1, 150000) AS gs
    CROSS JOIN lookups l
)
INSERT INTO fact_claims (
    claim_id, patient_id, provider_id, diagnosis_code,
    service_date_id, billed_amount, paid_amount, claim_status
)
SELECT
    claim_id,
    patient_id,
    provider_id,
    diagnosis_code,
    service_date_id,
    billed_amount,
    CASE
        WHEN status_roll < 0.75 THEN ROUND((billed_amount * pay_ratio)::numeric, 2)
        ELSE 0.00
    END AS paid_amount,
    CASE
        WHEN status_roll < 0.75 THEN 'APPROVED'
        WHEN status_roll < 0.90 THEN 'DENIED'
        ELSE 'PENDING'
    END AS claim_status
FROM raw_claims;

-- ============================================================
-- 6. Refresh PostgreSQL query planner statistics
-- ============================================================
ANALYZE dim_dates;
ANALYZE dim_diagnoses;
ANALYZE dim_providers;
ANALYZE dim_patients;
ANALYZE fact_claims;