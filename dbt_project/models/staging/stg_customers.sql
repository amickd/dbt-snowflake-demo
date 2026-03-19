-- Staging model: stg_customers
-- Reads from the raw customers table.
-- Renames columns only — this source is already clean.

select
    ID    as customer_id,
    NM    as customer_name,
    CTY   as country,
    SGMT  as segment

from {{ source('raw', 'customers') }}
