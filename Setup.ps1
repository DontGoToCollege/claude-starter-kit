<#
The Claude starter kit's one-time setup. Setup.cmd downloads and runs this.

Explains what it will do and waits for Enter. Lists the programs this computer is missing and installs them after one Enter,
signs you in to GitHub, then asks the few things that are really yours to choose, each explained (what yes and no mean,
and what could break). After a summary and your go-ahead, it makes your own copies of everything, in your GitHub account:
    <you>/claude-rules   your rules, settings, plugin list, and your own setup and publish scripts
    <you>/setup-band     the status band above Claude's prompt, as a plugin of your own
    <you>/handoff        a fork of the handoff plugin, for /handoff
Both repos are also downloaded into your projects folder. Then it runs your own Get-ClaudeRules.ps1, which sets up
this computer and automatic updates from your repos. After that nothing comes from the kit.
Running it again is safe: whatever already exists is kept, and only missing pieces are added.
#>
$KitVersion = '1.4.2'
$kit = 'DontGoToCollege/claude-starter-kit'
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'  # PowerShell 5.1's progress bar makes downloads many times slower
# Any failure ends with one plain sentence instead of PowerShell's red error text.
trap {
    Write-Host "`nSomething went wrong: $($_.Exception.Message)" -ForegroundColor Red
    # Repos only never keeps another GitHub account switched on (Restore-Gh is defined further down).
    if ($mode -eq 'repos' -and (Get-Command Restore-Gh -ErrorAction SilentlyContinue)) { Restore-Gh }
    Write-Host "Nothing was lost. Fix that if you can, then double-click Setup.cmd again."
    exit 1
}
# Runs gh quietly and reports success. 'Continue' here: PowerShell 5.1 turns hidden error output into a crash under 'Stop'.
function Test-Gh { $ErrorActionPreference = 'Continue'; & gh @args *> $null; $LASTEXITCODE -eq 0 }
# Runs git quietly; returns whether it worked.
function Invoke-Git { $ErrorActionPreference = 'Continue'; & git @args *> $null; $LASTEXITCODE -eq 0 }
# A fresh install isn't on this window's PATH yet: reload it from Windows.
function Update-Path { $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User') }

# --- Started from a Claude chat, this runs inside the Claude app, a Store-style (MSIX) app: Windows quietly moves anything
# written under AppData\Roaming into the app's private storage, so gh's GitHub sign-in would be invisible to everything else
# and the setup would look done but fail later. So it starts itself again outside the app, through a one-off Windows task.
# A test file shows whether a write lands in the app's storage. The copy goes to .claude, which isn't redirected.
function Test-InsideClaudeApp {
    $probe = "claude-rules-probe-$PID.tmp"
    try { [IO.File]::WriteAllText((Join-Path $env:APPDATA $probe), '') } catch { return $false }
    $trapped = [bool](Get-ChildItem "$env:LOCALAPPDATA\Packages\Claude_*\LocalCache\Roaming\$probe" -ErrorAction SilentlyContinue)
    Remove-Item (Join-Path $env:APPDATA $probe) -ErrorAction SilentlyContinue
    $trapped
}
$outside = 'Claude setup (outside the Claude app)'
# The task's own run never starts another, even if the test were wrong. Get-ClaudeRules.ps1 checks the same task.
$isOutsideRun = (Get-ScheduledTask -TaskName $outside -ErrorAction SilentlyContinue).State -eq 'Running'
if ($PSCommandPath -and -not $isOutsideRun -and (Test-InsideClaudeApp)) {
    $copy = Join-Path $HOME '.claude\claude-starter-kit-setup.ps1'
    New-Item -ItemType Directory -Force (Split-Path $copy) | Out-Null
    Copy-Item $PSCommandPath $copy -Force
    # Exit 2 means you stopped it on purpose; 1 means it failed, so the window stays open to show why.
    $run = "/d /c powershell -NoProfile -ExecutionPolicy Bypass -File `"$copy`" & if errorlevel 2 (exit 2) else if errorlevel 1 (pause & exit 1)"
    try {
        Register-ScheduledTask -TaskName $outside -Action (New-ScheduledTaskAction -Execute 'cmd.exe' -Argument $run) `
            -Principal (New-ScheduledTaskPrincipal -UserId $env:USERNAME -LogonType Interactive) -Force | Out-Null
    } catch {
        throw "This was started from inside the Claude app, and Windows wouldn't let it restart itself outside (often IT rules on a work computer). Close this, open File Explorer and double-click Setup.cmd there instead."
    }
    Write-Host "Running the setup outside the Claude app, in a window of its own: answer its questions there."
    Start-ScheduledTask -TaskName $outside
    # 267011: hasn't started yet; 267009: still running.
    do { Start-Sleep 2; $code = (Get-ScheduledTaskInfo -TaskName $outside).LastTaskResult } while ($code -in 267009, 267011)
    Unregister-ScheduledTask -TaskName $outside -Confirm:$false
    if ($code -eq 2) { Write-Host "Setup stopped where you chose to stop, in its own window. Run Setup.cmd again whenever you like."; exit 0 }
    if ($code -ne 0) { throw "The setup outside the Claude app didn't finish (code $code). Its window said why." }
    Write-Host "All set (it ran outside the Claude app)." -ForegroundColor Green
    exit 0
}

