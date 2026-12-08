# claude-starter-kit: notes for Claude

Build, test and release recipes, decisions and gotchas, kept in the repo so every computer has them.

`%USERPROFILE%\Music\Claude\Projects\claude-starter-kit` is the public repo DontGoToCollege/claude-starter-kit, started 2026-10-27. 1.3.1 is current. The owner's own claude-rules and rules-band are separate and untouched.

- **The owner's goal (2026-10-27):** friends run the kit **once** and are then fully self-sufficient. Nothing should keep pulling from the owner (no automations, no update-from-kit). Feedback from friends comes back through the owner.
- **Setup.cmd** (the release asset, CRLF) downloads the latest tag's Setup.ps1 to %TEMP% and runs it.
  - Setup.ps1 (1.3.0, 2026-12-07) first shows what it will do and waits for Enter. Every question says what y and n mean, with a yellow "If you pick n" warning where a choice breaks something; a summary lists "With these choices" notes and needs Enter before anything is made. Stopping on purpose exits 2 (failure 1). **Owner's requirement (2026-12-07):** keep it that way for every new option: what happens, how, what could go wrong, and alternatives for anything that would break the flow.
  - Questions: folder (warns on OneDrive/Dropbox/etc.), private/public, hands-off, band, ponytail, handoff, updates (signin/weekly/off, saved as `updates` in settings.json), and, only if ~.claudeCLAUDE.md exists, keep both / replace / only mine. Or it reads settings.json from an existing repo and asks nothing.
  - 1.3.1: it confirms the GitHub account (use it / sign in with another / stop), then checks whether this Windows user is already set up: `~.claudeclaude-rulessettings.json` and the update task's Description (`github.com/<repo>. Log`, the owner's task has it too). Another repo there: stop (default) / switch / repos only (clones in %TEMP%, computer and git config untouched, gh switched back). Same repo: "already set up", and on a rerun it stops for unpublished rule edits (differs and not an older version). Stop paths go through Stop-Setup (gh back to the starting account, exit 2). The kit's commits pass `-c user.name/email`, so they never use someone else's git identity. The template replaces an update task whose Description names another repo.
  - It offers to switch git's global email to the noreply address if it's a real one.
  - Run from a Claude chat it copies itself to ~.claude and reruns outside the MSIX app through a one-off task (same task name as the template's, so Get-ClaudeRules doesn't relaunch again).
  - handoff comes as a fork in the friend's account (`{{HANDOFF_REPO}}`); plugin on/off are blanks `{{ON_BAND}}` etc. in template plugins.json.
  - It makes `<login>/claude-rules` (always private) and `<login>/setup-band` (the friend's public/private choice) from `template/rules` and `template/band`, filling in the `{{BLANKS}}`. It adds only missing files, upgrades a 1.0.0 plugins.json, and makes a v1.0.0 Release.
  - Then it runs the friend's own Get-ClaudeRules.ps1 from their clone.
  - It refuses a claude-rules repo that has no settings.json, which keeps the owner's own repo safe.
- **The friend's Get-ClaudeRules.ps1** is the owner's script made generic: outside-app relaunch, winget bootstrap, Claude app + CLI installs, marketplace add before update, update task per `updates`. Messages for things the friend declined must not start with "Skipped" (the band flags those lines in last-run.log). The band hides the update check when `updates` is off. It adds `mcpServers` from plugins.json (`on` + `config`) through `claude mcp add-json`, quoting the command line by hand (Start-Process). PowerShell 5.1 breaks JSON that holds spaces; tested 2026-10-27 with CLAUDE_CONFIG_DIR set to a scratch folder.
- **Release:** raise `$KitVersion` in Setup.ps1, run `.\build.ps1` (archives a zip, refuses an existing one), commit, push, `gh release create v<v> Setup.cmd`.
- **Checks:** fill the templates into scratch, then ParseFile the .ps1 files, and run `claude plugin validate` and `claude plugin test` on the filled band. tsc with a scratch tsconfig (see rules-band-project).

**Why:** a friend gets the kit only once, so a release has to work the first time.
**How to apply:** port the owner's later fixes into template/ only when new friends need them; existing friends never receive them.
