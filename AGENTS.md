# job-hunt-agent — Agent Instructions

> This file is the single source of project instructions for any coding agent (Claude Code, Codex, Cursor, Gemini CLI, etc.). Tool-specific files such as `CLAUDE.md` only point here.

## Purpose
Automate the end-to-end job search workflow: discover → capture JD → tailor CV → interview prep → notify → apply.

## Read first, every session
1. `.agents/skills/job-hunt/state.md` — last scan, open actions
2. `index.md` — pipeline state for every job
3. The workflow file for whatever you were asked to do (table below)

## Folder map
```
./
  AGENTS.md              ← this file (CLAUDE.md just points here)
  index.md               ← master job status tracker (update after every action)
  site-index.md          ← target profile, search keywords, career sites
  backlog.md             ← job URLs the human pasted, to capture directly
  gaps.md                ← requirements the candidate cannot evidence, with a decision per gap
  facts/
    master.md            ← authoritative CV fact source
    xyz-format.md        ← optional XYZ-format bullet library
    cv-rules.md          ← disclosure policy, confidentiality, framing and fact-check rules
  companies/             ← one folder per company
    {company}/
      jobs/{job-id}.md       ← JD + extracted requirements + YAML status frontmatter
      jobs/{job-id}-prep.md  ← interview prep (created by prep-interview)
      cv/vN.md               ← tailored CV markdown
      cv/vN.docx / cv-*.docx ← built DOCX
      cv/vN-jobs.md          ← which job-ids this CV version covers
  .agents/agents/        ← the agent definition (job-hunt-agent.md)
  .agents/skills/        ← the job-hunt workflows and scripts (tool-neutral)
  .claude/agents, .claude/skills  ← symlinks to the above, so Claude Code auto-discovers them
  schedule/              ← run the pipeline on a schedule (cron / launchd), see schedule/README.md
```

`companies/example-co/` and the example rows in `index.md` / `gaps.md` are fictional. Delete them once real data exists.

## The agent
Your role, guardrails and start-up routine are defined in `.agents/agents/job-hunt-agent.md`. Read it and act as that agent. It covers interactive and scheduled runs.

## Workflows
Each workflow is a plain-markdown file with numbered steps. **To run one, open its `SKILL.md` and follow it exactly.** Agents with native skill support (e.g. Claude Code) load them automatically.

| Workflow | File | When to use |
|---|---|---|
| `job-hunt:pipeline` | `.agents/skills/job-hunt.pipeline/SKILL.md` | Full run: scan → tailor → notify. Flags: `--scan-only`, `--backlog-only`, `--cv-only`, `--prep-only` |
| `job-hunt:capture-jobs` | `.agents/skills/job-hunt.capture-jobs/SKILL.md` | Discover and capture new JDs (`--backlog` for backlog.md only) |
| `job-hunt:tailor-cv` | `.agents/skills/job-hunt.tailor-cv/SKILL.md` | Tailor and export a CV for one job: `{company}/{job-id}` |
| `job-hunt:prep-interview` | `.agents/skills/job-hunt.prep-interview/SKILL.md` | STAR interview prep for one job |
| `job-hunt:notify` | `.agents/skills/job-hunt.notify/SKILL.md` | Slack notification for a cv-ready job |

Plugin manifest: `.agents/skills/job-hunt/plugin.md`.

## Scheduled runs
`schedule/run-pipeline.sh` runs the pipeline headlessly through an agent CLI (claude, codex or gemini) and is meant for cron or launchd. Scheduled runs are unattended: they capture and tailor, but never apply, never ask questions, never edit `facts/` or the scripts, and never touch Slack (the runner sends the notification and checks that protected files are unchanged). The prompt is in `schedule/prompt.md`. Setup and permissions, including Claude Code's native scheduled tasks, are in `schedule/README.md`.

## Tools the workflows assume
The workflows describe goals, not specific tools. Use whatever your agent has:
- **Browsing** (capture-jobs): any browser-automation tool that can open pages, read text and use a signed-in session (a Chrome extension, Playwright, DevTools MCP, etc.).
- **Shell** to run `uv run` (CV builder) and, for notifications, `.agents/skills/job-hunt/scripts/notify.sh` (never call `curl` directly). Needs `uv` installed.
- **File read/write** for the markdown trackers.
If no browser tool exists, process `backlog.md` by asking the human to paste job text.

## Key rules
- **Facts source of truth:** `facts/master.md`. Never put content on a CV that is not traceable to it.
- **No fabrication:** every CV bullet must map to a real fact. Combining two true facts into a stronger claim counts as fabrication.
- **Gaps stay out of the CV:** record them in `gaps.md` and handle them in interview prep.
- **Confidentiality:** follow `facts/cv-rules.md`. Anything `master.md` marks "omit from CV" must never appear in a CV.
- **Corrections become rules:** when the human corrects a CV, add the lesson to `facts/cv-rules.md` so it applies to every future CV.
- **Ask before outward actions:** never apply to a job, send a message, or post anything on the human's behalf without explicit confirmation.
- **Keep trackers current:** update `index.md` and `state.md` after every action.
- **DOCX output:** `uv run .agents/skills/job-hunt/scripts/build_cv.py -i companies/X/cv/vN.md` (human style by default; `-s ats` for a plain submission file).

## Setup checklist
- [ ] Install uv: `brew install uv`
- [ ] Replace the example content in `facts/master.md` with real details
- [ ] Edit `facts/cv-rules.md` (disclosure, confidentiality, framing, fact-check rules)
- [ ] Edit `site-index.md`: Target Profile, keywords, sites
- [ ] Optional: set `SLACK_WEBHOOK_URL` in the shell profile for notifications
- [ ] Optional: give the agent a browser tool signed in to LinkedIn for site scanning
- [ ] Delete `companies/example-co/` and the example rows in `index.md` and `gaps.md`
