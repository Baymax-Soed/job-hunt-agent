---
name: job-hunt:prep-interview
description: Generate STAR interview questions from a JD, interview the human one question at a time, rewrite responses into STAR format, save to companies/{company}/jobs/{job-id}-prep.md, backfill new facts into facts/master.md, update plugin state.
---

# job-hunt:prep-interview

Structured interview preparation with STAR rewriting and fact backfill.

Args: `job-hunt:prep-interview {company-slug}/{job-id}`

---

## Memory: Read at Start

1. Read `.agents/skills/job-hunt/state.md` — any prior prep notes for this company or role type
2. Read `companies/{company-slug}/jobs/{job-id}.md` — role requirements and YAML status; confirm stage is `cv-ready` or later
3. Read `companies/{company-slug}/cv/{cv-version}.md` — tailored CV (cv-version from YAML frontmatter)
4. Read `facts/master.md` — existing facts to avoid re-asking known answers

---

## Step 1 — Generate question set

**A. Role-specific** (from JD requirements — up to 8):
- Behavioural framing: "Tell me about a time when…"
- Tag each question with the JD requirement it addresses

**B. Standard questions** (always included):
1. Walk me through your background — why this role?
2. Most complex technical challenge you've solved?
3. How do you influence without authority?
4. Disagreed with stakeholders — what happened?
5. Proudest achievement in the last 3 years?

Write to `companies/{company-slug}/jobs/{job-id}-prep.md`:

```markdown
# Interview Prep — {Job Title} at {Company}

## Role
{title} | {company} | {job-id}

## Questions & STAR Responses

### Q1: {question}
**JD requirement:** {requirement}
**Raw response:** (pending)
**STAR:**
- **Situation:** 
- **Task:** 
- **Action:** 
- **Result:** 
---
```

---

## Step 2 — Interview the human

Ask questions **one at a time**. Say at the start:
> "I'll ask you {N} questions one at a time. Answer naturally — I'll clean up the format. Ready?"

For each:
1. Present question
2. Wait for response
3. Ask one follow-up if the Result or metric is missing
4. Move on

---

## Step 3 — Rewrite as STAR

- **Situation:** 1-2 sentences of context
- **Task:** your specific responsibility
- **Action:** 3-5 concrete actions using "I", not "we"
- **Result:** quantified outcome — %, £/$, time, scale, recognition

Add `[Y: ?]` for missing metrics. Update `{job-id}-prep.md`.

---

## Step 4 — Backfill facts

Compare responses to `facts/master.md`. For each new fact, metric, or achievement:
1. Add under the relevant role with `<!-- from interview {date} -->`
2. Fill any `[Y: ?]` placeholders in `facts/xyz-format.md`

Ask human to confirm: "I found {N} new facts to add. Shall I update master.md now?"

---

## Step 5 — Update tracking

1. Set `stage: interview-prepped`, `interview-prepped: {today}` in YAML frontmatter of `companies/{company-slug}/jobs/{job-id}.md`
2. Update `index.md` stage column

---

## Step 6 — Notify

Run `job-hunt:notify {company-slug}/{job-id}`.

---

## Memory: Write at End

Update `.agents/skills/job-hunt/state.md`:
- Note prep completed for this job
- Record any new facts or metrics discovered (summary only — details are in master.md)
- Tick prep action in Open Actions; add `[ ] Submit {company} application`
