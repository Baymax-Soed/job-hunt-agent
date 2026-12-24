# Scheduling with Claude Code

Run the pipeline automatically (for example every weekday morning) so new postings are captured and CVs are drafted without you opening Claude Code. This uses Claude Code's built-in scheduling. There is no shell script or cron setup to maintain.

The prompt to give a scheduled run is in [`prompt.md`](prompt.md). Replace `{MODE}` with `--backlog-only` (recommended), or leave it empty for a full site scan.

## Two ways to schedule

| | Cloud scheduled task (`/schedule`) | Session loop (`/loop`) |
|---|---|---|
| Runs when | On a schedule, even if your laptop is off | Only while that Claude Code session stays open |
| Runs where | In the cloud, against a **GitHub copy of this repo** | Your machine, in this folder |
| Local files, `uv`, signed-in browser | No (cloud checkout only) | Yes |
| Good for | Daily `--backlog-only` runs | Short bursts while you are working |

### Set up a cloud scheduled task
1. Your repo must be on GitHub and **private** (it will hold your facts and CVs).
2. In Claude Code, type `/schedule`, paste the prompt from `prompt.md` with `{MODE}` set to `--backlog-only`, pick the repo, and choose a time (for example weekdays 08:00).
3. Make sure `uv` is available in the task's environment so CVs can be built. If it is not, the task can still capture jobs and draft the CV markdown.
4. Run it once manually and read the result before trusting the schedule.

You can also just ask Claude Code: *"Set up a scheduled task for this repo using schedule/prompt.md, weekdays at 08:00, backlog only."*

### Things to confirm in Claude Code (these change between releases)
- Where a cloud run's output lands (commits, a branch or a pull request) and whether you must merge it back into your local folder.
- Whether the cloud environment can run `uv` and use a browser. Assume it **cannot** use your signed-in LinkedIn session, which is why `--backlog-only` is the recommended mode.
- What the task may do without asking. Keep it limited to reading and writing files in the repo.

## Safety for unattended runs
A scheduled run has nobody watching and reads untrusted web pages, so a malicious job posting could try to steer the agent ("prompt injection"). To keep the risk small:
- **Prefer `--backlog-only`.** You choose every URL, so the agent reads far less untrusted content.
- **Keep the repo private** and don't put secrets in the task's environment.
- **Keep permissions narrow:** file edits inside the repo, and no network tools beyond what the browser step needs.
- **Never let a scheduled run apply to jobs or send messages.** The prompt forbids it, and `AGENTS.md` and the agent definition repeat the rule.
- **Review the output before acting on it.** A scheduled run produces drafts, never submissions. After each run, check the git diff, any new CVs in `companies/<company>/cv/`, and *Open Actions* in `.agents/skills/job-hunt/state.md`.
- Treat anything unexpected, such as changes to `facts/`, `AGENTS.md` or files under `.agents/`, as a sign the run went wrong: discard those changes.

These are precautions, not a sandbox. For stronger isolation, run Claude Code in a container or a separate OS user.

## Other agents
The prompt in `prompt.md` is plain text, so you can paste it into another agent's scheduler or headless mode. That path is untested here. Contributions that document it are welcome.
