-- GETTING total_paid, total_billed, total_claims, and denial rate
SELECT
    p.specialty,
    COUNT(*) AS total_claims,
    SUM(f.billed_amount) AS total_billed,
    SUM(f.paid_amount) AS total_paid,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE f.claim_status = 'DENIED') / COUNT(*),
        2
    ) AS denial_rate_pct
FROM fact_claims f
JOIN dim_providers p ON f.provider_id = p.provider_id
JOIN dim_dates d     ON f.service_date_id = d.date_id
WHERE d.year = 2026
GROUP BY p.specialty
ORDER BY denial_rate_pct DESC;


--Q2) GETTING THE TOP 3 most expensive diagnosis in each insurance plan


WITH ranked_diagnoses AS (
    SELECT
        dp.insurance_plan,
        dd.diagnosis_code,
        dd.description,
        SUM(fc.billed_amount) AS total_billed,
        DENSE_RANK() OVER (
            PARTITION BY dp.insurance_plan
            ORDER BY SUM(fc.billed_amount) DESC
        ) AS cost_rank
    FROM fact_claims fc
    JOIN dim_patients dp  ON fc.patient_id = dp.patient_id
    JOIN dim_diagnoses dd ON fc.diagnosis_code = dd.diagnosis_code
    GROUP BY dp.insurance_plan, dd.diagnosis_code, dd.description
)
SELECT
    insurance_plan,
    diagnosis_code,
    description,
    total_billed,
    cost_rank
FROM ranked_diagnoses
WHERE cost_rank <= 3
ORDER BY insurance_plan, cost_rank;


--getting monthly revenue as well as previous month rev. and total_paid


WITH monthly_revenue AS (
    SELECT
        d.month,
        d.month_name,
        SUM(f.paid_amount) AS total_paid
    FROM fact_claims f
    JOIN dim_dates d ON f.service_date_id = d.date_id
    WHERE d.year = 2026
    GROUP BY d.month, d.month_name
),
revenue_with_lag AS (
    SELECT
        month,
        month_name,
        total_paid,
        LAG(total_paid) OVER (ORDER BY month) AS prev_month_paid
    FROM monthly_revenue
)
SELECT
    month,
    month_name,
    total_paid,
    prev_month_paid,
    ROUND(
        100.0 * (total_paid - prev_month_paid) / NULLIF(prev_month_paid, 0),
        2
    ) AS mom_growth_pct
FROM revenue_with_lag
ORDER BY month;

--B.) INDEXING

-- QUERY FOR WHOM INDEXED (We do indexing to make queries run more efficiently) : 

EXPLAIN (ANALYZE, BUFFERS)
SELECT
    f.claim_id,
    d.full_date,
    pt.full_name,
    dg.diagnosis_code,
    f.billed_amount
FROM fact_claims f
JOIN dim_dates d      ON f.service_date_id = d.date_id
JOIN dim_patients pt  ON f.patient_id = pt.patient_id
JOIN dim_diagnoses dg ON f.diagnosis_code = dg.diagnosis_code
WHERE f.provider_id = 42
  AND f.claim_status = 'DENIED'
  AND d.year = 2026
  AND d.quarter = 4;

  -- INDEXING : 

  CREATE INDEX idx_fact_claims_provider_status
    ON fact_claims (provider_id, claim_status);

CREATE INDEX idx_fact_claims_service_date
    ON fact_claims (service_date_id);

ANALYZE fact_claims;
