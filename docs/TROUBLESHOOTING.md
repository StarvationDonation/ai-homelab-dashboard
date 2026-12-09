# AI Homelab Troubleshooting Guide

## Beszel Monitoring Stack

### Agent Not Connecting to Hub (401 errors)
**Symptom**: Agent logs show `WebSocket connection failed err="unexpected status code: 401"`

**Cause**: Wrong TOKEN in `/home/fleet/beszel_agent.env`

**Fix**:
1. Get correct token from hub: Check Beszel web UI → Settings → Tokens
2. Update env file on the affected node:
   ```bash
   ssh fleet@<node-ip> "sudo nano /home/fleet/beszel_agent.env"
   # Update TOKEN=*** line
   ```
3. **Recreate the container** (Docker bakes env at create time, restart won't work):
   ```bash
   ssh fleet@<node-ip> "docker stop beszel-agent-<node> && docker rm beszel-agent-<node>"
   # Then recreate with docker run --env-file /home/fleet/beszel_agent.env ...
   ```

### GPU Metrics Not Appearing
**Symptom**: No GPU data in Beszel dashboard, agent logs show "NVML not supported on this platform"

**Cause**: Using default `henrygd/beszel-agent:latest` image (Alpine/musl-based, can't run glibc nvidia-smi)

**Fix**: Use the NVIDIA-specific image:
```bash
docker run -d --name beszel-agent-<node> --restart=unless-stopped \
  --network host --gpus all \
  --env-file /home/fleet/beszel_agent.env \
  -v /var/run/docker.sock:/var/run/docker.sock:ro \
  -v /home/fleet/beszel_agent_data:/var/lib/beszel-agent \
  henrygd/beszel-agent-nvidia:latest
```

### Discord Notifications Not Firing
**Symptom**: Alerts trigger in Beszel but no Discord messages arrive

**Checklist**:
1. Verify webhook is configured: `sudo sqlite3 /home/fleet/beszel_data/data.db "SELECT settings FROM user_settings;"`
   - Should contain `"discord":"discord://[REDACTED]@<webhook-id>"`
2. Verify alert thresholds are reasonable (not set to 0 or infinity)
3. Check Beszel hub logs: `docker logs beszel-hub 2>&1 | grep -i discord`
4. Test webhook directly: `curl -X POST -d '{"content":"test"}' https://discord.com/api/webhooks/<id>/<token>`

## Container Watchdog

### Watchdog Not Running
**Symptom**: Containers die and aren't restarted

**Check**:
1. Is cron running? `sudo systemctl status cron`
2. Is the cron job installed? `crontab -l | grep watchdog`
3. Check logs: `cat ~/.hermes/logs/container-watchdog.log`
4. Manual test: `/usr/local/bin/container-watchdog.sh`

### Watchdog Restarting Wrong Containers
**Symptom**: Watchdog keeps restarting containers that don't exist on this node

**Cause**: Wrong REQUIRED set in the watchdog script

**Fix**: The node-aware watchdog script should auto-detect hostname. If it's using the wrong REQUIRED set:
```bash
ssh fleet@<node-ip> "sudo nano /usr/local/bin/container-watchdog.sh"
# Verify the case statement matches the actual hostname
# hostname should match one of: swarm-omen, swarm-K53E, swarm-beelink, swarm-thinkpad
```

## Ollama

### Model Not Loading / Empty Responses
**Symptom**: Ollama returns empty content or hangs

**Cause**: Thinking models (qwen3:*) need `think: false` in the request

**Fix**: Add top-level `"think": false` to the API request:
```bash
curl -s http://<node-ip>:11434/api/chat -d '{
  "model": "qwen3:8b",
  "stream": false,
  "think": false,
  "messages": [{"role": "user", "content": "..."}]
}'
```

### Ollama Container Not Starting
**Symptom**: `docker ps` shows ollama container exited

**Check**:
1. Logs: `docker logs ollama 2>&1 | tail -20`
2. GPU access: `docker exec ollama nvidia-smi` (should show GPU)
3. Port conflict: `sudo ss -tlnp | grep 11434`

### VRAM Not Pinned (Model Unloads Between Requests)
**Symptom**: First request is slow, subsequent requests are fast (or vice versa)

**Cause**: `OLLAMA_KEEP_ALIVE` not set or set to a short duration

**Fix**: Ensure the ollama container has `OLLAMA_KEEP_ALIVE=-1` in its environment:
```bash
docker inspect ollama --format '{{json .Config.Env}}' | grep KEEP_ALIVE
```

## Network / Tailscale

### Can't SSH to a Node
**Symptom**: `ssh fleet@<ip>` fails with "Permission denied (publickey)"

**Checklist**:
1. Is the node online? `ping <tailscale-ip>`
2. Is Tailscale running? `sudo tailscale status`
3. Is the correct key being used? `ssh -i /home/swarm/.hermes/ssh/id_ed25519 ...`
4. Check authorized_keys on the target: `ssh fleet@<ip> "cat ~/.ssh/authorized_keys"`

### Tailscale IP Changed
**Symptom**: Nodes unreachable at expected IPs

**Fix**: Tailscale IPs are stable per-device, but if a node was re-registered:
```bash
ssh fleet@<node-ip> "tailscale ip -4"
# Update fleet-ops skill and any hardcoded IPs
```

## Docker / Compose

### Container Name Conflict
**Symptom**: `docker run` fails with "container name already in use"

**Fix**: Remove the old container first:
```bash
docker rm -f <container-name>
```

### Compose File Not Found
**Symptom**: `docker compose up` fails with "no configuration file found"

**Fix**: Ensure you're in the right directory or specify the file:
```bash
docker compose -f /home/swarm/ai-homelab/docker-compose.yml up -d
```

## Discord Gateway

### Gateway Not Connecting
**Symptom**: Discord bot not responding, gateway container exited

**Check**:
1. Container status: `docker ps -a | grep hermes`
2. Logs: `docker logs hermes-gateway 2>&1 | tail -30`
3. Token valid: Check `DISCORD_BOT_TOKEN` in `/home/swarm/.hermes/.env`
4. Restart: `docker restart hermes-gateway`

### Gateway in Sleep Loop
**Symptom**: Container is "Up" but not actually running the gateway

**Cause**: Regression to `while true; do sleep 3600; done` pattern

**Fix**: Rebuild from compose file:
```bash
docker compose -f /home/fleet/<nodename>-hermes-sub.yml up -d --force-recreate
```

## Quick Diagnostic Commands

### Check All Nodes
```bash
for ip in 100.115.186.34 100.113.28.11 100.86.127.118 100.125.173.120; do
  echo "=== $ip ==="
  ssh -i /home/swarm/.hermes/ssh/id_ed25519 -o BatchMode=yes -o ConnectTimeout=5 fleet@$ip \
    "hostname && docker ps --format '{{.Names}}' | sort | tr '\n' ' ' && echo ''"
done
```

### Check Beszel Hub Health
```bash
ssh fleet@100.113.28.11 "curl -s http://localhost:8090/api/health"
```

### Check Ollama Models
```bash
for ip in 100.115.186.34 100.113.28.11 100.86.127.118 100.125.173.120; do
  echo "=== $ip ==="
  curl -s http://$ip:11434/api/tags | jq -r '.models[].name' 2>/dev/null || echo "unreachable"
done
```

### Check Discord Webhook
```bash
# Test webhook directly (replace with actual webhook URL)
curl -X POST -H "Content-Type: application/json" \
  -d '{"content":"Test from troubleshooting"}' \
  https://discord.com/api/webhooks/<webhook-id>/<webhook-token>
```