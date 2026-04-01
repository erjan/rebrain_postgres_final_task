sudo tee /etc/prometheus/prometheus.yml > /dev/null <<EOF
global:
  scrape_interval: 15s

scrape_configs:
  - job_name: 'prometheus'
    static_configs:
      - targets: ['localhost:9090']

  - job_name: 'postgres_nodes'
    static_configs:
      # All 4 DB nodes (Master + 3 Replicas)
      - targets: ['10.131.0.25:9100', '10.131.0.36:9100', '10.131.0.10:9100', '10.131.0.43:9100']

  - job_name: 'postgres_db_exporter'
    static_configs:
      # Database-level metrics (Queries, Bloat, etc.)
      - targets: ['10.131.0.25:9187', '10.131.0.36:9187', '10.131.0.10:9187', '10.131.0.43:9187']

  - job_name: 'pgbouncer_exporter'
    static_configs:
      # Your two Bouncer nodes
      - targets: ['10.131.0.28:9127', '10.131.0.20:9127']

  - job_name: 'haproxy_exporter'
    static_configs:
      # Your HAProxy entry point
      - targets: ['10.131.0.34:8404']
EOF

sudo systemctl restart prometheus