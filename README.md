# Claude starter kit

A ready-made way of working with Claude on Windows: every project gets its own folder, a version number, a backup on GitHub and a download page, and Claude follows the same rules every time, on every computer you use.

You run it once. It gives you your own copy of everything, on your own GitHub account: your rules, your settings, the scripts that set up and update your computers, and a status band for Claude. After that you never need this kit again. It's all yours to change, and you change it by asking Claude.

## What you need

- Windows 10 or 11
- A **Claude** account (setup offers to install the Claude app if it's missing)
- A **GitHub** account. It's free: make one at [github.com/signup](https://github.com/signup) if you don't have one. GitHub is where your rules and projects are backed up.

Setup offers to install anything else it needs (GitHub's own tool, Git, Node.js, the Claude app and Claude Code's command-line tool). It asks first each time and says what happens if you say no.

## Set it up

1. Open the [latest release](https://github.com/DontGoToCollege/claude-starter-kit/releases/latest) and download **Setup.cmd**.
2. Double-click it. If Windows shows a blue **"Windows protected your PC"** box, click **More info**, then **Run anyway**. Windows does that for any downloaded script.
3. It first shows what it's going to do. Press Enter to start; nothing has changed until then.
4. If you're not signed in to GitHub, a browser window opens: sign in, and type in the code the black window shows. It then checks that's the account you want, and lets you sign in with a different one.
   If this Windows user is already set up, it says so first. For **you**, running again is safe: it only adds what's missing, and stops to let you publish any rule edits that aren't on GitHub yet. For **someone else**, it asks whether to stop (the suggestion), switch this computer to you, or only make your repos on GitHub and leave the computer alone.
5. It asks how you want things. Each question says what **y** and **n** mean, and warns you in yellow if an answer would stop something working. Press Enter to take the suggestion in [brackets]:
   - **Where your projects live.** The suggestion is a `Claude Projects` folder in your user folder. (It warns you if the folder is inside OneDrive, Dropbox or similar.)
   - **Private or public** for the projects Claude backs up to GitHub. See below before you answer.
   - **Anything Claude must never touch.** It shows the names of your GitHub repos and project folders; type any you want left alone for good, separated by commas, or just press Enter.
   - **The status band**, **Ponytail** and **/handoff**: each one explained, each yours to turn on or off.
   - **Automatic updates**: at every sign-in (the suggestion), weekly, or never.
   - **Your existing rules**, only if this computer already has some: keep them alongside the kit's, replace them, or keep only yours.
6. It shows a summary of your answers, and what won't work with them. Press Enter to go ahead, or type `n` to stop with nothing made.
7. When it says **All set**, restart Claude if it's open, and start a new chat.

If something goes wrong, it says what in one red sentence and nothing is lost. Fix that if you can, then double-click `Setup.cmd` again. Running it again is always safe: it keeps whatever it already made and adds only what's missing.

## Public or private? Read this first

Every project Claude makes for you gets its own GitHub repo. You choose what that means:

- **Private** (the suggestion): only you can see your projects on GitHub.
- **Public**: **anyone on the internet can see and download your project's code.** That's great for sharing things with friends, but don't pick it if your projects might hold anything personal.

You can change your mind later: ask Claude *"make new projects private from now on"*, or *"make my PhotoRenamer repo public"* for just one. Either way, Claude checks for passwords, keys and personal details before anything goes to GitHub.

## What you get

Two repos on your GitHub account, both also downloaded into your projects folder:

- **`claude-rules`** (always private). Holds:
  - **your rules** (`CLAUDE.md`): how Claude works for you, every version kept
  - **your settings**: your projects folder, public or private, and your hands-off list
  - **your plugin list** (`plugins.json`): the Claude plugins, tool servers and tools every computer of yours gets
  - **your own setup script** (`Get-ClaudeRules.cmd`): sets up any computer of yours and keeps it up to date
- **`setup-band`**, a Claude plugin of your own. It's a line above the prompt in Claude that shows whether your rules are current and your projects are backed up, with buttons for whatever needs you. **Projects** downloads any of your GitHub projects onto this computer.

Plus, if you choose them:

- **Ponytail**, a Claude plugin that keeps the code Claude writes short and simple.
- **/handoff**, a command that saves a long chat's work to a file so a fresh chat can carry on (cheaper and sharper than one very long chat). Setup copies it into your account as a fork, so it only changes when you change it.
- **Automatic updates.** A Windows task called *Claude rules weekly update* runs your own setup script a minute after every sign-in and on Sundays (or only on Sundays). It brings this computer in line with your repos: your newest rules, plugins and tool servers.

## Using it

Just ask Claude for what you want, in plain words. A few examples:

- *"Make me a small app that resizes all the photos in a folder."* Claude makes the project's folder, writes it, gives it version 1.0.0, backs it up to GitHub and makes a download page.
- *"Add a dark mode and release it."* The new version goes up, and the old one is kept.
- *"Change my rules so you always explain things in simple words."* Claude edits your rules, raises their version and backs them up.
- *"What are my plugins?"*, or *"Add my Taxes folder to my hands-off list."*

## Making it your own

All of it is yours, so Claude can change any of it for you:

- **Plugins:** *"add the X plugin to all my computers"*. It goes in your `plugins.json`, and every computer gets it on its next update.
- **Tool servers (MCP)**, which give Claude new abilities: *"add the X tool server to my setup"*. They also go in `plugins.json`, and your setup script adds them to Claude on every computer. Connectors you add in Claude's own settings (like Gmail or Google Drive) already follow your Claude account everywhere, so they need nothing here.
- **Bands and other mods:** *"make me a band that shows…"*, or *"change my setup band to show only problems"*. Each mod gets its own project and repo, just like `setup-band`.
- **The setup itself:** *"make my setup script also install X"*. Anything a new computer needs goes into your own script.

## Bringing your existing projects in

Your older projects stay exactly as they are: Claude won't touch anything that existed before you set this up. To bring one in, ask for it by name, one at a time:

> *Bring my PhotoRenamer project into my setup. It's in Documents\PhotoRenamer.*

Claude copies it into its own folder in your projects folder (and asks before moving or deleting the original), adds a version number, a README and a license, then shows you what will go to GitHub before the first backup.

Anything you **never** want Claude to touch, even by mistake (say, a work repo, or a folder of personal papers), goes on your hands-off list. Name it in setup's third question, or ask Claude later: *"Add Taxes to my hands-off list."*

## On another computer

Open your own `claude-rules` repo on GitHub, go to its latest release, download `Get-ClaudeRules.cmd` and `Get-ClaudeRules.ps1` into the same folder, and double-click `Get-ClaudeRules.cmd`. Sign in with the same GitHub account. Your rules, settings, plugins and tool servers come along. (Double-clicking this kit's `Setup.cmd` there works too: it finds your repos and asks nothing.)

## Good to know

- **Nothing keeps coming from this kit.** After setup, your computers update only from your own repos. If this kit changes later, you don't get those changes, and you don't need them.
- **If you already had rules**, setup asks what to do with them. Whatever you pick, your old `CLAUDE.md` is also saved next to the new one as `CLAUDE.md.bak-<date>`, in `C:\Users\<you>\.claude`.
- **To change automatic updates later**, ask Claude: *"turn my automatic updates off"* (or back on). It changes `updates` in your settings and the next run sets up or removes the task. To switch the band, Ponytail or /handoff on or off, ask Claude to change it in your `plugins.json`.
- **Where things are:** your rules at `C:\Users\<you>\.claude\CLAUDE.md`; your settings, the saved setup script and the update log (`last-run.log`) in `C:\Users\<you>\.claude\claude-rules\`.

## Choices that can break things

Setup warns you about these as you answer. Here they are in one place, with what you'd see and what to do instead.

| If you… | What happens | Instead you can… |
|---|---|---|
| Say no to **GitHub CLI** or **Git** | Setup stops. Nothing is made: your rules live on GitHub, so it can't go on without them. | Install them yourself ([cli.github.com](https://cli.github.com), [git-scm.com](https://git-scm.com)) and run Setup.cmd again. |
| Keep **only your own rules** | Claude works like plain Claude: no project folders, repos, versions or releases, and it won't know to publish rule changes. The band and updates still work. | Pick **keep both**: your rules stay, after the kit's. Ask Claude to tidy any clashes. |
| Turn **automatic updates** off | Rule changes and plugins you add on another computer don't reach this one until you run `Get-ClaudeRules.cmd`. Nothing breaks, but computers drift apart. | Pick **weekly**, or keep it off and press **Update now** when the band says you're behind. |
| Say no to the **status band** | Nothing tells you when this computer falls behind, an update fails, or a project isn't backed up. | Ask Claude *"is my setup current?"* now and then, or turn the band on later. |
| Put projects in **OneDrive, Dropbox or similar** | Sync apps and Git fight over files: "file in use" errors, half-synced projects, duplicate files with your computer's name, failing builds. | Use a normal folder like `~\Claude Projects`. GitHub already backs it up. |
| Pick **public** repos | Everything in a project is public, including file paths with your Windows user name. Copies can't be taken back. | Pick **private**, and make single projects public when you want to share them. |
| Say no to **Node.js** | Plugins that need it (Ponytail) don't run, and Claude may show their errors in chats. | Install it later by running `Get-ClaudeRules.cmd` again. |
| Run setup on a Windows **without the Microsoft Store**, or with a broken one (trimmed or modified Windows) | Setup notices winget isn't working and installs it from Microsoft's own download. If that Windows can't run it at all, it downloads GitHub CLI, Git and Node.js straight from their makers instead (only correctly signed installers run). The Claude app can't be installed that way. | Install the Claude app yourself from [claude.ai/download](https://claude.ai/download), or use Claude in a terminal. |
| Run setup on a **work or school computer** | IT rules may block installs or the update task. Setup says what it couldn't do and carries on with the rest. | Ask IT, or run `Get-ClaudeRules.cmd` by hand to update. |
| Run setup on a computer **already set up for someone else**, and pick **switch** | Claude's rules, plugin list and update task on that Windows user become yours. Theirs are saved as backups and their repos aren't touched, but plugins their setup turned on stay on. | Pick **stop**, or **repos only** to make your repos without touching the computer. Best of all: use your own Windows user. |
| Run setup **again** with rule edits you haven't published | Setup notices and suggests stopping so you can publish them. If you go on, this computer gets GitHub's copy (yours is saved as a backup). | Ask Claude *"publish my rules"*, then run setup again. |
| Run setup **from inside a Claude chat** | It opens its own window outside the Claude app and runs there (the Claude app's private storage would hide your GitHub sign-in). Answer the questions in that window. | Double-click Setup.cmd in File Explorer. |

## What's in this repo

| File | What it's for |
|---|---|
| `Setup.cmd` | The one file you download: gets the newest setup and runs it |
| `Setup.ps1` | The one-time setup: explains itself, asks the questions and makes your repos |
| `template/rules/` | What your `claude-rules` repo starts with, including your own setup and publish scripts |
| `template/band/` | What your `setup-band` repo starts with |
| `build.ps1` | For whoever runs the kit: archives a version before it's released |

## License

MIT: free for anyone to use, change and share. See [LICENSE](LICENSE).
