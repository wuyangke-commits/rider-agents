param(
    [Parameter(Mandatory = $true)]
    [string]$IssueKey,

    [Parameter(Mandatory = $true)]
    [string]$MarkdownPath,

    [string]$ConfigPath,
    [string]$JiraUrl,
    [string]$JiraUsername,
    [string]$JiraApiToken
)

$ErrorActionPreference = 'Stop'

function Get-McpAtlassianConfig {
    $mcpPath = Join-Path $env:APPDATA 'Code\User\mcp.json'
    if (-not (Test-Path $mcpPath)) {
        return $null
    }

    try {
        $config = Get-Content -Raw -Path $mcpPath | ConvertFrom-Json
        return $config.servers.'mcp-atlassian'.env
    } catch {
        return $null
    }
}

function Resolve-JiraAuth {
    $mcpEnv = Get-McpAtlassianConfig

    $resolvedUrl = if ($JiraUrl) { $JiraUrl } elseif ($env:JIRA_URL) { $env:JIRA_URL } elseif ($mcpEnv.JIRA_URL) { $mcpEnv.JIRA_URL } else { $null }
    $resolvedUser = if ($JiraUsername) { $JiraUsername } elseif ($env:JIRA_USERNAME) { $env:JIRA_USERNAME } elseif ($mcpEnv.JIRA_USERNAME) { $mcpEnv.JIRA_USERNAME } else { $null }
    $resolvedToken = if ($JiraApiToken) { $JiraApiToken } elseif ($env:JIRA_API_TOKEN) { $env:JIRA_API_TOKEN } elseif ($mcpEnv.JIRA_API_TOKEN) { $mcpEnv.JIRA_API_TOKEN } else { $null }

    if (-not $resolvedUrl -or -not $resolvedUser -or -not $resolvedToken) {
        throw 'Unable to resolve Jira credentials. Provide JIRA_URL, JIRA_USERNAME, and JIRA_API_TOKEN via parameters, environment variables, or mcp.json.'
    }

    return [pscustomobject]@{
        Url = $resolvedUrl.TrimEnd('/')
        Username = $resolvedUser
        Token = $resolvedToken
    }
}

function New-BasicHeaders {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Username,
        [Parameter(Mandatory = $true)]
        [string]$Token,
        [switch]$Json
    )

    $pair = '{0}:{1}' -f $Username, $Token
    $basic = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes($pair))
    $headers = @{
        Authorization = "Basic $basic"
        Accept = 'application/json'
    }

    if ($Json) {
        $headers['Content-Type'] = 'application/json'
    }

    return $headers
}

function Invoke-JiraRest {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Uri,
        [Parameter(Mandatory = $true)]
        [hashtable]$Headers,
        [Parameter(Mandatory = $true)]
        [string]$Method,
        $Body
    )

    try {
        if ($PSBoundParameters.ContainsKey('Body')) {
            return Invoke-RestMethod -Uri $Uri -Headers $Headers -Method $Method -Body $Body
        }

        return Invoke-RestMethod -Uri $Uri -Headers $Headers -Method $Method
    } catch {
        if ($_.Exception.Response -and $_.Exception.Response.GetResponseStream()) {
            $reader = New-Object System.IO.StreamReader($_.Exception.Response.GetResponseStream())
            $errorBody = $reader.ReadToEnd()
            throw $errorBody
        }

        throw
    }
}

function Get-MarkdownLines {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    return Get-Content -Path $Path
}

function Convert-InlineMarkdownToJira {
    param(
        [string]$Text = ''
    )

    $converted = $Text
    $converted = [regex]::Replace($converted, '\[(.+?)\]\((.+?)\)', '[$1|$2]')
    $converted = [regex]::Replace($converted, '`([^`]+)`', '{{$1}}')
    $converted = [regex]::Replace($converted, '\*\*([^*]+)\*\*', '*$1*')
    return $converted
}