# --- Questions. Each one says what it is, what yes and no do, and (in yellow) what could break. ---
function Write-Lines($lines, $color) { foreach ($l in @($lines)) { if ($l) { if ($color) { Write-Host "   $l" -ForegroundColor $color } else { Write-Host "   $l" } } } }
# Returns $true for yes.
function Read-YesNo($title, $what, $yes, $no, $warnNo, $default = 'y') {
    Write-Host "`n$title" -ForegroundColor Cyan
    Write-Lines $what
    Write-Host "   y = $yes"
    Write-Host "   n = $no"
    if ($warnNo) {
        $w = @($warnNo)
        Write-Lines (@("! If you pick n: $($w[0])") + @($w | Select-Object -Skip 1 | ForEach-Object { "  $_" })) Yellow
    }
    do { $a = (Read-Host "   y or n? [$default]").Trim().ToLower(); if (-not $a) { $a = $default } } until ($a -in 'y', 'n')
    $a -eq 'y'
}
# $options: ordered key -> explanation. Returns the key picked.
function Read-Pick($title, $what, $options, $default) {
    Write-Host "`n$title" -ForegroundColor Cyan
    Write-Lines $what
    foreach ($o in $options.GetEnumerator()) { Write-Host "   $($o.Key) = $($o.Value)" }
    do { $a = (Read-Host "   $(@($options.Keys) -join ', ')? [$default]").Trim().ToLower(); if (-not $a) { $a = $default } } until ($a -in @($options.Keys))
    $a
}

