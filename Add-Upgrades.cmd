<# :
@echo off
rem Claude upgrades: double-click to pick working rules (and the house-rules plugin) for your Claude. Read WHATS-NEW.md first.
set "SELF=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "& ([scriptblock]::Create([IO.File]::ReadAllText($env:SELF))) %*"
pause
exit /b
#>
param([string]$Pick)
$ErrorActionPreference = 'Stop'

$rules = @(
    , @('Size the process to the risk', 'Small fixes stay quick; dangerous changes get a second pair of eyes. Uses subagents, so more of your usage limit.', @'
The process fits what breaks if a change is wrong, not whether it's called a feature. Say the size as you start; if unsure, take the bigger one. These rules are my standing request to use subagents as described.
- Small (a label, a layout nudge, an obvious one-file fix): one builder, or the chat itself when it's truly tiny. One real test, on the real thing. No review.
- Normal (a new option or window, easy to undo): one builder builds, tests and releases; a short review of the diff only if it's big.
- Risky (moves, replaces or deletes my files, app updates, or runs on every command): a builder, then a separate reviewer, then a third to release, holding back anything with a failed or unrun safety check. Write what counts as a pass before building. The reviewer names the one fact the change is safe because of and proves it by running code, or reports it unproven.
'@)
    , @('Keep testing short', 'Stops testing from eating hours and usage on a small change.', @'
Test in the lightest place that can catch the bug, briefly, and once: about 10 minutes, then report. The full check runs once, on the finished build. One full run and one repair run with only fixes for what failed; what still fails is held back, or ships as a known issue if it's only speed or looks. Safety checks on changed code that moves, replaces or deletes files always run to the end.
'@)
    , @('Make checks prove themselves', 'A check that can''t fail gives false confidence.', @'
When a rule gets broken or a bug slips through, first ask whether a script or the compiler could catch it, and add that check. A new check must be seen failing on the real past mistake before it counts. A check that only restates the code doesn't count.
'@)
    , @('Don''t chase ghost bugs', 'No more long hunts for something that only happened once.', @'
Never chase a bug just to see it fail: if it hasn't reproduced in about 10 minutes, fix what the code and logs show, check it against a faked bad state where possible, and say it wasn't reproduced, so the fix is unproven. No cause found: don't guess-fix, add logging that would catch it next time and say so.
'@)
    , @('Tiny changes: I test them', 'A renamed button doesn''t need a test run.', @'
Super small changes (a label, a layout nudge, a behaviour switched off) are mine to test: build, release, restart the app and tell me it's mine to try. This overrides any rule to smoke-test every build.
'@)
    , @('Silent tests', 'No surprise sounds while you''re using the PC.', @'
Every test is silent: nothing a test runs may be heard. Players and test media start with no audio output.
'@)
    , @('A question gets an answer', 'Asking "why?" no longer gets your files changed.', @'
Asked why, what, how or whether: reply with the answer and analysis and change nothing (looking things up is fine). Offer a fix in one line and wait. Work I already approved carries on.
'@)
    , @('Say big or vague tasks back first', 'Catches a misunderstanding before the work, not after.', @'
For a big or vague task, the line that starts the work says what you understood, in two or three lines; ask only if something is unclear. Small, clear tasks: just do them.
'@)
    , @('A blocked release tells you', 'You find out at once, not after hours of silence.', @'
When a check or review stops a release, start what satisfies it in the background, then ask me with the question box at once whether to wait (say how long) or skip it. Only I skip; never offer to skip secrets or privacy checks.
'@)
    , @('Two chats, one project', 'Chats stop undoing or half-shipping each other''s work.', @'
Another chat's uncommitted changes are its work in progress: never stash, revert, reformat or commit them as yours. Don't release your work alone while another chat has unreleased work in the same repo; one release ships both. Only exception, an urgent fix (a crash, or my files at risk): release it alone from a clean git worktree of the last release, and tell the other chat.
'@)
    , @('Version shown by the name', 'You can always see which build you''re running.', @'
Every app shows its version by its name, top left: the window title reads "Name 1.2.3", and so does the app's own header if it draws one.
'@)
)

$dir = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $HOME '.claude' }
$utf8 = New-Object Text.UTF8Encoding $false

# The rules step, on its own so that leaving it early still gets to house-rules below.
& {
Write-Host "Claude upgrades: extra working rules for your CLAUDE.md`n" -ForegroundColor Cyan
for ($i = 0; $i -lt $rules.Count; $i++) {
    Write-Host ('{0,3}. {1}' -f ($i + 1), $rules[$i][0])
    Write-Host ('     ' + $rules[$i][1]) -ForegroundColor DarkGray
}
Write-Host "`nRunning this again replaces what you picked last time."
if (-not $Pick) { $Pick = Read-Host 'Numbers to add (like 2,4,7), Enter for all, n for none' }
$Pick = "$Pick".Trim()
if ($Pick -eq 'n') { Write-Host 'No rules added.'; return }
if ($Pick -eq '' -or $Pick -eq 'all') { $numbers = 1..$rules.Count }
elseif ($Pick -match '^\d+([ ,]+\d+)*$') { $numbers = [int[]]($Pick -split '[ ,]+') | Sort-Object -Unique }
else { Write-Host "Didn't understand '$Pick'. Nothing changed." -ForegroundColor Red; return }
if ($numbers | Where-Object { $_ -lt 1 -or $_ -gt $rules.Count }) { Write-Host "Numbers go from 1 to $($rules.Count). Nothing changed." -ForegroundColor Red; return }

$file = Join-Path $dir 'CLAUDE.md'
$old = if (Test-Path $file) { [IO.File]::ReadAllText($file) } else { '' }

# A starter-kit computer gets CLAUDE.md from GitHub on each update, so the change has to be published.
# Only do that by itself when this computer and GitHub already agree; otherwise publishing could undo newer rules.
$repo = $null
$settings = Join-Path $dir 'claude-rules\settings.json'
if ((Test-Path $settings) -and -not $env:CLAUDE_CONFIG_DIR) {
    $folder = "$(([IO.File]::ReadAllText($settings) | ConvertFrom-Json).projectsFolder)" -replace '^~', $HOME
    if ($folder) { $repo = Join-Path $folder 'claude-rules' }
}
$inSync = $false
if ($repo -and (Test-Path (Join-Path $repo 'Publish-ClaudeRules.ps1'))) {
    $ErrorActionPreference = 'Continue'
    git -C $repo pull --ff-only -q 2>$null
    $pulled = $LASTEXITCODE -eq 0
    $ErrorActionPreference = 'Stop'
    $copy = Join-Path $repo 'CLAUDE.md'
    $inSync = $pulled -and (Test-Path $copy) -and ([IO.File]::ReadAllText($copy).Replace("`r", '').TrimEnd() -ceq $old.Replace("`r", '').TrimEnd())
}

$start = '<!-- claude-upgrades:start -->'
$end = '<!-- claude-upgrades:end -->'
$block = "$start`n# Extra working rules`nWhere these clash with rules above, these win.`n"
foreach ($n in $numbers) { $block += "`n## $($rules[$n - 1][0])`n$($rules[$n - 1][2].Replace("`r", '').Trim())`n" }
$block += $end

$kept = [regex]::Replace($old, "(?s)\s*$start.*?$end", '').TrimEnd()
$new = if ($kept) { "$kept`n`n$block`n" } else { "$block`n" }
if ($inSync) {
    $new = [regex]::new('Rules version: (\d+)\.(\d+)\.\d+').Replace($new, { param($m) "Rules version: $($m.Groups[1].Value).$([int]$m.Groups[2].Value + 1).0" }, 1)
}
New-Item -ItemType Directory -Force $dir | Out-Null
if ($old) {
    $backup = "$file.bak-$(Get-Date -Format 'yyyy-MM-dd-HHmmss')"
    Copy-Item $file $backup
    Write-Host "`nYour old rules are saved as $backup"
}
[IO.File]::WriteAllText($file, $new, $utf8)
Write-Host "Added $(@($numbers).Count) rule(s) to $file" -ForegroundColor Green

if ($repo) {
    $published = $false
    if ($inSync) {
        try { & (Join-Path $repo 'Publish-ClaudeRules.ps1'); $published = $true } catch { Write-Host $_.Exception.Message -ForegroundColor Yellow }
    }
    if (-not $published) { Write-Host 'Now open a Claude chat and say "publish my rules", or your next update puts the old rules back.' -ForegroundColor Yellow }
}
Write-Host "Start a new Claude chat to use them. To remove them, delete the part between the claude-upgrades lines in CLAUDE.md."
}

# --- house-rules: the same habits enforced by code, as your own copy of the plugin. ---
Write-Host "`nAlso add house-rules? A Claude plugin that stops private data going to GitHub, holds releases until checks pass, and more." -ForegroundColor Cyan
Write-Host "You get your own copy (a public fork on your GitHub account), so nothing keeps coming from its maker."
if ((Read-Host 'Add it? y or n [n]') -notmatch '^\s*y') { Write-Host 'house-rules not added.'; return }
$upstream = 'DontGoToCollege/house-rules'
try {
    $ErrorActionPreference = 'Continue'  # gh and claude write to stderr without failing; their exit codes are checked
    if (-not (Get-Command gh -ErrorAction SilentlyContinue)) { throw "GitHub's tool (gh) isn't installed (get it at cli.github.com)" }
    if (-not (Get-Command claude -ErrorAction SilentlyContinue)) { throw "the claude command isn't installed (get Claude Code at claude.com/claude-code)" }
    $login = gh api user --jq .login 2>$null
    if ($LASTEXITCODE -or -not $login) { throw "you're not signed in to GitHub (run: gh auth login)" }
    $have = $login -eq $upstream.Split('/')[0]
    if (-not $have) {
        $parent = gh api "repos/$login/house-rules" --jq .parent.full_name 2>$null
        if ($LASTEXITCODE -eq 0) {
            if ($parent -ne $upstream) { throw "you already have a different repo called $login/house-rules" }
            $have = $true
        }
    }
    # Before the plugin goes in, so it never runs without knowing your projects folder. The starter kit's settings say it already.
    $kit = Test-Path (Join-Path $dir 'claude-rules\settings.json')
    $config = Join-Path $dir 'house-rules.json'
    # (never for the maker's own account: with that file the plugin stops syncing their chats)
    if (-not $kit -and -not (Test-Path $config) -and $login -ne $upstream.Split('/')[0]) {
        while ($true) {
            $folder = "$(Read-Host 'Which folder do your projects live in? [~\Claude Projects]')".Trim()
            if (-not $folder) { $folder = '~\Claude Projects' }
            $full = ($folder -replace '^~(?=[\\/])', $HOME -replace '\\', '/').TrimEnd('/')
            if ($folder -match '^(~[\\/]|[A-Za-z]:[\\/]|\\\\)' -and $full -notmatch '^[A-Za-z]:$|/\.\.?(/|$)' -and -not "$($HOME -replace '\\', '/')/".StartsWith("$full/", [StringComparison]::OrdinalIgnoreCase)) { break }
            Write-Host 'Type a full path to a folder, like D:\Projects or ~\Claude Projects (not a whole drive, not your user folder itself).' -ForegroundColor Yellow
        }
        New-Item -ItemType Directory -Force $dir -ErrorAction Stop | Out-Null
        [IO.File]::WriteAllText($config, (@{ projectsFolder = $folder } | ConvertTo-Json), $utf8)
        Write-Host "Saved your projects folder in $config"
    }
    if (-not $have) {
        gh repo fork $upstream --clone=false
        if ($LASTEXITCODE) { throw "GitHub couldn't copy it to your account" }
    }
    # Added before from somewhere else (the maker's)? Out with it first, so nothing is left coming from there.
    $known = Join-Path $dir 'plugins\known_marketplaces.json'
    $had = if (Test-Path $known) { ([IO.File]::ReadAllText($known) | ConvertFrom-Json).'house-rules' }
    if ($had -and $had.source.repo -ne "$login/house-rules") {
        claude plugin marketplace remove house-rules
        if ($LASTEXITCODE) { throw "Claude couldn't remove the house-rules you had before" }
    }
    claude plugin marketplace add "$login/house-rules"
    if ($LASTEXITCODE) { throw "Claude couldn't add $login/house-rules (a new copy can take a minute: run this again)" }
    claude plugin install house-rules@house-rules
    if ($LASTEXITCODE) { throw "Claude couldn't install it (run this again)" }
} catch {
    Write-Host "house-rules was not added: $($_.Exception.Message)." -ForegroundColor Red
    return
}
Write-Host "house-rules added. Start a new Claude chat to use it." -ForegroundColor Green
if ($kit) { Write-Host "For your other computers, ask Claude: `"put house-rules from $login/house-rules in my plugins.json`"." }
