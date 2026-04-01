#!/bin/bash
# ==== EDIT PER NODE ====
NODE_NAME="etcd-3"        # Change to etcd-1, etcd-2, or etcd-3
NODE_IP="10.131.0.38"      # Change to .4, .19, or .3 accordingly
# =======================

CLUSTER="etcd-1=http://10.131.0.32:2380,etcd-2=http://10.131.0.5:2380,etcd-3=http://10.131.0.38:2380"

sudo apt update && sudo apt install -y wget tar
ETCD_VER="v3.5.16"
wget -q "https://github.com/etcd-io/etcd/releases/download/${ETCD_VER}/etcd-${ETCD_VER}-linux-amd64.tar.gz"
tar xzf etcd-${ETCD_VER}-linux-amd64.tar.gz
sudo mv etcd-${ETCD_VER}-linux-amd64/etcd* /usr/local/bin/

sudo useradd -r -s /sbin/nologin etcd || true
sudo mkdir -p /var/lib/etcd && sudo chown etcd:etcd /var/lib/etcd

cat <<EOF | sudo tee /etc/systemd/system/etcd.service
[Unit]
Description=etcd
After=network.target

[Service]
User=etcd
Type=notify
ExecStart=/usr/local/bin/etcd \\
  --name ${NODE_NAME} \\
  --initial-advertise-peer-urls http://${NODE_IP}:2380 \\
  --listen-peer-urls http://${NODE_IP}:2380 \\
  --listen-client-urls http://${NODE_IP}:2379,http://127.0.0.1:2379 \\
  --advertise-client-urls http://${NODE_IP}:2379 \\
  --initial-cluster ${CLUSTER} \\
  --initial-cluster-token patroni-etcd-cluster \\
  --initial-cluster-state new \\
  --data-dir /var/lib/etcd
Restart=always
[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload && sudo systemctl enable --now etcd