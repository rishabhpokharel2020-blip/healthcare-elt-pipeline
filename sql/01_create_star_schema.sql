-- Reset cleanly if re-running from scratch (fact table dropped first due to FKs)
DROP TABLE IF EXISTS fact_claims;
DROP TABLE IF EXISTS dim_patients;
DROP TABLE IF EXISTS dim_providers;
DROP TABLE IF EXISTS dim_diagnoses;
DROP TABLE IF EXISTS dim_dates;

-- 1. Dimension Tables
CREATE TABLE dim_patients (
    patient_id INTEGER PRIMARY KEY,
    full_name VARCHAR(100) NOT NULL,
    date_of_birth DATE NOT NULL,
    gender VARCHAR(20) NOT NULL,
    state CHAR(2) NOT NULL,
    insurance_plan VARCHAR(50) NOT NULL
);

CREATE TABLE dim_providers (
    provider_id INTEGER PRIMARY KEY,
    hospital_name VARCHAR(150) NOT NULL,
    specialty VARCHAR(100) NOT NULL,
    city VARCHAR(100) NOT NULL,
    state CHAR(2) NOT NULL
);

CREATE TABLE dim_diagnoses (
    diagnosis_code VARCHAR(10) PRIMARY KEY,
    description VARCHAR(255) NOT NULL,
    category VARCHAR(100) NOT NULL
);

CREATE TABLE dim_dates (
    date_id INTEGER PRIMARY KEY,
    full_date DATE NOT NULL UNIQUE,
    year INTEGER NOT NULL,
    quarter INTEGER NOT NULL CHECK (quarter BETWEEN 1 AND 4),
    month INTEGER NOT NULL CHECK (month BETWEEN 1 AND 12),
    month_name VARCHAR(15) NOT NULL,
    day_of_week VARCHAR(15) NOT NULL,
    is_weekend BOOLEAN NOT NULL
);

-- 2. Fact Table
CREATE TABLE fact_claims (
    claim_id INTEGER PRIMARY KEY,
    patient_id INTEGER NOT NULL REFERENCES dim_patients(patient_id),
    provider_id INTEGER NOT NULL REFERENCES dim_providers(provider_id),
    diagnosis_code VARCHAR(10) NOT NULL REFERENCES dim_diagnoses(diagnosis_code),
    service_date_id INTEGER NOT NULL REFERENCES dim_dates(date_id),
    billed_amount NUMERIC(10, 2) NOT NULL CHECK (billed_amount >= 0),
    paid_amount NUMERIC(10, 2) NOT NULL CHECK (paid_amount >= 0),
    claim_status VARCHAR(20) NOT NULL CHECK (claim_status IN ('APPROVED', 'DENIED', 'PENDING')),
    CONSTRAINT chk_paid_lte_billed CHECK (paid_amount <= billed_amount)
);