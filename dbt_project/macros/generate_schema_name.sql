-- Macro: generate_schema_name
-- Controls how dbt resolves schema names per environment.
--
-- In dev:  dbt_alice_staging, dbt_alice_marts  (personal sandbox)
-- In prod: staging, marts                       (shared production schemas)
--
-- Without this macro, dbt would name schemas like "dbt_alice_dbt_alice_staging"
-- which is ugly. This macro gives clean names in both environments.

{% macro generate_schema_name(custom_schema_name, node) -%}

    {%- set default_schema = target.schema -%}

    {%- if target.name == 'prod' -%}
        {# In production: use the schema defined in dbt_project.yml directly #}
        {{ custom_schema_name | trim }}

    {%- elif custom_schema_name is not none -%}
        {# In dev: prefix your personal schema to avoid collisions #}
        {{ default_schema }}_{{ custom_schema_name | trim }}

    {%- else -%}
        {{ default_schema }}

    {%- endif -%}

{%- endmacro %}
