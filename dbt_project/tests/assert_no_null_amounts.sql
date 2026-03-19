-- Singular test: assert_no_null_amounts
-- A custom test (as opposed to a schema.yml generic test).
-- dbt runs this SQL and expects it to return 0 rows.
-- Any rows returned = test failure.
--
-- This catches orders where amount is null AND status is 'delivered'
-- (a null amount on a delivered order is always a data pipeline bug).

select
    order_id,
    status,
    amount
from {{ ref('fct_orders') }}
where amount is null
  and status = 'delivered'
