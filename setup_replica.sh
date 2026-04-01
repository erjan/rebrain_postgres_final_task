#!/bin/bash
# REPLICA NODE SETUP - MARCH 2026
set -e

# --- 1. UPDATE THESE PER NODE ---
REPLICA_NAME="replica1"   # Change to replica2, replica3
REPLICA_IP="10.131.0.16"  # Change to 10.131.0.8 for replica2, 10.131.0.23 for replica3

# --- 2. SHARED VARIABLES ---
MASTER_IP="10.131.0.39"
ETCD_ENDPOINTS="10.131.0.39:2379,10.131.0.16:2379,10.131.0.8:2379,10.131.0.23:2379"

echo "--- 1. Installing Repos & Diagnostic Tools ---"
sudo apt update && sudo apt install -y curl ca-certificates gnupg net-tools
sudo install -d /usr/share/postgresql-common/pgdg
curl -fsSL https://www.postgresql.org/media/keys/ACCC4CF8.asc | sudo gpg --dearmor -o /usr/share/postgresql-common/pgdg/apt.postgresql.org.gpg
echo "deb [signed-by=/usr/share/postgresql-common/pgdg/apt.postgresql.org.gpg] http://apt.postgresql.org/pub/repos/apt $(lsb_release -cs)-pgdg main" | sudo tee /etc/apt/sources.list.d/pgdg.list
sudo apt update
sudo apt install -y postgresql-16 etcd-client python3-pip python3-dev libpq-dev

echo "--- 2. Fixing ETCD API Version Permanently ---"
grep -q "ETCDCTL_API=3" ~/.bashrc || echo 'export ETCDCTL_API=3' >> ~/.bashrc
export ETCDCTL_API=3

echo "--- 3. Cleaning Environment ---"
# Critical: Stop the default postgres service so Patroni can own the port
sudo systemctl disable --now postgresql || true
sudo systemctl stop patroni || true
sudo pkill -9 postgres || true

sudo rm -rf /var/lib/postgresql/16/main
sudo mkdir -p /var/lib/postgresql/16/main
sudo chown -R postgres:postgres /var/lib/postgresql/
sudo chmod 700 /var/lib/postgresql/16/main

echo "--- 4. Installing Patroni ---"
sudo pip3 install patroni[etcd3] psycopg2-binary

echo "--- 5. Generating Patroni Config ---"
sudo tee /etc/patroni.yml > /dev/null <<EOF
scope: pg-cluster
name: ${REPLICA_NAME}
namespace: /service/
restapi:
  listen: 0.0.0.0:8008
  connect_address: ${REPLICA_IP}:8008
etcd3:
  hosts: ${ETCD_ENDPOINTS}
postgresql:
  listen: 0.0.0.0:5432
  connect_address: ${REPLICA_IP}:5432
  data_dir: /var/lib/postgresql/16/main
  bin_dir: /usr/lib/postgresql/16/bin
  authentication:
    superuser: {username: postgres, password: postgrespassword}
    replication: {username: replicator, password: replpass}
EOF

echo "--- 6. Creating Systemd Service ---"
sudo tee /etc/systemd/system/patroni.service > /dev/null <<EOM
[Unit]
Description=Patroni
After=network.target
[Service]
Type=simple
User=postgres
Group=postgres
ExecStart=/usr/local/bin/patroni /etc/patroni.yml
Restart=always
[Install]
WantedBy=multi-user.target
EOM

echo "--- 7. Starting Service & Verifying Ports ---"
sudo systemctl daemon-reload
sudo systemctl enable --now patroni

echo "Waiting 10s for initialization..."
sleep 10

echo "--- DIAGNOSTICS ---"
netstat -tulpn | grep -E '8008|5432' || echo "No ports listening yet!"
sudo patronictl -c /etc/patroni.yml list