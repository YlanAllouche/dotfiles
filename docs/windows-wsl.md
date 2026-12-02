# Experimental Windows and Ubuntu WSL setup

This branch contains a first implementation draft. It has not been applied to
a Windows or WSL target. Review the changes and use a disposable VM for the first
full run. Local syntax and configuration checks do not validate Windows behavior.

## Local apply

The primary path needs no SSH server or WinRM listener. Start with Ubuntu on
WSL2, Python, and the ability to create a Python virtual environment. Enabling
the WSL platform initially can require Windows administrator access; ordinary
Ubuntu package installation needs Linux sudo, which is a separate permission.

From a clone inside Ubuntu:

```bash
# Only if Ubuntu does not already have the Python bootstrap prerequisites:
sudo apt-get update
sudo apt-get install python3 python3-venv git

bash scripts/bootstrap-wsl.sh -- -K
```

The bootstrap uses existing Ansible or installs it in a user-local Python venv,
installs the repository's Galaxy collections, and runs `playbooks/windows.yml`.
`-K` asks for the Linux sudo password. It does not request Windows elevation.
An existing Ansible installation can invoke the playbook directly:

```bash
ansible-galaxy collection install -r collections/requirements.yml
ansible-playbook playbooks/windows.yml -K
```

From a clone on Windows, use PowerShell:

```powershell
.\scripts\bootstrap-windows.ps1 -Distribution Ubuntu -AnsibleArguments @('-K')
```

The launcher translates the repository path and runs the same Linux bootstrap.
It honors the machine's PowerShell execution policy. If policy disallows local
scripts, use the manual Ubuntu instructions; the Windows host helper also needs
permission to run local PowerShell scripts. Do not disable company policy.
Keeping the clone and development projects in the Linux filesystem is preferable
for performance. The launcher also accepts Windows paths containing spaces.

`-InstallWSL` explicitly invokes `wsl --install --distribution Ubuntu` (or the
chosen distribution), then stops for any restart/account setup. It never
relaunches itself elevated or replaces an existing distribution. Without that
switch it uses the installed distro. Arch installation is deferred in this draft.

## Restricted machines

If Linux sudo is unavailable, skip system package and login-shell changes:

```bash
bash scripts/bootstrap-wsl.sh --config-only --skip-windows
```

This mode still installs user-local configuration, Git repositories, and pinned
Neovim/Node binaries. It needs existing bootstrap prerequisites, Git, archive
tools, and network access. It does not mean offline or zero-download mode.
Missing compiler/development libraries can limit plugin and Treesitter builds.
Windows host setup is separate: omit `--skip-windows` if user-scope Windows
operations are permitted.

Equivalent PowerShell switches are `-ConfigOnly` and `-SkipWindows`. When WSL is
absent and cannot be enabled, the Linux controller cannot run; the initial draft
reports that prerequisite. Independent host-only provisioning is deferred.

## Default scope

The profile installs shell/CLI packages with apt, user-local Antidote, tmux and
Neovim configuration, static theme files, and pinned Neovim and Node binary
archives. Ubuntu's `fd-find` and `bat` are exposed as `fd` and `bat` in
`~/.local/bin`. Node/npm support baseline editor servers and do not enable the
JavaScript development role, Bun, or global development packages.

Go, Java, .NET, R, Rust editor tooling, ImageMagick, FFmpeg, pass/OTP, rbw,
AWS/flyctl/cloud roles, all PIM/mail/sync roles, matugen installation, Bun,
Podman, Ubuntu Docker Engine, and AI CLI roles are off. The managed OpenCode
editor overlay is removed when its feature is disabled; installed applications
and private credentials are left alone. Existing profiles retain their current
selections except that managed R editor activation now follows `r_lang_enabled`.

Neovim plugin synchronization is initially off. After reviewing the generated
configuration, enable it with `-e nvim_bootstrap_plugins_enabled=true`. Opening
Neovim can still bootstrap Lazy, Mason tools, and selected Treesitter parsers;
this switch controls the Ansible headless step, not all editor downloads.
Neovim itself is downloaded as a verified binary; plugin/parser builds can use
the Ubuntu compiler toolchain.

WSL helpers open URLs/files in the Windows default application and bridge text
clipboard content. The profile does not change Windows browser defaults or
install a second Linux browser. Browser installation/selection and image
clipboard support remain future work.

## Windows applications

Ansible invokes `roles/windows_host/files/host.ps1` through WSL interop. The
helper installs missing applications as the current Windows user and returns
structured changed status. Existing applications are accepted without upgrades.

Default host choices are portable WezTerm, VS Code User Setup, and the VS Code
WSL extension. WezTerm uses a pinned archive and checksum; VS Code uses the
vendor's current user installer with a valid Microsoft Authenticode signature.
A new WezTerm configuration opens the selected WSL distro in Zsh. Existing
`.wezterm.lua` files are preserved unless replacement is explicitly enabled.

Configure options through extra vars or a consumer vars file:

```yaml
windows_package_backend: direct  # existing | direct | winget | scoop
windows_app_backends:
  vscode: existing
windows_terminal: wezterm       # wezterm | alacritty | existing
windows_vscode_enabled: true
windows_vscode_wsl_extension: true
windows_replace_terminal_config: false
windows_glazewm_enabled: false
windows_zebar_enabled: false
```

`existing` requires the selected application to be discoverable. Direct installs
currently cover WezTerm and VS Code. Alacritty, GlazeWM, and Zebar require an
existing installation or an explicit Scoop/WinGet backend. Managers must already
be installed; Scoop needs the extras bucket. WinGet always requests user scope
and fails if no compatible installer exists. There is no machine-scope fallback.
Chocolatey and manager bootstrapping remain deferred until their non-admin paths
are reviewed. Optional GlazeWM/Zebar installation does not configure autostart,
bar widgets, or install/repair WebView2 yet. WezTerm's pinned Windows build is
x64; Windows ARM64 behavior remains unvalidated.

The draft neither installs Docker Desktop nor changes its settings. Use an
existing Windows installation with WSL2 integration enabled for Ubuntu. Docker
detection, integration checks, and managed installation are follow-up work.

## Validation and remaining work

`--check` probes WSL/Windows capabilities and reports supported file changes;
it skips host application installation. A fresh-machine check can stop where
later tasks depend on files or directories that check mode did not create.
Use a normal apply on the disposable VM for full acceptance testing.

Run the local regression checks with:

```bash
nvim --headless -u NONE -l tests/nvim-go.lua
python3 tests/windows-draft.py
ansible-playbook playbooks/windows.yml --syntax-check
```

The first VM pass must exercise the public-clone/manual-local path without
remote services, then repeat as a standard Windows user with Linux sudo absent,
Store restrictions, spaces in paths, and preinstalled applications. Check repeat
applies, interrupted downloads, clipboard/terminal rendering, proxy and
certificate handling, application discovery, and optional tool transitions.

Remaining gaps include host-only bootstrap without WSL, Chrome installation,
Chocolatey and manager setup, GlazeWM/Zebar configuration and WebView2, Docker
Desktop management, complete apt support for opt-in language/identity/cloud
roles, and broader consumer migration. Enabling a role does not yet establish
Ubuntu support for it; for example, the .NET role still rejects Ubuntu.

The full design and acceptance checklist is in [the implementation plan](windows-wsl-plan.md).
