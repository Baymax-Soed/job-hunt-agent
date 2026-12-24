# job-hunt-agent

A job-search agent for Claude Code: find postings, save each job description, write a tailored, fact-checked CV for each one, prepare interview answers, and keep a tracker of every job. Every CV claim has to trace back to a facts file you write, so nothing gets invented.

> **Use this repo as a template, and keep your copy private.**
> Click **Use this template → Create a new repository** and choose **Private**. Do **not** fork it: a fork of a public repo is always public, so your facts, CVs and job notes would be exposed. Never commit your real `facts/` or `companies/` content to a public repository.

Everything in this folder is a fictional example (Alex Example, Acme Cloud, Example Co). Replace it with your own details.

## Works with
Built for **Claude Code**: the skills, the agent definition and the scheduling guide assume it. It is written to be as agent-agnostic as possible, though:
- `AGENTS.md` holds all project instructions, so other agents (Codex, Cursor, Gemini CLI, and others) can follow it. That path is less tested.
- `CLAUDE.md` is a one-line pointer to `AGENTS.md`.
- The agent definition and workflows are plain markdown in `.agents/`. Claude Code finds them through the `.claude/agents` and `.claude/skills` links; other agents are told in `AGENTS.md` to open the file and follow it.

Contributions that make it work better with other agents are welcome.

## What's inside
- **An agent definition** (`.agents/agents/job-hunt-agent.md`): role, guardrails and start-up routine. It will not apply to jobs or message anyone on your behalf.
- **Four workflows** (`.agents/skills/`): pipeline, capture-jobs, tailor-cv, prep-interview.
- **Scheduling guidance** (`schedule/`): how to run the pipeline automatically with Claude Code's built-in scheduled tasks.
- **Your facts** (`facts/`): the only source the CV writer may use, plus your own rules.

## What you need
- [Claude Code](https://claude.com/claude-code) (primary target), or another coding agent that reads `AGENTS.md`
- [uv](https://docs.astral.sh/uv/) to build the Word documents: `brew install uv`
- Optional: a browser tool for your agent (to scan job sites while signed in)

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
| Do everything: scan and tailor | "Run job-hunt:pipeline" |
| Capture only the URLs you pasted into `backlog.md` | "Run job-hunt:pipeline --backlog-only" |
| Scan sites for new jobs, nothing else | "Run job-hunt:capture-jobs" |
| Write a CV for one job | "Run job-hunt:tailor-cv company/job-id" |
| Prepare interview answers | "Run job-hunt:prep-interview company/job-id" |

Typical day: paste a few job URLs into `backlog.md`, run the pipeline with `--backlog-only`, review the Word files in `companies/<company>/cv/`, apply, then change `stage:` to `applied` in the job's file.

## Run it on a schedule
See `schedule/README.md` for Claude Code's built-in scheduled tasks (cloud `/schedule` and session `/loop`) and the prompt to use. Start with `--backlog-only`, and review the output before you act on it. Scheduled runs only capture and draft CVs; they never apply and never edit your facts.

## What a CV run does
1. Classifies the employer (vendor, customer or consultancy) and words your achievements for that side.
2. Drafts a CV from `facts/master.md`, checks it as an ATS, a recruiter, a hiring manager and a sceptical peer.
3. Runs a pass/fail gate: format, tone, facts, sources, chronology.
4. Logs anything you cannot evidence in `gaps.md` (never on the CV), and exports a Word file.

## Where things live
See the folder map in `AGENTS.md`. The workflows and CV builder are in `.agents/skills/`; the walkthrough example is `companies/example-co/`.

## Contributing
Contributions are welcome, especially better support for agents other than Claude Code, more job sites, and CV improvements. See `CONTRIBUTING.md`.

## License
MIT, see `LICENSE`.

## Tips
- When the agent gets a CV wrong, tell it, and ask it to add the lesson to `facts/cv-rules.md`. The same mistake then stops recurring.
- Keep `index.md` current: every workflow reads it first.
- Your CVs and fact files hold personal data. Keep your copy of this project in a **private** repository, and never fork this one (forks of a public repo are public).
- If you zip this folder for someone on Windows, the `.claude/` links may not survive. Recreate them with `ln -s ../.agents/skills .claude/skills` and `ln -s ../.agents/agents .claude/agents` (or copy the folders), or skip it if you don't use Claude Code.
