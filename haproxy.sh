#!/bin/bash
# -------------------------------------------------------------------
# HAPROXY DEPLOYMENT SCRIPT FOR PATRONI CLUSTER
# -------------------------------------------------------------------

echo "--- 1. Installing HAProxy ---"
sudo apt-get update
sudo apt-get install -y haproxy

echo "--- 2. Backing up original config ---"
sudo cp /etc/haproxy/haproxy.cfg /etc/haproxy/haproxy.cfg.bak

echo "--- 3. Writing New HAProxy Configuration ---"
# Note: We use port 5432 for Writes (Master) and 5433 for Reads (Replicas)
sudo tee /etc/haproxy/haproxy.cfg > /dev/null <<EOF
global
    log /dev/log local0
    log /dev/log local1 notice
    maxconn 2000
    user haproxy
    group haproxy
    daemon

defaults
    log global
    mode tcp
    option tcplog
    option dontlognull
    retries 3
    timeout connect 2s
    timeout client 30m
    timeout server 30m
    timeout check 2s

# --- STATS PAGE ---
# Access this at http://<HAPROXY_IP>:7000
listen stats
    bind *:7000
    mode http
    stats enable
    stats uri /
    stats refresh 5s
    stats auth admin:adminpassword  # Change this for security!

# --- WRITE PORT (5432) ---
# Only the leader returns 200 OK for /master
listen postgres_write
    bind *:5432
    option httpchk GET /master
    http-check expect status 200
    default-server inter 3s fall 3 rise 2 on-marked-down shutdown-sessions
    server master 10.131.0.14:5432 check port 8008
    server replica1 10.131.0.5:5432 check port 8008
    server replica2 10.131.0.23:5432 check port 8008
    server replica3 10.131.0.6:5432 check port 8008

# --- READ PORT (5433) ---
# Replicas return 200 OK for /replica
# Note: replica3 will return 503 because of 'noloadbalance: true' tag
listen postgres_read
    bind *:5433
    option httpchk GET /replica
    http-check expect status 200
    balance roundrobin
    server master 10.131.0.14:5432 check port 8008
    server replica1 10.131.0.5:5432 check port 8008
    server replica2 10.131.0.23:5432 check port 8008
    server replica3 10.131.0.6:5432 check port 8008
EOF

echo "--- 4. Validating and Restarting ---"
# Check if config is valid before restarting
sudo haproxy -c -f /etc/haproxy/haproxy.cfg

if [ $? -eq 0 ]; then
    sudo systemctl restart haproxy
    echo "--- SUCCESS: HAProxy is running! ---"
    echo "Check Stats: http://$(hostname -I | awk '{print $1}'):7000"
else
    echo "--- ERROR: Config validation failed! ---"
    exit 1
fi