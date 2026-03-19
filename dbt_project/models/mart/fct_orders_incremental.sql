-- Mart model: fct_orders_incremental
-- Incremental materialisation — only processes rows newer than the latest
-- order_date already in the table. On the very first run it behaves exactly
-- like a full table build; on every subsequent run it only touches new rows.
--
-- Why this matters for Snowflake:
--   Full rebuild on fct_orders scans ALL raw rows every run.
--   At 10M rows that might take 2 min and cost $X per run.
--   With incremental, a nightly load that adds 5,000 new rows takes ~2 seconds.
--
-- Depends on:
--   {{ ref('stg_orders') }}
--   {{ ref('stg_customers') }}

{{
    config(
        materialized='incremental',
        unique_key='order_id',
        on_schema_change='sync_all_columns'
    )
}}

with new_orders as (

    select
        o.order_id,
        o.order_date,
        o.amount,
        o.status,
        c.customer_id,
        c.customer_name,
        c.country,
        c.segment

    from {{ ref('stg_orders') }} o
    left join {{ ref('stg_customers') }} c
        on o.customer_id = c.customer_id

    {% if is_incremental() %}
    -- This block is only injected on runs AFTER the first build.
    -- dbt replaces is_incremental() with TRUE when the target table exists,
    -- FALSE on a full-refresh. The filter limits Snowflake to scanning only
    -- rows newer than what we already have — the whole point of incremental.
    where o.order_date > (
        select max(order_date) from {{ this }}
    )
    {% endif %}

)

select * from new_orders
