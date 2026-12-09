# Beszel Alert Configuration - COMPLETED

## Summary
Successfully configured comprehensive alert conditions in Beszel for all 4 fleet nodes with Discord webhook notifications enabled.

## Alert Configuration Details

### Alert Thresholds
All alerts are configured with a **90% threshold** for:
- **CPU Usage**: Triggers when CPU usage exceeds 90%
- **Memory Usage**: Triggers when memory usage exceeds 90%
- **Disk Usage**: Triggers when disk usage exceeds 90%

### Systems Covered
All 4 fleet nodes have been configured with identical alert conditions:

1. **swarm-omen** (HP Omen - RTX 3090)
   - CPU Usage: 90%
   - Memory Usage: 90%
   - Disk Usage: 90%

2. **swarm-K53E** (K53)
   - CPU Usage: 90%
   - Memory Usage: 90%
   - Disk Usage: 90%

3. **swarm-beelink** (Beelink - RTX 3060 Ti)
   - CPU Usage: 90%
   - Memory Usage: 90%
   - Disk Usage: 90%

4. **swarm-thinkpad** (ThinkPad - RTX 3070 Ti)
   - CPU Usage: 90%
   - Memory Usage: 90%
   - Disk Usage: 90%

### Total Alerts Configured
- **12 alert conditions** (3 per system × 4 systems)
- All alerts configured for user: `pa109gld1utpuhf`
- All alerts linked to Discord webhook notifications

## Discord Notification Configuration

### Webhook Details
- **Webhook ID**: `1579999080132911227`
- **Webhook URL**: `https://discord.com/api/webhooks/1579999080132911227/aM3pycGV2e_niF2HbriNMxlPG_8HDFJFkIqX0cwGmcDPZrYtVkAqdcLYuxSSlDRwzABC`
- **Beszel Format**: `discord://aM3pycGV2e_niF2HbriNMxlPG_8HDFJFkIqX0cwGmcDPZrYtVkAqdcLYuxSSlDRwzABC@1579999080132911227`

### Database Configuration
- **Location**: `/home/fleet/beszel_data/data.db` on K53
- **Table**: `user_settings`
- **User**: `pa109gld1utpuhf`
- **Status**: ✅ Configured and verified

## Technical Implementation

### Database Schema
The `alerts` table structure:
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

### Alert Insertion Method
Alerts were inserted using direct SQL commands via SSH with sudo privileges:
```sql
INSERT OR REPLACE INTO alerts (created, id, min, name, pending_since, state, system, triggered, updated, user, value) 
VALUES (datetime('now'), '<alert_id>', 90, '<metric_name>', '', '{}', '<system_name>', 0, datetime('now'), 'pa109gld1utpuhf', 0);
```

### Service Restart
- **Action**: Restarted `beszel-hub` container to activate new alert configurations
- **Status**: ✅ Hub restarted successfully

## Verification Status

### Database Verification
```
✅ 12 alerts configured across 4 systems
✅ All alerts set to 90% threshold
✅ Discord webhook configured in user_settings
✅ Beszel hub restarted and running
```

### Expected Behavior
When any metric exceeds 90%:
1. Beszel will detect the threshold breach
2. Alert will be triggered and logged in `alerts_history` table
3. Discord webhook notification will be sent to the home channel
4. Notification will appear in: `#cron-jobs-xplat-msgs` (Channel ID: `1570700030854168659`)

## Monitoring & Testing

### To Test Alert Functionality
1. **Monitor System Metrics**: Watch CPU, memory, and disk usage on any node
2. **Trigger Threshold Breach**: Push a system past 90% usage
3. **Verify Discord Notification**: Check the home channel for alert message
4. **Check Alert History**: Query `alerts_history` table in Beszel database

### To Modify Alert Thresholds
Connect to K53 and modify the database:
```bash
ssh -i /home/swarm/.hermes/ssh/id_ed25519 fleet@100.113.28.11
sudo sqlite3 /home/fleet/beszel_data/data.db
UPDATE alerts SET min = <new_threshold> WHERE id = '<alert_id>';
```

## Related Documentation
- `/home/swarm/ai-projects/ai-homelab-dashboard/docs/BESZEL-DISCORD-NOTIFICATIONS-COMPLETED.md` - Discord webhook setup
- `/home/swarm/ai-projects/ai-homelab-dashboard/docs/HIGH-PRIORITY-TASKS-COMPLETED.md` - Overall task status
- `/home/swarm/ai-projects/ai-homelab-dashboard/docs/DISCORD-WEBHOOK-SETUP.md` - Manual webhook creation guide

## Next Steps
1. **Monitor Alert Functionality**: Watch for Discord notifications when thresholds are breached
2. **Tune Thresholds**: Adjust alert thresholds based on observed patterns
3. **Add More Alert Types**: Consider adding GPU temperature, network usage, or container status alerts
4. **Configure Quiet Hours**: Set up quiet hours to suppress notifications during maintenance windows

## Performance Impact
- **Database Size**: Minimal increase (12 alert records)
- **Memory Usage**: Negligible (alerts are checked periodically)
- **Network Traffic**: Only when alerts trigger (Discord webhook calls)
- **CPU Impact**: Minimal (threshold checks are lightweight)

---
**Configuration Completed**: 2026-12-08 23:52 UTC
**Total Systems**: 4 (Omen, K53, Beelink, Thinkpad)
**Total Alerts**: 12 (3 per system)
**Notification Channel**: Discord #cron-jobs-xplat-msgs