# Cal-ITP Snowflake dbt Project

A complete, production-ready dbt project for the California Integrated Transit Planning (Cal-ITP) Snowflake data warehouse. This project implements a comprehensive multi-source data integration pipeline with support for GTFS schedule and realtime data, payment systems, benefits programs, and transit agency metadata.

## Project Overview

**Project Name**: calitp
**Version**: 1.0.0
**dbt Version**: 1.5+
**Snowflake Dialect**: Native

### Key Features

- Multi-layer architecture: Staging → Intermediate → Marts → Analytics
- 7 source systems with freshness monitoring
- 50+ production models with comprehensive testing
- Incremental processing with Snowflake Streams
- SCD Type 2 snapshots for dimensional changes
- Geographic/spatial data support (ST_POINT, GEOGRAPHY types)
- Comprehensive data quality tests
- Custom Snowflake-optimized macros

## Directory Structure

```
.
├── dbt_project.yml              # Project configuration
├── profiles.yml                 # Snowflake connection profiles
├── packages.yml                 # dbt package dependencies
├── models/
│   ├── sources/                 # 7 source definition files
│   ├── staging/                 # 32 staging models (views)
│   │   ├── gtfs_schedule/       # GTFS schedule staging (7 models)
│   │   ├── gtfs_rt/             # GTFS realtime staging (3 models)
│   │   ├── payments/            # Payment system staging (4 models)
│   │   ├── airtable/            # Airtable metadata staging (4 models)
│   │   ├── transit_database/    # NTD data staging (2 models)
│   │   ├── elavon/              # Elavon processor staging (1 model)
│   │   └── benefits/            # Benefits program staging (1 model)
│   ├── intermediate/            # 8 ephemeral models (CTEs)
│   │   ├── gtfs/                # GTFS transformations (4 models)
│   │   ├── payments/            # Payment logic (2 models)
│   │   └── airtable/            # Metadata enrichment (1 model)
│   ├── marts/                   # 50+ fact/dimension tables
│   │   ├── mart_gtfs/           # GTFS dimensions & facts (11 models)
│   │   ├── mart_gtfs_rt/        # GTFS-RT facts (4 models)
│   │   ├── mart_payments/       # Payment analytics (7 models)
│   │   ├── mart_airtable/       # Metadata facts (5 models)
│   │   ├── mart_transit_database/ # NTD facts (3 models)
│   │   └── mart_shared/         # Shared dimensions (2 models)
│   └── analytics/               # 3 analytics views
├── snapshots/                   # 2 SCD Type 2 snapshots
├── seeds/                       # 2 reference data files
├── macros/                      # 4 custom macros
└── tests/
    ├── generic/                 # 1 generic test
    └── singular/                # 2 singular tests
```

## Models Summary

### Source Definitions (7)

1. **src_gtfs_schedule.yml** - GTFS schedule data (routes, stops, trips, etc.)
2. **src_gtfs_rt.yml** - GTFS realtime (vehicle positions, trip updates, alerts)
3. **src_airtable.yml** - Organization & dataset metadata
4. **src_payments.yml** - Payment transactions and settlements
5. **src_transit_database.yml** - NTD annual performance data
6. **src_elavon.yml** - Elavon payment processor data
7. **src_benefits.yml** - Transit benefits program data

### Staging Models (32 Views)

Clean, consistent data layer with type casting, null handling, and simple transformations.

**GTFS Schedule (7 models)**
- stg_gtfs_schedule__routes
- stg_gtfs_schedule__stops (with ST_POINT geography)
- stg_gtfs_schedule__trips
- stg_gtfs_schedule__stop_times (largest staging model)
- stg_gtfs_schedule__agency
- stg_gtfs_schedule__calendar
- stg_gtfs_schedule__shapes

**GTFS Realtime (3 models)**
- stg_gtfs_rt__vehicle_positions (with GEOGRAPHY)
- stg_gtfs_rt__trip_updates
- stg_gtfs_rt__service_alerts

**Payments (4 models)**
- stg_payments__rides
- stg_payments__authorizations
- stg_payments__settlements
- stg_payments__participants

**Airtable (4 models)**
- stg_airtable__organizations
- stg_airtable__gtfs_datasets
- stg_airtable__services
- stg_airtable__transit_data_quality_issues

**Transit Database (2 models)**
- stg_transit_database__ntd_annual
- stg_transit_database__ntd_agencies

**Elavon (1 model)**
- stg_elavon__transactions

**Benefits (1 model)**
- stg_benefits__enrollments

### Intermediate Models (8 Ephemeral)

Business logic layer with complex transformations, CTEs, and enrichment.

**GTFS (4 models)**
- int_gtfs__active_feeds - Filters active feeds (30-day window)
- int_gtfs__enriched_routes - Routes with agency and type info
- int_gtfs__trip_stop_sequences - Trips with ordered stops
- int_gtfs__daily_service_windows - Calendar-based service patterns

