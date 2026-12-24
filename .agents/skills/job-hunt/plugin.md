---
name: job-hunt
version: 1.0
description: End-to-end job search automation plugin. Scans career sites, tailors CVs, prepares interview answers, and sends notifications. Designed to run as a scheduled loop.
---

# job-hunt Plugin

## Skills

| Workflow | Alias | When to use |
|---|---|---|
| `job-hunt:pipeline` | `/pipeline` | Full run: scan → tailor → notify. Entry point for scheduled loop. |
| `job-hunt:capture-jobs` | `/capture-jobs` | Discover and capture new JDs only. |
| `job-hunt:tailor-cv {company}/{job-id}` | `/tailor-cv` | Tailor and export CV for a specific job. |
| `job-hunt:prep-interview {company}/{job-id}` | `/prep-interview` | STAR interview prep for a specific job. |
| `job-hunt:notify {company}/{job-id}` | `/notify` | Send Slack notification for a cv-ready job. |

---

## Memory Contract

This plugin is self-contained. Its full state can be restored from these files:

### Configuration (human-maintained)
| File | Purpose |
|---|---|
| `site-index.md` | Enabled job sites and search keywords — toggle `[x]`/`[ ]` |
| `facts/master.md` | Authoritative candidate facts — source of truth for all CV content |
| `facts/xyz-format.md` | Pre-written XYZ-format bullet library |

### Runtime state (plugin-maintained)
| File | Purpose |
|---|---|
| `index.md` | Master job pipeline table — single source of truth for all job stages |
| `companies/{company}/jobs/{job-id}.md` | Individual job record with YAML status frontmatter |
| `companies/{company}/cv/vN.md` | Tailored CV markdown per company per version |
| `companies/{company}/cv/vN.docx` | Built DOCX output |
| `companies/{company}/cv/vN-jobs.md` | Batch manifest: which job-ids share this CV version |
| `.agents/skills/job-hunt/state.md` | Plugin session log: last scan, pending actions, notes |

### Scripts
| File | Purpose |
|---|---|
| `.agents/skills/job-hunt/scripts/build_cv.py` | CV DOCX builder — run via `uv run` |
| `.agents/skills/job-hunt/scripts/notify.sh` | Safe Slack poster: webhook from env only, JSON-encoded, hooks.slack.com only |

---

## Session Bootstrap

At the start of any session invoking this plugin:
1. Read `.agents/skills/job-hunt/state.md` — check last scan date and any pending actions
2. Read `index.md` — understand current pipeline state
3. Read `site-index.md` — note which sites and keywords are enabled

At the end of any session:
1. Update `state.md` with: last action taken, date, any open items for next session
2. Confirm `index.md` reflects all stage changes made this session

---

## Packaging Notes

To install this plugin in another project:
1. Copy the whole `.agents/skills/` folder into the target project (and, for Claude Code, link it: `ln -s ../.agents/skills .claude/skills`; also copy `.agents/agents/` and `schedule/` if you want the agent definition and scheduling)
2. Create `facts/master.md` and `facts/xyz-format.md` with candidate facts
3. Create `site-index.md` with target sites and keywords
4. Create `index.md` (empty table)
5. Create `companies/` directory
6. Ensure `uv` is installed (`brew install uv`)
