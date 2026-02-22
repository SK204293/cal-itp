{{ config(
    materialized='table',
    schema='marts_shared',
    tags=['marts', 'shared'],
    post_hook="{{ grant_select_on_schema(database=this.database, schema=this.schema) }}"
) }}

with date_spine as (
    {{ dbt_date.date_spine(
        datepart="day",
        start_date="to_date('2020-01-01')",
        end_date="to_date('2030-12-31')"
    ) }}
),

holidays as (
    select holiday_date
    from {{ ref('california_holidays') }}
)

select
    {{ dbt_utils.generate_surrogate_key(['date_day']) }} as date_key,
    date_day,
    extract(year from date_day) as year,
    extract(quarter from date_day) as quarter,
    extract(month from date_day) as month,
    extract(week from date_day) as week_of_year,
    extract(dayofweek from date_day) as day_of_week,
    dayname(date_day) as day_name,
    extract(day from date_day) as day_of_month,
    extract(dayofyear from date_day) as day_of_year,
    to_char(date_day, 'MMMM') as month_name,
    to_char(date_day, 'Mon') as month_short_name,
    case
        when extract(dayofweek from date_day) in (7, 1) then 1
        else 0
    end as is_weekend,
    case
        when h.holiday_date is not null then 1
        else 0
    end as is_holiday,
    case
        when extract(month from date_day) in (1, 2, 3) then 1
        when extract(month from date_day) in (4, 5, 6) then 2
        when extract(month from date_day) in (7, 8, 9) then 3
        else 4
    end as fiscal_quarter_calendar,
    case
        when extract(month from date_day) >= 7 then extract(year from date_day) + 1
        else extract(year from date_day)
    end as fiscal_year,
    date_trunc('month', date_day) as first_day_of_month,
    last_day(date_day) as last_day_of_month,
    date_trunc('week', date_day) as first_day_of_week,
    dateadd(day, 6, date_trunc('week', date_day)) as last_day_of_week,
    date_trunc('quarter', date_day) as first_day_of_quarter,
    current_timestamp() as dbt_inserted_at,
    current_timestamp() as dbt_updated_at
from date_spine
left join holidays h on date_spine.date_day = h.holiday_date
where date_day <= current_date() + 365
