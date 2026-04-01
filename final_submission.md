# REBRAIN PostgreSQL Final Assignment - Finish Guide

## 1) Architecture and Host Map (10 hosts)
Use 10 VMs with roles:
- `node1`..`node3`: Patroni + PostgreSQL core (leader + replicas)
- `node4`..`node5`: etcd cluster nodes (or combined with PG nodes)
- `node6`: HAProxy
- `node7`..`node8`: PgBouncer
- `node9`: Prometheus + node_exporter
- `node10`: Grafana + node_exporter

> For reliability, deploy etcd on 3 hosts (recommended: node1, node2, node3) and use dedicated monitoring hosts.

---

## 2) PostgreSQL + Patroni + etcd Quick Setup

### Install dependencies (Debian/Ubuntu example)
```bash
sudo apt update
sudo apt install -y postgresql-15 etcd curl python3-pip
pip3 install patroni[etcd]
```

### etcd config (for each etcd host)
`/etc/default/etcd` or systemd unit env:
```bash
ETCD_NAME="${HOSTNAME}"
ETCD_INITIAL_ADVERTISE_PEER_URLS="http://${HOST_PRIVATE_IP}:2380"
ETCD_ADVERTISE_CLIENT_URLS="http://${HOST_PRIVATE_IP}:2379"
ETCD_LISTEN_PEER_URLS="http://0.0.0.0:2380"
ETCD_LISTEN_CLIENT_URLS="http://0.0.0.0:2379"
ETCD_INITIAL_CLUSTER="node1=http://IP1:2380,node2=http://IP2:2380,node3=http://IP3:2380"
ETCD_INITIAL_CLUSTER_STATE="new"
ETCD_INITIAL_CLUSTER_TOKEN="rebrain-etcd"
```

Start etcd and verify `etcdctl endpoint health`.

### Patroni config (each postgres node)
`/etc/patroni.yml` sample:
```yaml
scope: rebrain-course-cluster
namespace: /service/
name: postgres-node1
restapi:
  listen: 0.0.0.0:8008
  connect_address: 10.0.0.1:8008
etcd:
  host: 10.0.0.1:2379,10.0.0.2:2379,10.0.0.3:2379
bootstrap:
  dcs:
    ttl: 30
    loop_wait: 10
    retry_timeout: 10
    maximum_lag_on_failover: 1048576
    postgresql:
      use_pg_rewind: true
      parameters:
        archive_mode: "on"
        archive_command: "cp %p /var/lib/postgresql/archive/%f"
  initdb:
  - encoding: UTF8
  - data-checksums
  users:
    admin:
      password: admin
      options:
        - createrole
        - createdb
postgresql:
  listen: 0.0.0.0:5432
  connect_address: 10.0.0.1:5432
  data_dir: /var/lib/postgresql/15/main
  bin_dir: /usr/lib/postgresql/15/bin
  parameters:
    max_connections: 200
    shared_buffers: 1GB
    wal_level: replica
    synchronous_commit: on
    wal_log_hints: on
    max_wal_senders: 10
    wal_keep_size: 1024
  pg_hba:
    - host all all 0.0.0.0/0 md5
    - host replication repl 0.0.0.0/0 md5
``` 

For each replica, set `name`, `connect_address`, and `data_dir`. Keep `synchronous_mode: true` in replica `postgresql.parameters` for node1 and node2 (or with failover priority). Put node3 as asynchronous with low priority.

### Patroni failover and priority policy
In Patroni config under `bootstrap.dcs` add:
```yaml
    failover:
      max_sync_standby_lag: 300
      synchronous_mode: true
```
For controlling priority use `tags` and `demote`: first sync replica should have higher priority.

---

## 3) HAProxy + PgBouncer

### HAProxy config (`/etc/haproxy/haproxy.cfg`)
```cfg
global
  log /dev/log local0
  maxconn 20000

defaults
  log global
  mode tcp
  timeout connect 10s
  timeout client 1m
  timeout server 1m

frontend pgbouncer_front
  bind *:6432
  mode tcp
  default_backend pgbouncer_back

backend pgbouncer_back
  mode tcp
  balance roundrobin
  server pgb1 10.0.0.7:6432 check
  server pgb2 10.0.0.8:6432 check
```

