---
name: job-hunt:capture-jobs
description: Browse enabled sites in site-index.md using enabled keywords, capture each qualifying JD as companies/{company}/jobs/{job-id}.md with YAML status frontmatter, skip already-captured jobs, update index.md. Uses any browser-automation tool the agent has (e.g. a Chrome extension, Playwright or DevTools MCP).
---

# job-hunt:capture-jobs

Discover and capture new job postings from enabled career sites, or from a manually curated URL backlog.

Optional args:
- `--site <slug>` to scan one site only (e.g. `--site linkedin`)
- `--backlog` to process only the URLs listed in `backlog.md`, skipping the `site-index.md` scan entirely (see Step 1b)

---

## Memory: Read at Start

1. Read `.agents/skills/job-hunt/state.md` — last scan date; skip sites scanned less than 24h ago unless forced (not applicable in `--backlog` mode)
2. If not `--backlog`: read `site-index.md` — collect all `[x]` keywords and `[x]` sites; skip `[ ]` entries
3. If `--backlog`: read `backlog.md` — collect every non-comment, non-blank URL line
4. List existing job IDs to skip duplicates:
   ```bash
   find companies/*/jobs -name "*.md" | sed 's|.*/||; s|\.md||'
   ```

---

## Step 1 — Scan each enabled site

Skip this step entirely in `--backlog` mode — go to Step 1b instead.

For each `[x]` site, run each `[x]` keyword in order.

**LinkedIn:**
```
https://www.linkedin.com/jobs/search/?keywords={keyword}&location=United+Kingdom&f_TPR=r604800
```
`f_TPR=r604800` = posted last 7 days. Change `location=` to your own market (edit this line once). Screenshot after load. If login wall appears, pause and ask human to log in.

**Direct company sites:** navigate to URL, use site search with keyword, filter to UK/London where available.

---

## Step 1b — Process backlog.md (only when `--backlog`)

For each URL line in `backlog.md`:
1. Navigate directly to the URL — no site-search or keyword filtering, since the human already chose this specific posting
2. Extract job ID from the URL (path segment or query param)
3. If job ID already in existing list → skip (duplicate); remove its line from `backlog.md` anyway
4. Apply the relevance filter from Step 2 as a sanity check only (log a note if it looks off-target, but still capture it — a human deliberately added this URL, so don't silently drop it)
5. If the domain is blocked by the browser tool's site permissions: leave the line in `backlog.md` untouched, note it as blocked in the summary, and continue to the next URL — do not retry the same domain more than once per run
6. On successful capture: run Step 3 (Capture JD) as normal, then remove that URL's line from `backlog.md`

Skip Step 2's site-scan logic — it doesn't apply here.

---

## Step 2 — Evaluate each result

Skip this step in `--backlog` mode (handled inline in Step 1b).

For each job card:
1. Note: title, company, location, job ID (from URL)
2. If job ID already in existing list → skip (duplicate)
3. Relevance filter:
   - Use the **Target Profile** section of `site-index.md` (seniority, domains, locations to keep / skip)
   - Default if that section is empty: keep roles at your target seniority in your target domains and locations; skip junior/graduate, unrelated domains, and out-of-market locations (unless explicitly remote)
4. If relevant: open full posting

---

## Step 3 — Capture JD

Derive `{company-slug}` (lowercase, hyphenated). Create `companies/{company-slug}/jobs/` if needed.

Write `companies/{company-slug}/jobs/{job-id}.md`:

```markdown
---
stage: discovered
cv-version: (pending)
discovered: {today}
cv-ready:
applied:
notes:
---

# {Job Title} — {Company}

## Meta
- **Company:** {Company}
- **Location:** {Location}
- **Job ID:** {job-id}
- **Source URL:** {url}
- **Posted:** {date}
- **Captured:** {today}

## Job Description
{full JD text — preserve all sections verbatim}

## Key Requirements (extracted)
<!-- 5-10 must-have requirements for CV tailoring -->
-
```

Add row to `index.md`:
```
| {Company} | [{job-id}](companies/{slug}/jobs/{job-id}.md) | {Role} | discovered | — | — | — |
```

---

## Step 4 — Summary

Report:
- Captured: list with company, role, job-id
- Skipped (duplicate): count
- Skipped (irrelevant): count (not applicable in `--backlog` mode)
- Blocked (site permissions): list URLs still sitting in `backlog.md`, with domain (only in `--backlog` mode)
- Suggested: `job-hunt:tailor-cv {company-slug}/{job-id}` for each new job

---

## Memory: Write at End

Update `.agents/skills/job-hunt/state.md`:
- If not `--backlog`: set `Last Scan` date and sites/keywords used
- If `--backlog`: note that a backlog-only run happened (date, count processed, count still blocked)
- Add newly captured jobs to `Open Actions` checklist as `[ ] Run job-hunt:tailor-cv {company}/{job-id}`
- If any URLs remain in `backlog.md` due to blocked permissions, keep/add the pickup note in `Open Actions`
