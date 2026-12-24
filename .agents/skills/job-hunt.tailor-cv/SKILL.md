---
name: job-hunt:tailor-cv
description: Generate a tailored CV for a specific job. Reads the JD, facts/master.md and facts/cv-rules.md, drafts companies/{company}/cv/vN.md, evaluates as ATS + recruiter + hiring manager + sceptical peer (up to 3 iterations), runs a pre-handover gate, exports DOCX via build_cv.py, updates index.md.
---

# job-hunt:tailor-cv

Tailor and export a CV for a specific job posting.

Args: `job-hunt:tailor-cv {company-slug}/{job-id}` — e.g. `job-hunt:tailor-cv example-co/12345`

---

## Memory: Read at Start

1. Read `.agents/skills/job-hunt/state.md` — any prior notes on this company or role type
2. Read `index.md` — confirm job is at `discovered` stage; check if a CV version already exists for this company
3. Read `companies/{company-slug}/jobs/{job-id}.md` — full JD, requirements, YAML status
4. Read `facts/master.md` — authoritative experience and skills (the ONLY source of CV claims)
5. Read `facts/xyz-format.md` — pre-written XYZ-format bullets
6. Read `facts/cv-rules.md` — the candidate's own disclosure policy, framing rules and fact-check rules. **These override the generic defaults below.** If the file is still the blank template, use the defaults and tell the human it is unconfigured.

---

## Step 1 — Classify employer type (do this before drafting anything)

Read the JD and classify the target employer as one of:

| Type | Examples | What they care about |
|---|---|---|
| **Vendor-side** | Product vendors, cloud providers, ISVs, SaaS companies | Revenue, pipeline, product adoption, partner ecosystem, consumption growth |
| **Consumer-side** | Banks, insurers, enterprises, public sector — buying and using technology | Governance, cost optimisation, programme delivery, vendor management, adoption at scale |
| **Consulting/SI** | Big-4 and system integrators | Both — client outcomes first, then commercial |

This classification **controls which framing is correct for every bullet** that comes from a vendor-side or customer-facing role in `facts/master.md`. Apply it before writing a single line.

### Framing rules by employer type (defaults — `facts/cv-rules.md` may refine these)

**VENDOR-SIDE target:**
- Lead with commercial and product impact: revenue grown, pipeline unlocked, consumption increased, products shipped
- Partnership and go-to-market language is appropriate

**CONSUMER-SIDE target:**
- Lead with enterprise outcomes: governance established, costs reduced, adoption scaled, risk managed
- **Never use** vendor-revenue language (consumption revenue, quota, pipeline unlocked) — it signals the wrong side of the table. Reframe the same achievement as the customer-side outcome it produced
- Vendor management, programme governance and cost optimisation angles are **more** relevant

**CONSULTING/SI target:**
- Lead with client outcomes and methodology; secondary commercial metrics are acceptable

Put any candidate-specific reframes (e.g. "bullet X becomes bullet Y for consumer-side roles") in `facts/cv-rules.md`, not here.

---

## Step 2 — Determine CV version

- List files in `companies/{company-slug}/cv/`
- If `vN-jobs.md` exists: check if same application batch (within ~2 weeks, same role type) → reuse version
- If the previous version was submitted, or the role type differs significantly → bump to v(N+1)
- If no version exists: start at v1
- Even when content is reused, two different job IDs should not share one CV file/manifest/export name — give each its own version

---

## Step 2b — Draft CV

Write `companies/{company-slug}/cv/vN.md` (see `companies/example-co/cv/v1.md` for the exact shape):

```markdown
# {Full Name}
{Email} | {Phone} | {LinkedIn} | {Location}

---

## Professional Summary
<!-- 2-3 sentences. Lead with the exact role title from the JD. Embed the top 2 JD keywords. -->

---

## Core Competencies
<!-- exactly 4 domain-categorised rows with bold domain labels -->
**Domain A:** skill · skill · skill  
**Domain B:** skill · skill · skill  
**Domain C:** skill · skill · skill  
**Domain D:** skill · skill · skill  

---

## Professional Experience

### {Employer} | {Division} | {MMM YYYY} – {MMM YYYY} | {Location}

#### {Role Title}
- {XYZ bullet aligned to a JD requirement}

---

## Education
{Degree} — {Institution}

---

## Certifications
{grouped by domain}

---

## Awards & Community
{awards, open source, speaking — brief}
```

