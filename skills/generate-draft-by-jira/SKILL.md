---
name: generate-draft-by-jira
description: "Use when given a JIRA ID (e.g. GDPC-437) to fetch its description via mcp-atlassian and generate a draft_<JIRA-ID>.md file in the .workspace folder. Triggers: generate draft, create draft from JIRA, JIRA to markdown, draft from ticket, draft_JIRA."
argument-hint: "JIRA issue ID (e.g. GDPC-437)"
---

# Generate Draft from JIRA

## Purpose

Given a JIRA issue ID, fetch the issue's full description via `mcp-atlassian` and save it as a formatted Markdown file named `draft_<JIRA-ID>.md` inside the `./.github/.workspace/` folder of the current workspace.

## When to Use

- User provides a JIRA ID and asks to "generate a draft" or "create a requirement doc"
- User invokes `/generate_draft_by_jira <JIRA-ID>`

## Procedure

1. **Extract the JIRA ID** from the user's input (e.g. `GDPC-437`).

2. **Fetch issue via mcp-atlassian**  
   Call `mcp_mcp-atlassian_jira_get_issue` with `issue_key = <JIRA-ID>`.  
   On success the result contains: `key`, `summary`, `description`, `status`, `issue_type`, `priority`, `assignee`, `reporter`, `created`, `updated`, `comments`.

3. **Determine output path**  
   - Target file: `./.github/.workspace/draft_<JIRA-ID>.md`  
   - If `./.github/.workspace/` does not exist, it will be created automatically by the file creation tool.

4. **Format the Markdown file** using the [template](./templates/draft_template.md) below, substituting values from the fetched issue.  
   - Render the `description` field as clean Markdown (unescape Jira-escaped characters: `\\*` → `*`, `\\_` → `_`, `{{code}}` blocks, etc.).  
   - Preserve all tables, headings, bullet lists from the original description.

5. **Create the file** at the resolved path.  
   Use `create_file` if the file does not exist, or `replace_string_in_file` / `multi_replace_string_in_file` if it does.

6. **Confirm** the file path to the user.

## Output File Format

```markdown
# <JIRA-ID>: <summary>

**JIRA:** <jira-url>/browse/<JIRA-ID>
**Type:** <issue_type> | **Status:** <status> | **Priority:** <priority>
**Assignee:** <assignee.display_name> | **Reporter:** <reporter.display_name>
**Created:** <created> | **Updated:** <updated>

---

<description — rendered as clean Markdown>
```

## Notes

- The JIRA base URL is `https://jira.ssnc-corp.cloud`.
- If the description contains Jira wiki markup artifacts (`{{`, `}}`, `\\*`, `\\_`), clean them to standard Markdown equivalents before writing.
- Do **not** include comments in the output file.
- If `./.github/.workspace/` does not exist in the project root, create it silently.
- File naming: always `draft_<JIRA-ID>.md` (preserving the original casing of the ID, e.g. `GDPC-437`).
