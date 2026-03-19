# Presenter talking points
## dbt + Snowflake learning session (45–60 min)

---

### Before you start

- Clone the repo and run `pip install -r requirements.txt`
- Fill in `.env` with your Snowflake credentials and run `dbt debug` to verify
- Load `data/raw_orders.csv` and `data/raw_customers.csv` into `RAW.PUBLIC`
- Have `dbt_project/models/` open in VS Code alongside your terminal

---

### 1. Set the stage (5 min)

**Open:** `data/raw_orders.csv`

Point out the problems:
- Column names like `ORD_ID`, `CUST_ID`, `STS` — cryptic, inconsistent
- Row with `STS = 'deleted'` — a soft delete that should be filtered
- Duplicate row for order 1002 — same order appearing twice
- Null `AMT` on order 1005 — incomplete data from the source system

Ask the audience: *"If your analyst builds a revenue dashboard directly on this table, what goes wrong?"*

Answer: duplicate revenue, deleted orders counted, confusing column names in every downstream query.

**The pitch:** dbt is the layer that fixes this once, centrally, in version-controlled SQL — so every downstream tool sees clean data.

---

### 2. Walk the model files (10 min)

**Open:** `dbt_project/models/staging/stg_orders.sql`

Key things to highlight:
- `{{ source('raw', 'orders') }}` — dbt knows this is a raw table, tracks it in the lineage
- The `ROW_NUMBER()` window function deduplicates in a single SQL pass
- `WHERE STS != 'deleted'` — soft deletes filtered here, once, forever
- Clean column aliases: `ORD_ID as order_id`, etc.

**Open:** `dbt_project/models/mart/fct_orders.sql`

Key things to highlight:
- `{{ ref('stg_orders') }}` and `{{ ref('stg_customers') }}` — these two calls are the entire dependency graph. dbt sees them and knows staging must run before mart.
- No hard-coded schema names — dbt resolves `staging.stg_orders` or `dbt_alice_staging.stg_orders` automatically based on the environment.

**Open:** `dbt_project/models/staging/schema.yml`

Key things to highlight:
- Tests live next to the model, not in a separate QA system
- `unique`, `not_null`, `accepted_values` — four lines of YAML replaces a test suite
- This file also generates the documentation automatically

---

### 3. Run the pipeline (10 min)

```bash
cd dbt_project
dbt run
```

Walk through the terminal output:
- dbt resolves execution order: staging first, then mart
- Each model shows create type (view vs table) and execution time

**Key point:** All this SQL ran inside Snowflake. dbt never moved the data — it just sent SQL. Open **Snowflake → Activity → Query History** and show the exact DDL statements dbt sent.

---

### 4. Run the tests (5 min)

```bash
dbt test
```

All green. Point out that this is what a healthy CI pipeline looks like — these tests run on every pull request before any code merges.

---

### 5. Break it on purpose (5–8 min) ← audience favourite

In Snowflake, manually insert a bad row:

```sql
INSERT INTO RAW.PUBLIC.orders VALUES (1001, 'C99', '2024-01-10', 999.99, 'placed');
```

Then rebuild and test:

```bash
dbt run --select stg_orders+
dbt test
```

Walk through the failures:
- `unique · stg_orders.order_id` — caught the duplicate
- `accepted_values · stg_orders.status` will catch an invalid status if you add one

**Key point:** These tests run in Snowflake as plain SQL — `SELECT ... HAVING count(*) > 1`. If any rows come back, the test fails. No magic.

Ask: *"What would have happened if these tests didn't exist?"* — the duplicate would have doubled revenue in every downstream dashboard.

Clean up: delete the bad row and run `dbt run --select stg_orders+` again.

---

### 6. Incremental models — the cost/performance story (10 min)

This is where dbt goes from "useful" to "essential" at scale.

**Setup:** The initial load has 4 clean orders (January). Now simulate a new batch of data arriving — as if the ingestion tool ran overnight.

**Open:** `data/raw_orders_new_batch.csv` — show the 5 new February orders.

Run the load script in Snowflake:

```sql
-- Paste contents of data/load_new_batch.sql into a Snowflake worksheet
-- This appends 5 new rows to RAW.PUBLIC.orders
```

**Ask the audience:** *"We now have 9 orders in raw. If we run `dbt run`, how much of the data does Snowflake scan to rebuild `fct_orders`?"*

