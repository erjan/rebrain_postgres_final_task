#!/bin/bash
# -------------------------------------------------------------------
# REBRAIN HA-PGBOUNCER (FIXED PERMISSIONS + TOOLS)
# -------------------------------------------------------------------

HAPROXY_IP="10.131.0.19"
DB_NAME="rebrain_courses_db"

echo "--- 1. Installing PgBouncer & Diagnostic Tools ---"
sudo apt-get update
sudo apt-get install -y pgbouncer net-tools postgresql-client

echo "--- 2. Setting up Directories & Userlist ---"
sudo mkdir -p /etc/pgbouncer
sudo mkdir -p /var/log/postgresql
sudo mkdir -p /var/run/postgresql
sudo chown -R postgres:postgres /var/log/postgresql /var/run/postgresql

# Simple 'admin' password setup
sudo tee /etc/pgbouncer/userlist.txt > /dev/null <<EOF
"rebrain_admin" "admin"
"postgres" "admin"
EOF

echo "--- 3. Writing pgbouncer.ini ---"
sudo tee /etc/pgbouncer/pgbouncer.ini > /dev/null <<EOF
[databases]
# Routing through HAProxy
rebrain_courses_db = host=$HAPROXY_IP port=5432 dbname=$DB_NAME

[pgbouncer]
listen_addr = 0.0.0.0
listen_port = 6432
auth_type = trust
auth_file = /etc/pgbouncer/userlist.txt
admin_users = postgres, rebrain_admin
pool_mode = transaction
max_client_conn = 5000
default_pool_size = 100
ignore_startup_parameters = extra_float_digits
# Using the existing 'postgres' system user
user = postgres
unix_socket_dir = /var/run/postgresql
logfile = /var/log/postgresql/pgbouncer.log
pidfile = /var/run/postgresql/pgbouncer.pid
EOF

echo "--- 4. Applying Permissions & Restarting ---"
sudo chown -R postgres:postgres /etc/pgbouncer
sudo chmod 600 /etc/pgbouncer/userlist.txt

# Ensure the systemd unit uses the correct user if necessary
sudo systemctl restart pgbouncer

echo -e "\n--- DIAGNOSTICS ---"
# Check if port is listening
if sudo netstat -tulpn | grep :6432; then
    echo "[OK] PgBouncer is listening on 6432"
else
    echo "[FAIL] PgBouncer failed to start. Check: sudo journalctl -u pgbouncer"
fi