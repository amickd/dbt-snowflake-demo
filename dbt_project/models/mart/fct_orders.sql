-- Mart model: fct_orders
-- Business-facing fact table. Joins cleaned orders with customer attributes.
-- Materialised as a TABLE so BI tools (Tableau, Looker, Sigma) hit
-- pre-computed results rather than re-running the join on every query.
--
-- Depends on:
--   - {{ ref('stg_orders') }}    -- must run first
--   - {{ ref('stg_customers') }} -- must run first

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
