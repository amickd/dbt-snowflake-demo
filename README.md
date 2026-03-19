# dbt + Snowflake Demo Project

A real dbt project wired to Snowflake, built for learning sessions and demos.

## Project structure

```
dbt_snowflake_demo/
├── data/
│   ├── raw_orders.csv                    # Initial batch — Jan 2024 orders
│   ├── raw_customers.csv                 # Customer master data
│   ├── raw_orders_new_batch.csv          # Second batch — Feb 2024 orders (incremental demo)
│   ├── load_new_batch.sql                # Run in Snowflake to simulate overnight ingestion
│   └── compiled_incremental_demo.sql     # What dbt actually sends to Snowflake — for transparency
├── dbt_project/
│   ├── dbt_project.yml                   # Project config — materialisation defaults per layer
│   ├── profiles.yml                      # Snowflake connection (dev + prod targets)
│   ├── models/
│   │   ├── staging/
│   │   │   ├── stg_orders.sql            # Cleans raw orders: dedup, filter, rename cols
│   │   │   ├── stg_customers.sql         # Renames customer columns
│   │   │   └── schema.yml                # Source declarations + tests + column docs
│   │   └── mart/
│   │       ├── fct_orders.sql            # Full-rebuild fact table (view of all orders)
│   │       ├── fct_orders_incremental.sql # Incremental fact table — only processes new rows
│   │       └── schema.yml                # Tests + column docs for both mart models
│   ├── tests/
│   │   └── assert_no_null_amounts.sql    # Custom singular test
│   └── macros/
│       └── generate_schema_name.sql      # Dev/prod schema isolation macro
├── docs/
│   └── talking_points.md                 # Presenter script for the session
├── .env.example
├── requirements.txt
└── README.md
```

## Quick start

### 1. Install dbt

```bash
pip install -r requirements.txt
```

### 2. Configure credentials

```bash
cp .env.example .env
```

Edit `dbt_project/profiles.yml` with your Snowflake `account`, `user`, `role`, `database`, and `warehouse`.

### 3. Load sample data into Snowflake

Upload `data/raw_orders.csv` and `data/raw_customers.csv` into `RAW.PUBLIC` in Snowflake.

### 4. Run the project

```bash
cd dbt_project

dbt debug                    # verify connection
dbt run                      # build all models
dbt test                     # run all tests
dbt build                    # run + test in one step
dbt docs generate            # build the lineage graph
dbt docs serve               # open lineage graph in browser
```

## Incremental model demo

`fct_orders_incremental` demonstrates how dbt handles large fact tables efficiently.

```bash
# 1. First run — full build (CREATE TABLE AS SELECT, all rows)
dbt run --select fct_orders_incremental

# 2. Simulate new data arriving — paste load_new_batch.sql into a Snowflake worksheet
#    This appends 5 new February orders to RAW.PUBLIC.orders

# 3. Incremental run — only the 5 new rows are processed (MERGE, not full rebuild)
dbt run --select fct_orders_incremental

# 4. Force a full rebuild at any time (e.g. after a schema change)
dbt run --select fct_orders_incremental --full-refresh
```

Open `data/compiled_incremental_demo.sql` to see exactly what SQL dbt sends to Snowflake on each run type.

## Key concepts illustrated

| Concept | Where to find it |
|---|---|
| `source()` — raw table tracking | `models/staging/schema.yml` |
| `ref()` — dependency graph | `models/mart/fct_orders.sql` |
| `view` materialisation | `models/staging/stg_orders.sql` |
| `table` materialisation | `models/mart/fct_orders.sql` |
| `incremental` + `is_incremental()` | `models/mart/fct_orders_incremental.sql` |
| `unique_key` for MERGE | `models/mart/fct_orders_incremental.sql` |
| Schema tests (YAML) | `models/staging/schema.yml` |
| Singular test (SQL) | `tests/assert_no_null_amounts.sql` |
| Dev/prod schema isolation | `macros/generate_schema_name.sql` |

## Demo flow

See `docs/talking_points.md` for the full 45–60 min presenter script.

| Step | What to show |
|------|-------------|
| 1. Raw data | Open `data/raw_orders.csv` — messy cols, duplicates, nulls |
| 2. Models | Walk `stg_orders.sql` → `fct_orders.sql`, point out `ref()` |
| 3. `dbt run` | Staging first, mart second — show Snowflake Query History |
| 4. `dbt test` | All green — explain compiled test SQL |
| 5. Break it | Insert duplicate row, watch `unique` test fail |
| 6. Incremental | Load new batch, show MERGE vs full rebuild in Query History |
| 7. Lineage | `dbt docs serve` — DAG in the browser |
