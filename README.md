# claude-code-statusline-plugin

A two-line status line for Claude Code, in a single bash script.

```
🧠 Fable 5.2 · high · think · 5h 23.5% ↻2h13m · 7d 1% ↻4d15h
█░░░░░░░░░ 6% · ~/dev/claude-statusline · ⎇ main* ↑1
```

- **Line 1:** model, effort level, `think` (purple, when extended thinking is on),
  5-hour and 7-day usage limits with the time left until each resets.
- **Line 2:** context window bar and percentage, working directory, git branch.
  `*` means there are uncommitted changes to tracked files. `↑n`/`↓n` means ahead of or behind upstream.

Colors for the bar and limits: green below 50%, yellow from 50%, red from 80%.

Missing fields are skipped. For example, `rate_limits` appears only on Pro/Max plans
after the first response. Invalid input still prints a minimal line.

## Requirements

- [Claude Code](https://claude.com/claude-code)
- macOS (tested). Linux should work but is untested. Native Windows is not supported.
- `jq` (`brew install jq`). `git` is optional.

## Install

```sh
curl -fsSL https://raw.githubusercontent.com/GokhanMaden/claude-code-statusline-plugin/main/install.sh | bash
```

Then restart Claude Code.

The installer:

- copies the script to `~/.claude/statusline/`
- sets `statusLine` in `~/.claude/settings.json` and touches no other key
- saves the original file as `~/.claude/settings.json.statusline-backup`
- asks before replacing a status line you already have

Prefer to read it first? [`install.sh`](install.sh) is short. Or clone the repo and run `./install.sh`.

Manual install: copy `statusline.sh` anywhere and point `statusLine.command` at it in `settings.json`.

## Speed

Each run starts one `jq` process. The script runs `git status` only when its cache is stale: one call per directory, cached for 5 seconds in `$TMPDIR/claude-statusline-<uid>/`.
A run takes about 10 ms with a warm cache and about 20 ms without one.

## Settings (environment variables)

| Variable | Default | Meaning |
|---|---|---|
| `CLAUDE_STATUSLINE_GIT_TTL` | `5` | Git cache lifetime in seconds |
| `CLAUDE_STATUSLINE_BAR_WIDTH` | `10` | Width of the context bar |
| `CLAUDE_STATUSLINE_ICON` | `🧠` | Icon at the start of the line |

## Test

```sh
test/run.sh
```

Runs `statusline.sh` against `test/*.json` and a few temporary git repos, and compares the output with `test/expected/`. The clock is fixed with `CLAUDE_STATUSLINE_NOW`, so results do not drift. After an intentional output change, run `test/run.sh --update` and review the diff.

## Uninstall

```sh
~/.claude/statusline/uninstall.sh
```

This removes `~/.claude/statusline/` and restores the `statusLine` setting you had before (or removes the key if there was none).

## License

[MIT](LICENSE)