**Payments (2 models)**
- int_payments__valid_transactions - Rides matched with authorizations
- int_payments__fare_capping - Daily and weekly fare cap calculations

**Airtable (1 model)**
- int_airtable__enriched_datasets - Datasets with organization and service counts

### Mart Models (50+ Tables)

Optimized dimensional and fact tables with clustering, surrogate keys, and aggregations.

**GTFS Mart (11 models)**
- Dimensions: dim_routes, dim_stops, dim_trips, dim_agencies, dim_calendar, dim_shapes, dim_gtfs_datasets, dim_feed_info
- Facts: fct_schedule_stop_times (incremental), fct_daily_feed_files, fct_route_daily_summary
- Clustering: feed_key, agency_id

**GTFS-RT Mart (4 models)**
- Facts: fct_vehicle_positions (incremental with Stream), fct_trip_updates (incremental), fct_service_alerts
- Aggregations: fct_schedule_adherence
- Clustering: service_date, feed_key

**Payments Mart (7 models)**
- Dimensions: dim_participants, dim_devices, dim_merchants
- Facts: fct_payments_rides_v2 (incremental), fct_payments_authorizations (incremental), fct_payments_settlements
- Aggregations: fct_payments_daily_summary
- Clustering: service_date, participant_id

**Airtable Mart (5 models)**
- Dimensions: dim_organizations (SCD Type 2), dim_services, dim_gtfs_datasets_airtable
- Facts: fct_transit_data_quality_issues, fct_issue_resolution_timeline
- Clustering: organization_id, reported_date

**Transit Database Mart (3 models)**
- Dimensions: dim_ntd_agencies, dim_ntd_modes
- Facts: fct_ntd_annual_data with derived metrics (cost per passenger, etc.)
- Clustering: agency_id, report_year

**Shared Mart (2 models)**
- dim_dates - Comprehensive date dimension with fiscal calendars (2020-2030)
- dim_geography - California counties, MPOs, RTPAs

### Analytics Views (3)

Tableau/BI-optimized semantic layer views for external consumption.

- vw_daily_ridership_summary - Daily rides, revenue, and participation
- vw_payment_analytics - Payment transactions and settlement reconciliation
- vw_data_quality_dashboard - Issue tracking, feed health status

### Snapshots (2)

Slowly Changing Dimension Type 2 tracking of metadata changes.

- scd_organizations - Organization changes over time
- scd_gtfs_datasets - Dataset status and configuration changes

### Seeds (2)

Reference data files.

- gtfs_route_types.csv - GTFS route type codes and descriptions (10 types)
- california_holidays.csv - California holidays 2024-2025

## Configuration

### dbt_project.yml Highlights

```yaml
name: 'calitp'
version: '1.0.0'
profile: 'calitp_snowflake'

vars:
  incremental_lookback_days: 3
  timezone: 'America/Los_Angeles'

models:
  staging:
    +materialized: view
    +schema: staging

  intermediate:
    +materialized: ephemeral

  marts:
    +materialized: table
    +cluster_by: [feed_key, date_column]

  analytics:
    +materialized: view
    +schema: analytics
```

### profiles.yml Setup

Three Snowflake target profiles with environment variable support:

- **prod**: CALITP_PROD database, TRANSFORM_WH warehouse, 16 threads
- **dev**: CALITP_DEV database, TRANSFORM_DEV_WH warehouse, 8 threads
- **staging**: CALITP_STAGING database, TRANSFORM_WH warehouse, 12 threads

All credentials via environment variables:
- SNOWFLAKE_ACCOUNT
- SNOWFLAKE_USER
- SNOWFLAKE_PASSWORD

### packages.yml Dependencies

```yaml
- dbt-labs/dbt_utils (1.1.1)
- dbt-labs/dbt_date (1.0.4)
- calogica/dbt_expectations (0.8.0)
- sfc-gh-bnicholas/dbt_snowflake_utils (0.2.3)
```

## Key Features

### Source Freshness Monitoring

- GTFS Schedule: Warn 24h, Error 48h
- GTFS Realtime: Warn 15min, Error 1h
- Other sources: Warn 24h, Error 48h

### Incremental Processing

- fct_schedule_stop_times: 3-day lookback window
- fct_vehicle_positions: Snowflake Stream-based
- fct_trip_updates: Snowflake Stream-based
- fct_payments_rides_v2: Event-based incremental
- fct_payments_authorizations: Time-based incremental

### Geographic Support

Models include Snowflake GEOGRAPHY types:
- dim_stops.stop_geography
- fct_vehicle_positions.vehicle_geography
- ST_POINT creation from lat/lon coordinates

### Testing

- 50+ column-level tests (not_null, unique, accepted_values)
- 3 relationship tests between key dimensions
- 3 custom tests:
  - test_feed_freshness: Validates feed data currency
  - assert_no_orphaned_trips: Ensures referential integrity
  - assert_payment_reconciliation: Reconciles rides vs settlements

