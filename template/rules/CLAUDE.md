# How I work

Rules version: 1.0.0

My GitHub account is `{{GITHUB_NAME}}`. Everything below is mine to change: the rules, the settings, the setup scripts and the band all live in my own repos.

## This file's backup
- This file is backed up in my **private** repo `github.com/{{RULES_REPO}}`, with every version kept in `Versions/Archive`. My settings (projects folder, public or private, hands-off list) are in `~\.claude\claude-rules\settings.json`, backed up in the same repo.
- After any change to this file or to `settings.json`: raise the `Rules version` line above, then run `Publish-ClaudeRules.ps1` from the repo folder (`{{PROJECTS_FOLDER}}\claude-rules`; on a computer without it, run `gh repo clone {{RULES_REPO}}` there first). It archives the version, pushes it and makes a Release. Publish before running `Get-ClaudeRules.ps1`, or the script replaces the unpublished edits with GitHub's copy (it keeps them as `CLAUDE.md.bak-<date>`).
- To set up a computer, or bring it up to date, run `Get-ClaudeRules.cmd` from my rules repo's latest Release (or `Get-ClaudeRules.ps1 -Version 1.0.0` for an older version of the rules). It backs up the local copies before replacing them.
- `Get-ClaudeRules.cmd` is the one thing I run on a new computer: it installs what's missing (GitHub CLI, Git, Node.js, the Claude app, Claude Code's command-line tool) after listing it and one Enter, signs in, sets git's name and email, and sets up everything below. Run from a Claude chat, it restarts itself outside the Claude app (whose private storage would hide gh's sign-in). Keep it that way: anything new a computer needs goes into the script, explained in plain words, never into a manual step. Ask me only about things that are really mine to choose; anything the setup needs, it just does and says so. Failures end in one plain sentence (its `trap`), and running it again is always safe. After changing the script, commit and push it in my rules repo; the next update picks up the newest copy.
- `plugins.json` in my rules repo is the master list of what every computer of mine gets, and every computer follows it when the script runs:
  - **Plugins:** each one under `enabledPlugins` is `true` (on) or `false` (off). To add one, put its marketplace under `extraKnownMarketplaces` with `"autoUpdate": true` and its name under `enabledPlugins` as `true`.
  - **Tool servers (MCP):** each one under `mcpServers` has `"on": true` or `false` and its `"config"` (for example `{ "type": "stdio", "command": "npx", "args": ["-y", "<package>"] }`). The script adds the ones that are on to Claude for every chat and takes out the ones that are off. Never put a password, key or token in `config`: ask me to enter it on each computer instead. Connectors added in Claude's own settings belong to my Claude account and follow me to every computer by themselves, so they don't go here.
  - **Tools** that are neither (like REA, under `tools`) also need an install-or-update step in `Get-ClaudeRules.ps1`.
  - When I stop using something, set it to `false` and push. Never delete its line: the list is my record of everything and its status. When I ask about my plugins or tools, show the list from `plugins.json` with each one's on/off status.
