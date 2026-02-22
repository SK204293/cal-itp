output "stream_names" {
  description = "Kinesis stream names"
  value       = { for k, v in aws_kinesis_stream.main : k => v.name }
}

output "stream_arns" {
  description = "Kinesis stream ARNs"
  value       = { for k, v in aws_kinesis_stream.main : k => v.arn }
}

output "firehose_vehicle_positions_name" {
  description = "Firehose delivery stream name for vehicle positions"
  value       = aws_kinesis_firehose_delivery_stream.rt_vehicle_positions.name
}

output "firehose_trip_updates_name" {
  description = "Firehose delivery stream name for trip updates"
  value       = aws_kinesis_firehose_delivery_stream.rt_trip_updates.name
}
