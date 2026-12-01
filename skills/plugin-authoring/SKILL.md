---
name: karina-plugin-authoring
description: >-
  Build, debug, test, and publish Karina plugins end to end: app, terminal, and icon themes,
  syntaxes, language packs, custom editors, HTML or TSX components sidebar panels, palette
  commands and shortcuts, and Node worker commands that react to workspace and agent events.
  Use when the user asks to make, change, fix, or ship a Karina plugin, to add a panel,
  command, theme, editor, or language to Karina, or works in a folder with a karina-plugin.json.
  Use `karina-workspace` only to list, enable, or disable plugins that are already installed.
version: 1.0.0
---

# Karina Plugin Authoring

This discovery stub loads the version-matched guide from the Karina executable used for this session.

## Resolve the CLI for this session

Choose the executable once and reuse it for every later command:

- If the `KARINA_CLI_COMMAND` environment variable is set, use its value. Terminals that
  Karina opens already set it.
- Otherwise, use the one already on `PATH`: `karina-cli` for the release build,
  `karina-dev-cli` for the dev build (Settings → AI 기능 → **Karina CLI** puts whichever
  build you are running there, and each name reaches its own app).
- Otherwise, use the full path of the installed binary.

**It is the CLI binary, not the app binary.** The app has no console and does not answer
these commands; the CLI writes JSON to stdout.

Below, `KARINA` is a placeholder for the executable you resolved. Substitute it before
running anything; do not create a shell variable or run `KARINA` literally.

If the selected executable cannot run, report its exact error and stop. Do not fall through
to another executable, which could silently target a different Karina build.

## Load the version-matched guide before running Karina commands

```text
KARINA skills get karina-plugin-authoring
```

Don't guess subcommands or flags from memory or from a cached copy of this stub. The guide
names the references to read with `--reference`; read only those.

**Drain stdout while the command runs — never wait for exit and read afterwards.** The guide
is larger than a pipe's default buffer, so a caller that blocks on process exit before
reading will deadlock. Use a call that reads and waits together
(`subprocess.run(..., capture_output=True)`, `Command::output()`, `execFile`).

## Why the name starts with `karina-`

`~/.agents/skills/` is a shared directory that several tools install into, so a skill whose
name collides with another tool's gets overwritten by whichever was installed last. That is
why this skill is named `karina-plugin-authoring` and drives `karina-cli plugin ...`.
