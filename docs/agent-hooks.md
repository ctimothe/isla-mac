# Agent Live Activity hooks

Isla can display any background AI agent, build, deploy or Shortcut on the
notch via `isla://agent/...` URLs (always use `open -g` so your active window
never loses focus) or through the **Start / Update / End Agent Activity**
Shortcuts actions.

Nothing runs passively and nothing leaves your Mac.

## Quick test from Terminal

```bash
# Start with step progress (lagoon rim)
open -g "isla://agent/start?title=Claude%20Code&status=Running%20tests&step=2&total=5&app=com.apple.Terminal"

# Ask for attention (amber rim, expands card with Open App + Dismiss)
open -g "isla://agent/update?phase=needs_input&status=Approve%20migration%3F"

# Finish cleanly (green rim, auto-dismisses after 8 s)
open -g "isla://agent/finish?status=All%20tests%20passed"
```

## Parameters

| Parameter | Values |
| --- | --- |
| path / `action` | `start`, `update`, `finish`, `fail`, `end` |
| `title` | Up to 60 characters (default `Agent`) |
| `status` | Up to 120 characters |
| `phase` | `running`, `needs_input`, `done`, `failed` |
| `progress` | `0.0` to `1.0` |
| `step`, `total` | Positive integers (shows e.g. `2/5` in the compact wing) |
| `app` | Bundle ID to activate on **Open** (e.g. `com.apple.Terminal`, `com.mitchellh.ghostty`, `com.apple.dt.Xcode`) |
| `id` | Optional session ID so updates match one task |
| `ttl` | Auto-expiry in seconds (default 600 s while running) |

## Shell wrapper (`zsh` / `bash`)

```bash
isla-run() {
  local label="${1:-Task}"
  shift
  open -g "isla://agent/start?title=$(python3 -c 'import urllib.parse,sys;print(urllib.parse.quote(sys.argv[1]))' "$label")&status=Running&app=com.apple.Terminal"
  if "$@"; then
    open -g "isla://agent/finish?status=Succeeded"
  else
    local code=$?
    open -g "isla://agent/fail?status=Exit%20$code"
    return $code
  fi
}
```
