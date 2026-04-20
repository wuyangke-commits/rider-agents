---
name: generate-test-plan
description: 'Use when asked to generate a Test Plan from a JIRA draft file and an OpenAPI spec. Triggers: generate test plan, create test plan, write test plan, draft test plan, test plan from JIRA, test plan from draft. Reads draft_*.md in ./.github/.workspace/ and openai.json, then produces a structured test_plan.md with Title, Summary, In Scope, Out of Scope, Environment, Scenarios table, and Regression Test sections.'
argument-hint: 'Optionally specify a JIRA ID (e.g. GDPC-437) or leave empty to auto-detect from ./.github/.workspace/draft_*.md'
---

# Generate Test Plan

## When to Use

Invoke this skill when asked to:
- Generate / create / write / draft a **Test Plan**
- Produce a test plan from a JIRA ticket, a draft file, or an OpenAPI doc
- Save a test plan to `./.github/.workspace/test_plan.md`

## Prerequisites

The following files must exist under `./.github/.workspace/` in the repository root:
- `draft_<JIRA-ID>.md` — JIRA ticket content exported as a markdown draft
- `openai.json` — OpenAPI 3.x spec for the service under test

## Procedure

### Step 1 — Locate the draft file

Search for `draft_*.md` under `./.github/.workspace/`. If multiple files exist, use the one that matches the JIRA ID argument. Read the full file.

### Step 2 — Read the OpenAPI spec

Read `./.github/.workspace/openai.json`. Identify:
- Service name (`info.title`)
- All relevant paths and HTTP methods for the endpoints mentioned in the draft
- Request parameters (path, query, body) for those endpoints
- Response status codes and their meanings

### Step 3 — Generate test_plan.md

Create `./.github/.workspace/test_plan.md` with exactly **7 sections** as described below.

---

## Output Structure

### 1. Title

```
# [Test Plan] <JIRA ticket title — copy verbatim from draft>
```

### 2. Summary

Summarise what the JIRA ticket introduces or changes. Include:
- The JIRA ID and parent ticket (if any)
- What behavior is changing (old vs. new)
- Which areas are affected (name validation, key validation, SDK, etc.)
- A note if existing automation must be updated

### 3. In Scope

Bullet list of everything being tested. Extract from the draft's change descriptions and test cases. Include:
- Endpoints or SDK methods under test
- Valid input cases (accepted)
- Invalid input cases (rejected) — grouped by rejection reason
- Regression inversion cases from prior JIRA tickets

### 4. Out of Scope

Bullet list of things explicitly excluded. Extract from the draft's "Out of Scope" section. If absent, infer sensible exclusions based on what is NOT mentioned in the draft changes.

### 5. Environment

Table format:

| Item | Value |
|---|---|
| Base URL | `<from draft>` |
| Feature Branch | `<from draft>` |
| Namespace | `<from draft>` |
| Credentials | `<from draft — list each token type and its required scopes>` |

### 6. Scenarios

Render as a **Markdown table** with four columns:

| Scenario | Step | Expected | Examples (`<variable>`) |
|---|---|---|---|

**Scenario column** format:
```
<JIRA-ID>-<NN> <concise title of what is being verified>
```
- `<NN>` is a two-digit sequence starting at `01`
- Title must be concise and describe the exact behavior under test

**Step column**: numbered steps showing the sequence of HTTP requests or SDK calls. Use `<br>` between steps within the same cell.

**Expected column**: HTTP status code + brief key assertion (e.g., field value, error message keyword). Keep it short — one or two items maximum.

**Examples column**: List parameterized test data values when multiple inputs share the same step and expected outcome. If there is only one variant, put `-`.

#### Merging rules

Apply these rules to reduce row count:
- **Merge** rows that share identical steps AND the same status code response → put varying inputs in the Examples column, label with short annotation in parentheses
- **Keep separate** rows that differ in step count, method, or expected status code
- **Keep separate** rows that have unique assertions beyond the status code (e.g., specific field checked in the response)

### 7. Regression Test

Default text:
```
All <service-name> automation cases.
```

If the draft contains a "Regression Summary" or lists specific prior-ticket cases with inverted expectations, append it below the default text.

---

## Quality Rules

- Scenario IDs must use the JIRA ticket ID from the draft (not the parent ticket)
- Examples column must use placeholder syntax `<variable_name>` in Steps when merged
- Preserve technical names exactly (regex patterns, endpoint paths, field names, error codes) as inline code
- Do not add speculative scenarios not supported by the draft or OpenAPI spec

## File Output

Save to: `./.github/.workspace/test_plan.md`
