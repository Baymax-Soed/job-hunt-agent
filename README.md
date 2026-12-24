# job-hunt-agent

A job-search agent that works with any coding agent.

An agent-driven project that runs a job search end to end: find postings, save each job description, write a tailored CV for each one, prepare interview answers, and notify you. Every CV claim has to trace back to a facts file you write, so nothing gets invented.

Everything in this folder is a fictional example (Alex Example, Acme Cloud, Example Co). Replace it with your own details.

## Works with
Any agent that reads `AGENTS.md`: Claude Code, Codex, Cursor, Gemini CLI, and others.
- `AGENTS.md` holds all project instructions.
- `CLAUDE.md` is a one-line pointer to it, for Claude Code.
- The agent definition and workflows are plain markdown in `.agents/`. Claude Code finds them through the `.claude/agents` and `.claude/skills` links; other agents are told in `AGENTS.md` to open the file and follow it.

## What's inside
- **An agent definition** (`.agents/agents/job-hunt-agent.md`): role, guardrails and start-up routine. It will not apply to jobs or message anyone on your behalf.
- **Five workflows** (`.agents/skills/`): pipeline, capture-jobs, tailor-cv, prep-interview, notify.
- **A schedule** (`schedule/`): run the pipeline automatically with cron or launchd.
- **Your facts** (`facts/`): the only source the CV writer may use, plus your own rules.

## What you need
- A coding agent of your choice
- [uv](https://docs.astral.sh/uv/) to build the Word documents: `brew install uv`
- Optional: a browser tool for your agent (to scan job sites while signed in), and a Slack incoming webhook

## 5-minute setup
1. Open this folder in your agent.
2. Edit **`facts/master.md`**: your contact details, experience, certifications. This is the only source the CV writer may use.
3. Edit **`facts/cv-rules.md`**: what to show or leave out, confidentiality, how to word achievements for different employers, and traps to avoid.
4. Edit **`site-index.md`**: the Target Profile (seniority, domains, locations), keywords and sites to scan.
5. Delete the example: the `companies/example-co/` folder and the example rows in `index.md` and `gaps.md`.

## How to use it
Ask your agent to run a workflow by name. In Claude Code you can also type it as a slash command, e.g. `/job-hunt:pipeline`.

| You want to | Say |
|---|---|
| Do everything: scan, tailor, notify | "Run job-hunt:pipeline" |
| Capture only the URLs you pasted into `backlog.md` | "Run job-hunt:pipeline --backlog-only" |
| Scan sites for new jobs, nothing else | "Run job-hunt:capture-jobs" |
| Write a CV for one job | "Run job-hunt:tailor-cv company/job-id" |
| Prepare interview answers | "Run job-hunt:prep-interview company/job-id" |
| Send yourself a Slack ping | "Run job-hunt:notify company/job-id" |

Typical day: paste a few job URLs into `backlog.md`, run the pipeline with `--backlog-only`, review the Word files in `companies/<company>/cv/`, apply, then change `stage:` to `applied` in the job's file.

## Run it on a schedule
`schedule/run-pipeline.sh` runs the pipeline unattended through your agent's headless mode. Scheduled runs only capture and draft CVs; they never apply, never ask questions, never edit your facts or scripts, and cannot touch Slack (the runner sends the notification and flags any change to protected files). Start with `DRY_RUN=1 schedule/run-pipeline.sh`, then follow `schedule/README.md`: either cron/launchd with the script, or Claude Code's native `/schedule` (cloud, needs a private GitHub repo) and `/loop` (local, while a session is open).

## What a CV run does
1. Classifies the employer (vendor, customer or consultancy) and words your achievements for that side.
2. Drafts a CV from `facts/master.md`, checks it as an ATS, a recruiter, a hiring manager and a sceptical peer.
3. Runs a pass/fail gate: format, tone, facts, sources, chronology.
4. Logs anything you cannot evidence in `gaps.md` (never on the CV), and exports a Word file.

## Where things live
See the folder map in `AGENTS.md`. The workflows and CV builder are in `.agents/skills/`; the walkthrough example is `companies/example-co/`.

## License
MIT, see `LICENSE`.

## Tips
- When the agent gets a CV wrong, tell it, and ask it to add the lesson to `facts/cv-rules.md`. The same mistake then stops recurring.
- Keep `index.md` current: every workflow reads it first.
- Your CVs and fact files hold personal data. Keep this project private.
- If you zip this folder for someone on Windows, the `.claude/` links may not survive. Recreate them with `ln -s ../.agents/skills .claude/skills` and `ln -s ../.agents/agents .claude/agents` (or copy the folders), or skip it if you don't use Claude Code.
