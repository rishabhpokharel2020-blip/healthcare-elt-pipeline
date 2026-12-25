# Healthcare Claims ELT Pipeline & Data Warehouse

End-to-end data engineering and analytics warehouse built on **PostgreSQL 16** (Dockerized with `pgvector`). Modeled using a **Star Schema** for healthcare insurance claims analytics, seeded with 150,000 synthetic claims, and tuned with targeted B-Tree indexing.

## Star Schema Architecture

One row in `fact_claims` represents a single submitted healthcare claim, linked via enforced foreign keys to four dimension tables (`dim_patients`, `dim_providers`, `dim_diagnoses`, and `dim_dates`).

![Healthcare Claims Star Schema](docs/healthcare_star_schema_erd.png)

## Query Performance & Indexing Benchmark

Tested a selective analytical query filtering for `DENIED` claims for a single provider (`provider_id = 42`) in Q4 2026 across **150,000 rows** using `EXPLAIN (ANALYZE, BUFFERS)` before and after adding a composite B-Tree index on `fact_claims (provider_id, claim_status)`.

| Metric | Before Indexing | After Indexing | Improvement |
| :--- | :--- | :--- | :--- |
| **Scan Type (`fact_claims`)** | `Seq Scan` | `Bitmap Index Scan` + `Bitmap Heap Scan` | Index lookup |
| **Rows Discarded by Filter** | `149,900` | `0` (exact 100 matched rows fetched) | Full scan eliminated |
| **Buffers Read (`fact_claims`)** | `1,435` pages | `99` pages (`97 hit, 2 read`) | **93.1% reduction** |
| **Total Query Buffers** | `1,460` pages | `124` pages (`122 hit, 2 read`) | **91.5% reduction** |
| **Execution Time** | `5.985 ms` | `0.244 ms` | **24.5x faster** |

## Project Structure

```text
healthcare-elt-pipeline/
├── docs/
│   ├── star_schema.dbml
│   └── healthcare_star_schema_erd.png
├── sql/
│   ├── 01_create_star_schema.sql      # Star schema DDL with PK/FK and CHECK constraints
│   ├── 02_seed_synthetic_data.sql     # 150,000 synthetic claims + dimension tables
│   └── 03_analytics_and_indexing.sql  # Business KPI queries + EXPLAIN ANALYZE benchmarks
├── docker-compose.yml                 # Local PostgreSQL 16 + pgvector container
└── requirements.txt                   # Python dependencies