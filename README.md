# claude-bot

Gives Claude Code and Codex a browser and a computer to work with, on Mac and Windows. Your agent can open pages in the browser you're already signed in to, click through desktop apps, and test sites in a clean browser, all in the background while you keep working.

| Tool | What your agent can do with it |
|---|---|
| [browse](https://opencode.ai/product/browse) | Use your real browser, with your logins, in its own background tabs |
| [cua-driver](https://github.com/trycua/cua/tree/main/libs/cua-driver) | See and click desktop apps such as Keynote, Excel and Settings |
| [Playwright](https://github.com/microsoft/playwright-mcp) | Test sites in a clean browser that has none of your logins |
| [Ardia](https://ardia.dev) (optional, Mac only) | Drive a separate Mac browser, if you use it |

It also adds a short set of rules so agents know which tool to pick and don't change live data unless you ask.

## Before you start

- A Mac on macOS 14 or newer, or a 64-bit Windows 10 or 11 PC
- [Claude Code](https://claude.com/claude-code), Codex, or both
- Chrome, Edge, or another Chrome-based browser
- [Node.js](https://nodejs.org) and [Git](https://git-scm.com/downloads)

## Install on a Mac

```bash
git clone https://github.com/lrendina/claude-bot.git ~/claude-bot
cd ~/claude-bot && ./install.sh
```

Three steps need you:

1. **Browser:** when the Chrome Web Store page opens, click **Add to Chrome** and keep the browser open.
2. **Mac permissions:** turn on **Accessibility** and **Screen Recording** for Cua Driver when the guide opens.
3. **Restart** Claude Code and Codex.

Use `./install.sh --dry-run` to see what it would change first. Add `--with-ardia` if you want the Ardia browser too.

## Install on Windows

Run this yourself in PowerShell, opened normally (not as administrator). Don't have your agent run it, because it needs your clicks:

```powershell
git clone https://github.com/lrendina/claude-bot.git $HOME\claude-bot
cd $HOME\claude-bot
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

Three steps need you:

1. **Windows prompt:** choose **Yes** when Windows asks to let cua-driver make changes. It adds a background helper that starts when you sign in and runs with administrator rights. App control doesn't work without it. If you chose No, run the installer again.
2. **Browser:** when the Chrome Web Store page opens, add the extension and keep the browser open.
3. **Restart** Claude Code and Codex.

Add `-DryRun` to the last command to see what it would change first. Open a new PowerShell window before running any `browse` or `cua-driver` command.

## Try it

- "Use browse to open my Gmail and summarize the top 3 emails."
- "Use cua-driver to open Calculator and work out 17 × 23."
- "Use Playwright to check that our homepage loads on a phone-sized screen."

## Stay safe

browse and cua-driver act **as you**, with your logins.

- The rules tell agents to only read on live sites unless you ask for a change. They are instructions, not a lock, so watch anything that touches money or customer data.
- Keep banking and personal accounts in a separate browser profile without the extension.
- Never share a pairing code.
- cua-driver sends anonymous usage stats by default. To stop that: `cua-driver telemetry disable`.

## If something isn't working

Run `./doctor.sh`. It lists what's wrong and how to fix each item. `./doctor.sh --full` also tests desktop app control. On Windows, run `powershell -ExecutionPolicy Bypass -File .\doctor.ps1`, with `-Full` for the same extra test.

**Pairing.** If the browser doesn't connect by itself:

1. Run `browse pair` to get a code. It works once and expires in 10 minutes.
2. In your browser, open the Extensions menu (puzzle icon), then **browse**, then **Options**.
3. Click **Pair with a code**, enter it, and click **Connect**.

**Turning off the Windows helper.** Run `cua-driver autostart disable`, then `cua-driver stop`. Your agent can't control desktop apps until you run the installer again.

**The agent can't see the tools.** Quit and reopen Claude Code or Codex.

## Update

```bash
cd ~/claude-bot && git pull && ./install.sh
```

On Windows, run `git pull` in the `claude-bot` folder, then the install command again.

browse updates itself. For cua-driver, run `cua-driver update --apply`.

## Remove

`./uninstall.sh` (on Windows, `powershell -ExecutionPolicy Bypass -File .\uninstall.ps1`) takes out the rules and disconnects browse, cua-driver and Playwright from your agents, including any you had connected before the kit. To delete the apps as well, run these on a Mac:

```bash
browse uninstall
/bin/bash -c "$(curl -fsSL https://cua.ai/driver/uninstall.sh)"
```

Or these in PowerShell on Windows:

```powershell
browse uninstall
irm https://cua.ai/driver/uninstall.ps1 | iex
```

## Changing this kit

Edit `rules/browser-tools.md` to change how agents behave; everyone gets it on their next update. Every push is tested with real installs on clean Mac and Windows machines. Never commit logins, tokens or pairing codes.

## License

[MIT](LICENSE). The tools it installs are separate projects with their own licenses.
