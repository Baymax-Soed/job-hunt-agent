#!/usr/bin/env bash
# Post ONE plain-text message to Slack.
# Usage: notify.sh "message"
# - Webhook comes only from the SLACK_WEBHOOK_URL environment variable.
# - The message is JSON-encoded here (never spliced into JSON by hand), Slack control
#   characters (& < >) are escaped, and link previews are disabled.
# - Posts only to https://hooks.slack.com/. Falls back to printing if unset.
set -euo pipefail
msg="${1:-}"
[ -n "$msg" ] || { echo "usage: notify.sh MESSAGE" >&2; exit 2; }
if [ -z "${SLACK_WEBHOOK_URL:-}" ]; then
  printf '%s\n' "$msg"
  echo "Slack not configured (SLACK_WEBHOOK_URL unset): printed to terminal." >&2
  exit 0
fi
case "$SLACK_WEBHOOK_URL" in
  https://hooks.slack.com/*) ;;
  *) echo "SLACK_WEBHOOK_URL must start with https://hooks.slack.com/" >&2; exit 2 ;;
esac
payload="$(python3 -I -c 'import json,sys
t = sys.argv[1][:3000].replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
print(json.dumps({"text": t, "unfurl_links": False, "unfurl_media": False}))' "$msg")"
curl -fsS -X POST -H 'Content-type: application/json' --data "$payload" "$SLACK_WEBHOOK_URL" >/dev/null
