{{ config(
    materialized='table',
    schema='marts_transit_database',
    cluster_by=['agency_id', 'report_year'],
    tags=['marts', 'transit_database'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

with annual_data as (
    select
        ntd_record_id,
        agency_id,
        report_year,
        mode,
        vehicle_revenue_miles,
        vehicle_revenue_hours,
        total_unlinked_passengers,
        operating_expenses,
        capital_expenses
    from {{ ref('stg_transit_database__ntd_annual') }}
)

select
    {{ dbt_utils.generate_surrogate_key(['agency_id', 'report_year', 'mode']) }} as ntd_data_key,
    ntd_record_id,
    agency_id,
    report_year,
    mode,
    vehicle_revenue_miles,
    vehicle_revenue_hours,
    total_unlinked_passengers,
    operating_expenses,
    capital_expenses,
    case
        when vehicle_revenue_hours > 0
        then vehicle_revenue_miles / vehicle_revenue_hours
        else 0
    end as avg_speed_mph,
    case
        when vehicle_revenue_hours > 0
        then total_unlinked_passengers / vehicle_revenue_hours
        else 0
    end as passengers_per_revenue_hour,
    case
        when total_unlinked_passengers > 0
        then operating_expenses / total_unlinked_passengers
        else 0
    end as cost_per_passenger,
    operating_expenses + capital_expenses as total_expenses,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from annual_data
