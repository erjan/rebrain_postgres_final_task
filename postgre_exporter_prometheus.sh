# 1. Download and Install
export VERSION="0.15.0"
wget https://github.com/prometheus-community/postgres_exporter/releases/download/v${VERSION}/postgres_exporter-${VERSION}.linux-amd64.tar.gz
tar -xzvf postgres_exporter*.tar.gz
sudo mv postgres_exporter-*.linux-amd64/postgres_exporter /usr/local/bin/

# 2. Set the Connection String (Matches your 'pgpass' from earlier)
export DATA_SOURCE_NAME="postgresql://postgres:pgpass@localhost:5432/postgres?sslmode=disable"

# 3. Create the Systemd Service
sudo tee /etc/systemd/system/postgres_exporter.service > /dev/null <<EOF
[Unit]
Description=Prometheus PostgreSQL Exporter
After=network.target

[Service]
User=postgres
Environment=DATA_SOURCE_NAME=$DATA_SOURCE_NAME
ExecStart=/usr/local/bin/postgres_exporter
Restart=always

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable --now postgres_exporter