# Changelog

All notable changes to Leap are documented here.

## 1.1.1 — 2026-12-01

### Bug Fixes

- Cycle through every window; show Accessibility status (#7)
## 1.1.0 — 2026-12-01

### Bug Fixes

- Stop repeating the version header per group
- Login item, move-to-Applications prompt, macOS 14 minimum (#1)
- Ask for Accessibility once, open new windows reliably (#4)

### CI

- Split CI into separate Build/Tests/Lint/Format workflows
- Group all checks under one CI workflow as separate jobs
- Cache SwiftPM .build and mise tools
- Changelog via its own PR, release checks it (#5)

### Documentation

- Add install + Gatekeeper trust step; bump CI actions
- Add shields (CI, tests, release, license, platform, Swift)
- Position Leap as a minimal, dev-focused, lightweight alternative
- Clarify script actions (inline via TOML) and drop Carbon mention

### Features

- Show/hide cheatsheet option
- Drag to reorder slots and use a switch for the cheat sheet (#2)
- Liquid Glass settings redesign for regular users (#3)
## 1.0.0 — 2026-07-14

### Bug Fixes

- Run commands in the existing terminal instance
- Don't open a second terminal window on cold launch

### CI

- Make releases an admin-only, bump-driven workflow
- Drop the local release trigger; GitHub Actions only

### Documentation

- Refresh README, add CONTRIBUTING/AGENTS, move dev docs out of docs/

### Features

- Initial Leap menu-bar hotkey launcher
- Add hold-Option overlay listing bound hotkeys
- Add icons, orientation/position config, and settings shortcut
- Make entries clickable and right-align shortcuts
- Distinct placeholder icons for script and command actions
- Run script files by path
- Two-tab settings window with TOML validation
- Slot editor dialog and a Logs tab
- Run commands in a terminal, with configurable/custom terminal
- Color the log views by level and subsystem
- Add app icon (⌥ glyph) and Icon Composer layer sources
- Bolder blue→magenta diagonal gradient
- Cobalt blue with a center-weighted gradient blend
- Ship Liquid Glass app icon compiled from icon.icon
