{{ config(
    materialized='table',
    schema='marts_shared',
    tags=['marts', 'shared'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

with counties as (
    select
        county_id,
        county_name,
        fips_code
    from {{ ref('stg_airtable__organizations') }}
    where county is not null
    qualify row_number() over (partition by county order by county_id) = 1
),

mpo_rtpa as (
    select distinct
        region as region_name,
        'REGION' as region_type
    from {{ ref('stg_airtable__organizations') }}
    where region is not null
)

select
    {{ dbt_utils.generate_surrogate_key(['coalesce(c.county_id, m.region_name)']) }} as geography_key,
    coalesce(c.county_id, '') as county_id,
    coalesce(c.county_name, '') as county_name,
    coalesce(c.fips_code, '') as fips_code,
    coalesce(m.region_name, '') as region_name,
    coalesce(m.region_type, '') as region_type,
    'California' as state_name,
    'CA' as state_code,
    'USA' as country_name,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from counties c
full outer join mpo_rtpa m on 1 = 1
