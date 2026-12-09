# Discord Webhook Setup for Beszel Notifications

## Problem
The Discord bot token in `/home/swarm/.hermes/.env` doesn't have permission to create webhooks in the home channel (`cron-jobs-xplat-msgs`, ID `1570700030854168659`). Discord error 1010 = "disallowed".

## Manual Setup Required

### Step 1: Create Discord Webhook
1. Open Discord in your browser
2. Navigate to the **cron-jobs-xplat-msgs** channel
3. Click the channel name → **Integrations** → **Webhooks**
4. Click **New Webhook**
5. Name it: `Beszel Notifications`
6. Click **Copy Webhook URL**

### Step 2: Extract Credentials from Webhook URL
The webhook URL format is:
```
https://discord.com/api/webhooks/<webhook-id>/<webhook-token>
```

For Beszel, convert to this format:
```
discord://<webhook-token>@<webhook-id>
```

### Step 3: Configure Beszel Hub
1. Access the Beszel web UI at: `http://100.113.28.11:8090`
2. Log in (credentials should be in the Beszel documentation or database)
3. Navigate to **Settings** → **Notifications**
4. Add Discord notification with the converted format: `discord://<token>@<id>`

### Alternative: Direct Database Access
If you can access the Beszel database on K53:
- Location: `/home/fleet/beszel_data/` or similar
- Look for SQLite database file
- Insert notification configuration directly

## Verification
Once configured, test with:
```bash
curl -X POST "https://discord.com/api/webhooks/<webhook-id>/<webhook-token>" \
  -H "Content-Type: application/json" \
  -d '{"content":"Test notification from Beszel"}'
```

## Current Status
- ✅ All 4 Beszel agents connected to hub
- ✅ Container watchdog deployed and working
- ❌ Discord webhook creation blocked (bot lacks permissions)
- ⏳ Need manual webhook creation in Discord UI