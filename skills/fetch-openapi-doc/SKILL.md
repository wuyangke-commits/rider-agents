---
name: fetch-openapi-doc
description: "Use when given an API documentation URL to fetch and save the OpenAPI JSON spec. Triggers: fetch openapi, download api doc, save openapi.json，fetch api doc，save api doc, download api doc. Fetches the OpenAPI JSON from the given URL, saves it as openai.json under .workspace/, and pretty-prints it for readability."
argument-hint: "<api-docs-url>  e.g. https://example.com/api/docs"
---

# Fetch OpenAPI Documentation

## When to Use

- User provides an API documentation URL (Swagger UI / ReDoc page or direct JSON URL)
- User wants to save the OpenAPI spec as `openai.json` under `.workspace/`
- Triggers: "fetch api doc", "fetch openapi", "download api doc", "save openapi.json"

## Procedure

### Step 1 — Resolve the JSON URL

The user supplies a URL which may be:
- A **Swagger UI / ReDoc HTML page** (e.g. `.../docs`, `.../api/docs`)
- A **direct JSON URL** (e.g. `.../openapi.json`)

If it is an HTML page, use `fetch_webpage` to load it and look for a link like:
```
/xxx/openapi.json
```
Construct the full JSON URL by combining the origin with that path.

### Step 2 — Download the raw JSON

Use `fetch_webpage` on the resolved JSON URL to retrieve the raw content.

If the fetch tool returns truncated content, fall back to running a terminal command:
```powershell
Invoke-WebRequest -Uri "<json-url>" -OutFile "./.github/.workspace/openai.json"
```

### Step 3 — Ensure .workspace directory exists

```powershell
New-Item -ItemType Directory -Force -Path "./.github/.workspace" | Out-Null
```

### Step 4 — Save and pretty-print

If the file was saved via `Invoke-WebRequest` (step 2 fallback), pretty-print in place:
```powershell
$json = Get-Content "./.github/.workspace/openai.json" -Raw | ConvertFrom-Json
$json | ConvertTo-Json -Depth 100 | Set-Content "./.github/.workspace/openai.json" -Encoding UTF8
```

If the content was returned directly by `fetch_webpage`, write it through `create_file` or save via terminal.

### Step 5 — Confirm

Report the final file path and size to the user:
```powershell
Get-Item "./.github/.workspace/openai.json" | Select-Object Name, Length
```

## Notes

- Output file is always named **`openai.json`** and placed at **`./.github/.workspace/openai.json`** relative to the workspace root.
- Use `-Depth 100` with `ConvertTo-Json` to avoid object truncation on deeply nested schemas.
- If the server requires authentication, inform the user that a Bearer token or cookie may need to be passed via `-Headers`.
