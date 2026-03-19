-- load_new_batch.sql
-- Run this in Snowflake to simulate a second batch of orders arriving in the
-- RAW layer — as if your ingestion tool (Fivetran, Airbyte, etc.) dropped
-- new rows overnight.
--
-- After running this script, execute:
--   dbt run --select fct_orders_incremental
--
-- Watch the query history: Snowflake only scans rows where
-- order_date > '2024-01-14' (the previous max). All earlier rows are skipped.
-- Compare that to fct_orders (full table), which rescans everything.

USE DATABASE RAW;
USE SCHEMA PUBLIC;

-- Append the new batch — do NOT truncate, existing rows must stay
INSERT INTO orders (ORD_ID, CUST_ID, ORD_DT, AMT, STS)
VALUES
    (1006, 'C01', '2024-02-01', 310.00,  'placed'),
    (1007, 'C03', '2024-02-02',  75.00,  'shipped'),
    (1008, 'C02', '2024-02-03', 430.50,  'placed'),
    (1009, 'C04', '2024-02-04',  92.00,  'delivered'),
    (1010, 'C01', '2024-02-05', 180.00,  'shipped');

-- Verify: you should now see 11 rows (6 original + 5 new)
SELECT count(*) AS total_raw_rows FROM orders;

-- Show the new rows only
SELECT * FROM orders WHERE ORD_DT >= '2024-02-01' ORDER BY ORD_DT;
