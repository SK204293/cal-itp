"""Kinesis Streams and Firehose Module"""

resource "aws_kinesis_stream" "main" {
  for_each = var.kinesis_streams

  name             = each.key
  retention_period = each.value.retention
  shard_count      = each.value.shard_count

  tags = merge(
    var.tags,
    {
      Name        = each.key
      Description = each.value.description
    }
  )
}

# Kinesis Firehose for GTFS Realtime Vehicle Positions
resource "aws_kinesis_firehose_delivery_stream" "rt_vehicle_positions" {
  name            = "calitp-gtfs-rt-vehicle-positions-firehose"
  destination     = "extended_s3"
  kinesis_source_configuration {
    kinesis_stream_arn = aws_kinesis_stream.main["calitp-gtfs-rt-vehicle-positions"].arn
    role_arn          = var.firehose_role_arn
  }

  extended_s3_configuration {
    role_arn   = var.firehose_role_arn
    bucket_arn = "arn:aws:s3:::calitp-data-raw"
    prefix     = "gtfs/realtime/vehicle-positions/year=!{timestamp:yyyy}/month=!{timestamp:MM}/day=!{timestamp:dd}/hour=!{timestamp:HH}/"
    error_output_prefix = "gtfs/realtime/vehicle-positions-errors/year=!{timestamp:yyyy}/month=!{timestamp:MM}/day=!{timestamp:dd}/!{firehose:error-output-type}"

    buffer_size     = 128
    buffer_interval = 300

    cloudwatch_logging_options {
      enabled         = true
      log_group_name  = aws_cloudwatch_log_group.firehose_logs.name
      log_stream_name = "vehicle-positions"
    }

    data_format_conversion_configuration {
      enabled = true

      schema_configuration {
        database_name = "calitp_raw"
        table_name    = "gtfs_rt_vehicle_positions"
        region        = data.aws_region.current.name
        version       = "1.0"
        role_arn      = var.firehose_role_arn
      }

      input_format_configuration {
        deserializer {
          open_x_ser_de {}
        }
      }

      output_format_configuration {
        serializer {
          parquet_ser_de {}
        }
      }
    }
  }

  tags = var.tags
}

# Kinesis Firehose for GTFS Realtime Trip Updates
resource "aws_kinesis_firehose_delivery_stream" "rt_trip_updates" {
  name            = "calitp-gtfs-rt-trip-updates-firehose"
  destination     = "extended_s3"
  kinesis_source_configuration {
    kinesis_stream_arn = aws_kinesis_stream.main["calitp-gtfs-rt-trip-updates"].arn
    role_arn          = var.firehose_role_arn
  }

  extended_s3_configuration {
    role_arn   = var.firehose_role_arn
    bucket_arn = "arn:aws:s3:::calitp-data-raw"
    prefix     = "gtfs/realtime/trip-updates/year=!{timestamp:yyyy}/month=!{timestamp:MM}/day=!{timestamp:dd}/hour=!{timestamp:HH}/"
    error_output_prefix = "gtfs/realtime/trip-updates-errors/year=!{timestamp:yyyy}/month=!{timestamp:MM}/day=!{timestamp:dd}/!{firehose:error-output-type}"

    buffer_size     = 128
    buffer_interval = 300

    cloudwatch_logging_options {
      enabled         = true
      log_group_name  = aws_cloudwatch_log_group.firehose_logs.name
      log_stream_name = "trip-updates"
    }

    data_format_conversion_configuration {
      enabled = true

      schema_configuration {
        database_name = "calitp_raw"
        table_name    = "gtfs_rt_trip_updates"
        region        = data.aws_region.current.name
        version       = "1.0"
        role_arn      = var.firehose_role_arn
      }

      input_format_configuration {
        deserializer {
          open_x_ser_de {}
        }
      }

      output_format_configuration {
        serializer {
          parquet_ser_de {}
        }
      }
    }
  }

  tags = var.tags
}

resource "aws_cloudwatch_log_group" "firehose_logs" {
  name              = "/aws/kinesisfirehose/calitp-gtfs-rt"
  retention_in_days = 7

  tags = var.tags
}

data "aws_region" "current" {}
