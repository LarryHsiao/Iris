# Iris hook: write a marker file for the active Claude Code session.
#
# Wired to UserPromptSubmit, PreToolUse, and PostToolUse. Reads the JSON hook
# payload from stdin and writes
#   %USERPROFILE%\.claude\iris-status\<session_id>.json
# which Iris polls to light its Claude tile.
#
# Prints nothing (stdout of a prompt hook reaches the model) and always exits 0
# so it can never block Claude Code.
try {
    $ErrorActionPreference = 'Stop'
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    $stdin = New-Object System.IO.StreamReader([Console]::OpenStandardInput(), $utf8)
    $data = $stdin.ReadToEnd() | ConvertFrom-Json
    if ($null -eq $data) { exit 0 }

    $sid = if ($data.session_id) { [string]$data.session_id } else { 'unknown' }
    $tool = if ($data.tool_name) { [string]$data.tool_name } else { $null }
    $project = ''
    if ($data.cwd) {
        $project = [System.IO.Path]::GetFileName(([string]$data.cwd).TrimEnd('\', '/'))
    }
    if (-not $project) { $project = 'unknown' }

    $directory = Join-Path $env:USERPROFILE '.claude\iris-status'
    [void][System.IO.Directory]::CreateDirectory($directory)
    $marker = [ordered]@{
        sessionId = $sid
        project   = $project
        status    = if ($tool) { 'tool' } else { 'thinking' }
        tool      = $tool
        since     = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    }
    $path = Join-Path $directory "$sid.json"
    [System.IO.File]::WriteAllText($path, ($marker | ConvertTo-Json -Compress), $utf8)
} catch {
}
exit 0
