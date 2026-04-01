#!/bin/bash
# REBRAIN High-Availability Cluster Validation Suite (10-Node Version)

# --- CONFIGURATION ---
HAPROXY_IP="10.131.0.34"
PGBOUNCER_IP="10.131.0.28" # Use one of your bouncer IPs
DB_NODES=("10.131.0.25" "10.131.0.36" "10.131.0.10" "10.131.0.43")

# Use the simplified passwords we just set up
DB_USER="rebrain_admin"
DB_PASS="adminpass"
DB_NAME="rebrain_courses_db"

export PGPASSWORD=$DB_PASS

echo "=========================================================="
echo "STEP 1: Testing Physical DB Node Connectivity (Port 5432)"
echo "=========================================================="
for ip in "${DB_NODES[@]}"; do
    if nc -z -w 2 $ip 5432; then
        echo "[OK] Node $ip is accepting Postgres connections."
    else
        echo "[FAIL] Node $ip is REJECTING connections on 5432."
    fi
done

echo -e "\n=========================================================="
echo "STEP 2: Testing HAProxy Routing -> Master"
echo "=========================================================="
MASTER_IP=$(psql -h $HAPROXY_IP -p 5432 -U $DB_USER -d $DB_NAME -t -c "SELECT inet_server_addr();" | xargs)
if [ ! -z "$MASTER_IP" ]; then
    echo "[OK] HAProxy successfully routed to Master at: $MASTER_IP"
else
    echo "[FAIL] HAProxy failed to route to a Master node."
fi

echo -e "\n=========================================================="
echo "STEP 3: Testing PgBouncer -> HAProxy -> Master"
echo "=========================================================="
# Note: We connect to the BOUNCER IP here, not HAProxy!
PGB_STATUS=$(psql -h $PGBOUNCER_IP -p 6432 -U $DB_USER -d primary_db -t -c "SELECT version();" | grep "PostgreSQL")
if [[ $PGB_STATUS == *"PostgreSQL"* ]]; then
    echo "[OK] PgBouncer is successfully pooling connections to Master."
else
    echo "[FAIL] PgBouncer connection to 'primary_db' failed."
fi

echo -e "\n=========================================================="
echo "STEP 4: Testing Replication Health"
echo "=========================================================="
psql -h $HAPROXY_IP -p 5432 -U $DB_USER -d $DB_NAME -x -c "SELECT client_addr, state, sync_state FROM pg_stat_replication;"

echo "=========================================================="
echo "VALIDATION COMPLETE"