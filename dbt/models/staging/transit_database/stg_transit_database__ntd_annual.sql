{{ config(
    materialized='view',
    tags=['staging', 'transit_database'],
) }}

with raw_ntd as (
    select
        ntd_record_id,
        agency_id,
        report_year::integer as report_year,
        mode,
        vehicle_revenue_miles::decimal(15, 2) as vehicle_revenue_miles,
        vehicle_revenue_hours::decimal(15, 2) as vehicle_revenue_hours,
        total_unlinked_passengers::decimal(15, 2) as total_unlinked_passengers,
        operating_expenses::decimal(15, 2) as operating_expenses,
        capital_expenses::decimal(15, 2) as capital_expenses,
        loaded_at
    from {{ source('transit_database', 'ntd_annual_data') }}
)

select
    ntd_record_id,
    agency_id,
    report_year,
    mode,
    coalesce(vehicle_revenue_miles, 0.00) as vehicle_revenue_miles,
    coalesce(vehicle_revenue_hours, 0.00) as vehicle_revenue_hours,
    coalesce(total_unlinked_passengers, 0.00) as total_unlinked_passengers,
    coalesce(operating_expenses, 0.00) as operating_expenses,
    coalesce(capital_expenses, 0.00) as capital_expenses,
    loaded_at,
    current_timestamp() as dbt_updated_at
from raw_ntd
where ntd_record_id is not null