function Convert-MarkdownToJira {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    $lines = Get-MarkdownLines -Path $Path
    $result = New-Object System.Collections.Generic.List[string]
    $inCodeBlock = $false

    foreach ($line in $lines) {
        if ($line -match '^```') {
            if ($inCodeBlock) {
                $result.Add('{code}')
                $inCodeBlock = $false
            } else {
                $result.Add('{code}')
                $inCodeBlock = $true
            }
            continue
        }

        if ($inCodeBlock) {
            $result.Add($line)
            continue
        }

        if ($line -match '^(#{1,6})\s+(.*)$') {
            $level = $Matches[1].Length
            $heading = Convert-InlineMarkdownToJira -Text $Matches[2]
            $result.Add(('h{0}. {1}' -f $level, $heading))
            continue
        }

        if ($line -match '^(\s*)([-*])\s+(.*)$') {
            $indent = $Matches[1].Length
            $level = [Math]::Floor($indent / 2) + 1
            $prefix = '*' * $level
            $content = Convert-InlineMarkdownToJira -Text $Matches[3]
            $result.Add(('{0} {1}' -f $prefix, $content))
            continue
        }

        if ($line -match '^(\s*)\d+\.\s+(.*)$') {
            $indent = $Matches[1].Length
            $level = [Math]::Floor($indent / 2) + 1
            $prefix = '#' * $level
            $content = Convert-InlineMarkdownToJira -Text $Matches[2]
            $result.Add(('{0} {1}' -f $prefix, $content))
            continue
        }

        $result.Add((Convert-InlineMarkdownToJira -Text $line))
    }

    return ($result -join "`n")
}

function Remove-AllAttachments {
    param(
        [Parameter(Mandatory = $true)]
        [string]$BaseUrl,
        [Parameter(Mandatory = $true)]
        [hashtable]$Headers,
        $Issue
    )

    foreach ($attachment in @($Issue.fields.attachment)) {
        Invoke-RestMethod -Uri "$BaseUrl/rest/api/2/attachment/$($attachment.id)" -Headers $Headers -Method Delete | Out-Null
    }
}

function Add-Attachment {
    param(
        [Parameter(Mandatory = $true)]
        [string]$BaseUrl,
        [Parameter(Mandatory = $true)]
        [string]$IssueKey,
        [Parameter(Mandatory = $true)]
        [string]$FilePath,
        [Parameter(Mandatory = $true)]
        [string]$Username,
        [Parameter(Mandatory = $true)]
        [string]$Token
    )

    $pair = '{0}:{1}' -f $Username, $Token
    $basic = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes($pair))
    $status = & curl.exe -s -o NUL -w '%{http_code}' -H "Authorization: Basic $basic" -H 'X-Atlassian-Token: no-check' -F "file=@$FilePath" "$BaseUrl/rest/api/2/issue/$IssueKey/attachments"

    if ($status -notin @('200', '201')) {
        throw "Attachment upload failed with HTTP status $status"
    }
}

function New-CreateIssueFields {
    param(
        [Parameter(Mandatory = $true)]
        $Config,
        [Parameter(Mandatory = $true)]
        [string]$JiraDescription
    )

    if (-not $Config.projectKey) {
        throw 'Config is missing projectKey.'
    }
    if (-not $Config.issueType) {
        throw 'Config is missing issueType.'
    }
    if (-not $Config.summary) {
        throw 'Config is missing summary.'
    }

    $fields = @{
        project = @{ key = [string]$Config.projectKey }
        issuetype = @{ name = [string]$Config.issueType }
        summary = [string]$Config.summary
        description = $JiraDescription
    }

    if ($Config.priority) {
        $fields.priority = @{ name = [string]$Config.priority }
    }
    if ($Config.components) {
        $fields.components = @($Config.components | ForEach-Object { @{ name = [string]$_ } })
    }
    if ($Config.labels) {
        $fields.labels = @($Config.labels)
    }
    if ($Config.assignee) {
        $fields.assignee = @{ name = [string]$Config.assignee }
    }
    if ($Config.teamId) {
        $fields.customfield_13400 = @{ id = [int]$Config.teamId }
    }
    if ($Config.extraFields) {
        foreach ($property in $Config.extraFields.PSObject.Properties) {
            $fields[$property.Name] = $property.Value
        }
    }

    return $fields
}

