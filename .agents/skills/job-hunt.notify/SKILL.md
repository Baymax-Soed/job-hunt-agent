---
name: job-hunt:notify
description: Send a Slack notification that a job CV is ready for human review and application. Reads job details from YAML frontmatter. Uses SLACK_WEBHOOK_URL env var; falls back to terminal output if not set.
---

# job-hunt:notify

Notify human that a job is ready to review and apply.

Args: `job-hunt:notify {company-slug}/{job-id}`

---

## Memory: Read at Start

Read `companies/{company-slug}/jobs/{job-id}.md` — extract: role title, company, stage, cv-version from YAML frontmatter.

---

## Step 1 — Build message

```json
{
  "text": ":briefcase: *Job ready to apply*\n*Role:* {title}\n*Company:* {company}\n*CV:* companies/{company}/cv/{cv-version}.docx\n*Stage:* {stage}\n*Job ID:* {job-id}\n*Next step:* Review DOCX, then apply at {source-url}"
}
```

---

## Step 2 — Send

```bash
curl -s -X POST "$SLACK_WEBHOOK_URL" \
  -H 'Content-type: application/json' \
  --data '{payload}'
```

If `SLACK_WEBHOOK_URL` is unset or curl fails:
- Print message to terminal
- Remind human: `export SLACK_WEBHOOK_URL="https://hooks.slack.com/services/..."` in shell profile

---

## Step 3 — Confirm

Report: "Notification sent for {title} at {company}" or "Slack not configured — printed to terminal."

---

## Memory: Write at End

Update `.agents/skills/job-hunt/state.md`: note notification sent for this job.
