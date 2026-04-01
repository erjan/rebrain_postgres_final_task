#!/bin/bash
# REBRAIN PostgreSQL HA Replica Setup
set -e

# --- CHANGE THESE PER NODE ---
NODE_NAME="replica1"      # or replica2, replica3
NODE_IP="10.131.0.5"     # or 10.131.0.23, 10.131.0.6

echo "--- Installing Dependencies ---"
sudo apt-get update
sudo apt-get install -y musl prometheus-node-exporter prometheus-postgres-exporter

echo "--- Fixing Exporter Permissions & Config ---"
sudo tee /etc/default/prometheus-postgres-exporter <<EOF
DATA_SOURCE_NAME="postgresql://user:iuuumad@localhost:5432/postgres?sslmode=disable"
EOF

echo "--- Configuring Patroni for $NODE_NAME ---"
sudo tee /etc/patroni.yml <<EOF
scope: pg-cluster
name: $NODE_NAME
namespace: /service/
restapi:
  listen: 0.0.0.0:8008
  connect_address: $NODE_IP:8008
etcd3:
  hosts: 10.131.0.4:2379,10.131.0.19:2379,10.131.0.3:2379
postgresql:
  listen: 0.0.0.0:5432
  connect_address: $NODE_IP:5432
  data_dir: /var/lib/postgresql/16/main
  bin_dir: /usr/lib/postgresql/16/bin
  config_dir: /etc/postgresql/16/main
  authentication:
    replication: {username: replicator, password: repl_password}
    superuser: {username: postgres, password: postgres_password}
EOF

echo "--- Cleanup Ghost Processes (Port 9187/8008) ---"
sudo fuser -k 9187/tcp || true
sudo fuser -k 8008/tcp || true

echo "--- Launching Services ---"
sudo systemctl daemon-reload
sudo systemctl enable --now patroni prometheus-node-exporter prometheus-postgres-exporter
sudo systemctl restart prometheus-postgres-exporter