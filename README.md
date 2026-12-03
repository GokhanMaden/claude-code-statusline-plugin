# claude-statusline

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

`bash`, `jq`. `git` is optional.

## Install

`~/.claude/settings.json`:

```json
{
  "statusLine": {
    "type": "command",
    "command": "/Users/gokhan/dev/claude-statusline/statusline.sh"
  }
}
```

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
for f in test/*.json; do ./statusline.sh < "$f"; done
```

The `resets_at` values in `test/*.json` are fixed timestamps, so the countdowns will show `0m` after a while. That is expected.

## Uninstall

```sh
cp ~/.claude/settings.json.bak ~/.claude/settings.json
```

Or delete only the `statusLine` key from `settings.json`.
