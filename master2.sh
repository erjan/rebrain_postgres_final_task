#!/bin/bash
# REBRAIN PostgreSQL HA Master Setup
set -e

echo "--- Installing Dependencies (Fixing musl bug) ---"
sudo apt-get update
sudo apt-get install -y musl prometheus-node-exporter prometheus-postgres-exporter

echo "--- Configuring Postgres Exporter ---"
# Using the credentials you provided
sudo tee /etc/default/prometheus-postgres-exporter <<EOF
DATA_SOURCE_NAME="postgresql://user:iuuumad@localhost:5432/postgres?sslmode=disable"
EOF

echo "--- Creating Patroni Config (Metrics Enabled) ---"
sudo tee /etc/patroni.yml <<EOF
scope: pg-cluster
name: master
namespace: /service/
restapi:
  listen: 0.0.0.0:8008
  connect_address: 10.131.0.14:8008
etcd3:
  hosts: 10.131.0.4:2379,10.131.0.19:2379,10.131.0.3:2379
postgresql:
  listen: 0.0.0.0:5432
  connect_address: 10.131.0.14:5432
  data_dir: /var/lib/postgresql/16/main
  bin_dir: /usr/lib/postgresql/16/bin
  config_dir: /etc/postgresql/16/main
  authentication:
    replication: {username: replicator, password: repl_password}
    superuser: {username: postgres, password: postgres_password}
    rewind: {username: rewind_user, password: rewind_password}
bootstrap:
  dcs:
    ttl: 30
    loop_wait: 10
    retry_timeout: 10
    postgresql:
      use_pg_rewind: true
      parameters:
        wal_level: replica
        hot_standby: "on"
        track_activities: "on"
        track_counts: "on"
EOF

echo "--- Starting Services ---"
sudo systemctl daemon-reload
sudo systemctl enable --now patroni prometheus-node-exporter prometheus-postgres-exporter
sudo systemctl restart prometheus-postgres-exporter # Ensure port 9187 is fresh