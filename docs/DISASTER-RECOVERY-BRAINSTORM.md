# AI Homelab Disaster Recovery Plan (Brainstorm)

## Current State Assessment

### What We Have
- **4 nodes**: Omen (orchestrator), K53 (hub + LB), Beelink, Thinkpad
- **Monitoring**: Beszel hub on K53, agents on all nodes
- **Log aggregation**: Loki + Promtail on Omen
- **Alerting**: Discord webhook → #cron-jobs-xplat-msgs
- **Git repo**: Omen hosts authoritative repo, pushes to GitHub
- **Container watchdog**: Node-aware script on all 4 nodes (cron */2)

### Single Points of Failure
1. **K53** — hosts Beszel hub + nginx LB + Ollama. If K53 dies:
   - No monitoring alerts
   - No load-balanced Ollama delegation
   - K53's own Ollama becomes unreachable
2. **Omen** — hosts git repo + Loki + Promtail + hermes-gateway. If Omen dies:
   - No Discord bot (can't receive alerts)
   - No log aggregation
   - No git push capability
3. **Tailscale** — if tailnet goes down, all node-to-node communication fails

## Recovery Scenarios

### Scenario 1: K53 Dies
**Impact**: Lose monitoring, LB, and K53's Ollama
**Recovery**:
- **Immediate**: Agents on other nodes will buffer stats locally (beszel-agent has local SQLite)
- **Short-term**: Restart K53 → containers auto-restart (`restart=unless-stopped`)
- **Long-term**: Consider moving Beszel hub to Omen (more critical node)

**Mitigation**:
- Add K53 to watchdog REQUIRED on other nodes? (No — watchdog only checks local containers)
- Document manual Beszel hub recovery steps
- Consider running a second Beszel hub on Omen as backup

### Scenario 2: Omen Dies
**Impact**: Lose Discord bot, log aggregation, git repo
**Recovery**:
- **Immediate**: No Discord alerts (can't notify!)
- **Short-term**: Restart Omen → containers auto-restart
- **Long-term**: Git repo is on GitHub, can clone from any node

**Mitigation**:
- Discord bot token is in `/home/swarm/.hermes/.env` (bind-mounted, survives container restart)
- Git repo can be cloned from GitHub to any node
- Loki/Promtail data is in Docker volumes (survives container restart)

### Scenario 3: Beelink or Thinkpad Dies
**Impact**: Lose one Ollama endpoint, reduced delegation capacity
**Recovery**:
- nginx LB on K53 will mark the node as down (passive health check)
- Other nodes continue serving
- Restart the dead node → containers auto-restart

**Mitigation**:
- nginx LB already handles this gracefully
- Ollama models are in named volumes (persist across container restart)

### Scenario 4: Tailscale Goes Down
**Impact**: All node-to-node communication fails
**Recovery**:
- Nodes can't reach each other by Tailscale IP
- Local operations still work (Ollama on localhost, local containers)
- Restart tailscaled on affected nodes

**Mitigation**:
- Tailscale is generally reliable
- Consider having a fallback LAN IP configuration (not implemented)

### Scenario 5: GitHub Goes Down / Repo Lost
**Impact**: Can't push/pull git repo
**Recovery**:
- Local repo on Omen still works
- Can create new GitHub repo and push
- Can clone from any node that has the repo

**Mitigation**:
- Regular backups of the repo (not implemented)
- Consider mirroring to a second git host (not implemented)

## Backup Strategy (Proposed)

### What to Backup
1. **Beszel database**: `/home/fleet/beszel_data/data.db` on K53
2. **Hermes config**: `/home/swarm/.hermes/` on Omen (contains tokens, config)
3. **Git repos**: `/home/swarm/ai-homelab` and `/home/swarm/ai-projects/ai-homelab-dashboard`
4. **Docker volumes**: Ollama model data, Loki chunks

### Backup Method Options
1. **Rclone to cloud** (already have rclone scripts for Obsidian vault)
2. **Git bundle** (for repos)
3. **Tar + scp to another node** (for configs)
4. **Snapshot ZFS/btrfs** (if using those filesystems)

### Recommended Approach
- **Daily**: Git push to GitHub (already happening via autocommit script)
- **Weekly**: Tar backup of `.hermes/` and `beszel_data/` to a fifth location (or cloud)
- **Monthly**: Full system snapshot (if feasible)

## Runbook: Recovering from Major Failure

### If K53 is Dead and Won't Restart
1. Move Beszel hub to Omen:
   ```bash
   # On Omen
   docker run -d --name beszel-hub --restart=unless-stopped \
     -v /home/fleet/beszel_data:/beszel_data \
     -p 8090:8090 \
     henrygd/beszel:latest
   ```
2. Update agent HUB_URL on all nodes to point to Omen
3. Recreate agent containers with new HUB_URL

### If Omen is Dead and Won't Restart
1. Promote Beelink or Thinkpad to orchestrator:
   - Update hermes config to use Discord bot token
   - Start hermes-gateway instead of hermes-sub
2. Clone git repo from GitHub to the new orchestrator
3. Update all configs to point to the new orchestrator IP

### If All Nodes Are Dead
1. Start with one node (any)
2. Restore `.hermes/` from backup
3. Restore Beszel DB from backup
4. Clone git repos from GitHub
5. Start containers in order: Ollama → Beszel agents → Beszel hub → hermes-gateway

## Monitoring the Monitoring
- **Beszel hub health**: `curl http://100.113.28.11:8090/api/health`
- **Agent connectivity**: Check `docker logs beszel-agent-*` for "WebSocket connected"
- **Discord webhook**: Periodic test message (cron job?)
- **Loki ingestion**: `curl http://100.115.186.34:3100/loki/api/v1/labels`

## Open Questions
1. Should we run a second Beszel hub on Omen for redundancy?
2. Should we implement automated backups (rclone to cloud)?
3. Should we add a fifth "witness" node just for backups?
4. What's the RTO/RPO we're targeting?
5. Do we need off-site backup (cloud) or is local backup sufficient?

## Next Steps
- [ ] Decide on backup strategy and implement
- [ ] Document recovery runbooks in TROUBLESHOOTING.md
- [ ] Test recovery scenarios (dry run)
- [ ] Consider adding a witness/backup node
- [ ] Implement automated health checks (cron → Discord)