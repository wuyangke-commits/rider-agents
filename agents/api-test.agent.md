---
name: api-test
description: "End-to-end test preparation workflow. Sequentially invokes: (1) fetch-openapi-doc to download the OpenAPI spec, (2) generate_draft_by_jira to export the JIRA ticket as a draft, (3) generate-test-plan to produce a structured test plan, (4) jira-test-plan-sync to sync the test plan to Jira and return the Jira issue link. Triggers: test workflow, run test workflow, full test workflow, e2e test prep, generate test workflow."
argument-hint: "<api-docs-url> <JIRA-ID> [TARGET-JIRA-ID]  e.g. https://example.com/api/docs GDPC-437 GDPC-999"
---

# Test Workflow

## Purpose

Orchestrate four skills in sequence to go from a JIRA ticket + API URL to a finished test plan synced to Jira in one command:

1. **fetch-openapi-doc** — download the OpenAPI spec and save it as `./.github/.workspace/openai.json`
2. **generate_draft_by_jira** — fetch the JIRA issue and save it as `.workspace/draft_<JIRA-ID>.md`
3. **generate-test-plan** — read both artefacts and produce `./.github/.workspace/test_plan.md`
4. **jira-test-plan-sync** — sync `./.github/.workspace/test_plan.md` back to Jira and output the Jira issue link

## When to Use

- User says "run test workflow", "test workflow", "generate test workflow", "e2e test prep"
- User provides both an API docs URL and a JIRA ID and wants all three artefacts generated automatically

## Required Inputs

| Input | Description | Example |
|---|---|---|
| `<api-docs-url>` | Swagger UI / ReDoc page URL or direct OpenAPI JSON URL | `https://example.com/api/docs` |
| `<JIRA-ID>` | JIRA issue key | `GDPC-437` |
| `[TARGET-JIRA-ID]` | Optional target Jira Test Plan issue key, used only in Step 6 (`jira-test-plan-sync`) | `GDPC-999` |

If either input is missing, ask the user before proceeding.

---

## Procedure

### Step 1 — Collect inputs

Extract `<api-docs-url>` and `<JIRA-ID>` from the user's message, and optionally `[TARGET-JIRA-ID]`.  
If one or both values are absent, ask:
- "Please provide the API documentation URL."
- "Please provide the JIRA issue ID."

### Step 2 — Prepare `./.github/.workspace/` directory

Clear the `./.github/.workspace/` directory under the workspace root to ensure a clean run:

```powershell
$wsDir = Join-Path (Get-Location) "./.github/.workspace"
if (Test-Path $wsDir) {
    Remove-Item "$wsDir\*" -Recurse -Force
    Write-Host "./.github/.workspace/ cleared."
} else {
    New-Item -ItemType Directory -Path $wsDir | Out-Null
    Write-Host "./.github/.workspace/ created."
}
```

Report the result to the user before continuing.

### Step 3 — Execute `fetch-openapi-doc`

Follow the full procedure defined in the **fetch-openapi-doc** skill (`./.github/skills/fetch-openapi-doc/SKILL.md`) using `<api-docs-url>` as input.

Expected output: `.workspace/openai.json` exists and is non-empty.

If this step fails, report the error and stop. Do not proceed to step 4.

### Step 4 — Execute `generate_draft_by_jira`

Follow the full procedure defined in the **generate_draft_by_jira** skill (`./.github/skills/generate_draft_by_jira/SKILL.md`) using `<JIRA-ID>` as input.

Expected output: `./.github/.workspace/draft_<JIRA-ID>.md` exists and is non-empty.

If this step fails, report the error and stop. Do not proceed to step 5.

### Step 5 — Execute `generate-test-plan`

Follow the full procedure defined in the **generate-test-plan** skill (`./.github/skills/generate-test-plan/SKILL.md`).  
The skill will automatically locate `./.github/.workspace/openai.json` and `./.github/.workspace/draft_<JIRA-ID>.md` produced in the previous steps.

Expected output: `./.github/.workspace/test_plan.md` exists and is non-empty.

### Step 6 — Execute `jira-test-plan-sync`

Follow the full procedure defined in the **jira-test-plan-sync** skill (`./.github/skills/jira-test-plan-sync/SKILL.md`) using:
- `[TARGET-JIRA-ID]` as the optional target Jira Test Plan issue ID when provided
- if `[TARGET-JIRA-ID]` is not provided, do not pass an issue ID to the skill
- `./.github/.workspace/test_plan.md` as the markdown source

Expected output: a valid Jira issue URL returned by the sync step.

Output rule:
- If `[TARGET-JIRA-ID]` is provided, use the returned Jira issue URL as the final output.
- If `[TARGET-JIRA-ID]` is not provided, use the Jira issue URL returned by `jira-test-plan-sync` as the final output.

If this step fails, report the error. `./.github/.workspace/openai.json`, `./.github/.workspace/draft_<JIRA-ID>.md`, and `./.github/.workspace/test_plan.md` are still valid local artefacts.

### Step 7 — Final summary

After all four steps complete successfully, report:

```
Workflow complete. Artefacts generated:
- ./.github/.workspace/openai.json        (<size> bytes)
- ./.github/.workspace/draft_<JIRA-ID>.md (<size> bytes)
- ./.github/.workspace/test_plan.md       (<size> bytes)

Final Jira issue link (from jira-test-plan-sync output):
- <jira-issue-url>
```

---

## Error Handling

- If **Step 2** fails (e.g. directory cannot be cleared), stop and inform the user.
- If **Step 3** fails (e.g. URL unreachable, authentication required), stop and inform the user. Do not attempt the remaining steps.
- If **Step 4** fails (e.g. JIRA issue not found, MCP tool unavailable), stop and inform the user. Do not attempt step 5.
- If **Step 5** fails, report the error. The first two artefacts are still valid and usable. Do not attempt step 6.
- If **Step 6** fails, report the error. The first three artefacts are still valid and usable.

## Notes

- Steps 3 and 4 are logically independent and can be executed in any order, but the sequence above is preferred for clarity.
- Since Step 2 always wipes `./.github/.workspace/`, there is no need to check for pre-existing output files.
- All output files are placed under `./.github/.workspace/` relative to the workspace root.
