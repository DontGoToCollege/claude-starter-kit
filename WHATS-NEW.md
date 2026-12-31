# What changed in my Claude setup (last week of December 2026)

A week of changes to how Claude works for me: mostly testing, subagents and not wasting my time. Take what's useful.

## Add them to your Claude

1. Download **Add-Upgrades.cmd** from the [latest release](https://github.com/DontGoToCollege/claude-starter-kit/releases/latest).
2. Double-click it (if Windows shows "Windows protected your PC": **More info**, then **Run anyway**).
3. Type the numbers you want, press Enter for all, or `n` for none.
4. It then asks whether to add [house-rules](#house-rules-the-same-habits-enforced-by-code) too (the answer is no unless you type `y`). Start a new Claude chat.

It adds the picked rules to your `~\.claude\CLAUDE.md` in one marked block and saves a copy of the old file first. Running it again replaces the block; deleting the block removes the rules. You don't need the starter kit for this. If you do use the kit, it also publishes the change to your rules repo, or tells you to.

## The rules (the script adds these)

| # | Before | After | What you get |
|---|---|---|---|
| 1. Size the process to the risk | How a task was handled depended mostly on how long it was. | It depends on what breaks if it's wrong: small = one quick test; normal = build and test; risky (deletes or moves files, updates) = builder, separate reviewer, separate releaser. | Small things got quicker, dangerous ones safer. Uses subagents, so more usage. |
| 2. Keep testing short | Testing had no stopping point. | About 10 minutes per builder, one full check at the end, one repair round. | Predictable time and usage. |
| 3. Checks prove themselves | A bug got a check added. | The check has to fail on the old mistake first, and one that only repeats the code doesn't count. | You can trust a pass. |
| 4. No ghost-bug hunting | Claude could keep trying to reproduce a rare bug. | About 10 minutes, then it fixes from the evidence and says it's unproven, or adds logging. | No lost afternoons. |
| 5. Tiny changes are mine to test | Every build got a test launch. | A label or layout nudge is just built and handed to me. | Instant small tweaks. |
| 6. Silent tests | Nothing said about sound. | Tests make no sound. | No surprises while using the PC. |
| 7. A question gets an answer | A "why does it do that?" could turn into edits. | Claude answers, offers a fix, and waits. | You stay in control. |
| 8. Say big tasks back first | Work started straight away. | Two or three lines of "here's what I understood" first. | Misunderstandings caught early. |
| 9. A blocked release tells you | It could sit there waiting. | Claude starts the fix and asks: wait, or skip? | No silent stalls. |
| 10. Two chats, one project | One rule: never release without the other chat's work. | Same, plus an exception for urgent fixes. | No clobbered work, no stuck crash fix. |
| 11. Version by the name | The version was in the source. | It's also in the window title. | You know which build you're looking at. |

## house-rules: the same habits, enforced by code

My [house-rules](https://github.com/DontGoToCollege/house-rules) plugin does by code what rules only ask for. Say `y` to the script's last question to get it:

- You get **your own copy**, a public fork on your GitHub account. Nothing keeps coming from me.
- It works in your projects folder and with your GitHub account. If you don't use the starter kit, it asks where your projects live and saves that in `~\.claude\house-rules.json`.
- My chat sync and test PC stay off for you.
- It needs GitHub's `gh` tool, signed in, and the `claude` command (Claude Code). The starter kit installs both.
- With the starter kit, ask Claude *"put house-rules from <your account>/house-rules in my plugins.json"* so your other computers get it too.
- To remove it: ask Claude to uninstall the house-rules plugin.

What's new in it, plus two other changes:

| What | Before | After |
|---|---|---|
| Test list per project | Claude decided each time what to re-test. | One command runs the checks a change calls for, and a release waits until they pass. |
| Testing limit | A rule Claude could drift past. | A subagent's next test is refused after about 10 minutes. |
| Reviewer and releaser limits | Any subagent could edit anything. | A reviewer can't weaken existing checks; a releaser can't rewrite app code. |
| Long build output | The whole log went into the chat. | Start, errors and end only; the rest is saved to a file. Saves usage. |
| Parallel subagents | Review and safety tests could repeat. | Review first, safety tests once, quick fixes ship first, every piece must start the app. |
| Test PC | One throwaway Windows virtual machine. | Several, shared between chats, so testing stays off my desktop. |
| [handoff](https://github.com/DontGoToCollege/handoff) | You opened the next chat yourself. | The next chat is started for you where Claude can. |
| Rules file | About 17,700 characters. | About 16,600, with more rules in it: detail moved into skills that load only when needed. |

One add-on you can install yourself if you write C#: Claude can then jump to definitions and see compile errors.

```
dotnet tool install --global csharp-ls
claude plugin install csharp-lsp@claude-plugins-official
```
