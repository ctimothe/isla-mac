# Agent Live Activity hooks

Isla can display any background AI agent, build, deploy or Shortcut on the
notch via `isla://agent/...` URLs (always use `open -g` so your active window
never loses focus) or through the **Start / Update / End Agent Activity**
Shortcuts actions.

Nothing runs passively and nothing leaves your Mac. **Agents and Scripts** in
Isla's Settings turns it off.

## Quick test from Terminal

```bash
# Start with step progress (lagoon rim; under music it waits as the bubble)
open -g "isla://agent/start?id=demo&title=Claude%20Code&status=Running%20tests&step=2&total=5&app=com.apple.Terminal"

# Ask for attention (yellow rim, expands the card)
open -g "isla://agent/update?id=demo&phase=needs_input&status=Approve%20migration%3F"

# Finish cleanly (green rim, goes by itself after 8 s)
open -g "isla://agent/finish?id=demo&status=All%20tests%20passed"
```

## Parameters

| Parameter | Values |
| --- | --- |
| path / `action` | `start`, `update`, `finish`, `fail`, `end` |
| `id` | Which session the command is about, up to 64 characters. Give every run its own; see below for commands without one |
| `title` | Up to 60 characters (default `Agent`) |
| `status` | Up to 120 characters |
| `phase` | `running`, `needs_input`, `done`, `failed` (`start` and `update` only) |
| `progress` | `0.0` to `1.0` |
| `step`, `total` | Positive integers (shows e.g. `2/5` in the compact wing). Above 999 they show as progress, without the numbers |
| `app` | Bundle ID to activate on **Open** (e.g. `com.apple.Terminal`, `com.mitchellh.ghostty`, `com.apple.dt.Xcode`). Without it the card has no **Open** button |
| `ttl` | Seconds until the session ends by itself, counted from the last command (`start` and `update` only; at most 86400, a day) |

Titles and statuses are shown as one line: line breaks and control characters
become spaces, and invisible and text-direction characters are removed.

## Several sessions

Each `id` is its own session, and Isla keeps up to eight. The island shows the
most urgent: one that needs input, then a failed one, then a running one, then
a finished one. When a ninth arrives, the least urgent goes, the oldest first.

A command without an `id` goes to:

1. the default session, the one a `start` without an `id` (or the Shortcuts
   action) opens, if it is there;
2. otherwise the only session, if there is exactly one;
3. otherwise the default session again: `update`, `finish` and `fail` open
   it, and `end` does nothing. Another session is never touched.

Two jobs that may overlap therefore need an `id` each.

## When a session ends

| Phase | Without a `ttl` |
| --- | --- |
| `running` | After 10 minutes without a command the card says there has been no update, and 10 minutes later it goes. A `ttl` given while running holds for that session's later updates too |
| `needs_input` | Stays until it is answered, dismissed or a day old. Send `update?phase=running` once you have the answer |
| `failed` | Stays until dismissed, opened or started again |
| `done` | Goes after 8 seconds |

- A `ttl` under a minute ends a running session without the notice.
- `finish` or `fail` after the session has gone still shows the result, under
  the title it had.
- **Dismiss** puts a session away. Ordinary progress does not bring it back; a
  question, a result or a new `start` does.

The card opens for a question, and again when its `status` changes. More than
five of these cues within 20 seconds are held back, and one follows for the most
urgent session.

## Shell wrapper (`zsh` / `bash`)

`isla-run "Build" swift build` shows the command while it runs and how it
ended. Every run has its own `id`, so two at once stay apart, and a `ttl` of
twelve hours, because the wrapper sends nothing in between.

```bash
isla-run() (
  if [ $# -lt 2 ]; then
    echo 'usage: isla-run <title> <command> [arguments]' >&2
    exit 2
  fi
  id="run-$(uuidgen)"
  title=$(python3 -c 'import urllib.parse,sys;print(urllib.parse.quote(sys.argv[1]))' "$1")
  shift
  # Ctrl-C or a closed window clears it instead of leaving it running.
  trap 'open -g "isla://agent/end?id=$id"; exit 130' INT TERM HUP
  open -g "isla://agent/start?id=$id&title=$title&status=Running&app=com.apple.Terminal&ttl=43200"
  if "$@"; then
    open -g "isla://agent/finish?id=$id&status=Succeeded"
  else
    code=$?
    open -g "isla://agent/fail?id=$id&status=Exit%20$code"
    exit $code
  fi
)
```
