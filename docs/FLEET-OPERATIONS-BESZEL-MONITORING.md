# Fleet Operations Documentation - Beszel Monitoring Stack

**Date**: 2026-12-08  
**Status**: ✅ FULLY OPERATIONAL

## Overview

The AI Homelab fleet is now monitored using **Beszel**, a lightweight self-hosted monitoring solution. This document covers the complete deployment, configuration, and operational procedures.

## Architecture

### Components

1. **Beszel Hub** (K53)
   - Location: `http://100.113.28.11:8090`
   - Database: `/home/fleet/beszel_data/data.db`
   - Status: Running in Docker container `beszel-hub`

2. **Beszel Agents** (All 4 nodes)
   - Omen: `beszel-agent-omen`
   - K53: `beszel-agent-k53`
   - Beelink: `beszel-agent-beelink`
   - Thinkpad: `beszel-agent-thinkpad`
   - Port: 45876 (LISTEN)
   - Auth: Shared token from `/home/fleet/beszel_agent.env`

3. **Discord Notifications**
   - Webhook ID: `1579999080132911227`
   - Channel: `#cron-jobs-xplat-msgs` (ID: `1570700030854168659`)
   - Format: `discord://<token>@<webhook-id>`

### Fleet Topology

| Node | IP | Containers | Role |
|------|----|-----------| ---------|
| **Omen** | 100.115.186.34 | beszel-agent-omen, hermes-gateway, promtail, loki, ollama | Lead Developer / Heavy Reasoning |
| **K53** | 100.113.28.11 | beszel-agent-k53, hermes-sub, ollama, beszel-hub | Parser / Medium Reasoning |
| **Beelink** | 100.86.127.118 | beszel-agent-beelink, hermes-sub, ollama | Senior QA & Code Reviewer |
| **Thinkpad** | 100.125.173.120 | beszel-agent-thinkpad, hermes-sub, ollama | UI/UX & Canvas Stylist |

## Alert Configuration

### Current Alert Conditions

All systems have identical alert thresholds:

- **CPU Usage**: 90%
- **Memory Usage**: 90%
- **Disk Usage**: 90%

**Total Alerts**: 12 (3 per system × 4 systems)

### Alert Database Schema

```sql
CREATE TABLE `alerts` (
  `created` TEXT DEFAULT '' NOT NULL,
  `id` TEXT PRIMARY KEY DEFAULT ('r'||lower(hex(randomblob(7)))) NOT NULL,
  `min` NUMERIC DEFAULT 0 NOT NULL,
  `name` TEXT DEFAULT '' NOT NULL,
  `pending_since` TEXT DEFAULT '' NOT NULL,
  `state` JSON DEFAULT NULL,
  `system` TEXT DEFAULT '' NOT NULL,
  `triggered` BOOLEAN DEFAULT FALSE NOT NULL,
  `updated` TEXT DEFAULT '' NOT NULL,
  `user` TEXT DEFAULT '' NOT NULL,
  `value` NUMERIC DEFAULT 0 NOT NULL
);
```

### Managing Alerts

#### View Current Alerts
```bash
ssh -i /home/swarm/.hermes/ssh/id_ed25519 fleet@100.113.28.11
sudo sqlite3 /home/fleet/beszel_data/data.db 'SELECT id, name, min, system FROM alerts;'
```

#### Modify Alert Threshold
```bash
sudo sqlite3 /home/fleet/beszel_data/data.db "UPDATE alerts SET min = 85 WHERE id = 'cpu_alert_omen';"
```

#### Add New Alert
```bash
sudo sqlite3 /home/fleet/beszel_data/data.db "INSERT OR REPLACE INTO alerts (created, id, min, name, pending_since, state, system, triggered, updated, user, value) VALUES (datetime('now'), 'gpu_alert_omen', 80, 'GPU Temperature', '', '{}', 'swarm-omen', 0, datetime('now'), 'pa109gld1utpuhf', 0);"
```

## Container Watchdog

### Deployment Status

- **Script**: `/usr/local/bin/container-watchdog.sh` (140 lines)
- **Status**: ✅ Deployed on all 4 nodes
- **Cron**: `*/2 * * * * /usr/local/bin/container-watchdog.sh`
- **Log**: `~/.hermes/logs/container-watchdog.log`

### Watchdog Logic

