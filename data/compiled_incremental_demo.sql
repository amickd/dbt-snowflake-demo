-- compiled_incremental_demo.sql
-- This is what dbt actually sends to Snowflake on an incremental run.
-- Useful to show your audience during the demo — open Snowflake Query History
-- and you'll see exactly this statement (minus the comments).
--
-- dbt compiles is_incremental() → TRUE when the table already exists,
-- which causes the WHERE clause to be injected automatically.

-- ── Run 1: first build (table does not exist yet) ────────────────────────────
-- dbt sends:
CREATE OR REPLACE TABLE ANALYTICS.marts.fct_orders_incremental AS
SELECT
    o.order_id,
    o.order_date,
    o.amount,
    o.status,
    c.customer_id,
    c.customer_name,
    c.country,
    c.segment
FROM ANALYTICS.staging.stg_orders o
LEFT JOIN ANALYTICS.staging.stg_customers c
    ON o.customer_id = c.customer_id;
-- Result: 4 rows inserted (the clean orders from the initial load)


-- ── Run 2: incremental run after new_batch is loaded ────────────────────────
-- dbt sends a MERGE — it does NOT recreate the table:
MERGE INTO ANALYTICS.marts.fct_orders_incremental AS target
USING (
    SELECT
        o.order_id,
        o.order_date,
        o.amount,
        o.status,
        c.customer_id,
        c.customer_name,
        c.country,
        c.segment
    FROM ANALYTICS.staging.stg_orders o
    LEFT JOIN ANALYTICS.staging.stg_customers c
        ON o.customer_id = c.customer_id
    WHERE o.order_date > (              -- <── this is the is_incremental() block
        SELECT MAX(order_date)
        FROM ANALYTICS.marts.fct_orders_incremental
    )
) AS source
ON target.order_id = source.order_id   -- <── this is the unique_key
WHEN MATCHED THEN UPDATE SET           -- handles late-arriving updates
    target.order_date    = source.order_date,
    target.amount        = source.amount,
    target.status        = source.status,
    target.customer_name = source.customer_name,
    target.country       = source.country,
    target.segment       = source.segment
WHEN NOT MATCHED THEN INSERT (         -- handles genuinely new rows
    order_id, order_date, amount, status,
    customer_id, customer_name, country, segment
) VALUES (
    source.order_id, source.order_date, source.amount, source.status,
    source.customer_id, source.customer_name, source.country, source.segment
);
-- Result: 5 rows merged (the 5 new orders only — Snowflake never touched the first 4)


-- ── Force a full rebuild at any time ────────────────────────────────────────
-- If you need to rebuild from scratch (schema change, historical reprocess):
--   dbt run --select fct_orders_incremental --full-refresh
-- dbt drops and recreates the table exactly like Run 1.
