# Leap

[![CI](https://img.shields.io/github/actions/workflow/status/anish-sahoo/leap/ci.yml?branch=main&label=CI)](https://github.com/anish-sahoo/leap/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/anish-sahoo/leap?color=blue)](https://github.com/anish-sahoo/leap/releases/latest)
[![License](https://img.shields.io/github/license/anish-sahoo/leap)](LICENSE)
![Platform](https://img.shields.io/badge/macOS-14%2B-black?logo=apple&logoColor=white)
![Swift](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)

A macOS menu-bar hotkey launcher. Bind global hotkeys to apps, shell commands,
or scripts; launch / focus / cycle app windows; and see a cheat-sheet overlay of
your bindings. Configured with a simple TOML file or an in-app settings window.

Launchers like [Raycast](https://raycast.com) and Alfred are powerful, do-it-all
tools. Leap isn't trying to be that. It's deliberately **minimal** and aimed at
**development workflows** — a fast, keyboard-driven way to jump between editors,
terminals, and project scripts. No plugin store, no accounts, no background
indexing; just a tiny native menu-bar app and a text config. It's **much
lighter** as a result: a single small binary that stays out of your way.

**Stack:** Swift 6 + AppKit, built with SwiftPM.

## Features

- **Menu-bar app** (no Dock icon).
- **Global hotkeys** bound to per-slot actions:
  - **app** — launch, focus, or cycle its windows (Accessibility API).
  - **command** — run in a new terminal window (Ghostty / iTerm2 / Terminal / …).
  - **script** — run a script file, or an inline one-liner (headless,
    fire-and-forget; the settings dialog handles files, inline bodies via TOML).
- **Cheat-sheet overlay** — hold the trigger key (default ⌥) to see all bindings;
  entries are clickable. Position/orientation/trigger are configurable.
- **Settings window** — General and Slots tabs (drag slots to reorder), an
  Advanced tab (raw-TOML editor with syntax highlighting and validation, config
  import/export, logs), and an About tab with a link for reporting issues.
- **Config** at `~/.config/leap/config.toml` with import/export for sharing.
- **Start-at-login** (`SMAppService`) and `.app` bundling.

## Requirements

- macOS 26 (Tahoe) or later. Leap is built for the Liquid Glass design.
- Xcode (Swift 6 toolchain)
- [mise](https://mise.jdx.dev/) (recommended, for tasks)

## Install

Download `Leap.app` from the [latest release](https://github.com/anish-sahoo/leap/releases/latest)
(unzip, or open the `.dmg` and drag it to `/Applications`).

The app is ad-hoc signed (not notarized), so macOS Gatekeeper will refuse to
open it with *"Apple could not verify Leap.app is free of malware."* Clear the
quarantine flag once:

```sh
xattr -dr com.apple.quarantine /Applications/Leap.app
```

Then open it normally. (Alternatively: **System Settings → Privacy & Security →
Open Anyway**.)

## Quick start (from source)

```sh
mise run setup    # install dev tools + git hooks (first time)
mise run open     # build, bundle, and launch Leap.app
```

Grant **Accessibility** permission when prompted (needed to control other apps'
windows), then press `⌥ 1`–`⌥ 5`, or hold `⌥` for the cheat sheet. Open **Settings…**
from the menu bar (or `⌥ ,`) to edit bindings.

## Uninstall

Leap only touches three places. To remove it completely:

1. **Quit** Leap and turn off **Start at Login** first (menu bar → the toggle),
   so no login item is left behind.
2. **Delete the app:** `rm -rf /Applications/Leap.app` (or wherever you put it,
   e.g. `dist/Leap.app`).
3. **Delete the config:** `rm -rf ~/.config/leap`.
4. **Revoke permissions (optional):** System Settings → Privacy & Security →
   **Accessibility** (and **Input Monitoring**) → remove Leap.

That's everything — no other files, caches, or hidden state.

## Docs

- [Configuration](docs/configuration.md) — the TOML format and every option.

For contributors: [CONTRIBUTING.md](CONTRIBUTING.md) ·
[ARCHITECTURE.md](ARCHITECTURE.md) · [RELEASING.md](RELEASING.md) ·
[AGENTS.md](AGENTS.md)

## License

See [LICENSE](LICENSE).