The watchdog uses node-aware logic based on hostname:

#### Omen (swarm-omen)
- **Compose File**: `/home/swarm/ai-homelab/docker-compose.yml`
- **Required Containers**: `ollama hermes-gateway`
- **Thermal Logic**: HWMON-aware Case A/B/C

#### Aux Nodes (K53, Beelink, Thinkpad)
- **Compose File**: `/home/fleet/{node}-compose.yml`
- **Required Containers**: `ollama hermes-sub`
- **Thermal Logic**: HWMON-aware Case A/B/C

### Thermal Watchdog Cases

- **Case A**: Only ollama missing + HWMON mitigated → Wait (thermal throttling in progress)
- **Case B**: Ollama missing, HWMON not mitigated → `docker start ollama`
- **Case C**: Hermes container missing or ollama restart failed → Full clean restart

### Stale Files Cleanup

✅ **Completed**: Removed orphaned watchdog copies from aux nodes:
- `/home/fleet/.hermes/ai-homelab/workspace/container-watchdog.sh` (1306-1311 bytes)
- These were not referenced by cron and have been removed

## Troubleshooting

### Common Issues

#### 1. Agent Cannot Connect to Hub (401 Error)
**Symptom**: `WARN WebSocket connection failed err="unexpected status code: 401"`

**Cause**: Wrong token in `/home/fleet/beszel_agent.env`

**Fix**:
```bash
# Check current token
cat /home/fleet/beszel_agent.env

# Update with correct token (from hub Settings → Tokens)
sudo sed -i 's|^TOKEN=.*|TOKEN=<correct-token>|' /home/fleet/beszel_agent.env

# Recreate container (Docker bakes env at create time)
docker stop beszel-agent-<node>
docker rm beszel-agent-<node>
docker run -d --name beszel-agent-<node> ...
```

#### 2. Watchdog Not Running
**Symptom**: Containers not restarting after crash

**Check**:
```bash
# Verify cron is running
crontab -l | grep container-watchdog

# Check watchdog log
tail -f ~/.hermes/logs/container-watchdog.log

# Verify script exists and is executable
ls -la /usr/local/bin/container-watchdog.sh
```

#### 3. Discord Notifications Not Working
**Symptom**: Alerts trigger but no Discord messages

**Check**:
```bash
# Verify webhook is configured
sudo sqlite3 /home/fleet/beszel_data/data.db 'SELECT settings FROM user_settings WHERE user = "pa109gld1utpuhf";'

# Test webhook directly
curl -X POST "https://discord.com/api/webhooks/1579999080132911227/<token>" \
  -H "Content-Type: application/json" \
  -d '{"content":"Test notification"}'
```

## Maintenance

### Backup Strategy

1. **Beszel Database**: Backup `/home/fleet/beszel_data/data.db` weekly
2. **Watchdog Script**: Version controlled in git repo
3. **Compose Files**: Tracked in respective repos

### Monitoring Health

Check fleet status:
```bash
# On each node
docker ps | grep beszel-agent

# On K53 (hub)
docker ps | grep beszel-hub
curl http://localhost:8090/api/health
```

## Security Notes

- **Tokens**: All tokens stored in `[REDACTED]` format in documentation
- **Access**: SSH key-based authentication only
- **Database**: Requires sudo access on K53
- **Webhooks**: Stored securely, not exposed in logs

## Related Documentation

- `/home/swarm/ai-projects/ai-homelab-dashboard/docs/BESZEL-AUTH-RESOLUTION.md`
- `/home/swarm/ai-projects/ai-homelab-dashboard/docs/BESZEL-DISCORD-NOTIFICATIONS-COMPLETED.md`
- `/home/swarm/ai-projects/ai-homelab-dashboard/docs/BESZEL-ALERT-CONFIGURATION-COMPLETED.md`
- `/home/swarm/ai-projects/ai-homelab-dashboard/docs/DISCORD-WEBHOOK-SETUP.md`

## Change Log

### 2026-12-08
- ✅ Removed stale orphan watchdog copies from aux nodes
- ✅ Documented complete Beszel deployment
- ✅ Created comprehensive fleet operations guide
- ✅ All monitoring tasks complete

---
**Last Updated**: 2026-12-08 23:55 UTC  
**Status**: ✅ OPERATIONAL