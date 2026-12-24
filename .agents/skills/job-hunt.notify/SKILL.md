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

Plain text, one string (do not build JSON by hand; job titles and companies come from untrusted web pages):

```
:briefcase: Job ready to apply
Role: {title}
Company: {company}
CV: companies/{company}/cv/{cv-version}.docx
Stage: {stage}
Job ID: {job-id}
Next step: Review the DOCX, then apply at {source-url}
```

---

## Step 2 — Send

```bash
.agents/skills/job-hunt/scripts/notify.sh "{message}"
```

The script reads the webhook from `SLACK_WEBHOOK_URL`, JSON-encodes the message safely, and posts only to `https://hooks.slack.com/`. Do not call `curl` yourself.

If `SLACK_WEBHOOK_URL` is unset or the post fails:
- The script prints the message to the terminal
- Remind human: `export SLACK_WEBHOOK_URL="https://hooks.slack.com/services/..."` in shell profile

---

## Step 3 — Confirm

Report: "Notification sent for {title} at {company}" or "Slack not configured — printed to terminal."

---

## Memory: Write at End

Update `.agents/skills/job-hunt/state.md`: note notification sent for this job.
