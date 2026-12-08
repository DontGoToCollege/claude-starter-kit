<#
Sets up this computer for Claude the way I work: my rules, settings, plugins, tool servers, and a weekly update.

    .\Get-ClaudeRules.ps1                   everything, newest rules
    .\Get-ClaudeRules.ps1 -Version 1.0.0    the same, with an archived version of the rules
    .\Get-ClaudeRules.ps1 -Quiet            what the update task runs: never asks anything, skips what needs me

Lists what's missing first (GitHub CLI, Git, Node.js, the Claude app, Claude Code's command-line tool) and installs it
after one Enter, then signs in to GitHub.
Downloads my rules (CLAUDE.md) and settings from {{RULES_REPO}} into this computer's .claude folder, backing up the
current copies first. Copies the plugins listed in plugins.json, on or off, into .claude\settings.json and installs
them; adds the tool servers (MCP) switched on there to Claude and takes out the ones switched off; installs the tools
switched on there (REA); and sets up a Windows task (at every sign-in and weekly) that runs the newest copy of this
script with -Quiet.
#>
# -InstallAll: the kit's Setup already listed the missing programs and got an Enter, so don't ask again.
param([string]$Version, [switch]$Quiet, [switch]$InstallAll)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'  # PowerShell 5.1's progress bar makes downloads many times slower
# Any failure ends with one plain sentence instead of PowerShell's red error text.
trap {
    Write-Host "`nSomething went wrong: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "Nothing was lost. Fix that if you can, then run Get-ClaudeRules.cmd again."
    exit 1
}
$repo = '{{RULES_REPO}}'
# Runs gh quietly and reports success. 'Continue' here: PowerShell 5.1 turns hidden error output into a crash under 'Stop'.
function Test-Gh { $ErrorActionPreference = 'Continue'; & gh @args *> $null; $LASTEXITCODE -eq 0 }
if ($Quiet) { Write-Host "Update, $(Get-Date -Format 'yyyy-MM-dd HH:mm')" }

