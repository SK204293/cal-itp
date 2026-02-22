#!/usr/bin/env python3
"""
GTFS Real-Time Producer

Continuously polls GTFS-RT feeds, parses protobuf messages,
and sends records to Kinesis Data Streams for real-time ingestion.
"""

import logging
import os
import time
import json
import threading
from datetime import datetime
from typing import Any, Dict, List, Optional
import traceback

import boto3
import requests
from google.transit import gtfs_realtime_pb2
from botocore.exceptions import ClientError

# Configure logging
logging.basicConfig(
    level=os.getenv("LOG_LEVEL", "INFO"),
    format="%(asctime)s - %(name)s - %(levelname)s - %(message)s",
)
logger = logging.getLogger(__name__)

# Configuration
KINESIS_STREAM_NAME = os.getenv("KINESIS_STREAM_NAME", "calitp-gtfs-rt")
POLL_INTERVAL = int(os.getenv("POLL_INTERVAL", "20"))
REGION = os.getenv("AWS_REGION", "us-west-2")
HEALTH_CHECK_PORT = int(os.getenv("HEALTH_CHECK_PORT", "8000"))

# Feed configurations - would normally come from Snowflake
GTFS_RT_FEEDS = [
    {
        "feed_key": "ac-transit-rt",
        "feed_url": "https://api.511.org/transit-data/gtfs-realtime/ac-transit",
        "data_types": ["vehicle_positions", "trip_updates"],
    },
    {
        "feed_key": "bart-rt",
        "feed_url": "https://api.511.org/transit-data/gtfs-realtime/bart",
        "data_types": ["vehicle_positions", "trip_updates"],
    },
]


