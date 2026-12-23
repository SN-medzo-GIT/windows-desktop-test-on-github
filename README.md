# windows-desktop-test-on-github

An agent skill (open `SKILL.md` format) plus standalone scripts to test a Windows desktop app without owning a Windows computer. GitHub Actions lends a real Windows machine; a script installs the app there, clicks, types, takes screenshots, and sends the report back.

```bash
scripts/run.sh result
```

```text
First start
  ok    the window opens with its content  [1.0 s]
  ok    real click on Save
  ok    the typed text is in the file  [Zoé (100 %) + 1]
Fake system tools
  ok    full path: the fake tool is not started
  ok    bare name: the check catches it  ["reg.exe" /?]
```

What it can check:

- installation, first start, pages, update and removal;
- real clicks and typing, by control name or by coordinates;
- screens enlarged to 125, 150 or 200 %, dark theme;
- damaged settings files, crashes, processor load, ports open to the network;
- fake `powershell`, `cmd`, `reg` and `tar`, to see whether the app starts system tools unsafely.

## Try it

1. Copy `.github/workflows/windows-desk.yml`, `scripts/` and `example/` into your repository, on its default branch, and push.
2. Run `scripts/run.sh result`. The included example builds a small app and tests it.
3. Copy `example/test.ps1`, replace the small app with yours, and pass `script=path/to/your-test.ps1`.

Requirements: a GitHub repository with Actions enabled, `git`, `bash` and the [GitHub CLI](https://cli.github.com). Runs use your GitHub Actions minutes; public repositories run on standard machines for free.

**In a public repository, the logs, screenshots and report are public too.** Do not show a real account, a key or an unreleased product.

It is Windows Server in English, on a virtual machine: sound, microphone, graphics card and the installation warning seen by real people are not covered.

To test a Linux app on an invisible desktop, see [isolated-linux-desktop-test](https://github.com/SN-medzo-GIT/isolated-linux-desktop-test).

## Install as a skill

This skill uses the open [Agent Skills](https://agentskills.io) format, so it is not tied to one AI. Copy the folder into the one your agent reads:

| Agent | Folder |
| --- | --- |
| Claude Code | `~/.claude/skills/` |
| OpenAI Codex, Gemini CLI, GitHub Copilot | `~/.agents/skills/` |

It has only been run with Claude Code so far. The launcher needs a computer with a terminal, so it cannot work in a web chat. Without any agent, the scripts work on their own.

See [SKILL.md](SKILL.md) for the full workflow and limits.

## Author

Created by **Médoune Mitchell Fall** ([@SN-medzo-GIT](https://github.com/SN-medzo-GIT)).

## License

MIT © 2026 Médoune Mitchell Fall. You may reuse, modify and share this skill, including commercially, as long as you keep the copyright notice and the license.