### PgBouncer config (`/etc/pgbouncer/pgbouncer.ini`)
```ini
[databases]
rebrain_courses_db = host=10.0.0.1 port=5432 dbname=rebrain_courses_db

[pgbouncer]
listen_addr = 0.0.0.0
listen_port = 6432
auth_type = md5
auth_file = /etc/pgbouncer/userlist.txt
pool_mode = transaction
max_client_conn = 2500
default_pool_size = 50

timeout = 30
```
`userlist.txt`:
```
"rebrain_admin" "md5<password_hash>"
```

> If the assignment expects etcd-driven dynamic endpoint updates, maintain a small script to rewrite pgbouncer database lines from Patroni endpoint in etcd and reload PgBouncer.

---

## 4) DB restore and user permissions

1. Create user and DB in PostgreSQL leader:
```sql
CREATE USER rebrain_admin WITH PASSWORD 'StrongPass123';
CREATE DATABASE rebrain_courses_db OWNER rebrain_admin;
GRANT ALL PRIVILEGES ON DATABASE rebrain_courses_db TO rebrain_admin;
```
2. Restore from backup file:
```bash
psql -U postgres -d rebrain_courses_db -f /path/to/rebrain_courses_db_task04.sql.bqp
```
3. Verify table count and row counts.

---

## 5) Monitoring (Prometheus + Node Exporter + postgres_exporter + Grafana)

### Prometheus `prometheus.yml` snippet
```yaml
global:
  scrape_interval: 15s
scrape_configs:
  - job_name: node_exporter
    static_configs:
      - targets: ['10.0.0.1:9100','10.0.0.2:9100', ...]
  - job_name: postgres_exporter
    static_configs:
      - targets: ['10.0.0.1:9187']
```

### Grafana
- Import dashboard ID `1860` for node metrics
- Import dashboard ID `9628` for postgres metrics
- Set time range default to `Last 30 minutes` on both dashboards.

---

## 6) Load tests

### a) Medium load
```bash
pgbench -h 127.0.0.1 -p 6432 -U rebrain_admin -c 500 -j 5 -T 180 rebrain_courses_db
```

### b) High load
```bash
pgbench -h 127.0.0.1 -p 6432 -U rebrain_admin -c 5000 -j 25 -T 180 rebrain_courses_db
```

### c) High load + killed master
1. Start pgbench high load.
2. Kill master process on Patroni leader host: `sudo systemctl stop patroni` (or `pkill -f postgres` on leader).
3. Observe failover: first synchronous replica should become leader quickly.
4. Wait 3 min; if old master not recovered, confirm fallback to reserve replica.

Capture screenshots of Grafana dashboards after each test.

---

## 7) What to collect for submission
1. All config files from 10 hosts:
   - etcd
   - patroni
   - postgresql.conf/pg_hba.conf
   - haproxy.cfg
   - pgbouncer.ini/userlist
   - prometheus.yml
   - grafana provisioning (if used)
2. 2 screenshots per load test (system + postgres dashboards)
3. Written report:
   - key DBA observations (CPU, disk IO, replication lag, failover latency)
   - why failover behaved as expected
   - evidence from dashboards (time windows, spikes, failover events)

---

## 8) Quick validation checklist
- [ ] Patroni cluster is healthy and leader/replica states visible via `patronictl list`
- [ ] Replication mode: one sync replica, one async replica, one reserve
- [ ] HAProxy route works to PgBouncer at 6432
- [ ] PgBouncer pool_mode=transaction, max_client_conn=2500, default_pool_size=50
- [ ] DB and user created, privileges granted
- [ ] PgBench test runs and returns TPS/latency metrics
- [ ] Failover test correctly promotes sync replica
- [ ] Grafana dashboards show 30-minute range and metrics

---

## 9) Short final report outline (for submission)
1. Setup summary (components and topology)
2. Configuration highlights (Patroni sync/async/reserve settings, HAProxy+PgBouncer details)
3. Test results:
   - medium load TPS/latency
   - high load TPS/latency
   - failover event timeline + new leader
4. Monitoring insights (what graphs show):
   - CPU and IO behavior
   - replication lag and commit delay
   - connection pooling and active connections
5. Conclusions and what changed after tuning.

---

## 10) If you need me to generate real config per host now
Tell me your host names/IPs and I can generate 10 complete YAML/ini files with exact values, then you can copy them to each node.
