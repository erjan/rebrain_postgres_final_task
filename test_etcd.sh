#!/bin/bash
# etcd Cluster Health & Quorum Test

# Update these with your actual etcd node IPs
ETCD_NODES="10.131.0.32:2379,10.131.0.5:2379,10.131.0.38:2379"



echo "--- 1. Checking Member List ---"
sudo etcdctl --endpoints=$ETCD_NODES member list

echo -e "\n--- 2. Checking Endpoint Health ---"
sudo etcdctl --endpoints=$ETCD_NODES endpoint health

echo -e "\n--- 3. Checking Endpoint Status (Database Size & Leader) ---"
sudo etcdctl --endpoints=$ETCD_NODES --write-out=table endpoint status

echo -e "\n--- 4. Testing Write/Read (DCS Readiness) ---"
sudo etcdctl --endpoints=$ETCD_NODES put /rebraintest "success"
RESULT=$(sudo etcdctl --endpoints=$ETCD_NODES get /rebraintest -w simple | grep "success")

if [ "$RESULT" == "success" ]; then
    echo "[OK] etcd is successfully reading and writing data."
    sudo etcdctl --endpoints=$ETCD_NODES del /rebraintest
else
    echo "[FAIL] etcd write/read test failed."
fi