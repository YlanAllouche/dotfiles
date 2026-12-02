[CmdletBinding()]
param(
    [ValidateSet('Probe', 'Apply')][string]$Action = 'Probe',
    [string]$PlanPath
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

function Find-App([string]$Name) {
    $commands = @{ wezterm = 'wezterm.exe'; alacritty = 'alacritty.exe'; vscode = 'code.cmd'; glazewm = 'glazewm.exe'; zebar = 'zebar.exe' }
    $command = Get-Command $commands[$Name] -ErrorAction SilentlyContinue
    if ($command) { return $command.Source }
    if ($Name -eq 'vscode') {
        foreach ($root in @($env:LOCALAPPDATA + '\Programs', $env:ProgramFiles)) {
            $candidate = Join-Path $root 'Microsoft VS Code\bin\code.cmd'
            if (Test-Path -LiteralPath $candidate) { return $candidate }
        }
    }
    if ($Name -eq 'wezterm') {
        foreach ($root in @($env:ProgramFiles, ($env:LOCALAPPDATA + '\Programs'))) {
            $candidate = Join-Path $root 'WezTerm\wezterm.exe'
            if (Test-Path -LiteralPath $candidate) { return $candidate }
        }
        $root = Join-Path $env:LOCALAPPDATA 'Programs\dotfiles\wezterm'
        if (Test-Path -LiteralPath $root) {
            $candidate = Get-ChildItem -LiteralPath $root -Filter wezterm.exe -Recurse | Select-Object -First 1
            if ($candidate) { return $candidate.FullName }
        }
    }
    return $null
}

function Install-Direct([string]$Name, $Plan) {
    $cache = Join-Path $env:LOCALAPPDATA 'dotfiles\downloads'
    New-Item -ItemType Directory -Path $cache -Force | Out-Null
    if ($Name -eq 'wezterm') {
        if ($Plan.weztermVersion -notmatch '^[a-zA-Z0-9-]+$') { throw 'Invalid WezTerm version.' }
        $archive = Join-Path $cache ('wezterm-' + $Plan.weztermVersion + '.zip')
        $url = 'https://github.com/wezterm/wezterm/releases/download/' + $Plan.weztermVersion + '/WezTerm-windows-' + $Plan.weztermVersion + '.zip'
        Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $archive
        if ((Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash -ne $Plan.weztermSha256) { throw 'WezTerm checksum mismatch.' }
        $destination = Join-Path $env:LOCALAPPDATA ('Programs\dotfiles\wezterm\' + $Plan.weztermVersion)
        Expand-Archive -LiteralPath $archive -DestinationPath $destination -Force
        return
    }
    if ($Name -eq 'vscode') {
        $installer = Join-Path $cache 'vscode-user-setup.exe'
        $arch = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'arm64' } else { 'x64' }
        Invoke-WebRequest -UseBasicParsing -Uri ('https://update.code.visualstudio.com/latest/win32-' + $arch + '-user/stable') -OutFile $installer
        $signature = Get-AuthenticodeSignature -LiteralPath $installer
        if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch 'O=Microsoft Corporation') {
            throw 'VS Code installer does not have a valid Microsoft signature.'
        }
        $process = Start-Process -FilePath $installer -ArgumentList '/VERYSILENT', '/NORESTART', '/MERGETASKS=!runcode' -PassThru -Wait
        if ($process.ExitCode -ne 0) { throw ('VS Code installation failed: ' + $process.ExitCode) }
        return
    }
    throw ('Direct installation is not implemented for ' + $Name + '. Use an existing installation, Scoop or WinGet.')
}

try {
    if ($Action -eq 'Probe') {
        @{ home = $env:USERPROFILE; localAppData = $env:LOCALAPPDATA; architecture = $env:PROCESSOR_ARCHITECTURE } | ConvertTo-Json -Compress
        exit 0
    }
    if (-not $PlanPath) { throw 'Apply requires -PlanPath.' }
    $plan = Get-Content -Raw -Encoding UTF8 -LiteralPath $PlanPath | ConvertFrom-Json
    $applications = @()
    if ($plan.terminal -ne 'existing') { $applications += $plan.terminal }
    if ($plan.vscode) { $applications += 'vscode' }
    if ($plan.glazewm) { $applications += 'glazewm' }
    if ($plan.zebar) { $applications += 'zebar' }
    $ids = @{ wezterm = 'wez.wezterm'; vscode = 'Microsoft.VisualStudioCode'; alacritty = 'Alacritty.Alacritty'; glazewm = 'glzr-io.glazewm'; zebar = 'glzr-io.zebar' }
    $scoopNames = @{ wezterm = 'extras/wezterm'; vscode = 'extras/vscode'; alacritty = 'extras/alacritty'; glazewm = 'extras/glazewm'; zebar = 'extras/zebar' }
    $changed = $false
    foreach ($name in $applications) {
        if (Find-App $name) { continue }
        $backend = $plan.backend
        if ($plan.backends.PSObject.Properties[$name]) { $backend = $plan.backends.$name }
        switch ($backend) {
            'existing' { throw ('Required application is missing: ' + $name) }
            'direct' { Install-Direct $name $plan }
            'winget' {
                if (-not (Get-Command winget.exe -ErrorAction SilentlyContinue)) { throw 'WinGet must already be available.' }
                & winget.exe install --id $ids[$name] --exact --source winget --scope user --silent --disable-interactivity --accept-package-agreements --accept-source-agreements | Out-Null
                if ($LASTEXITCODE -ne 0) { throw ('WinGet user-scope installation failed for ' + $name) }
            }
            'scoop' {
                if (-not (Get-Command scoop -ErrorAction SilentlyContinue)) { throw 'Scoop must already be available with the extras bucket.' }
                & scoop install $scoopNames[$name] | Out-Null
                if ($LASTEXITCODE -ne 0) { throw ('Scoop installation failed for ' + $name) }
            }
            default { throw ('Unsupported installation backend: ' + $backend) }
        }
        if (-not (Find-App $name)) { throw ('Application installed but not discoverable; reopen the Windows session and retry: ' + $name) }
        $changed = $true
    }
    if ($plan.terminal -eq 'wezterm') {
        $programs = [Environment]::GetFolderPath('Programs')
        $shortcutPath = Join-Path $programs 'WezTerm.lnk'
        if (-not (Test-Path -LiteralPath $shortcutPath)) {
            New-Item -ItemType Directory -Path $programs -Force | Out-Null
            $shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut($shortcutPath)
            $shortcut.TargetPath = Find-App 'wezterm'
            $shortcut.Save()
            $changed = $true
        }
    }
    if ($plan.vscode -and $plan.wslExtension) {
        $code = Find-App 'vscode'
        $extensions = & $code --list-extensions
        if ($LASTEXITCODE -ne 0) { throw 'Could not list VS Code extensions.' }
        if ($extensions -notcontains 'ms-vscode-remote.remote-wsl') {
            & $code --install-extension ms-vscode-remote.remote-wsl | Out-Null
            if ($LASTEXITCODE -ne 0) { throw 'Could not install the VS Code WSL extension.' }
            $changed = $true
        }
    }
    @{ changed = $changed; applications = $applications } | ConvertTo-Json -Compress
} catch {
    Write-Error $_ -ErrorAction Continue
    exit 1
}
