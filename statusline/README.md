# Claude Code status line: plan limits

A three-line status line for [Claude Code](https://code.claude.com) that shows how much of your plan's usage limits you have left, when each one resets, and whether you're on pace to run out first.

```
Opus 5.5 │ Claude │ ⎇ main* │ ctx 35%
5h ████░░░░░░ 40/100 left · resets in 3h 0m (13:12) ⚠ runs out ~11:32 │ week █████████░ 89/100 left · resets in 3d 16h (Tue 02:12)
⏱ 46m │ +56 −1 │ effort medium │ cache 42m
```

**Line 1:** model · current folder · git branch, with `*` when there are uncommitted changes · how full the context window is (yellow at 60%, red at 85%).

**Line 2:** your 5-hour and weekly limits. The bar works like a battery: full means everything is left. The number is how much is left out of 100, then a countdown to the reset and the reset time on your clock. Green, then yellow at 40 or less left, red at 15 or less.
**⚠ runs out ~11:32** appears when, at the rate you've used the limit so far in this window, you'd hit 100% before it resets. It waits until 5% of the window has passed, since earlier guesses are noise.

**Line 3:** how long this session has run · lines of code added and removed · effort level · how long Claude's prompt cache of this conversation stays warm. Replying while the cache is warm uses less of your limits. It turns yellow under 5 minutes and shows `cache cold` once it has expired.

All of it comes from the session data Claude Code passes to the status line (`rate_limits`, `context_window`, `cost`, `effort`, `prompt_cache`, `model`, `workspace`), plus a local `git status`. The script runs locally, makes no network calls and uses none of your limits; one refresh takes well under half a second. Anything Claude Code doesn't send is left out. For example, with an API key instead of a plan there are no limits, so line 2 disappears.

## Install

Needs `bash` and [`jq`](https://jqlang.org).

1. Install jq:
   - Windows: `winget install jqlang.jq`, then reopen the terminal. If Git Bash still can't find `jq`, copy `jq.exe` from `%LOCALAPPDATA%\Microsoft\WinGet\Packages\jqlang.jq_*\` into a folder on your PATH, such as `~/.local/bin`.
   - macOS: `brew install jq`
   - Linux / WSL: `sudo apt install jq`
2. Copy `statusline-command.sh` to `~/.claude/statusline-command.sh`. It must have LF line endings. If you see `$'\r': command not found`, run `sed -i 's/\r$//' ~/.claude/statusline-command.sh`.
3. Add this to `~/.claude/settings.json`:
   ```json
   "statusLine": {
     "type": "command",
     "command": "bash ~/.claude/statusline-command.sh",
     "refreshInterval": 60
   }
   ```
   On Windows, if `bash` isn't found, use `"\"C:/Program Files/Git/bin/bash.exe\" ~/.claude/statusline-command.sh"`.
4. Test it:
   ```bash
   echo '{"model":{"display_name":"Opus"},"workspace":{"current_dir":"'$PWD'"},"rate_limits":{"five_hour":{"used_percentage":16,"resets_at":'$(( $(date +%s) + 7200 ))'},"seven_day":{"used_percentage":11,"resets_at":'$(( $(date +%s) + 300000 ))'}}}' \
     | bash ~/.claude/statusline-command.sh
   ```

Use Windows Terminal rather than the old cmd window, so the bar characters and colours show correctly.