Write-Host "Claude starter kit $KitVersion`n" -ForegroundColor Cyan
Write-Host @"
This sets up Claude on this computer with a tested way of working: Claude keeps each project in its own folder,
backs it up to GitHub, numbers its versions, and follows rules you can change. Here's what happens, in order:

 1. It lists the programs this computer is missing (GitHub's command-line tool, Git, Node.js, the Claude app, Claude
    Code's command-line tool) and installs them once you press Enter.
 2. It signs you in to GitHub in your browser. A free account is enough.
 3. It asks a couple of questions (where your projects go, private or public). Nothing is made until you've seen a summary
    and said go.
 4. It makes repos in your GitHub account: claude-rules (always private: your rules, settings and setup scripts),
    setup-band (the status band above Claude's prompt) and a copy of the handoff plugin.
 5. It sets up this computer from those repos: Claude's rules, the plugins (the status band, Ponytail, /handoff) and
    automatic updates. You can switch any of them off later by asking Claude.

It takes about 5 to 15 minutes, mostly downloads.

Good to know:
 - Nothing is deleted. Before it replaces Claude's rules or settings on this computer, it saves the old copy next to it
   (named ...bak-<date>).
 - If this Windows user is already set up, for you or for someone else, it says so and asks before changing anything.
 - You can stop at any time by closing this window. Running Setup.cmd again picks up where it stopped.
 - Windows may ask "Do you want to allow this app to make changes?" for an installer. That's expected: say yes.
 - On a work or school computer, IT rules may block installs or Windows tasks. Setup says plainly what it couldn't do.
 - If Claude is open, restart it at the end so it picks up the new rules and plugins.
 - After this, nothing comes from this kit again: everything lives in your own repos and is yours to change.
"@
$null = Read-Host "Press Enter to start, or close this window to stop (nothing has changed yet)"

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

# Installs a missing program setup can't go on without.
function Assert-Program($command, $wingetId, $name, $url) {
    if ((Test-Has $command) -or (Install-Program $command $wingetId)) { return }
    throw "$name didn't install. Install it yourself from $url, then run Setup.cmd again."
}

# "~\Claude Projects" -> "C:\Users\<you>\Claude Projects". Settings keep the ~ form so they suit every computer.
function Expand-Folder($path) {
    if ($path -match '^~([\\/]|$)') { return Join-Path $HOME $path.Substring(1).TrimStart('\', '/') }
    $path
}
# Writes text as UTF-8 without a byte-order mark, which PowerShell 5.1's own file commands would add.
function Write-Text($path, $text) {
    New-Item -ItemType Directory -Force (Split-Path $path) | Out-Null
    [IO.File]::WriteAllText($path, $text, [Text.UTF8Encoding]::new($false))
}
# Fetched as base64 so PowerShell can't mangle the text encoding on the way.
function Get-RepoText($from, $path, $ref) {
    $url = "repos/$from/contents/$path" + $(if ($ref) { "?ref=$ref" })
    $b64 = gh api $url --jq .content
    if ($LASTEXITCODE -ne 0) { throw "Couldn't download $path from $from." }
    [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String(($b64 -join '')))
}

# --- Programs: one notice for everything missing, not a question each. Saying no to any would only stop setup, which closing
# the window already does. Setup installs gh and Git; Get-ClaudeRules.ps1 the rest (passed -InstallAll, so it doesn't ask again).
# Get-AppxPackage itself fails on a Windows whose app system is broken: that counts as no Claude app.
$hasClaudeApp = { try { (Get-AppxPackage | Where-Object PackageFamilyName -like 'Claude_*') -or (Test-Path "$env:LOCALAPPDATA\AnthropicClaude") } catch { $false } }
$hasClaudeCli = { (Test-Path (Join-Path $HOME '.local\bin\claude.exe')) -or (Get-Command claude -ErrorAction SilentlyContinue) }
$missing = @(
    if (-not (Test-Has gh)) { 'GitHub CLI: makes your repos and backs up your projects' }
    if (-not (Test-Has git)) { 'Git: keeps every project''s history; Claude downloads plugins with it' }
    if (-not (Test-Has npm)) { 'Node.js: Ponytail and some tool servers run on it' }
    if (-not (Test-Has $hasClaudeApp)) { 'the Claude app: where you chat with Claude' }
    if (-not (Test-Has $hasClaudeCli)) { 'Claude Code''s command-line tool: installs plugins, and runs Claude in a terminal' }
)
if ($missing) {
    Write-Host "`nThis computer needs:" -ForegroundColor Cyan
    Write-Lines ($missing | ForEach-Object { "- $_" })
    Write-Lines @('They come from winget (Windows'' own installer), or straight from their makers if winget can''t run here.',
        'Windows may ask you to allow an installer: say yes. Setup can''t work without them; to stop instead, close this window.')
    $null = Read-Host "Press Enter to install them"
}
Assert-Program gh GitHub.cli 'The GitHub CLI' 'https://cli.github.com'
Assert-Program git Git.Git 'Git' 'https://git-scm.com'

# The account gh used before this run: a run that stops, or only makes repos, switches back to it.
$startLogin = if (Test-Gh auth status --hostname github.com) { & { $ErrorActionPreference = 'Continue'; gh api user --jq .login 2>$null } }
function Restore-Gh {
    if ($startLogin -and $login -and $startLogin -ne $login) {
        & { $ErrorActionPreference = 'Continue'; gh auth switch --hostname github.com --user $startLogin *> $null }
        Write-Host "Switched GitHub back to $startLogin. ($login stays signed in too; 'gh auth switch' moves between them.)"
    }
}
# Stopping on purpose: exit 2 (see the restart outside the Claude app above).
function Stop-Setup($message) { Restore-Gh; Write-Host "`n$message"; exit 2 }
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
if (-not $startLogin) {
    Write-Host "`nYou're not signed in to GitHub yet. Sign in with your own GitHub account"
    Write-Host "(no account yet? make a free one at https://github.com/signup first)."
    Connect-GitHub
    if (-not (Test-Gh auth status --hostname github.com)) { throw "GitHub sign-in didn't finish. Run this again to retry." }
}
do {
    $me = gh api user | ConvertFrom-Json
    if ($LASTEXITCODE -ne 0 -or -not $me.login) { throw "Couldn't read your GitHub account." }
    $login = $me.login
    $pick = Read-Pick "You're signed in to GitHub as $login" 'Your repos will be made in this account, and Claude will back up your projects to it.' ([ordered]@{
        '1' = "use $login"
        '2' = "sign in with a different GitHub account now. $login stays signed in too, and setup switches back to it if it stops
       early or only makes repos."
        '3' = 'stop here, so nothing is made in the wrong account'
    }) '1'
    if ($pick -eq '3') { Stop-Setup 'Stopped: nothing was made.' }
    if ($pick -eq '2') {
        Write-Host "A browser window will open. If it signs you straight in as $login, sign out of GitHub in the browser first,"
        Write-Host "then sign in with the other account."
        Connect-GitHub
    }
} until ($pick -eq '1')
gh auth setup-git --hostname github.com
if ($LASTEXITCODE -ne 0) { throw "Couldn't let git use the GitHub sign-in (gh auth setup-git)." }
$bandRepo = "$login/setup-band"
# GitHub's private address for this account: commits show your GitHub name, never your real email.
$noreply = "$($me.id)+$login@users.noreply.github.com"

# --- Your rules repo's name: claude-rules, or the name this computer was set up with last time. If that name is taken
# by a repo the kit didn't make (no settings.json), it's never touched: pick another name instead.
function Test-RepoUsed($r) { (Test-Gh api "repos/$r" --silent) -and (Test-Gh api "repos/$r/commits?per_page=1" --silent) }
$repo = "$login/claude-rules"
try {
    $last = ([IO.File]::ReadAllText((Join-Path $HOME '.claude\claude-rules\settings.json')) | ConvertFrom-Json).rulesRepo
    if ($last -like "$login/*") { $repo = $last }
} catch { }
while ((Test-RepoUsed $repo) -and -not (Test-Gh api "repos/$repo/contents/settings.json" --silent)) {
    # The same GitHub account may already have a rules repo the kit made under another name (from another computer).
    $found = @(& { $ErrorActionPreference = 'Continue'; gh repo list $login --limit 200 --json name --jq '.[].name' 2>$null } |
        Where-Object { $_ -like 'claude-rules*' -and "$login/$_" -ne $repo } |
        Where-Object { Test-Gh api "repos/$login/$_/contents/settings.json" --silent } | ForEach-Object { "$login/$_" })
    # A rules repo with its own setup script (like the one the kit's maker uses) can set up this computer by itself.
    $hasOwnScript = Test-Gh api "repos/$repo/contents/Get-ClaudeRules.ps1" --silent
    $n = 2; while (Test-Gh api "repos/$login/claude-rules-$n" --silent) { $n++ }
    $options = [ordered]@{}; $does = @{}; $k = 1
    foreach ($r in $found) {
        $options["$k"] = "use $r, the rules repo the kit made for you before (on another computer, say): its settings come along"
        $does["$k"] = 'kit', $r; $k++
    }
    if ($hasOwnScript) {
        $options["$k"] = "use $repo as it is: setup makes and changes nothing, and runs that repo's own Get-ClaudeRules.ps1
       to set up this computer (your other setup, not the kit's)"
        $does["$k"] = 'own', $repo; $k++
    }
    $options["$k"] = "make $login/claude-rules-$n, a new private repo for the kit's rules"; $does["$k"] = 'new', "$login/claude-rules-$n"; $k++
    $options["$k"] = 'type another name. A new name starts fresh; the name of a repo the kit made before picks up its settings.'; $does["$k"] = 'type', $null; $k++
    $options["$k"] = 'stop here: nothing is made or changed'; $does["$k"] = 'stop', $null
    $pick = Read-Pick "You already have a repo called $repo that the starter kit didn't make" @(
        'It has no settings.json, so setup never changes it. Pick what to do:') $options '1'
    $what, $target = $does[$pick]
    if ($what -eq 'stop') { Stop-Setup 'Stopped: nothing was made or changed.' }
    if ($what -eq 'own') {
        # Its own script, as it is: it signs in, installs and sets up by its own rules. Nothing of the kit's is used.
        $script = Join-Path $env:TEMP "Get-ClaudeRules-$($login).ps1"
        [IO.File]::WriteAllText($script, (Get-RepoText $repo 'Get-ClaudeRules.ps1'), [Text.UTF8Encoding]::new($true))
        Write-Host "`nSetting up this computer with $repo's own Get-ClaudeRules.ps1. The starter kit makes and changes nothing.`n" -ForegroundColor Green
        & { $ErrorActionPreference = 'Continue'; & powershell -NoProfile -ExecutionPolicy Bypass -File $script }
        if ($LASTEXITCODE -ne 0) { throw "$repo's own setup script stopped with an error (shown above)." }
        exit 0
    }
    $repo = if ($what -eq 'type') {
        do { $t = (Read-Host '   Repo name (letters, numbers, - _ .)').Trim() } until ($t -match '^[A-Za-z0-9._-]+$')
        "$login/$t"
    } else { $target }
}

# --- Is this Windows user already set up? The kit's settings say for whom; the update task names the repo it updates from
# (any setup like this one has it, the kit's or not). Another repo there means someone else's setup lives here.
$mode = 'full'  # full: repos and this computer; repos: only the repos on GitHub
$mineDir = Join-Path $HOME '.claude\claude-rules'
$setRepos = @()
try {
    $s = [IO.File]::ReadAllText((Join-Path $mineDir 'settings.json')) | ConvertFrom-Json
    $setRepos += $(if ($s.rulesRepo) { $s.rulesRepo } elseif ($s.owner) { "$($s.owner)/claude-rules" })
} catch { }
$taskInfo = (Get-ScheduledTask -TaskName 'Claude rules weekly update' -ErrorAction SilentlyContinue).Description
if ($taskInfo -match 'github\.com/(\S+?)\.\s+Log') { $setRepos += $Matches[1] }
$others = @($setRepos | Where-Object { $_ -and $_ -ne $repo } | Select-Object -Unique)
if ($others) {
    $who = ($others | ForEach-Object { $_.Split('/')[0] } | Select-Object -Unique) -join ' and '
    Write-Host "`nThis Windows user already has a Claude setup, and it belongs to $who (it updates from $($others -join ', '))." -ForegroundColor Yellow
    $pick = Read-Pick "Set up $login here anyway?" "Here's what each choice does:" ([ordered]@{
        '1' = 'stop here (recommended if you''re not sure): nothing is made or changed.'
        '2' = "switch this Windows user to ${login}: Claude's rules, plugin list and update task here become ${login}'s.
       The current rules and settings are saved next to them (...bak-<date>). ${who}'s repos, projects and chats aren't
       touched; to switch back, $who runs Get-ClaudeRules.cmd from their own setup, signed in to GitHub as themselves.
       Plugins the old setup switched on stay on (two status bands, say): ask Claude to turn off any you don't want."
        '3' = "make ${login}'s repos on GitHub only, and leave this computer exactly as it is. Good for testing, or to set up
       $login on another computer later (with Get-ClaudeRules.cmd from ${login}'s claude-rules repo)."
    }) '1'
    if ($pick -eq '1') { Stop-Setup 'Stopped: nothing was made or changed.' }
    if ($pick -eq '3') { $mode = 'repos' }
    else { Write-Lines "! From now on Claude on this Windows user follows ${login}'s rules, and the update task updates from $repo." Yellow }
} elseif ($setRepos) {
    Write-Host "`nThis computer is already set up for you ($repo). Running again only adds what's missing and brings it up to date;" -ForegroundColor Green
    Write-Host "nothing in your repos is replaced." -ForegroundColor Green
}

$gitEmail = & { $ErrorActionPreference = 'Continue'; git config --global user.email 2>$null }
if ($mode -eq 'repos') {
    # This computer stays as it is, git's settings included: the kit's commits name $login by themselves (Add-Missing).
} elseif (-not $gitEmail) {
    git config --global user.name $login
    git config --global user.email $noreply
    Write-Host "Set git's name and email to $login's private GitHub address."
} elseif ($gitEmail -notlike '*@users.noreply.github.com' -and (Read-YesNo "Git on this computer already uses the email $gitEmail" `
    'Every commit records that email, and anyone who can see a repo can read it.' `
    "switch to GitHub's private address ($noreply). Your future commits in every project on this computer use it." `
    "keep $gitEmail." "commits in your repos show $gitEmail, and in a public repo anyone can read it.")) {
    git config --global user.email $noreply
    Write-Host "Git now uses $login's private GitHub address."
}
# The kit's newest release; 'main' only before the first one.
$kitRef = & { $ErrorActionPreference = 'Continue'; gh api "repos/$kit/releases/latest" --jq .tag_name 2>$null }
if ($LASTEXITCODE -ne 0 -or -not $kitRef) { $kitRef = 'main' }

# --- Your settings: from your claude-rules repo if you have one, else the questions. ---
# Plugins and existing rules only matter for a new repo; a repo made earlier keeps its own plugin list and rules.
$oldRules = 'replace'
$localRules = Join-Path $HOME '.claude\CLAUDE.md'
# No repo, or an empty one from a first run that stopped halfway (GitHub lists no commits for an empty repo).
$hasRepo = Test-RepoUsed $repo  # a repo the kit made: the name check above ruled out any other
if ($hasRepo) {
    $settings = (Get-RepoText $repo 'settings.json') | ConvertFrom-Json
    Write-Host "`nFound your settings in $repo, so no questions this time.$(if ($mode -eq 'full') { ' This computer gets set up from them.' })"
    # Your own rules here differ from GitHub's without being an older version: edits made here and never published.
    if ($mode -eq 'full' -and -not $others -and (Test-Path $localRules)) {
        $rulesHere = [IO.File]::ReadAllText($localRules)
        $rulesThere = Get-RepoText $repo 'CLAUDE.md'
        $vOf = { param($t) [regex]::Match($t, 'Rules version: (\d+\.\d+(?:\.\d+)?)').Groups[1].Value }
        $vHere = & $vOf $rulesHere; $vThere = & $vOf $rulesThere
        $isSame = ($rulesHere -replace "`r", '').Trim() -eq ($rulesThere -replace "`r", '').Trim()
        $isBehind = $vHere -and $vThere -and ([version]$vHere -lt [version]$vThere)
        if ($isBehind) {
            Write-Host "This computer's rules ($vHere) get updated to $vThere."
        } elseif (-not $isSame) {
            $pick = Read-Pick "This computer's rules have changes that aren't on GitHub" `
                @("$localRules differs from the copy in $repo, and isn't an older version of it:",
                  'most likely edits made on this computer that were never published.') ([ordered]@{
                '1' = 'stop, so you can publish them first (recommended): ask Claude "publish my rules", then run Setup.cmd again.'
                '2' = "go on: this computer gets GitHub's copy. These changes are saved as CLAUDE.md.bak-<date>, but Claude stops
       following them."
            }) '1'
            if ($pick -eq '1') { Stop-Setup 'Stopped: nothing was changed. Publish your rules, then run Setup.cmd again.' }
        }
    }
    $null = Read-Host "Press Enter to go ahead, or close this window to stop"
} else {
    Write-Host "`nWelcome, $login. A few questions, asked only this once. Press Enter to take the answer in [brackets]." -ForegroundColor Cyan
    $notes = @()  # what won't work with these answers, for the summary

    do {
        Write-Host "`n1. Where should your projects live?" -ForegroundColor Cyan
        Write-Lines 'Every project Claude makes gets its own folder in here. ~ is your user folder.'
        $folder = Read-Host "   Folder [~\Claude Projects]"
        if (-not $folder) { $folder = '~\Claude Projects' }
        if ($folder -notmatch '^~([\\/]|$)' -and -not [IO.Path]::IsPathRooted($folder)) { Write-Host "   '$folder' isn't a full folder path like D:\Projects or ~\Claude Projects." -ForegroundColor Yellow; continue }
        # Inside your user folder: kept as ~\..., so the same setting works on your other computers.
        $full = (Expand-Folder $folder).TrimEnd('\')
        $folder = if ($full.StartsWith("$HOME\", [StringComparison]::OrdinalIgnoreCase)) { '~' + $full.Substring($HOME.Length) } else { $full }
        $synced = $full -match '\\(OneDrive|Dropbox|Google Drive|iCloud ?Drive|Box)( [^\\]*)?(\\|$)'
        if (-not $synced) { break }
        if (Read-YesNo 'That folder is synced by a cloud drive app' `
            @('Cloud drive apps and Git both change the same files. That can give "file in use" errors, half-synced projects,',
              'duplicate files with your computer''s name added, and builds that fail. GitHub already backs your projects up.') `
            'keep this folder anyway' 'pick another folder (recommended), like ~\Claude Projects' $null 'n') {
            $notes += 'Your projects folder is synced by a cloud drive app: if Git or builds show odd errors, pause syncing or move the folder.'
            break
        }
    } while ($true)

    $vis = if (Read-YesNo '2. Should the projects Claude makes be private?' `
        @('Every project gets backed up to its own GitHub repo. Your rules repo is always private, whatever you pick here.') `
        'private: only you can see them. You can still make one public later by asking Claude.' `
        'public: anyone on the internet can see and download their code.' `
        @('whatever goes into a project is public: notes, file paths with your Windows user name, test data. Claude checks before',
          'each push, but once something is public, others may already have copied it.')) { 'private' } else { 'public' }

    Write-Host ""
    $yours = @(& { $ErrorActionPreference = 'Continue'; gh repo list $login --limit 200 --json name --jq '.[].name' 2>$null }) | Where-Object { $_ }
    $here = if (Test-Path $full) { @(Get-ChildItem $full -Directory | Select-Object -ExpandProperty Name) } else { @() }
    $known = @(@($yours) + @($here) | Where-Object { $_ -notin 'claude-rules', 'setup-band', 'handoff', $repo.Split('/')[1] } | Sort-Object -Unique)
    Write-Host "3. Anything Claude must never touch?" -ForegroundColor Cyan
    Write-Lines @('Projects you already have stay untouched anyway until you ask Claude to bring them in.',
        'This list is for things you never want touched at all, even by mistake. You can add to it later.')
    if ($known.Count -gt 0) { Write-Lines "Your GitHub repos and project folders now: $($known -join ', ')" }
    $handsOff = @((Read-Host "   Names, separated by commas, or Enter for none") -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })

    # Only your own existing rules: on someone else's setup, or with repos only, this computer's rules aren't yours to bring along.
    if ($mode -eq 'full' -and -not $others -and (Test-Path $localRules) -and ([IO.File]::ReadAllText($localRules)).Trim()) {
        $oldRules = Read-Pick '4. This computer already has rules for Claude' `
            @("Claude follows $localRules in every chat. Setup brings its own rules, which tell Claude how this whole setup works.") `
            ([ordered]@{
                '1' = 'keep both (recommended): the kit''s rules first, then yours under "My earlier rules". If they disagree,
       Claude may get mixed instructions; ask it to tidy them up later.'
                '2' = 'replace yours with the kit''s. Yours are saved next to it (CLAUDE.md.bak-<date>), but Claude stops following them.'
                '3' = 'keep only yours (for experts). This breaks most of the setup: Claude won''t know about your projects folder,
       repos, versions or publishing rule changes, so it works like plain Claude. Only the band and the update task still work.'
            }) '1'
        $oldRules = @{ '1' = 'both'; '2' = 'replace'; '3' = 'mine' }[$oldRules]
        if ($oldRules -eq 'mine') { $notes += 'Only your own rules: Claude won''t follow the kit''s way of working (folders, repos, versions, publishing).' }
    }

    $settings = [pscustomobject][ordered]@{
        owner = $login; rulesRepo = $repo; projectsFolder = $folder; newRepos = $vis; handsOff = $handsOff
        since = (Get-Date -Format 'yyyy-MM-dd'); updates = 'signin'
    }

    # --- Summary, then the go-ahead. Nothing has been made on GitHub or in the projects folder yet. ---
    Write-Host "`nHere's what you chose:" -ForegroundColor Cyan
    Write-Lines @(
        "Projects folder:     $folder"
        "New project repos:   $vis"
        "Never touch:         $(if ($handsOff) { $handsOff -join ', ' } else { '(nothing listed)' })"
        "This computer:       $(if ($mode -eq 'repos') { 'left exactly as it is (repos only)' } elseif ($others) { "switches from $who to $login" } else { "set up for $login" })"
        $(if ($mode -eq 'full' -and -not $others -and (Test-Path $localRules)) { "Your existing rules: $(@{ both = 'kept, after the kit''s'; replace = 'replaced (backup kept)'; mine = 'kept on their own' }[$oldRules])" })
    )
    Write-Host "`nYou also get: the status band above Claude's prompt, Ponytail (lean code), /handoff (carry a long chat over to a"
    Write-Host "fresh one), and automatic updates a minute after every sign-in and on Sundays. Ask Claude any time to switch one off."
    if ($notes) { Write-Host "`nWith these choices:" -ForegroundColor Yellow; Write-Lines ($notes | ForEach-Object { "- $_" }) Yellow }
    Write-Host "`nNext: make $repo (private), $bandRepo ($vis) and the $login/handoff fork on GitHub$(if ($mode -eq 'full') { ', then set up this computer' })."
    Write-Host 'Everything above can be changed later by asking Claude.'
    if ((Read-Host "Press Enter to go ahead, or type n to stop (nothing has been made yet; run Setup.cmd again to choose differently)") -match '^n') {
        Stop-Setup 'Stopped: nothing was made.'
    }
}
# Repos only: the clones go to a temporary folder (removed at the end), so nothing lands in this computer's projects folder.
$full = if ($mode -eq 'repos') { Join-Path $env:TEMP "claude-starter-kit-$login" } else { Expand-Folder $settings.projectsFolder }
$vis = $settings.newRepos

# --- handoff: your own fork, so the plugin changes only when you change it. ---
$handoffRepo = 'DontGoToCollege/handoff'
if (-not $hasRepo) {
    $parent = & { $ErrorActionPreference = 'Continue'; gh api "repos/$login/handoff" --jq '.parent.full_name' 2>$null }
    if ("$login/handoff" -eq $handoffRepo) {
        # The plugin's maker: use the original as it is.
    } elseif ($parent -eq $handoffRepo) {
        $handoffRepo = "$login/handoff"
    } elseif (Test-Gh api "repos/$login/handoff" --silent) {
        Write-Host "You already have a repo called $login/handoff that isn't the plugin, so /handoff comes from the original instead (it updates from its maker)." -ForegroundColor Yellow
    } elseif (Test-Gh repo fork $handoffRepo --clone=false --default-branch-only) {
        $handoffRepo = "$login/handoff"
        Write-Host "Copied the handoff plugin to github.com/$handoffRepo"
    } else {
        Write-Host "Couldn't copy the handoff plugin to your account, so /handoff comes from the original instead (it updates from its maker)." -ForegroundColor Yellow
    }
}

$note = if ($vis -eq 'public') {
    'I chose public at setup: anyone can see and download the code, so the check before every push matters.'
} else {
    'I chose private at setup: only I can see them. To share a project, ask me first, then make just that repo public.'
}
$blanks = [ordered]@{
    GITHUB_NAME = $login; RULES_REPO = $repo; BAND_REPO = $bandRepo; NOREPLY_EMAIL = $noreply; PROJECTS_FOLDER = $settings.projectsFolder
    REPO_VISIBILITY = $vis; VISIBILITY_NOTE = $note; START_DATE = $settings.since; YEAR = (Get-Date).Year
    HANDOFF_REPO = $handoffRepo
}
# A kit file with your details filled in.
function Get-KitFile($path) {
    $text = Get-RepoText $kit $path $kitRef
    foreach ($b in $blanks.GetEnumerator()) { $text = $text.Replace("{{$($b.Key)}}", [string]$b.Value) }
    if ($text -match '\{\{[A-Z_]+\}\}') { throw "The kit's $path has a blank nobody filled in: $($Matches[0])." }
    $text
}
# Your first rules: the kit's, yours, or both, as you chose.
function Get-FirstRules {
    $old = if ($oldRules -ne 'replace') { [IO.File]::ReadAllText($localRules).Trim() }
    switch ($oldRules) {
        'mine' { "# How I work`n`nRules version: 1.0.0`n`n$old`n" }
        'both' { (Get-KitFile 'template/rules/CLAUDE.md').TrimEnd() + "`n`n## My earlier rules`n`n$old`n" }
        default { Get-KitFile 'template/rules/CLAUDE.md' }
    }
}

# Your repo on GitHub and its folder in your projects folder, made if missing. A run that stopped halfway left the repo
# and maybe its folder: both are picked up again. Returns the folder.
function Get-OwnRepo($name, $visibility, $description) {
    $clone = Join-Path $full ($name -split '/')[1]
    $origin = if (Test-Path (Join-Path $clone '.git')) { & { $ErrorActionPreference = 'Continue'; git -C $clone remote get-url origin 2>$null } }
    if ((Test-Path $clone) -and $origin -notlike "*github.com/$name*") { throw "There's already a folder at $clone that isn't $name. Move or rename it, then run this again." }
    if (-not (Test-Gh api "repos/$name" --silent)) {
        gh repo create $name "--$visibility" --description $description
        if ($LASTEXITCODE -ne 0) { throw "Couldn't make your repo $name on GitHub." }
        Write-Host "Made your $visibility repo github.com/$name"
    }
    New-Item -ItemType Directory -Force $full | Out-Null
    if (-not $origin) { Invoke-Git clone -q "https://github.com/$name.git" $clone | Out-Null }
    if (-not (Test-Path (Join-Path $clone '.git'))) { throw "Couldn't download your repo $name." }
    if ($origin) { Invoke-Git -C $clone pull -q --ff-only | Out-Null }
    $clone
}

# Adds each file that isn't there yet (never replacing one), then saves and backs it up; a first Release if there's none.
function Add-Missing($clone, $name, $files, $message, $releaseFiles) {
    $added = @()
    foreach ($f in $files.GetEnumerator()) {
        $dest = Join-Path $clone $f.Key
        if (Test-Path $dest) { continue }
        $text = if ($f.Value -is [scriptblock]) { & $f.Value } else { Get-KitFile $f.Value }
        # cmd reads its own line endings most reliably; GitHub hands files over with Unix ones.
        if ($f.Key -like '*.cmd') { $text = $text -replace "`r?`n", "`r`n" }
        Write-Text $dest $text
        $added += $f.Key
    }
    if ($added.Count -gt 0) {
        Invoke-Git -C $clone add -A | Out-Null
        if (-not (Invoke-Git -C $clone -c "user.name=$login" -c "user.email=$noreply" commit -q -m $message)) { throw "Couldn't save the new files in $clone." }
        if (-not (Invoke-Git -C $clone push -q -u origin HEAD)) { throw "Couldn't back up $name to GitHub. Run this again to retry." }
        Write-Host "Added to $name`: $($added -join ', ')"
    }
    if (-not (Test-Gh release view v1.0.0 -R $name)) {
        Push-Location $clone
        try { & { $ErrorActionPreference = 'Continue'; gh release create v1.0.0 @releaseFiles --title "$(($name -split '/')[1]) 1.0.0" --notes 'Made by the Claude starter kit.' *> $null } }
        finally { Pop-Location }
        if ($LASTEXITCODE -ne 0) { throw "Couldn't make the first Release of $name." }
    }
}

# --- Your claude-rules ---
$rulesDir = Get-OwnRepo $repo 'private' 'My Claude rules, settings and setup'
# Where each file goes in your repo -> the kit file it comes from (filled in), or a script block that makes it.
$rules = [ordered]@{ 'CLAUDE.md' = { Get-FirstRules }; 'Versions\Archive\CLAUDE-1.0.0.md' = { Get-FirstRules }; 'settings.json' = { $settings | ConvertTo-Json } }
foreach ($f in 'plugins.json', 'README.md', 'Get-ClaudeRules.cmd', 'Get-ClaudeRules.ps1', 'Publish-ClaudeRules.ps1') { $rules[$f] = "template/rules/$f" }
$rules['LICENSE'] = 'template/LICENSE'
# Made by kit 1.0.0, whose plugin list used the kit's own band: from now on it's your own.
$list = Join-Path $rulesDir 'plugins.json'
if ((Test-Path $list) -and ($old = [IO.File]::ReadAllText($list)) -match 'claude-starter-kit') {
    Write-Text $list $old.Replace('DontGoToCollege/claude-starter-kit', $bandRepo).Replace('"claude-starter-kit"', '"setup-band"').Replace('setup-band@claude-starter-kit', 'setup-band@setup-band')
    Invoke-Git -C $rulesDir -c "user.name=$login" -c "user.email=$noreply" commit -q -am 'Plugins: my own setup-band' | Out-Null
}
Add-Missing $rulesDir $repo $rules 'Rules 1.0.0, from the Claude starter kit' @('Versions\Archive\CLAUDE-1.0.0.md', 'Get-ClaudeRules.cmd', 'Get-ClaudeRules.ps1')

# --- Your setup-band: the kit's band, as a plugin of your own. Made even when it's off, so switching it on later just works. ---
$bandDir = Get-OwnRepo $bandRepo $vis 'The status band above my Claude prompt: is my setup current and backed up?'
$band = [ordered]@{}
foreach ($f in '.claude-plugin/plugin.json', '.claude-plugin/marketplace.json', 'hooks/hooks.json', 'hooks/register.tsx', 'types/index.d.ts',
    'tests/projects.test.tsx', 'tsconfig.json', '.gitignore', 'README.md') { $band[$f] = "template/band/$f" }
$band['LICENSE'] = 'template/LICENSE'
Add-Missing $bandDir $bandRepo $band 'setup-band 1.0.0, from the Claude starter kit' @()

if ($mode -eq 'repos') {
    Remove-Item -Recurse -Force $full -ErrorAction SilentlyContinue
    Write-Host "`nDone: $login's repos are ready on GitHub, and this computer was left as it was." -ForegroundColor Green
    Write-Host "To set up a computer for $login, download Get-ClaudeRules.cmd and Get-ClaudeRules.ps1 from the latest release of"
    Write-Host "github.com/$repo, put them in one folder and double-click Get-ClaudeRules.cmd (signed in to GitHub as $login)."
    Restore-Gh
    exit 0
}

# --- This computer: your own setup script, from your own repo, does the rest (and keeps doing it, if you chose updates). ---
Write-Host "`nYour repos are ready. Now setting up this computer from them.`n" -ForegroundColor Green
& (Join-Path $rulesDir 'Get-ClaudeRules.ps1') -InstallAll