class GTFSRTProducer:
    """Continuously produce GTFS-RT data to Kinesis."""

    def __init__(self):
        """Initialize the GTFS-RT producer."""
        self.kinesis_client = boto3.client("kinesis", region_name=REGION)
        self.session = requests.Session()
        self.stream_name = KINESIS_STREAM_NAME
        self.poll_interval = POLL_INTERVAL
        self.running = True
        self.metrics = {
            "polls": 0,
            "messages_sent": 0,
            "errors": 0,
            "vehicles": 0,
            "updates": 0,
            "alerts": 0,
        }

    def fetch_feed(self, feed_url: str, feed_key: str) -> Optional[bytes]:
        """
        Fetch GTFS-RT protobuf data from URL.

        Args:
            feed_url: URL to fetch from
            feed_key: Feed identifier

        Returns:
            Protobuf bytes, or None if failed
        """
        try:
            logger.debug(f"Fetching GTFS-RT feed: {feed_key}")

            response = self.session.get(feed_url, timeout=30)
            response.raise_for_status()

            logger.debug(f"Received {len(response.content)} bytes for {feed_key}")
            return response.content

        except requests.RequestException as e:
            logger.error(f"Error fetching feed {feed_key}: {e}")
            self.metrics["errors"] += 1
            return None

    def parse_feed(self, data: bytes) -> Optional[gtfs_realtime_pb2.FeedMessage]:
        """
        Parse GTFS-RT protobuf data.

        Args:
            data: Protobuf bytes

        Returns:
            FeedMessage object, or None if failed
        """
        try:
            feed = gtfs_realtime_pb2.FeedMessage()
            feed.ParseFromString(data)
            return feed
        except Exception as e:
            logger.error(f"Error parsing feed: {e}")
            self.metrics["errors"] += 1
            return None

    def extract_vehicle_positions(
        self, feed: gtfs_realtime_pb2.FeedMessage, feed_key: str
    ) -> List[Dict[str, Any]]:
        """
        Extract vehicle positions from feed.

        Args:
            feed: Parsed feed message
            feed_key: Feed identifier

        Returns:
            List of vehicle position records
        """
        records = []

        for entity in feed.entity:
            if entity.HasField("vehicle"):
                vehicle = entity.vehicle
                record = {
                    "feed_key": feed_key,
                    "entity_id": entity.id,
                    "timestamp": feed.header.timestamp,
                    "vehicle_id": vehicle.vehicle.id,
                    "trip_id": vehicle.trip.trip_id if vehicle.HasField("trip") else None,
                    "route_id": vehicle.trip.route_id if vehicle.HasField("trip") else None,
                    "latitude": vehicle.position.latitude if vehicle.HasField("position") else None,
                    "longitude": vehicle.position.longitude if vehicle.HasField("position") else None,
                    "bearing": vehicle.position.bearing if vehicle.HasField("position") else None,
                    "speed": vehicle.position.speed if vehicle.HasField("position") else None,
                    "stop_id": vehicle.stop_id,
                    "current_status": vehicle.current_status.name,
                    "event_time": datetime.fromtimestamp(feed.header.timestamp).isoformat(),
                }
                records.append(record)
                self.metrics["vehicles"] += 1

        return records

    def extract_trip_updates(
        self, feed: gtfs_realtime_pb2.FeedMessage, feed_key: str
    ) -> List[Dict[str, Any]]:
        """
        Extract trip updates from feed.

        Args:
            feed: Parsed feed message
            feed_key: Feed identifier

        Returns:
            List of trip update records
        """
        records = []

        for entity in feed.entity:
            if entity.HasField("trip_update"):
                update = entity.trip_update
                record = {
                    "feed_key": feed_key,
                    "entity_id": entity.id,
                    "timestamp": feed.header.timestamp,
                    "trip_id": update.trip.trip_id,
                    "route_id": update.trip.route_id if update.trip.HasField("route_id") else None,
                    "schedule_relationship": update.trip.schedule_relationship.name,
                    "vehicle_id": update.vehicle.id if update.HasField("vehicle") else None,
                    "delay": update.delay if update.HasField("delay") else None,
                    "event_time": datetime.fromtimestamp(feed.header.timestamp).isoformat(),
                }

                # Include stop updates as JSON
                if update.stop_time_update:
                    stop_updates = []
                    for stop_update in update.stop_time_update:
                        stop_rec = {
                            "stop_id": stop_update.stop_id,
                            "stop_sequence": stop_update.stop_sequence,
                        }
                        if stop_update.HasField("arrival"):
                            stop_rec["arrival_delay"] = stop_update.arrival.delay
                            stop_rec["arrival_time"] = stop_update.arrival.time
                        if stop_update.HasField("departure"):
                            stop_rec["departure_delay"] = stop_update.departure.delay
                            stop_rec["departure_time"] = stop_update.departure.time
                        stop_updates.append(stop_rec)

                    record["stop_time_updates"] = json.dumps(stop_updates)

                records.append(record)
                self.metrics["updates"] += 1

        return records

    def extract_alerts(
        self, feed: gtfs_realtime_pb2.FeedMessage, feed_key: str
    ) -> List[Dict[str, Any]]:
        """
        Extract service alerts from feed.

        Args:
            feed: Parsed feed message
            feed_key: Feed identifier

        Returns:
            List of alert records
        """
        records = []

        for entity in feed.entity:
            if entity.HasField("alert"):
                alert = entity.alert
                record = {
                    "feed_key": feed_key,
                    "entity_id": entity.id,
                    "timestamp": feed.header.timestamp,
                    "alert_id": entity.id,
                    "cause": alert.cause.name if alert.HasField("cause") else None,
                    "effect": alert.effect.name if alert.HasField("effect") else None,
                    "header_text": alert.header_text.translation[0].text
                    if alert.header_text.translation
                    else None,
                    "description_text": alert.description_text.translation[0].text
                    if alert.description_text.translation
                    else None,
                    "event_time": datetime.fromtimestamp(feed.header.timestamp).isoformat(),
                }
                records.append(record)
                self.metrics["alerts"] += 1

        return records

    def send_to_kinesis(self, records: List[Dict[str, Any]], record_type: str) -> bool:
        """
        Send records to Kinesis with batching.

        Args:
            records: List of records
            record_type: Type of record (vehicles, updates, alerts)

        Returns:
            True if successful, False otherwise
        """
        if not records:
            return True

        try:
            # Send in batches
            batch_size = 100
            for i in range(0, len(records), batch_size):
                batch = records[i : i + batch_size]

                for record in batch:
                    # Use partition key for sharding
                    partition_key = record.get("feed_key", "default")

                    self.kinesis_client.put_record(
                        StreamName=self.stream_name,
                        Data=json.dumps(record),
                        PartitionKey=partition_key,
                    )

                logger.debug(f"Sent {len(batch)} {record_type} records to Kinesis")

            self.metrics["messages_sent"] += len(records)
            return True

        except ClientError as e:
            logger.error(f"Kinesis error sending {record_type}: {e}")
            self.metrics["errors"] += 1
            return False

    def process_feed(self, feed_key: str, feed_url: str, data_types: List[str]) -> None:
        """
        Process a single GTFS-RT feed.

        Args:
            feed_key: Feed identifier
            feed_url: URL to fetch from
            data_types: List of data types to extract
        """
        try:
            # Fetch
            data = self.fetch_feed(feed_url, feed_key)
            if not data:
                return

            # Parse
            feed = self.parse_feed(data)
            if not feed:
                return

            # Extract and send
            if "vehicle_positions" in data_types:
                vehicles = self.extract_vehicle_positions(feed, feed_key)
                self.send_to_kinesis(vehicles, "vehicle_positions")

            if "trip_updates" in data_types:
                updates = self.extract_trip_updates(feed, feed_key)
                self.send_to_kinesis(updates, "trip_updates")

            if "alerts" in data_types:
                alerts = self.extract_alerts(feed, feed_key)
                self.send_to_kinesis(alerts, "alerts")

        except Exception as e:
            logger.error(f"Error processing feed {feed_key}: {e}")
            logger.error(traceback.format_exc())
            self.metrics["errors"] += 1

    def start_health_check_server(self) -> None:
        """Start simple health check server."""
        try:
            from http.server import HTTPServer, BaseHTTPRequestHandler

            class HealthHandler(BaseHTTPRequestHandler):
                def do_GET(self):
                    if self.path == "/health":
                        self.send_response(200)
                        self.send_header("Content-type", "application/json")
                        self.end_headers()
                        self.wfile.write(json.dumps({"status": "ok"}).encode())
                    else:
                        self.send_response(404)
                        self.end_headers()

                def log_message(self, format, *args):
                    pass  # Suppress logging

            server = HTTPServer(("0.0.0.0", HEALTH_CHECK_PORT), HealthHandler)
            logger.info(f"Health check server started on port {HEALTH_CHECK_PORT}")
            server.serve_forever()

        except Exception as e:
            logger.error(f"Error starting health check server: {e}")

    def run(self) -> None:
        """Run the GTFS-RT producer continuously."""
        # Start health check in background
        health_thread = threading.Thread(target=self.start_health_check_server, daemon=True)
        health_thread.start()

        logger.info("Starting GTFS-RT producer")

        while self.running:
            try:
                self.metrics["polls"] += 1

                for feed in GTFS_RT_FEEDS:
                    self.process_feed(feed["feed_key"], feed["feed_url"], feed["data_types"])

                # Log metrics every 10 polls
                if self.metrics["polls"] % 10 == 0:
                    logger.info(f"Metrics: {json.dumps(self.metrics)}")

                time.sleep(self.poll_interval)

            except KeyboardInterrupt:
                logger.info("Received interrupt signal")
                self.running = False
            except Exception as e:
                logger.error(f"Error in producer loop: {e}")
                logger.error(traceback.format_exc())
                self.metrics["errors"] += 1
                time.sleep(self.poll_interval)

        logger.info("GTFS-RT producer stopped")


def main():
    """Entry point."""
    producer = GTFSRTProducer()
    producer.run()


if __name__ == "__main__":
    main()
