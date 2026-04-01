#!/bin/bash
# REBRAIN Replica Load-Balancing & Failover Test

HAPROXY_IP="158.160.244.79"
REPLICA_PORT="5433"  # Change to your HAProxy Replica listener port
DB_USER="user"
DB_NAME="postgres"
ITERATIONS=10

echo "----------------------------------------------------------"
echo "TESTING REPLICA ROTATION (Expecting 10.131.0.5 and 10.131.0.23)"
echo "----------------------------------------------------------"

for i in $(seq 1 $ITERATIONS); do
    # We query the internal IP of the server HAProxy connected us to
    SERVER_IP=$(PGPASSWORD=iuuumad psql -h $HAPROXY_IP -p $REPLICA_PORT -U $DB_USER -d $DB_NAME -t -c "SELECT inet_server_addr();" | xargs)
    
    echo "Iteration $i: Connected to -> $SERVER_IP"
    sleep 0.5
done

echo -e "\n----------------------------------------------------------"
echo "SIMULATING FAILOVER: Stop Patroni on one replica to see shift"
echo "----------------------------------------------------------"
echo "Run 'sudo systemctl stop patroni' on 10.131.0.5 now."
echo "Then watch this script - it should only show 10.131.0.23."