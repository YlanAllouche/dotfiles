# Role Map

Role ownership reference. For entrypoints and profile layering, see `docs/playbook-interface.md`.

## Core roles

- `common`: shared directories and repo-level assumptions.
- `aur`: Arch AUR foundation and yay builder setup.
- `identity`: machine identity, git identity, rbw/pass/rclone slots, safe identity scaffolding.
- `appearance`: static theme outputs, pywal-compatible files, wallpaper generation, matugen/colorwhirl integration.
- `shell`: zsh, antidote, oh-my-posh wiring, shell snippets, shell helpers.
- `tty`: tmux, tmux-sessionizer, CLI helpers, optional gh/glab/newsboat/neofetch/pywal.
- `sound`: PipeWire, Bluetooth, and audio-stack reconciliation.
- `python_dev`: Python tooling, virtualenv/pip defaults, optional poetry.
- `ecmascript`: node/npm/pnpm, Playwright, frontend CLI helpers.
- `golang`: Go toolchain plus editor helpers.
- `tower`: Ansible and local automation tooling.
- `system_tty_login`: tty1 autologin and Hyprland start hook.

## Desktop roles

- `linux_desktop`: desktop-adjacent Linux apps, launchers, capture scripts, mpv, pacmixer, zathura.
- `hyprland`: Hyprland, hyprlock, hypridle, waybar, swaync, and Hyprland-specific helpers.
- `desktop`: dormant placeholder scope for GTK/theme/cursor config that is not wired yet.
- `browser_base`: browser install, the managed `browser` launcher, and default-browser wiring for macOS/Linux.
- `browser_personal`: tridactyl config, bitwarden toggle, tridactyl native host.
- `media`: local music and media helpers such as mpd/ncmpcpp, Jellyfin/Kodi scripts, and the released Jellyfin MPV Shim config/autostart wiring.
- `games`: optional game-adjacent clients such as Moonlight; package-only by default.

## Editor and workflow roles

- `nvim`: base Neovim install, Ubuntu binary/editor runtime downloads, imported config tree, and managed editor feature selection.
- `pkm`: Obsidian, obsidian.json, capturemd/dashboard-md, dataview/markdown overlays.
- `pim`: calendar, sync, task, and mail-adjacent PIM tooling.
- `llm`: opt-in LLM tooling such as OpenCode and Claude Code.
- `vscode`: editor install skeleton and later config ownership.

## Optional workflow roles

- `email`: mbsync-based mail account rendering, msmtp, notmuch, neomutt, and mail-adjacent helper tooling.
- `r_lang`: R install, user library path, default packages.
- `dotnet`: .NET 10 SDK, ASP.NET, native AOT dependencies, C#/F# tools and Neovim overlays (opt-in). See `roles/dotnet/README.md`.
- `java`: OpenJDK and Maven.
- `share_sync`: share root and sync client baseline.
- `peripherals`: currently dormant hardware-specific notes including Bluetooth and touch/gesture placeholders.
- `x11`: dormant placeholder home for X11-era config files.
- `paper`: dormant placeholder for printer, scanner, messaging, and other operational skeleton notes.
- `cloud`: optional AWS/Fly/Terraform tooling.
- `oci`: optional podman/docker/k3-style container tooling.
- `android_dev`: Android platform tools, off by default.
- `hammerspoon`: currently unwired macOS automation placeholder.
- `wsl2`: experimental Ubuntu WSL2 checks, Windows URL/file opening, and text clipboard helpers.
- `windows_host`: experimental current-user Windows application setup and WezTerm configuration through local WSL interop.

## Current boundaries to refine later

- Some PKM-specific Neovim behavior still exists in the imported base Neovim tree and is then overlaid by `pkm`.
- `nvim` owns baseline editor runtimes; optional language tools must honor the selected features instead of implicitly enabling SDK roles.
- Browser, PKM, desktop, and shell scripts still need a second pass to reduce overlap and move more logic into clearly owned folders.
- Base roles should avoid deleting files that are intentionally reintroduced by overlay roles during the same run.

Related docs:

- `docs/theme-pipeline.md` for the `appearance` role
- `docs/browser-automation.md` for the managed browser/debug-launcher flow
- `docs/consumer-contracts.md` for private config and app-owned state patterns
