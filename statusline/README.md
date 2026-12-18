# Claude Code status line: plan limits

A two-line status line for [Claude Code](https://code.claude.com) that shows how much of your plan's usage limits you have left, and when each one resets.

```
Opus 5.5 │ Claude │ ⎇ main │ ctx 35%
5h ████████░░ 84/100 left · resets in 3h 24m (13:30) │ week █████████░ 89/100 left · resets in 3d 15h (Tue 02:05)
```

**Line 1:** model · current folder · git branch (in a git repository) · how full the context window is (yellow at 60%, red at 85%).

**Line 2:** your 5-hour and weekly limits. The bar works like a battery: full means everything is left. The number is how much is left out of 100, then a countdown to the reset and the reset time on your clock. Green, then yellow at 40 or less left, red at 15 or less.

All of it comes from the session data Claude Code passes to the status line (`rate_limits`, `context_window`, `model`, `workspace`). The script runs locally, makes no network calls and uses none of your limits. When Claude Code sends no `rate_limits` (for example when signed in with an API key instead of a plan), line 2 is left out.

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