# A fresh install isn't on this window's PATH yet: reload it from Windows.
function Update-Path { $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User') }

# --- Run from a Claude chat, this script is inside the Claude app, a Store-style (MSIX) app: Windows quietly moves anything it
# writes under AppData\Roaming into the app's private storage, where nothing else sees it (gh's sign-in, npm's installs).
# So it starts itself again outside the app, through a one-off Windows task, and waits for that run.
# A test file shows whether a write lands in the app's storage.
function Test-InsideClaudeApp {
    $probe = "claude-rules-probe-$PID.tmp"
    try { [IO.File]::WriteAllText((Join-Path $env:APPDATA $probe), '') } catch { return $false }
    $trapped = [bool](Get-ChildItem "$env:LOCALAPPDATA\Packages\Claude_*\LocalCache\Roaming\$probe" -ErrorAction SilentlyContinue)
    Remove-Item (Join-Path $env:APPDATA $probe) -ErrorAction SilentlyContinue
    $trapped
}
$outside = 'Claude setup (outside the Claude app)'
# The task's own run never starts another, even if the test were wrong.
$isOutsideRun = (Get-ScheduledTask -TaskName $outside -ErrorAction SilentlyContinue).State -eq 'Running'
if ($PSCommandPath -and -not $isOutsideRun -and (Test-InsideClaudeApp)) {
    $pass = @(if ($Version) { '-Version', $Version }; if ($Quiet) { '-Quiet' }; if ($InstallAll) { '-InstallAll' }) -join ' '
    # Its own window, so questions and sign-ins work; it stays open only if something went wrong, to show why.
    $run = if ($Quiet) { "/d /c powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$PSCommandPath`" $pass" }
           else { "/d /c powershell -NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" $pass || (pause & exit 1)" }
    try {
        Register-ScheduledTask -TaskName $outside -Action (New-ScheduledTaskAction -Execute 'cmd.exe' -Argument $run) `
            -Principal (New-ScheduledTaskPrincipal -UserId $env:USERNAME -LogonType Interactive) -Force | Out-Null
    } catch {
        throw "This was started from inside the Claude app, and Windows wouldn't let it restart itself outside (often IT rules on a work computer). Double-click Get-ClaudeRules.cmd in File Explorer instead."
    }
    if (-not $Quiet) { Write-Host "Running this outside the Claude app, in a window of its own: answer any questions there." }
    Start-ScheduledTask -TaskName $outside
    # 267011: hasn't started yet; 267009: still running.
    do { Start-Sleep 2; $code = (Get-ScheduledTaskInfo -TaskName $outside).LastTaskResult } while ($code -in 267009, 267011)
    Unregister-ScheduledTask -TaskName $outside -Confirm:$false
    if ($code -ne 0) { throw "The run outside the Claude app didn't finish (code $code). Its window said why." }
    if (-not $Quiet) { Write-Host "All set (it ran outside the Claude app)." -ForegroundColor Green }
    exit 0
}

# --- Installing programs. Usually winget (Windows' package manager) does it. It comes with Windows, but through the Store's
# App Installer, which a brand-new, trimmed-down or broken Windows may not have working. Only when a program is missing:
# Repair-Winget switches winget on, or installs it from Microsoft's own GitHub release with the parts it needs; if this
# Windows can't run it at all, Install-Direct gets the program's own installer from its maker instead.
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$arch = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'arm64' } else { 'x64' }
function Test-Winget {
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { return $false }
    $ErrorActionPreference = 'Continue'; & winget --version *> $null; $LASTEXITCODE -eq 0
}
function Get-GitHubAsset($repo, $pattern) {
    # In a variable first: PowerShell 5.1 passes a downloaded list down a pipeline as one item.
    $release = Invoke-RestMethod "https://api.github.com/repos/$repo/releases/latest" -UseBasicParsing
    $release.assets | Where-Object { $_.name -match $pattern } | Select-Object -First 1 -ExpandProperty browser_download_url
}
# Downloads to TEMP. -Signed: an installer runs only with a valid signature, so a tampered download never does.
function Get-Download($url, [switch]$Signed) {
    if (-not $url) { throw "couldn't find the download" }
    $file = Join-Path $env:TEMP (Split-Path $url -Leaf)
    Invoke-WebRequest $url -OutFile $file -UseBasicParsing
    if ($Signed -and (Get-AuthenticodeSignature $file).Status -ne 'Valid') {
        Remove-Item $file -ErrorAction SilentlyContinue
        throw "$(Split-Path $url -Leaf) isn't signed properly, so it wasn't run"
    }
    $file
}
$script:wingetTried = $false
function Repair-Winget {
    if ($script:wingetTried -or (Test-Winget)) { return }
    $script:wingetTried = $true
    # Installed but not switched on yet (a brand-new Windows): registering does what the Store would.
    try { Add-AppxPackage -RegisterByFamilyName -MainPackage Microsoft.DesktopAppInstaller_8wekyb3d8bbwe -ErrorAction Stop } catch { }
    Update-Path
    if (Test-Winget) { return }
    Write-Host "Windows' package manager (winget) isn't working here (no Microsoft Store, say). Installing it from Microsoft's own download..."
    try {
        $bundle = Get-Download (Get-GitHubAsset 'microsoft/winget-cli' '\.msixbundle$')
        $zip = Get-Download (Get-GitHubAsset 'microsoft/winget-cli' '^DesktopAppInstaller_Dependencies\.zip$')
        $deps = Join-Path $env:TEMP 'winget-dependencies'
        Remove-Item -Recurse -Force $deps -ErrorAction SilentlyContinue
        Expand-Archive $zip $deps
        # The parts winget needs (VCLibs, Windows App Runtime), for this computer's kind of processor.
        $parts = @(Get-ChildItem $deps -Recurse -Include *.appx, *.msix | Where-Object { $_.FullName -match "[\\_]$arch[\\_.]" } | Select-Object -ExpandProperty FullName)
        if ($parts) { Add-AppxPackage $bundle -DependencyPath $parts -ErrorAction Stop } else { Add-AppxPackage $bundle -ErrorAction Stop }
    } catch { }
    Update-Path
    # winget's command lives in WindowsApps, which a fresh install may not have added to PATH yet.
    $apps = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps'
    if (($env:Path -split ';') -notcontains $apps) { $env:Path += ";$apps" }
    if (Test-Winget) { Write-Host 'winget works now.' }
    else { Write-Host "winget can't run on this Windows, so programs come straight from their makers instead." -ForegroundColor Yellow }
}
# The program's own installer, from its maker, for a Windows where winget can't run. Returns whether it finished.
function Install-Direct($wingetId) {
    try {
        $url = switch ($wingetId) {
            'GitHub.cli' { Get-GitHubAsset 'cli/cli' "_windows_$(if ($arch -eq 'arm64') { 'arm64' } else { 'amd64' })\.msi$" }
            'Git.Git' { Get-GitHubAsset 'git-for-windows/git' "^Git-[\d.]+-$(if ($arch -eq 'arm64') { 'arm64' } else { '64-bit' })\.exe$" }
            'OpenJS.NodeJS.LTS' {
                $all = Invoke-RestMethod https://nodejs.org/dist/index.json -UseBasicParsing
                $lts = @($all | Where-Object { $_.lts })[0]
                # Not every version has an ARM installer; the x64 one runs on ARM too.
                $a = if ($arch -eq 'arm64' -and $lts.files -contains 'win-arm64-msi') { 'arm64' } else { 'x64' }
                "https://nodejs.org/dist/$($lts.version)/node-$($lts.version)-$a.msi"
            }
            default { return $false }  # no maker's installer known (the Claude app): the caller says where to get it
        }
        Write-Host "Downloading $(Split-Path $url -Leaf) from its maker. Windows may ask you to allow the installer: say yes."
        $file = Get-Download $url -Signed
        $p = if ($file -like '*.msi') { Start-Process msiexec.exe "/i `"$file`" /passive /norestart" -Wait -PassThru }
             else { Start-Process $file '/VERYSILENT /NORESTART /SP-' -Wait -PassThru }
        $p.ExitCode -in 0, 3010  # 3010: done, a restart finishes it
    } catch {
        Write-Host "Couldn't install it from its maker: $($_.Exception.Message)" -ForegroundColor Yellow
        $false
    }
}
# $test is a command name, or a scriptblock that says whether something is installed.
function Test-Has($test) { if ($test -is [scriptblock]) { [bool](& $test) } else { [bool](Get-Command $test -ErrorAction SilentlyContinue) } }
# winget if it works (fixing it first if it doesn't), else the maker's installer. Returns whether it's there now.
function Install-Program($test, $wingetId) {
    Repair-Winget
    if (Test-Winget) {
        & { $ErrorActionPreference = 'Continue'; winget install --id $wingetId --exact --source winget --accept-package-agreements --accept-source-agreements }
        Update-Path
        if (Test-Has $test) { return $true }
        Write-Host "winget didn't install it, so trying its maker's own installer..."
    }
    Install-Direct $wingetId | Out-Null
    Update-Path
    Test-Has $test
}

# Installs a missing program, never under -Quiet (the one notice below covers them all). Returns whether it's there now.
function Confirm-Program($test, $wingetId) {
    if (Test-Has $test) { return $true }
    if ($Quiet) { return $false }
    Install-Program $test $wingetId
}

# --- Programs: one notice for everything missing, not a question each. Saying no to any would only break the setup, which
# closing the window stops just as well. Get-AppxPackage itself fails where Windows' app system is broken: no Claude app then.
$hasClaudeApp = { try { (Get-AppxPackage | Where-Object PackageFamilyName -like 'Claude_*') -or (Test-Path "$env:LOCALAPPDATA\AnthropicClaude") } catch { $false } }
$claudeBin = Join-Path $HOME '.local\bin'
$hasClaudeCli = { (Test-Path (Join-Path $claudeBin 'claude.exe')) -or (Get-Command claude -ErrorAction SilentlyContinue) }
$missing = @(
    if (-not (Test-Has gh)) { 'GitHub CLI: downloads your rules from GitHub' }
    if (-not (Test-Has git)) { 'Git: Claude downloads plugins and backs up your projects with it' }
    if (-not (Test-Has npm)) { 'Node.js: Ponytail and some tool servers run on it' }
    if (-not (Test-Has $hasClaudeApp)) { 'the Claude app: where you chat with Claude' }
    if (-not (Test-Has $hasClaudeCli)) { 'Claude Code''s command-line tool: installs plugins, and runs Claude in a terminal' }
)
if ($missing -and -not $Quiet -and -not $InstallAll) {
    Write-Host "`nThis computer needs:" -ForegroundColor Cyan
    $missing | ForEach-Object { Write-Host "   - $_" }
    Write-Host "   They come from winget (Windows' own installer), or straight from their makers if winget can't run here."
    Write-Host "   Windows may ask you to allow an installer: say yes. To stop instead, close this window."
    $null = Read-Host "Press Enter to install them"
}

# Writes text as UTF-8 without a byte-order mark, which PowerShell 5.1's own file commands would add.
function Write-Text($path, $text) { [IO.File]::WriteAllText($path, $text, [Text.UTF8Encoding]::new($false)) }

# gh's sign-in asks its own questions in this window, which look like setup's. Git set up to use gh first means gh
# skips "Authenticate Git with your GitHub credentials?" (a no there read like declining setup); the browser step is explained.
function Connect-GitHub {
    if (Get-Command git -ErrorAction SilentlyContinue) {
        & { $ErrorActionPreference = 'Continue'; gh auth setup-git --hostname github.com --force *> $null }
    }
    Write-Host "`nGitHub's own tool (gh) takes over for a moment:" -ForegroundColor Cyan
    Write-Host "   When it says 'Press Enter to open github.com/login/device', press Enter: your browser opens. Sign in there,"
    Write-Host "   then type the code shown here (it's already copied, so you can paste it with Ctrl+V)."
    Write-Host "   If it asks 'Authenticate Git with your GitHub credentials?', either answer is fine: setup sets that itself."
    Write-Host "   To stop instead, close this window."
    & { $ErrorActionPreference = 'Continue'; gh auth login --hostname github.com --web --git-protocol https }
}

# --- GitHub CLI: installed and signed in? ---
if (-not (Confirm-Program gh GitHub.cli)) {
    if ($Quiet) { Write-Host "Skipped: the GitHub CLI isn't installed. Run Get-ClaudeRules.cmd yourself once."; return }
    throw "The GitHub CLI isn't installed. Install it from https://cli.github.com, then run this again."
}
# Git before sign-in, so gh's sign-in can skip its Git question.
$hasGit = Confirm-Program git Git.Git
if (-not (Test-Gh auth status --hostname github.com)) {
    if ($Quiet) { Write-Host "Skipped: not signed in to GitHub. Run Get-ClaudeRules.cmd yourself once."; return }
    Write-Host "You're not signed in to GitHub yet: sign in as {{GITHUB_NAME}}."
    Connect-GitHub
    if (-not (Test-Gh auth status --hostname github.com)) { throw "GitHub sign-in didn't finish. Run this again to retry." }
}
if (-not (Test-Gh api "repos/$repo" --silent)) {
    $who = gh api user --jq .login
    throw "You're signed in to GitHub as '$who', which can't see $repo. Run 'gh auth logout', then run this again and sign in as {{GITHUB_NAME}}."
}

# --- Git: Claude downloads plugins with it, and commits with my private GitHub address. ---
if ($hasGit) {
    # Lets git use gh's sign-in, so Claude can download plugins from private repos (setup-band) without a sign-in window.
    gh auth setup-git --hostname github.com
    if ($LASTEXITCODE -ne 0) { throw "Couldn't let git use the GitHub sign-in (gh auth setup-git)." }
    if (-not (git config --global user.email)) {
        git config --global user.name {{GITHUB_NAME}}
        git config --global user.email {{NOREPLY_EMAIL}}
        Write-Host "Set git's name and email to {{GITHUB_NAME}}'s private GitHub address."
    }
} else {
    Write-Host "Skipped: Git isn't installed, so Claude can't download plugins yet. Install it from https://git-scm.com, then run this again."
}
$hasNode = Confirm-Program npm OpenJS.NodeJS.LTS

# --- The Claude app itself (a Store-style app now; older copies installed into AnthropicClaude). Signing in to it stays mine.
# Not "Skipped" (which the band reports as a problem): on a Windows whose app system is broken, it can never install.
if (-not (Confirm-Program $hasClaudeApp Anthropic.Claude)) {
    Write-Host "Not installed: the Claude app. Get it from https://claude.ai/download, or use Claude in a terminal."
}

# --- Claude Code's command-line tool (`claude`): installs plugins and tool servers, and opens chats in a terminal.
# Anthropic's own installer puts it in .local\bin and keeps it updated, but doesn't add that folder to PATH, so this does.
if (-not (Test-Has $hasClaudeCli)) {
    if ($Quiet) {
        Write-Host "Not installed: Claude Code's command-line tool. Run Get-ClaudeRules.cmd yourself to install it."
    } else {
        # Its own window: Anthropic's installer ends with 'exit', which would otherwise end this script too.
        & { $ErrorActionPreference = 'Continue'; & powershell -NoProfile -ExecutionPolicy Bypass -Command 'irm https://claude.ai/install.ps1 | iex' }
        if (-not (Test-Path (Join-Path $claudeBin 'claude.exe'))) { throw "Claude Code's command-line tool didn't install. Run this again to retry." }
    }
}
if (Test-Path (Join-Path $claudeBin 'claude.exe')) {
    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    if (($userPath -split ';') -notcontains $claudeBin) {
        [Environment]::SetEnvironmentVariable('Path', "$($userPath.TrimEnd(';'));$claudeBin", 'User')
        Write-Host "Added Claude Code's command-line tool to PATH. New terminal windows can run 'claude'."
    }
    if (($env:Path -split ';') -notcontains $claudeBin) { $env:Path += ";$claudeBin" }
}

# Fetched as base64 so PowerShell can't mangle the text encoding on the way.
function Get-RepoFile($path) {
    $b64 = gh api "repos/$repo/contents/$path" --jq .content
    if ($LASTEXITCODE -ne 0) { throw "Couldn't download $path from $repo." }
    [Convert]::FromBase64String(($b64 -join ''))
}
function Get-Text($bytes) { [Text.Encoding]::UTF8.GetString($bytes) }

# Puts downloaded bytes at $dest unless they're the same, keeping a dated backup of a different old copy.
function Install-File($bytes, $dest, $label) {
    if ((Test-Path $dest) -and (Get-FileHash $dest).Hash -eq (Get-FileHash -InputStream ([IO.MemoryStream]::new($bytes))).Hash) {
        Write-Host "Already up to date: $dest"; return
    }
    if (Test-Path $dest) {
        $backup = "$dest.bak-$(Get-Date -Format yyyyMMdd-HHmmss-fff)"
        [IO.File]::Copy($dest, $backup, $false)  # $false: never overwrite an earlier backup
        Write-Host "Backed up your old copy to $backup"
    }
    [IO.File]::WriteAllBytes($dest, $bytes)
    Write-Host "Installed $label at $dest"
}

# --- Rules and settings (projects folder, public or private, hands-off list) ---
$dir = Join-Path $HOME '.claude'
$selfDir = Join-Path $dir 'claude-rules'
New-Item -ItemType Directory -Force $selfDir | Out-Null
$path = if ($Version) { "Versions/Archive/CLAUDE-$Version.md" } else { 'CLAUDE.md' }
$bytes = Get-RepoFile $path
$got = [regex]::Match((Get-Text $bytes), 'Rules version: (\S+)').Groups[1].Value
Install-File $bytes (Join-Path $dir 'CLAUDE.md') "rules $(if ($got) { "version $got" } else { $path })"
Install-File (Get-RepoFile 'settings.json') (Join-Path $selfDir 'settings.json') 'settings'

# --- Plugins: copy plugins.json into settings.json. The list wins, so a plugin marked off there is turned off here too. ---
$want = (Get-Text (Get-RepoFile 'plugins.json')) | ConvertFrom-Json
$settingsPath = Join-Path $dir 'settings.json'
$settings = if (Test-Path $settingsPath) { [IO.File]::ReadAllText($settingsPath) | ConvertFrom-Json }
if (-not $settings) { $settings = [pscustomobject]@{} }
$changed = $false
foreach ($key in 'extraKnownMarketplaces', 'enabledPlugins') {
    if (-not $want.$key) { continue }
    if (-not $settings.$key) { $settings | Add-Member $key ([pscustomobject]@{}) -Force }
    foreach ($entry in $want.$key.PSObject.Properties) {
        $have = $settings.$key.($entry.Name)
        if ($null -eq $have) { $settings.$key | Add-Member $entry.Name $entry.Value }
        elseif (($have | ConvertTo-Json -Compress -Depth 20) -ne ($entry.Value | ConvertTo-Json -Compress -Depth 20)) { $settings.$key.($entry.Name) = $entry.Value }
        else { continue }
        $changed = $true
    }
}
$names = ($want.enabledPlugins.PSObject.Properties | ForEach-Object { "$($_.Name -replace '@.*') $(if ($_.Value) { 'on' } else { 'off' })" }) -join ', '
if ($changed) {
    if (Test-Path $settingsPath) {
        $backup = "$settingsPath.bak-$(Get-Date -Format yyyyMMdd-HHmmss-fff)"
        [IO.File]::Copy($settingsPath, $backup, $false)
        Write-Host "Backed up your old Claude settings to $backup"
    }
    Write-Text $settingsPath ($settings | ConvertTo-Json -Depth 20)
    Write-Host "Set plugins: $names. Claude applies this the next time you start it."
} else {
    Write-Host "Plugins already set up: $names"
}

# --- Plugins, installed now: rather than waiting for Claude to fetch them in a chat, install or update each one
# that's on, with Claude's own commands. Open chats switch to a new version by themselves (setup-band reloads them).
function Find-Claude {
    $cmd = Get-Command claude -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    # The desktop app keeps its own copy of Claude Code, one folder per version: take the newest.
    Get-ChildItem "$env:LOCALAPPDATA\Claude-Data", "$env:APPDATA\Claude" -Recurse -Depth 6 -Filter claude.exe -ErrorAction SilentlyContinue |
        Where-Object FullName -match '\\claude-code\\' | Sort-Object LastWriteTime -Descending | Select-Object -First 1 -ExpandProperty FullName
}
function Get-PluginVersions {
    $records = Join-Path $dir 'plugins\installed_plugins.json'
    $found = @{}
    if (Test-Path $records) {
        $plugins = ([IO.File]::ReadAllText($records) | ConvertFrom-Json).plugins
        foreach ($p in $plugins.PSObject.Properties) { $found[$p.Name] = @($p.Value)[0].version }
    }
    $found
}
$on = @($want.enabledPlugins.PSObject.Properties | Where-Object { $_.Value } | ForEach-Object { $_.Name })
$claude = Find-Claude
if (-not $claude) {
    Write-Host "Claude installs the plugins itself the next time you start a chat."
} elseif ($on.Count -gt 0) {
    $before = Get-PluginVersions
    & {
        # Claude's commands print progress to stderr; 'Continue' keeps PowerShell 5.1 from treating that as a failure.
        $ErrorActionPreference = 'Continue'
        foreach ($market in ($on | ForEach-Object { ($_ -split '@')[1] } | Select-Object -Unique)) {
            # A marketplace new to this computer must be added before it can update; adding a known one does nothing.
            $source = $want.extraKnownMarketplaces.$market.source.repo
            if ($source) { & $claude plugin marketplace add $source *> $null }
            & $claude plugin marketplace update $market *> $null
        }
        foreach ($id in $on) { & $claude plugin install $id *> $null; & $claude plugin update $id *> $null }
    }
    $after = Get-PluginVersions
    foreach ($id in $on) {
        $name = $id -replace '@.*'
        if (-not $after[$id]) { Write-Host "Couldn't install $name yet; Claude tries again when you start a chat." }
        elseif ($after[$id] -ne $before[$id]) { Write-Host "Installed $name $($after[$id]). Open chats switch to it by themselves." }
        else { Write-Host "$name $($after[$id]) is current." }
    }
}

# --- Tool servers (MCP): each one in plugins.json's "mcpServers" that's on is added to Claude for every chat, with
# its "config" exactly as written there; one that's off is taken out. Servers not on the list are left alone. ---
$servers = @($want.mcpServers.PSObject.Properties)
$claudeJson = Join-Path $HOME '.claude.json'
# One argument in Windows' own quoting. PowerShell 5.1's quoting breaks JSON that holds spaces, so it's done by hand.
function ConvertTo-Arg($s) { '"' + (($s -replace '(\\*)"', '$1$1\"') -replace '(\\+)$', '$1$1') + '"' }
function Invoke-Claude($arguments) { (Start-Process $claude -ArgumentList $arguments -Wait -PassThru -WindowStyle Hidden).ExitCode }
if ($servers.Count -gt 0 -and -not $claude) {
    Write-Host "Skipped tool servers: couldn't find Claude on this computer. Start Claude once, then run this again."
} elseif ($servers.Count -gt 0) {
    $have = if (Test-Path $claudeJson) { ([IO.File]::ReadAllText($claudeJson) | ConvertFrom-Json).mcpServers }
    foreach ($s in $servers) {
        $now = $have.($s.Name)
        $json = $s.Value.config | ConvertTo-Json -Compress -Depth 20
        if ($s.Value.on -and $now -and ($now | ConvertTo-Json -Compress -Depth 20) -eq $json) { Write-Host "Tool server $($s.Name) is set up."; continue }
        if (-not $s.Value.on -and -not $now) { continue }
        if ($now) { Invoke-Claude "mcp remove $(ConvertTo-Arg $s.Name) --scope user" | Out-Null }
        if ($s.Value.on -and (Invoke-Claude "mcp add-json $(ConvertTo-Arg $s.Name) $(ConvertTo-Arg $json) --scope user") -ne 0) {
            throw "Couldn't add the tool server $($s.Name) to Claude. Check its config in plugins.json."
        }
        Write-Host $(if ($s.Value.on) { "Added tool server $($s.Name). It loads in your next new chat." } else { "Took out tool server $($s.Name): it's off in plugins.json." })
    }
}

# --- Automatic updates: keep the newest copy of this script in .claude\claude-rules and run it quietly, as `updates` in
# settings.json says: signin (a minute after every sign-in, and Sundays), weekly (Sundays), or off (no task). ---
$self = Join-Path $selfDir 'Get-ClaudeRules.ps1'
[IO.File]::WriteAllBytes($self, (Get-RepoFile 'Get-ClaudeRules.ps1'))
$mode = ([IO.File]::ReadAllText((Join-Path $selfDir 'settings.json')) | ConvertFrom-Json).updates
if ($mode -notin 'signin', 'weekly', 'off') { $mode = 'signin' }
$task = 'Claude rules weekly update'  # the band looks for this name
$existing = Get-ScheduledTask -TaskName $task -ErrorAction SilentlyContinue
$hasLogon = [bool]($existing.Triggers | Where-Object { $_.CimClass.CimClassName -eq 'MSFT_TaskLogonTrigger' })
# A task that updates from another repo belongs to a setup this computer just switched away from: it's replaced.
$isOurs = $existing.Description -like "*github.com/$repo.*"
if ($mode -eq 'off') {
    if ($existing) {
        Unregister-ScheduledTask -TaskName $task -Confirm:$false
        Write-Host "Removed the automatic update task: updates are off in settings.json. Run Get-ClaudeRules.cmd to update."
    }
} elseif (-not $existing -or -not $isOurs -or $hasLogon -ne ($mode -eq 'signin')) {
    $log = Join-Path $selfDir 'last-run.log'
    # cmd does the logging: redirecting inside PowerShell 5.1 would turn npm's and gh's progress messages into errors.
    $action = New-ScheduledTaskAction -Execute 'cmd.exe' -Argument "/d /c powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$self`" -Quiet > `"$log`" 2>&1"
    $triggers = @(New-ScheduledTaskTrigger -Weekly -DaysOfWeek Sunday -At 12pm)
    if ($mode -eq 'signin') {
        $atLogon = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME
        $atLogon.Delay = 'PT1M'  # gives the network a minute to come up after sign-in
        $triggers += $atLogon
    }
    $when = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
    try {
        Register-ScheduledTask -TaskName $task -Action $action -Trigger $triggers -Settings $when -Force `
            -Description "Runs Get-ClaudeRules.ps1 -Quiet: newest Claude rules, plugins and tools from github.com/$repo. Log: $log" -ErrorAction Stop | Out-Null
        Write-Host "Set up a Windows task ('$task') that keeps all of this up to date: $(if ($mode -eq 'signin') { 'a minute after every sign-in, and ' })Sundays at noon (or at the next start if missed)."
    } catch {
        # Not worth failing the whole setup over: everything else is in place.
        Write-Host "Couldn't set up automatic updates: Windows refused the task (often IT rules on a work computer). Everything else is set up; run Get-ClaudeRules.cmd yourself now and then to update." -ForegroundColor Yellow
    }
}

# --- Tools: install or update the ones switched on in plugins.json's "tools". ---
if ($want.tools.rea) {
    if (-not $hasNode) {
        Write-Host "Skipped REA: it needs Node.js (https://nodejs.org). Install it, then run this again."
    } else {
        $latest = npm view rea-agents version
        if ($LASTEXITCODE -ne 0 -or -not $latest) { throw "Couldn't ask npm for REA's newest version." }
        $pkg = Join-Path (npm root -g) 'rea-agents\package.json'
        $have = if (Test-Path $pkg) { ([IO.File]::ReadAllText($pkg) | ConvertFrom-Json).version }
        if ($have -ne $latest) {
            npm install -g "rea-agents@$latest"
            if ($LASTEXITCODE -ne 0) { throw "Couldn't install REA $latest." }
        }
        $reg = if (Test-Path $claudeJson) { ([IO.File]::ReadAllText($claudeJson) | ConvertFrom-Json).mcpServers.rea.args -join ' ' }
        if ($have -eq $latest -and $reg -like "*rea-agents@$latest *") {
            Write-Host "REA already up to date: $latest"
        } else {
            # REA's own setup points Claude at this version and installs the matching skill, backing up .claude.json first.
            npx -y "rea-agents@$latest" setup --client claude_code --yes
            if ($LASTEXITCODE -ne 0) { throw "REA setup failed." }
            Write-Host "Set up REA $latest for Claude. It loads in your next new chat."
        }
    }
}

if (-not $Quiet) {
    # --- Open the Claude app, ready to sign in. Its installer finishes in the background after it reports back, so the app can
    # take a minute or two to appear: wait up to two minutes for it in the Start menu. Never during the quiet updates.
    if ((Test-Has $hasClaudeApp) -and (Get-Command Get-StartApps -ErrorAction SilentlyContinue)) {
        $claudeApp = $null
        for ($i = 0; $i -lt 24; $i++) {
            $claudeApp = @(Get-StartApps | Where-Object Name -eq 'Claude')[0]
            if ($claudeApp) { break }
            if ($i -eq 0) { Write-Host "Waiting for the Claude app to finish installing (it can take a minute or two to appear)..." }
            Start-Sleep 5
        }
        if ($claudeApp) { Start-Process "shell:AppsFolder\$($claudeApp.AppID)"; Write-Host "Opened the Claude app." }
        else { Write-Host "The Claude app can take a minute or two to appear in the Start menu: open it from there once it does." }
    }
    Write-Host "`nAll set. Sign in to the Claude app (if it was already open, close it fully and start it again), then start a" -ForegroundColor Green
    Write-Host "new chat to use everything." -ForegroundColor Green
    Write-Host "The first time you run 'claude' in a terminal, it asks you to sign in there too."
}
