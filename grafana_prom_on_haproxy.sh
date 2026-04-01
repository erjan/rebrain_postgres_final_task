#!/bin/bash
# -------------------------------------------------------------------
# REBRAIN MONITORING - DIRECT DEB INSTALL (BYPASS REPOS)
# -------------------------------------------------------------------
set -e

echo "--- 1. Cleaning up and Installing Prometheus ---"
sudo rm -f /etc/apt/sources.list.d/grafana.list
sudo apt-get update
sudo apt-get install -y prometheus prometheus-node-exporter adduser libfontconfig1 musl

echo "--- 2. Downloading & Installing Grafana (Direct DEB) ---"
# Downloading the latest stable OSS version directly
wget https://dl.grafana.com/oss/release/grafana_10.4.2_amd64.deb
sudo dpkg -i grafana_10.4.2_amd64.deb

echo "--- 3. Configuring Prometheus Scrape Config ---"
sudo mkdir -p /etc/prometheus
sudo tee /etc/prometheus/prometheus.yml > /dev/null <<EOF
global:
  scrape_interval: 5s

scrape_configs:
  - job_name: 'node'
    static_configs:
      - targets:
        - '10.131.0.19:9100' # HAProxy
        - '10.131.0.32:9100' # Etcd-1
        - '10.131.0.5:9100'  # Etcd-2
        - '10.131.0.38:9100' # Etcd-3
        - '10.131.0.35:9100' # Pgb-1
        - '10.131.0.34:9100' # Pgb-2
        - '10.131.0.39:9100' # Master
        - '10.131.0.16:9100' # Repl-1
        - '10.131.0.8:9100'  # Repl-2
        - '10.131.0.23:9100' # Repl-3

  - job_name: 'postgres'
    static_configs:
      - targets:
        - '10.131.0.39:9187'
        - '10.131.0.16:9187'
        - '10.131.0.8:9187'
        - '10.131.0.23:9187'
EOF

echo "--- 4. Starting Services ---"
sudo systemctl daemon-reload
sudo systemctl enable --now prometheus
sudo systemctl restart prometheus
sudo systemctl enable --now grafana-server
sudo systemctl restart grafana-server

echo -e "\n--- MONITORING IS LIVE ---"
echo "Grafana: http://158.160.240.162:3000 (admin / admin)"
echo "Prometheus: http://158.160.240.162:9090"