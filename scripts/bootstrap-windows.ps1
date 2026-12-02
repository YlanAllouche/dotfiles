[CmdletBinding()]
param(
    [string]$Distribution,
    [switch]$InstallWSL,
    [switch]$ConfigOnly,
    [switch]$SkipWindows,
    [string[]]$AnsibleArguments = @()
)
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
if (-not (Get-Command wsl.exe -ErrorAction SilentlyContinue)) {
    throw 'WSL is unavailable. Ask IT to enable WSL2, then run this script again.'
}
if ($InstallWSL) {
    $installArgs = @('--install', '--distribution', 'Ubuntu')
    if ($Distribution) { $installArgs[-1] = $Distribution }
    & wsl.exe @installArgs
    if ($LASTEXITCODE -ne 0) { throw 'WSL installation did not complete. Platform enablement may require IT/admin access.' }
    Write-Host 'Complete any restart and Ubuntu account setup, then rerun without -InstallWSL.'
    exit 0
}
$wslArgs = @()
if ($Distribution) { $wslArgs += @('--distribution', $Distribution) }
$linuxRoot = & wsl.exe @wslArgs --exec wslpath -u $repoRoot
if ($LASTEXITCODE -ne 0) { throw 'Could not start the selected WSL distro. Complete Ubuntu setup or ask IT to enable WSL2.' }
$linuxRoot = ($linuxRoot | Out-String).Trim()
$bootstrapArgs = @()
if ($ConfigOnly) { $bootstrapArgs += '--config-only' }
if ($SkipWindows) { $bootstrapArgs += '--skip-windows' }
$bootstrapArgs += '--'
$bootstrapArgs += $AnsibleArguments
& wsl.exe @wslArgs --exec bash ($linuxRoot + '/scripts/bootstrap-wsl.sh') @bootstrapArgs
exit $LASTEXITCODE
