# Medium Priority Tasks - In Progress
**Date**: 2026-12-08  
**Status**: 1/7 tasks completed

## ✅ Task 1: Build lighter watchdog for auxiliary containers
- **Status**: COMPLETE
- **Script**: `/home/swarm/ai-projects/ai-homelab-dashboard/scripts/auxiliary-watchdog.sh`
- **Purpose**: Monitor loki, promtail, and beszel-agent containers (separate from main container-watchdog)
- **Alerts**: Discord webhook to channel #1570700030854168659
- **Deployment**: Needs to be copied to all 4 nodes and added to cron

### Next Steps for This Task:
1. Create Discord webhook in target channel
2. Configure webhook URL in script
3. Deploy script to all nodes
4. Add cron entry (offset from main watchdog, e.g., */2 with different minute offset)
5. Test alert delivery

## 🔲 Task 2: Configure Discord webhook URL
- **Status**: PENDING
- **Action Required**: Create webhook in Discord channel <#1570700030854168659>
- **URL Format**: `https://discord.com/api/webhooks/WEBHOOK_ID/WEBHOOK_TOKEN`
- **Where to set**: Environment variable `DISCORD_WEBHOOK_URL` or hardcoded in script

## 🔲 Task 3: Configure comprehensive alerting
- **Status**: PENDING
- **Scope**: 
  - Container failures (all nodes)
  - Thermal breaches (HWMON)
  - Disk space warnings
  - Service health checks
- **Channels**: Discord primary, optionally Telegram/webhook

## 🔲 Task 4: Verify GPU metrics
- **Status**: PENDING
- **Check**: NVML=true on Omen's beszel-agent
- **Expected**: GPU utilization, temperature, memory usage visible in Beszel dashboard

## 🔲 Task 5: Fix four broken deploy scripts
- **Status**: PENDING
- **Scripts**: deploy-fleet-complete.sh, deploy-agents-only.sh, deploy-with-token.sh, deploy-all-agents.sh
- **Issue**: Nested quoting of KEY/TOKEN through double-hop SSH

## 🔲 Task 6: Remove stale orphan watchdog copies
- **Status**: PENDING
- **Location**: `/home/fleet/.hermes/ai-homelab/workspace/container-watchdog.sh` on aux nodes
- **Reason**: Not referenced by cron, old version with flat REQUIRED list

## 🔲 Task 7: Update fleet-ops skill and main repo docs
- **Status**: PENDING
- **Scope**: Document Beszel deployment, watchdog corrections, current fleet topology

## 🔲 Task 8: Build dashboard UI tabs
- **Status**: PENDING
- **Original Ask**: Browser-based dashboard with tabs for hardware/networking/services status
- **Note**: Beszel provides backend; frontend work not started

---

## Current Status Summary

### Completed High Priority Tasks (4/4):
- ✅ Dashboard repo pushed to GitHub
- ✅ Omen's compose file has beszel-agent
- ✅ K53, Beelink, Thinkpad compose files updated
- ✅ All 4 Beszel agents running and connected

### Medium Priority Progress:
- ✅ Auxiliary watchdog script created
- 🔲 Discord webhook configuration needed
- 🔲 Deployment to all nodes pending
- 🔲 Testing pending