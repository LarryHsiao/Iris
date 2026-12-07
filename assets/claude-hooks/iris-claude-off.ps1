# Iris hook: clear the marker file when a Claude Code session settles.
#
# Wired to Stop. Reads the JSON hook payload from stdin and removes
#   %USERPROFILE%\.claude\iris-status\<session_id>.json
# so Iris drops the Claude tile. Always exits 0.
try {
    $ErrorActionPreference = 'Stop'
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    $stdin = New-Object System.IO.StreamReader([Console]::OpenStandardInput(), $utf8)
    $data = $stdin.ReadToEnd() | ConvertFrom-Json
    if ($null -eq $data) { exit 0 }

    $sid = if ($data.session_id) { [string]$data.session_id } else { 'unknown' }
    $path = Join-Path $env:USERPROFILE ".claude\iris-status\$sid.json"
    if ([System.IO.File]::Exists($path)) { [System.IO.File]::Delete($path) }
} catch {
}
exit 0
