-- Staging model: stg_orders
-- Reads from the raw orders source table and applies light cleaning:
--   1. Rename cryptic column names to readable names
--   2. Remove soft-deleted rows (STS = 'deleted')
--   3. Deduplicate on ORD_ID (keep the first occurrence by date)

with source as (

    select * from {{ source('raw', 'orders') }}

),

deduped as (

    select
        *,
        row_number() over (
            partition by ORD_ID
            order by ORD_DT
        ) as _row_num

    from source
    where STS != 'deleted'

)

select
    ORD_ID   as order_id,
    CUST_ID  as customer_id,
    ORD_DT   as order_date,
    AMT      as amount,
    STS      as status

from deduped
where _row_num = 1