### Mandatory quality-control checklist

1. **Fact check (100% accuracy — no over- or under-selling)**
   - Summary and bullets MUST be traceable to `facts/master.md`.
   - Apply every attribution and header rule in the "Fact-check rules" section of `facts/cv-rules.md` (e.g. which employer an achievement belongs to, which company header a role sits under).
2. **Tone check (consumer-side vs vendor-side)** — see Step 1 and `facts/cv-rules.md`.
3. **Format check** — `Core Competencies` MUST be 4 domain-categorised rows with bold labels (`**Domain:** a · b · c`). Never write an un-categorised single line of `·`-separated items.
4. **Output naming** — `cv-{company-slug}-{role-short-form}-{yyyymmdd}.docx`. `{role-short-form}` is optional when there is only one role at that company.

### Disclosure policy

Apply the "Disclosure policy" section of `facts/cv-rules.md` before drafting (graduation years, certification dates, how far back to detail, what to omit). Strategic omission is correct: a CV is a curated subset, not full disclosure. Anything `master.md` marks "omit from CV" must not appear.

---

## Step 3 — ATS scan (pass 1)

- List the top 10 JD keywords
- Check each: present verbatim or as a close synonym?
- Fix any gap that is traceable to facts; note the genuinely absent ones

---

## Step 4 — Recruiter skim (pass 2)

Simulate a 5–10 second scan — bold text, headers, first bullet per role only:
- Is the target role obvious from the summary?
- Does the most recent role signal relevance immediately?
- Are dates, titles and employers clearly separated?

---

## Step 5 — Hiring manager review (pass 3)

Simulate a 2–3 minute full read:
- Do bullets show impact and seniority appropriate for the level?
- Are claims specific and credible — not vague or generic?
- Is there evidence of the key JD requirements beyond keyword matching?
- Red flags: gaps, level mismatches, **wrong-side framing** (vendor language in a consumer-side CV or vice versa)?
- Does the career narrative hold together?

Fix all weaknesses. Repeat passes 3–5 up to 3 total iterations.

Flag unresolvable gaps as:
```
[GAP: {what's missing} — consider job-hunt:prep-interview {company}/{job-id}]
```

---

## Step 6 — Sceptical peer review (pass 4)

Simulate a senior professional in the candidate's field who has interviewed many candidates at this level and can smell padding, mis-framing and overclaiming.

For every issue found, insert a `[FLAG: ...]` comment inline at the relevant line, then fix it before export.

**Credibility** — Does every claim have enough specificity to be believable? Are any bullets generic enough to apply to any candidate? Does the stated seniority match the evidence (team sizes, budget, stakeholder level)?

**Framing** — Is the Step 1 classification consistently applied? Does the summary make a specific value proposition rather than list adjectives? Is the most recent role framed as a credible step, not a gap or downgrade?

**Narrative** — Is there a clear arc leading to this role? Any jarring transitions a sceptic would question? Do the oldest roles add credibility or doubt about currency?

**Self-sabotage** — Underselling (achievements buried, impact not quantified where it could be)? Overclaiming (superlatives without evidence, inflated team sizes, unclear scope)? Buzzword padding ("thought leader", "passionate about", "results-driven")?

Remove `[FLAG: ...]` markers after fixing. If an issue cannot be fixed without new facts, leave the flag and add it to the report.

---

## Step 6b — Write gaps to gaps.md

For every unresolvable gap (skill, experience or context not in `facts/master.md`):

1. Read `gaps.md`; skip if the gap is already logged
2. Append a row:

```
| {Company} | [{job-id}](companies/{slug}/jobs/{job-id}.md) | {Gap — specific, one line} | **Clarify** or **Real gap** | {Decision rationale} |
```