Answer: all 9 rows — it drops and recreates the whole table every time. At 10 million rows that's expensive.

**Open:** `dbt_project/models/mart/fct_orders_incremental.sql`

Point out the two key parts:

1. The `config` block at the top:
   ```sql
   {{ config(materialized='incremental', unique_key='order_id') }}
   ```
   This tells dbt to generate a `MERGE` instead of `CREATE TABLE AS SELECT`.

2. The `is_incremental()` block:
   ```sql
   {% if is_incremental() %}
   where o.order_date > (select max(order_date) from {{ this }})
   {% endif %}
   ```
   On first run, `is_incremental()` is `FALSE` — full build, all rows.
   On every subsequent run, it's `TRUE` — only rows newer than the table's current maximum date are processed.

**Run the first build:**

```bash
dbt run --select fct_orders_incremental
```

In Query History: Snowflake ran `CREATE TABLE AS SELECT` — all 4 January orders.

**Run it again after the new batch:**

```bash
dbt run --select fct_orders_incremental
```

In Query History: Snowflake ran a `MERGE` statement with a `WHERE order_date > '2024-01-14'` filter. Only 5 rows were scanned. The 4 January rows were never touched.

**Open:** `data/compiled_incremental_demo.sql`

Show the compiled SQL side by side — the full build vs the MERGE. This is the moment that lands: the audience can see exactly what Snowflake executed and why it's cheaper.

**Key talking points:**
- At 4 rows the difference is invisible. At 100M rows, a full rebuild might cost $50 and take 10 minutes; the incremental run costs $0.05 and takes 8 seconds.
- `unique_key='order_id'` means late-arriving updates (e.g. a status change on an existing order) are handled as `WHEN MATCHED THEN UPDATE` — they don't create duplicates.
- `--full-refresh` drops and rebuilds from scratch whenever you need it: `dbt run --select fct_orders_incremental --full-refresh`
- The `is_incremental()` block is plain Jinja — you can use any filter logic: by ID range, by updated_at timestamp, by partition key.

**Ask the audience:** *"When would you NOT use incremental?"*

Answer: small tables (under ~1M rows), tables that need historical reprocessing often, or tables where the source doesn't have a reliable timestamp. For those, a full table rebuild is simpler and safer.

---

### 7. Lineage (3 min)

```bash
dbt docs generate
dbt docs serve
```

Point out the DAG and explain selectors:
- `dbt run --select stg_orders+` — run this model and everything downstream
- `dbt run --select +fct_orders` — run everything upstream of the mart
- `fct_orders_incremental` appears as a sibling to `fct_orders` in the graph — both depend on the same staging models

---

### Wrap-up talking points

- Every transformation is a SQL file in Git — reviewable, diffable, rollback-able
- Dev/prod isolation: each developer gets their own Snowflake schema (`dbt_alice_staging`) — they can't break production
- Snowflake virtual warehouses auto-suspend — dbt jobs only cost money while running
- Incremental models are the primary lever for controlling Snowflake costs at scale
- dbt Cloud adds scheduling, CI, hosted docs, and observability on top of this

---

### Common questions

**Q: Does dbt replace our ingestion tool (Fivetran, Airbyte)?**
A: No — dbt only transforms data that's already in Snowflake. Ingestion tools load raw data; dbt cleans and models it.

**Q: What's the difference between dbt Core and dbt Cloud?**
A: Core is open source, runs from your CLI. Cloud adds a hosted scheduler, CI integration, a visual lineage explorer, and team collaboration features.

**Q: Does all SQL run in Snowflake?**
A: Yes — dbt never touches the data itself. It compiles your SQL models into DDL statements and sends them to Snowflake. All compute runs on your Snowflake virtual warehouse.

**Q: What if incremental logic misses some rows — can I reprocess history?**
A: Yes — `dbt run --select fct_orders_incremental --full-refresh` drops the table and rebuilds it completely. You'd typically do this after a schema change or if you discover a bug in the filter logic.

**Q: Can the incremental filter be more complex than a date comparison?**
A: Absolutely — any SQL expression works inside the `is_incremental()` block. Common patterns: filter by `updated_at > (select max(updated_at) from {{ this }})`, or by a partition key, or a combination of both.