### Custom Macros

1. **generate_surrogate_key** - Snowflake MD5-based surrogate key generation
2. **incremental_stream_filter** - Snowflake Stream pattern for incremental processing
3. **grant_select_on_schema** - Role-based access control post-hook
4. **test_freshness_hours** - Custom freshness test macro

## Running the Project

### Prerequisites

```bash
# Install dbt
pip install dbt-snowflake

# Install dependencies
dbt deps
```

### Load Reference Data

```bash
# Load seeds (route types, holidays)
dbt seed
```

### Build Full Project

```bash
# Full refresh (development)
dbt run

# Production run with tests
dbt run --select tag:marts
dbt test
```

### Incremental Runs

```bash
# Incremental run (respects 3-day lookback)
dbt run --models tag:incremental
```

### Snapshots

```bash
# Execute snapshots for SCD tracking
dbt snapshot
```

### Generate Documentation

```bash
dbt docs generate
dbt docs serve
```

## Data Dictionary

### Key Dimensions

**dim_routes**
- route_key (surrogate), feed_key, route_id, agency_id
- route_short_name, route_long_name, route_type, route_type_description
- Clustered by: feed_key, agency_id

**dim_stops**
- stop_key (surrogate), feed_key, stop_id
- stop_name, stop_lat, stop_lon, stop_geography (GEOGRAPHY type)
- Clustered by: feed_key

**dim_dates**
- date_key (surrogate), date_day, year, month, quarter, week_of_year
- day_name, day_of_week, is_weekend, is_holiday
- fiscal_year, fiscal_quarter_calendar
- first/last_day_of_month, first/last_day_of_week, first_day_of_quarter

**dim_participants**
- participant_key, participant_id, participant_type, status
- enrollment_date, days_enrolled, income_level

### Key Facts

**fct_schedule_stop_times** (INCREMENTAL)
- stop_time_key, feed_key, trip_id, route_id, service_id
- stop_id, stop_sequence, arrival_time, departure_time
- shape_dist_traveled, service_date
- Clustered by: service_date, feed_key

**fct_payments_rides_v2** (INCREMENTAL)
- ride_key, ride_id, participant_id, service_date
- boarding_time, fare_amount, subsidy_amount, total_ride_cost
- ride_status (VALID, UNAUTHORIZED, INCOMPLETE)
- Clustered by: service_date, participant_id

**fct_vehicle_positions** (INCREMENTAL)
- vehicle_position_key, feed_key, vehicle_id, trip_id, route_id
- latitude, longitude, vehicle_geography (GEOGRAPHY), bearing, speed
- occupancy_status, occupancy_percentage, service_date
- Clustered by: service_date, feed_key

**fct_transit_data_quality_issues**
- issue_key, issue_id, organization_id
- issue_type, severity, status, severity_rank
- reported_date, resolved_date, days_to_resolution
- Clustered by: reported_date, severity

## Deployment

### Development Workflow

1. Create feature branch
2. Modify models/tests locally
3. Run `dbt run` and `dbt test` in dev environment
4. Commit and create PR
5. Approve and merge to main

### Production Deployment

1. Merge to main branch
2. Run CI/CD pipeline
3. Execute `dbt run --profiles-dir profiles/` with prod target
4. Verify data quality tests pass
5. Monitor performance metrics

### Monitoring & Alerts

- Snowflake query performance monitoring
- dbt test failure alerts
- Source freshness warnings
- Data quality dashboard (vw_data_quality_dashboard)

## Best Practices

- All models use surrogate keys for joins and relationships
- Incremental models use unique_id for merge-based upserts
- Clustering keys chosen for common filter/join patterns
- Comments and descriptions on all public models
- Test coverage minimum 80% of columns
- NULL handling explicit with coalesce()
- Timestamps always TIMESTAMP_NTZ for consistency
- Geographic data cast to GEOGRAPHY type for spatial queries
- Tags used for selective model execution (staging, marts, incremental)

## Troubleshooting

### Common Issues

**Freshness Check Failures**
- Check source system data pipelines
- Verify network connectivity to source systems
- Review dbt logs: `dbt source freshness --show-errors`

**Incremental Run Issues**
- Clear incremental state: `dbt run --full-refresh --models tag:incremental`
- Check for duplicate unique_id values
- Verify Snowflake Stream existence and retention

**Test Failures**
- Review specific test SQL: `dbt show --models <model_name>`
- Check source data quality
- Adjust test expectations if business rules changed

## Support & Maintenance

- Model owner: Data Engineering Team
- Last updated: February 2026
- dbt version requirement: 1.5+
- Snowflake edition: Business Critical or Enterprise

## Additional Resources

- [dbt Documentation](https://docs.getdbt.com)
- [Snowflake dbt Adapter](https://docs.getdbt.com/reference/warehouse-setups/snowflake-setup)
- [Cal-ITP Documentation](https://dot.ca.gov/transit)
- [GTFS Specification](https://gtfs.org)