**Classification**
- **Clarify** — the JD requires it, but the candidate may already have it covered and it just isn't in `facts/master.md`. Write a specific question that resolves it.
- **Real gap** — the JD requires it and there is no plausible basis for the claim. Note the closest transferable strength and whether it materially affects fit.

Remove `[GAP: ...]` markers from the CV after writing to `gaps.md` — gaps live in `gaps.md`, never in the CV body.

---

## Step 6c — Pre-handover gate

Before exporting, run these as an explicit pass/fail gate. Do not proceed to Step 7 until all pass.

```
[GATE: format check]     PASS/FAIL — Core Competencies is 4 domain-categorised rows with bold labels; no stray un-categorised `·` lines; headers/dates/employers consistently formatted
[GATE: tone check]       PASS/FAIL — Step 1 framing applied consistently; zero wrong-side language; no bold-label bullet prefixes; no self-congratulatory or reader-directed phrasing
[GATE: fact check]       PASS/FAIL — every claim traces to facts/master.md; all rules in cv-rules.md "Fact-check rules" satisfied; no fabricated or inflated detail; nothing included that master.md marks "omit from CV". No inferred upgrades: a claim assembled by combining two true facts into a stronger one is fabrication unless master.md states the combined claim. Watch for location/residency inferred from org alignment, seniority inferred from scope, and regional coverage inferred from a customer list
[GATE: source check]     PASS/FAIL — CV prose draws ONLY on raw JD text + facts/master.md. No conversation-sourced intelligence (recruiter calls, interview debriefs, company context notes) restated as a JD requirement or as the candidate's own experience. No gap conceded in CV prose — phrasings like "depth is X rather than Y", "though not directly...", "while lacking..." are automatic FAIL
[GATE: chronology check] PASS/FAIL — the current/most-recent employer in master.md is the first entry in the CV body; all roles are in strict reverse-chronological order; no summary or bullet calls an achievement "most recent", "current" or "now" unless it belongs to that top entry and its end date confirms it
```

If any gate fails: fix the specific issue and re-run that gate only. An unresolved gate is a blocking issue, not a note for the report.

---

## Step 7 — Export DOCX

```bash
uv run .agents/skills/job-hunt/scripts/build_cv.py \
  -i companies/{company-slug}/cv/vN.md \
  -o companies/{company-slug}/cv/cv-{company-slug}-{role-short-form}-{today}.docx
```

Default style is `human` (colour, hyperlinks). Pass `-s ats` only if the job board explicitly requires a plain, uncoloured document.

---

## Step 7b — Page check

The script prints a line count and page estimate.
- More than ~80 content lines: trim and re-export until ≤ 80
- Note it: `[PAGE CHECK: estimated N pages — trimmed to target 2 pages]`

---

## Step 8 — Update tracking

1. In `companies/{company-slug}/jobs/{job-id}.md` YAML: `stage: cv-ready`, `cv-version: vN`, `cv-ready: {today}`
2. Append to `companies/{company-slug}/cv/vN-jobs.md`: `- {job-id}: cv-ready {today}`
3. Update `index.md`: Stage → `cv-ready`, CV → the DOCX
4. Confirm gaps were written to `gaps.md` (or note "no gaps" in the report)

---

## Step 9 — Report

- Pre-handover gate: format / tone / fact / source / chronology — each PASS
- CV file: `companies/{company-slug}/cv/{filename}.docx`
- ATS keyword coverage: N/10 matched
- Sceptical peer flags: resolved N / unresolved N (list unresolved)
- Gaps written to `gaps.md`: list each (Clarify / Real gap)
- Suggested next step: `job-hunt:prep-interview {company-slug}/{job-id}`

---

## Memory: Write at End

Update `.agents/skills/job-hunt/state.md`:
- Note the CV version created and any role-specific tailoring decisions worth remembering
- Tick `[ ] Run job-hunt:tailor-cv {company}/{job-id}` in Open Actions
- Add `[ ] Submit {company} application` to Open Actions

**When the human corrects you:** record the pattern as a rule in `facts/cv-rules.md` (not in this file), so the correction applies to every future CV.
