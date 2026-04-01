#!/bin/bash
# MASTER NODE SETUP - 10.131.0.39
set -e

# 1. Variables
MASTER_IP="10.131.0.39"
# Updated to use your 3 dedicated etcd nodes
ETCD_ENDPOINTS="10.131.0.32:2379,10.131.0.5:2379,10.131.0.38:2379"
DB_NAME="rebrain_courses_db"
DB_USER="rebrain_admin"
DB_PASS="agqmfac" # Updated to match your provided password

echo "--- 1. Fixing Repositories & Installing Core ---"
sudo apt update && sudo apt install -y curl ca-certificates gnupg lsb-release
sudo install -d /usr/share/postgresql-common/pgdg
curl -fsSL https://www.postgresql.org/media/keys/ACCC4CF8.asc | sudo gpg --dearmor -o /usr/share/postgresql-common/pgdg/apt.postgresql.org.gpg
echo "deb [signed-by=/usr/share/postgresql-common/pgdg/apt.postgresql.org.gpg] http://apt.postgresql.org/pub/repos/apt $(lsb_release -cs)-pgdg main" | sudo tee /etc/apt/sources.list.d/pgdg.list
sudo apt update
sudo apt install -y postgresql-16 etcd-client python3-pip python3-dev libpq-dev

echo "--- 2. Setting ETCD API Version Permanently ---"
grep -q "ETCDCTL_API=3" ~/.bashrc || echo 'export ETCDCTL_API=3' >> ~/.bashrc
export ETCDCTL_API=3

echo "--- 3. Cleaning Old State ---"
sudo systemctl stop patroni || true
sudo systemctl stop postgresql || true
sudo pkill -9 postgres || true
# Clean DCS state to avoid old leader conflicts
etcdctl --endpoints=$ETCD_ENDPOINTS del /service/pg-cluster --prefix || echo "ETCD already clean"
sudo rm -rf /var/lib/postgresql/16/main
sudo mkdir -p /var/lib/postgresql/16/main
sudo chown -R postgres:postgres /var/lib/postgresql/
sudo chmod 700 /var/lib/postgresql/16/main

echo "--- 4. Installing Patroni ---"
sudo pip3 install patroni[etcd3] psycopg2-binary

echo "--- 5. Configuring Patroni ---"
sudo tee /etc/patroni.yml > /dev/null <<EOF
scope: pg-cluster
name: master
namespace: /service/
restapi:
  listen: 0.0.0.0:8008
  connect_address: ${MASTER_IP}:8008
etcd3:
  hosts: ${ETCD_ENDPOINTS}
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
  initdb:
  - encoding: UTF8
  - data-checksums
  pg_hba:
  - host replication replicator 0.0.0.0/0 md5
  - host all all 0.0.0.0/0 md5
  - local all all trust
postgresql:
  listen: 0.0.0.0:5432
  connect_address: ${MASTER_IP}:5432
  data_dir: /var/lib/postgresql/16/main
  bin_dir: /usr/lib/postgresql/16/bin
  authentication:
    superuser: {username: postgres, password: postgrespassword}
    replication: {username: replicator, password: replpass}
EOF

echo "--- 6. Setting up Systemd ---"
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

sudo systemctl daemon-reload
sudo systemctl enable --now patroni

echo "--- 7. Waiting for Leader & Creating DB ---"
sleep 20
sudo -u postgres psql -d postgres -c "CREATE DATABASE ${DB_NAME};" || true
sudo -u postgres psql -d postgres -c "CREATE USER ${DB_USER} WITH PASSWORD '${DB_PASS}';" || true
sudo -u postgres psql -d postgres -c "GRANT ALL PRIVILEGES ON DATABASE ${DB_NAME} TO ${DB_USER};"
# Grant schema permissions for pgbench (Fix for the previous 'Permission Denied' error)
sudo -u postgres psql -d ${DB_NAME} -c "GRANT ALL ON SCHEMA public TO ${DB_USER};"

echo "--- 8. Cluster Status ---"
sudo patronictl -c /etc/patroni.yml list