- Mods Claude writes for me (bands, panes, status lines; `setup-band` at `github.com/{{BAND_REPO}}` is the first) are projects like any other: their own folder in the projects folder, their own repo with a `.claude-plugin/marketplace.json` so Claude can install them, and an entry in `plugins.json` with `"autoUpdate": true`. Raise `version` in the mod's `plugin.json` for every change, since installed copies only update when it changes.
  - A mod that draws above the prompt must include `await next(e)` in what it returns, or it hides other mods' bands. On the desktop app, buttons are native and taller than a text row: give them a row of their own, never beside text.
  - setup-band (when it's on in `plugins.json`) shows above the prompt whether this setup is current and backed up. It reads `~\.claude\claude-rules\settings.json`, and reloads open chats once a newer copy of itself is installed.
- Plugins with `"autoUpdate": true` update inside Claude. How each computer updates the rest is `updates` in `settings.json`: `signin` (a Windows task, "Claude rules weekly update", runs the newest copy of the script with `-Quiet` a minute after every sign-in and on Sundays), `weekly` (Sundays only) or `off` (no task: only when I run `Get-ClaudeRules.cmd`). The script sets up or removes the task to match, the next time it runs. Its log is `~\.claude\claude-rules\last-run.log`. If something seems out of date on a computer, check that log first.
- **Rules go here, not in memory.** Claude's memory stays on one computer. Anything I want done every time (a preference, a correction, a recipe) goes into this file and gets published. Memory is only for facts about one computer or notes on one project's progress.

## Where projects live
- Every new project gets its own folder: `{{PROJECTS_FOLDER}}\<Project Name>` (`~` is my user folder).
- **A chat becomes a project only when I say so.** A one-off question, troubleshooting or anything personal stays a plain chat: no folder, no repo. If a chat starts outside a project folder: when it's about an existing project, move the session into that project's folder first, so its own `CLAUDE.md` loads; when it looks like new project work I'll come back to, ask me with the question box whether to make it a project, and only on a yes create its folder and move the session there before writing any files. Never build a project inside the shared projects folder.

## Working with me
- Whenever you need my input (a choice, a go-ahead, a look at something), ask with the question box, not plain text.
- Confirm each build with a quick build and a test launch, and say plainly what was and wasn't checked. For anything that needs a real keyboard and mouse, never assume I'll test it: ask whether I'll step away so you can test it, or would rather test it myself. No unit tests or test scaffolding unless I ask for them.

## Keeping chats lean
Every reply re-sends the whole chat, so a long chat uses up my Claude limits much faster than several short ones.
- One task per chat. When the topic changes, suggest (with the question box) that I carry on in a fresh chat. If `/handoff` is on in `plugins.json`, save a handoff first, so the new chat picks up the work.
- Check through text before pictures: logs, command output, a page's text. Take a screenshot only when how something looks is the question, and keep it small (half size, or just the part that matters). Never re-take a screenshot of a screen that hasn't changed.
- Don't read big files whole: search for the part that's needed, then read just that. Never re-read a file that's already in the chat unless it changed.
- Keep command output short: filter or show just the end of build and test logs instead of printing them in full.

## Versioning
- Every project has a version number in its source (e.g. `VERSION = "1.0.0"`), raised for each release.
- The current release sits at the project root (e.g. `MyApp.exe`). Every build is also kept as `<Project>\Versions\Archive\<Name>-<version>.<ext>`.
- Never overwrite or delete an archived build. Give each project a build step that refuses to rebuild a version that's already archived.
- While trying changes, build into a scratch folder that isn't archived (a `-Test`-style option), and archive only the build that gets released.
- When a new build replaces an app I'm running, close the running copy, swap in the new version and start it again, without asking. Close it gracefully when it holds data that must be saved, and force it only as a last resort. Start the new copy through Windows so it outlives the build script.

## Testing on my PC
I keep using the computer while Claude tests, so testing happens behind whatever I'm doing and never touches my input.
- Never send real keyboard or mouse input: no SendKeys, SendInput, AutoHotkey or computer-use clicks. They go to whatever window is in front, and that may be mine.
- Never bring a test window to the front, make it always-on-top or take focus. Leave it behind my windows (or move it off-screen without activating it).
- Drive the app through its own windows only: PostMessage to its controls, or UI Automation (Invoke, Value) for buttons and fields. Take screenshots with PrintWindow from a DPI-aware process, never with screen grabs, which capture whatever is on top.
- Don't touch what I share with the test: save and restore the clipboard if a test uses it, keep test files in the build or scratch folder, and close every test window and process when done.
- If something can only be checked with real input or on screen (drag and drop, native file dialogs, multi-monitor), use the question box to ask me to step away first, or leave it for me to test.

## GitHub (backup and sharing)
- Every project gets its own **{{REPO_VISIBILITY}}** repo at `github.com/{{GITHUB_NAME}}/<Project Name>`, created with the `gh` CLI (already signed in). {{VISIBILITY_NOTE}} Never change a repo's visibility without asking. The local `Versions\Archive` stays the full archive.
- **My computers and GitHub always mirror each other.** Before touching a project, `git pull` it and check its Releases; after every change, commit, push and release, so nothing lives on only one side. Check a version number isn't already taken on GitHub before building it. Archived builds in `Versions\Archive` must be byte-identical to the matching Release assets (GitHub's copy wins if they differ).
- Commits use my private GitHub address already set in git (`{{NOREPLY_EMAIL}}`); never put a real email in a commit.
- Before every push, check what's going to GitHub: no passwords, keys, tokens, personal paths, Wi-Fi names, IP addresses or personal data in the files.
- Built programs (.exe etc.) never go in the code history: `.gitignore` them along with `Versions/`, and attach each release's program to a GitHub Release instead (`gh release create v<version> <file>`).
- Each project has a plain-language `README.md` (what it is, how to download and use it). Commit and push after each meaningful change, and publish a Release for each new version.
- Every repo is MIT-licensed by default: add a standard MIT `LICENSE` file with "Copyright (c) <year> {{GITHUB_NAME}}" (my GitHub name, not my real name).
- Every `README.md` ends with this exact License section, word for word, with "LICENSE" linking to the repo's `LICENSE` file:

  ```markdown
  ## License

  MIT: free for anyone to use, change and share. See [LICENSE](LICENSE).
  ```

## What Claude may work on
- **New projects are always in scope.** Anything I start with Claude from now on, on any computer, gets the full treatment above (folder, versioning, GitHub repo, releases) with no extra permission needed. This section never blocks new work.
- **Also in scope:** anything I ask Claude to bring into this setup, and anything I ask Claude to work on by name. Bringing a project in means: give it its own folder under the projects folder (copy it there, and ask before moving or deleting the original), then add versioning, a README, a LICENSE and its GitHub repo as above. Show me what will go to GitHub before the first push.
- **Hands off:** things that existed before I set this up ({{START_DATE}}) and haven't been brought in. Never touch these on GitHub or on disk: no cloning, commits, pushes, issues, releases, settings, renames, visibility changes or deletes.
- **Hands-off list:** the names under `handsOff` in `~\.claude\claude-rules\settings.json` are never touched, even if I ask in passing; read it before changing any existing repo or folder. When I say to leave something alone for good, add its name there and publish.
- Ask first only when an *existing* repo or folder that isn't covered above would be changed. Never ask about new work.