$resolvedMarkdownPath = (Resolve-Path $MarkdownPath).Path
if (-not (Test-Path $resolvedMarkdownPath)) {
    throw "Markdown file not found: $MarkdownPath"
}

$auth = Resolve-JiraAuth
$plainHeaders = New-BasicHeaders -Username $auth.Username -Token $auth.Token
$jsonHeaders = New-BasicHeaders -Username $auth.Username -Token $auth.Token -Json
$jiraDescription = Convert-MarkdownToJira -Path $resolvedMarkdownPath

$updatePayload = @{ fields = @{ description = $jiraDescription } } | ConvertTo-Json -Depth 10
$issueMissing = $false

try {
    Invoke-JiraRest -Uri "$($auth.Url)/rest/api/2/issue/$IssueKey" -Headers $jsonHeaders -Method Put -Body $updatePayload | Out-Null

    $issueResponse = Invoke-WebRequest -Uri "$($auth.Url)/rest/api/2/issue/$IssueKey?fields=attachment" -Headers $plainHeaders -Method Get
    $existingIssue = $issueResponse.Content | ConvertFrom-Json

    Remove-AllAttachments -BaseUrl $auth.Url -Headers $plainHeaders -Issue $existingIssue
    Add-Attachment -BaseUrl $auth.Url -IssueKey $IssueKey -FilePath $resolvedMarkdownPath -Username $auth.Username -Token $auth.Token

    [pscustomobject]@{
        action = 'updated'
        issueKey = $IssueKey
        browseUrl = "$($auth.Url)/browse/$IssueKey"
        attachmentName = [System.IO.Path]::GetFileName($resolvedMarkdownPath)
    } | ConvertTo-Json -Depth 5
    return
} catch {
    $statusCode = $null
    $errorBody = ''

    if ($_.Exception.Response) {
        try {
            $statusCode = [int]$_.Exception.Response.StatusCode
        } catch {
            $statusCode = $null
        }

        if ($_.Exception.Response.GetResponseStream()) {
            $reader = New-Object System.IO.StreamReader($_.Exception.Response.GetResponseStream())
            $errorBody = $reader.ReadToEnd()
        }
    }

    if ($statusCode -eq 404 -or $errorBody -match 'Issue Does Not Exist' -or $errorBody -match 'does not exist') {
        $issueMissing = $true
    } else {
        if ($errorBody) {
            throw $errorBody
        }
        throw
    }
}

if ($issueMissing -and -not $ConfigPath) {
    throw 'Issue does not exist. Provide -ConfigPath to create a new Jira issue.'
}

$resolvedConfigPath = (Resolve-Path $ConfigPath).Path
$config = Get-Content -Raw -Path $resolvedConfigPath | ConvertFrom-Json
$fields = New-CreateIssueFields -Config $config -JiraDescription $jiraDescription
$createPayload = @{ fields = $fields } | ConvertTo-Json -Depth 20
$created = Invoke-JiraRest -Uri "$($auth.Url)/rest/api/2/issue" -Headers $jsonHeaders -Method Post -Body $createPayload

Add-Attachment -BaseUrl $auth.Url -IssueKey $created.key -FilePath $resolvedMarkdownPath -Username $auth.Username -Token $auth.Token

[pscustomobject]@{
    action = 'created'
    issueKey = $created.key
    browseUrl = "$($auth.Url)/browse/$($created.key)"
    attachmentName = [System.IO.Path]::GetFileName($resolvedMarkdownPath)
} | ConvertTo-Json -Depth 5