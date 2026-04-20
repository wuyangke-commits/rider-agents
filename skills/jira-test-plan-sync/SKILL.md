---
name: jira-test-plan-sync
description: 'Sync a Jira Test Plan issue from a test_plan.md file. Use when given a Jira issue ID and a markdown test plan, and update the Jira Description plus replace attachments. If the Jira issue does not exist, create a new issue from a JSON config file and attach the markdown file.'
argument-hint: 'markdown file path, optional JIRA issue JSON template path, and optional JIRA issue ID, e.g. "./.github/.workspace/test_plan.md ./.github/skills/jira-test-plan-sync/assets/create-issue-config.example.json AOCXRAY-495"'
user-invocable: true
disable-model-invocation: false
---

# Jira Test Plan Sync

## When to Use
- Update an existing Jira Test issue from a `test_plan.md` file.
- Replace the Jira issue attachment with the current markdown file.
- Create a new Jira issue when the supplied issue ID does not exist.
- Drive new-issue fields from a JSON file instead of hardcoding project settings.

Typical trigger phrases:
- update jira from test_plan.md
- sync test plan to jira
- replace jira attachment with markdown
- create jira from config if issue does not exist

## Inputs
- Markdown file path, for example `./.github/.workspace/test_plan.md`
- JIRA issue JSON template, for example `./.github/skills/jira-test-plan-sync/assets/create-issue-config.example.json`
- Jira issue ID, for example `AOCXRAY-495`

## What the Skill Does
1. Reads Jira credentials from `JIRA_URL`, `JIRA_USERNAME`, and `JIRA_API_TOKEN`.
2. Falls back to the user `mcp.json` Atlassian server config if those environment variables are not set.
3. Converts markdown into Jira wiki markup.
4. If the issue exists:
   - updates only the `Description`
   - deletes existing attachments on the issue
   - uploads the current markdown file as the replacement attachment
5. If the issue does not exist:
   - reads creation parameters from the JSON config file
   - creates the Jira issue
   - uploads the markdown file as an attachment
6. Prints the resulting issue key and browse URL.

## Procedure
1. Confirm the markdown file exists.
2. If the issue may need to be created, confirm a create-config JSON file exists.
3. Run [the sync script](./.github/skills/jira-test-plan-sync/jira-test-plan-sync.ps1).

Example:

```powershell
powershell -ExecutionPolicy Bypass -File ./.github/skills/jira-test-plan-sync/scripts/jira-test-plan-sync.ps1 -IssueKey AOCXRAY-495 -MarkdownPath ./test_plan.md
```

Create-if-missing example:

```powershell
powershell -ExecutionPolicy Bypass -File ./.github/skills/jira-test-plan-sync/scripts/jira-test-plan-sync.ps1 -IssueKey AOCXRAY-999999 -MarkdownPath ./test_plan.md -ConfigPath ./.github/skills/jira-test-plan-sync/assets/create-issue-config.example.json
```

## Config Format
Use [the example config](./.github/skills/jira-test-plan-sync/assets/create-issue-config.example.json) as the template for new-issue creation.

Supported keys:
- `projectKey`
- `issueType`
- `summary`
- `priority`
- `components`
- `labels`
- `assignee`
- `teamId`
- `extraFields`

The script always writes the converted markdown into the Jira `Description` field and always uploads the markdown file as the attachment.

## Output
The script prints JSON with:
- `action`: `updated` or `created`
- `issueKey`
- `browseUrl`
- `attachmentName`

## References
- [sync script](./.github/skills/jira-test-plan-sync/scripts/jira-test-plan-sync.ps1)
- [create config example](./.github/skills/jira-test-plan-sync/assets/create-issue-config.example.json)