# Contributing

Thanks for helping make this better. The project is built for **Claude Code** first and tries to stay as agent-agnostic as possible, so contributions in either direction are welcome.

## Good places to start
- **Other agents:** equivalents of the skills, the agent definition or scheduling for Codex, Cursor, Gemini CLI and others. `AGENTS.md` is the single source of instructions; keep it that way.
- **Job sources:** more sites and keyword ideas for `site-index.md`, and notes on which browser tools work with them.
- **CV output:** new templates or styles in `build_cv.py`, better ATS handling, tests for the builder.
- **Workflows:** clearer steps, better gap handling, better interview prep.

## Ground rules
1. **Never include real personal data.** Examples must stay fictional (Alex Example, Acme Cloud, Example Co). Do not paste real CVs, job notes, names, emails or phone numbers into issues or pull requests.
2. **No fabrication by design.** Changes must keep the rule that every CV claim traces to `facts/master.md`.
3. **Keep outward actions human-only.** Nothing may apply to jobs or message people on the user's behalf.
4. **Try it before you send it.** Run `uv run .agents/skills/job-hunt/scripts/build_cv.py -i companies/example-co/cv/v1.md` and check the example still builds.
5. **Keep changes small and explain why** in the pull request description.

## Reporting a problem
Open an issue with what you expected, what happened, and which agent and version you used. Leave out anything personal.
