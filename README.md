# Hevo Data Interview Project

End-to-end data pipeline: PostgreSQL → Hevo → Snowflake → dbt

## Architecture

```
PostgreSQL (Docker)  →  Hevo Pipeline  →  Snowflake  →  dbt  →  customers table
[Source DB]            [Logical Replication CDC]  [Warehouse]  [Transform]
```

## Prerequisites

- Docker Desktop
- Python 3.9+
- A Snowflake account
- A Hevo account (via Snowflake Partner Connect)
- ngrok (for exposing local PostgreSQL to Hevo cloud)

## Setup Instructions

### 1. Clone the Repository

```bash
git clone <repo-url>
cd hevo_project
```

### 2. Set Up Python Environment

```bash
python3 -m venv hevo_venv
source hevo_venv/bin/activate
pip install dbt-snowflake
```

### 3. Configure Environment Variables

Create a `.env` file in the project root (never commit this file):

```bash
DBT_SNOWFLAKE_ACCOUNT=<your_snowflake_account_locator>
DBT_SNOWFLAKE_USER=<your_snowflake_username>
DBT_SNOWFLAKE_PASSWORD=<your_snowflake_password>
DBT_SNOWFLAKE_ROLE=<your_role>
DBT_SNOWFLAKE_DATABASE=<your_database>
DBT_SNOWFLAKE_WAREHOUSE=<your_warehouse>
DBT_SNOWFLAKE_SCHEMA=PUBLIC
```

### 4. Set Up PostgreSQL via Docker

```bash
docker run -d \
  --name hevo_postgres \
  -e POSTGRES_USER=hevouser \
  -e POSTGRES_PASSWORD=hevopassword \
  -e POSTGRES_DB=hevo_db \
  -p 5432:5432 \
  postgres:14 \
  -c wal_level=logical \
  -c max_replication_slots=5 \
  -c max_wal_senders=5
```

Load source data:

```bash
docker cp raw_customers.csv hevo_postgres:/tmp/raw_customers.csv
docker cp raw_orders.csv hevo_postgres:/tmp/raw_orders.csv
docker cp raw_payments.csv hevo_postgres:/tmp/raw_payments.csv
docker cp setup/create_tables.sql hevo_postgres:/tmp/create_tables.sql
docker exec -it hevo_postgres psql -U hevouser -d hevo_db -f /tmp/create_tables.sql
```

### 5. Expose PostgreSQL via ngrok

```bash
ngrok tcp 5432
```

Use the forwarding URL as the host in the Hevo pipeline configuration.

### 6. Hevo Pipeline

- Sign up via Snowflake Partner Connect
- Create a pipeline: PostgreSQL (Logical Replication) → Snowflake
- Source: ngrok URL, database `hevo_db`, user `hevouser`
- Destination: Snowflake `PC_HEVODATA_DB`, schema `PUBLIC`

### 7. Run dbt

```bash
# Load environment variables
set -a && source .env && set +a

# Verify connection
dbt debug

# Build all models
dbt run

# Run all tests
dbt test

# Build and test in one command
dbt run && dbt test
```

## dbt Project Structure

```
models/
├── staging/
│   ├── stg_customers.sql   # Cleans raw_customers
│   ├── stg_orders.sql      # Cleans raw_orders
│   ├── stg_payments.sql    # Cleans raw_payments (cents → dollars)
│   └── schema.yml          # Source definitions + tests
└── marts/
    ├── customers.sql        # Final materialized table
    └── schema.yml           # Tests + documentation
```

## Final Output

The `customers` table in Snowflake contains:

| Column | Description |
|--------|-------------|
| customer_id | Primary key |
| first_name | Customer first name |
| last_name | Customer last name |
| first_order | Date of first order |
| most_recent_order | Date of most recent order |
| number_of_orders | Total orders placed |
| customer_lifetime_value | Sum of all payments (in dollars) |

## Test Results

```
dbt run  → PASS=4  ERROR=0
dbt test → PASS=15 ERROR=0
```

## Security

- No credentials are hardcoded in any file
- All sensitive values are read from environment variables via `env_var()`
- `.env` file is excluded from version control via `.gitignore`

## Notes on Local Development

The Hevo pipeline uses Logical Replication (CDC) mode. Since PostgreSQL runs locally in Docker, ngrok is used to expose port 5432 to Hevo's cloud infrastructure. In production environments with a stable public IP, ngrok is not required.
