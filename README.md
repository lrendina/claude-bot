# claude-bot

Gives Claude Code and Codex a browser and a Mac to work with. Your agent can open pages in the browser you're already signed in to, click through Mac apps, and test sites in a clean browser, all in the background while you keep working.

| Tool | What your agent can do with it |
|---|---|
| [browse](https://opencode.ai/product/browse) | Use your real browser, with your logins, in its own background tabs |
| [cua-driver](https://github.com/trycua/cua/tree/main/libs/cua-driver) | See and click Mac apps such as Keynote, Finder and Settings |
| [Playwright](https://github.com/microsoft/playwright-mcp) | Test sites in a clean browser that has none of your logins |
| [Ardia](https://ardia.dev) (optional) | Drive a separate Mac browser, if you use it |

It also adds a short set of rules so agents know which tool to pick and don't change live data unless you ask.

## Before you start

- A Mac on macOS 14 or newer
- Access to the MediaMaxxing GitHub organization, and GitHub signed in on this Mac (`brew install gh`, then `gh auth login`)
- [Claude Code](https://claude.com/claude-code), Codex, or both
- Chrome, or another Chrome-based browser
- [Node.js](https://nodejs.org)

## Install

```bash
git clone https://github.com/mediamaxxing/claude-bot.git ~/claude-bot
cd ~/claude-bot && ./install.sh
```

Three steps need you:

1. **Browser:** when the Chrome Web Store page opens, click **Add to Chrome** and keep the browser open.
2. **Mac permissions:** turn on **Accessibility** and **Screen Recording** for Cua Driver when the guide opens.
3. **Restart** Claude Code and Codex.

Use `./install.sh --dry-run` to see what it would change first. Add `--with-ardia` if you want the Ardia browser too.

## Try it

- "Use browse to open my Gmail and summarize the top 3 emails."
- "Use cua-driver to open Calculator and work out 17 × 23."
- "Use Playwright to check that our homepage loads on a phone-sized screen."

## Stay safe

browse and cua-driver act **as you**, with your logins.

- The rules tell agents to only read on live sites unless you ask for a change. They are instructions, not a lock, so watch anything that touches money, creators or brands.
- Keep banking and personal accounts in a separate browser profile without the extension.
- Never share a pairing code.
- cua-driver sends anonymous usage stats by default. To stop that: `cua-driver telemetry disable`.

## If something isn't working

Run `./doctor.sh`. It lists what's wrong and how to fix each item. `./doctor.sh --full` also tests Mac app control.

**Pairing.** If the browser doesn't connect by itself:

1. Run `browse pair` to get a code. It works once and expires in 10 minutes.
2. In your browser, open the Extensions menu (puzzle icon), then **browse**, then **Options**.
3. Click **Pair with a code**, enter it, and click **Connect**.

**The agent can't see the tools.** Quit and reopen Claude Code or Codex.

## Update

```bash
cd ~/claude-bot && git pull && ./install.sh
```

browse updates itself. For cua-driver, run `cua-driver update --apply`.

## Remove

`./uninstall.sh` takes out the rules and disconnects browse, cua-driver and Playwright from your agents, including any you had connected before the kit. To delete the apps as well, run these:

```bash
browse uninstall
/bin/bash -c "$(curl -fsSL https://cua.ai/driver/uninstall.sh)"
```

## Changing this kit

Edit `rules/browser-tools.md` to change how agents behave; everyone gets it on their next update. Run `tests/run.sh` before pushing. Never commit logins, tokens or pairing codes.
