# Windows and WSL implementation draft

Status: first implementation draft, not Windows or WSL VM validated. See
[the current usage and limitations](windows-wsl.md). The Go selection fix was
shipped separately to main before starting the Windows implementation branch.

## Baseline

Run locally from a public repository clone as a standard Windows user. Do not
require WinRM, SSH, administrator access, or a Windows package manager. Use the
existing Ubuntu WSL2 distribution when available. Detect its release and Linux
sudo capability separately from Windows permissions. Support Ubuntu 24.04 and
26.04 first, with explicit Arch selection as a later alternative.

For new installations, offer the Ubuntu entry supplied by WSL. On 2026-12-01,
Microsoft's modern distribution manifest maps that entry to Ubuntu 26.04.1 LTS.
Discover installed versions instead of relying on that moving default. Never
upgrade, replace, or unregister an existing distribution automatically.

Sources: [WSL distribution manifest](https://raw.githubusercontent.com/microsoft/WSL/master/distributions/DistributionInfo.json)
and [Ubuntu distribution policy](https://ubuntu.com/wsl/docs/latest/reference/distributions/).

## Default features

The initial environment includes shell, terminal CLI tools, tmux, Git, Neovim,
and Windows browser and VS Code integration. Use existing host applications
where possible. Offer WezTerm as the initial terminal choice, existing Windows
Terminal as an alternative to validate, and Alacritty as an additional backend.
Keep basic Python needed for Ansible separate from the Python development stack.

The Windows and WSL profile must explicitly disable these features:

- glab, Go, Java, .NET, R, and Bun.
- ImageMagick, FFmpeg, matugen, and generated wallpaper tooling.
- pass, OTP helpers, rbw, and unrelated identity or sync packages.
- AWS CLI, flyctl, and other optional cloud tooling.
- All PIM, mail, and sync roles, including goimapnotify.
- Podman and distro-installed Docker Engine, daemon, and Compose packages.
- AI CLI tools and their editor overlays. Set `llm_enabled`,
  `llm_opencode_enabled`, and `llm_claudecode_enabled` to false explicitly.
- GlazeWM, Zebar, and their autostart entries unless selected.

Disabled features must not be installed indirectly by Mason, plugin hooks,
global npm packages, or startup commands. Disabling a feature does not uninstall
user-owned applications or remove private configuration. Reapplying must avoid
activating previously installed optional tools through managed configuration.

## Local bootstrap and Ansible ownership

Provide a documented manual path and a thin PowerShell launcher using the same
configuration. A user can clone the repository, complete the minimum WSL and
Python prerequisites, and invoke Ansible locally. The launcher automates those
prerequisites where permitted and then invokes the same playbook through
`wsl.exe`; it does not duplicate role logic.

If WSL is absent and the platform cannot be enabled without admin, report the
specific prerequisite and leave existing distributions untouched. Host setup
that can run independently should remain available. Linux package tasks need
Linux sudo; a configuration-only path must avoid system tasks when it is absent.

Ansible owns package choices, downloads, checksums, versions, templates, feature
selection, and ordering. Windows operations run through WSL interop and narrowly
scoped PowerShell helpers that report structured changed and failure status.
Do not assume `ansible.windows` modules run directly over a Linux local
connection. WinRM or SSH may be used for VM testing, but local acceptance tests
must pass without either service.

Native Windows cannot serve as an Ansible control node. WSL controllers are
usable for this workstation flow but are not officially supported for production
by Ansible: [Windows support](https://docs.ansible.com/projects/ansible-core/devel/os_guide/intro_windows.html).

## Windows package installation

Support configuring existing installations, direct vendor downloads, WinGet,
Scoop, and Chocolatey, with per-application overrides. Start with direct
user-scope installs and existing applications so no manager is mandatory.
Never fall back silently from user scope to a machine-wide installer.

GlazeWM and Zebar are Windows applications. Their upstream MSI definitions use
machine-wide installation. Investigate the application extraction approach used
by Scoop for the no-admin direct backend; verify it on the VM before claiming
support. Detect Zebar's WebView2 dependency. Use current-user configuration and
startup entries, with autostart separately selectable.

References: [GlazeWM Scoop manifest](https://github.com/ScoopInstaller/Extras/blob/master/bucket/glazewm.json),
[Zebar Scoop manifest](https://github.com/ScoopInstaller/Extras/blob/master/bucket/zebar.json),
and [WebView2 deployment](https://learn.microsoft.com/en-us/microsoft-edge/webview2/concepts/distribution).

## Ubuntu packages and editor integration

Add role-owned apt package mappings and apt tasks. Keep native Ansible package
modules and avoid treating Arch package names as portable. Supply user-local
`fd` and `bat` links for Ubuntu's `fdfind` and `batcat` commands. Use Ubuntu's
jq-based `yq` unless a concrete script requires another implementation.

Use an official, pinned Neovim binary archive with a verified checksum, installed
under the user's home. Allow apt when its Neovim version meets the actual config
and locked-plugin requirements. Check the semantic-token API and Treesitter APIs
as well as `vim.lsp.config`; a minimum of 0.11 alone does not establish full
compatibility. Neovim must not require compilation; audit plugin and parser
build requirements separately.

The Neovim role exports `golang_enabled` to Lua. Both Mason's installation list
and LSP activation honor it, including when Go or gopls already exists.
Standalone unmanaged config copies fall back to detecting an existing Go binary.

Remaining editor work includes ImageMagick-dependent image previews, R LSP
activation, language parser selection, other automatic tool downloads, and
stale optional overlays such as opencode.nvim. Disable optional features
consistently before enabling the Windows profile.

Replace unconditional Kitty commands with terminal-aware behavior. Implement
clipboard, URL and file opening, Windows path conversion, and VS Code host/WSL
settings placement. Treat a Windows interactive browser and Linux Playwright
browser binaries as separate features.

## Docker integration

Offer Docker Desktop on Windows with its WSL2 backend and integration for the
selected Ubuntu distribution. Installation is optional; detect an IT-provided
installation. Do not install a competing engine inside Ubuntu. Verify the
backend, CLI, Compose, socket access, and bind mounts from the Linux filesystem.
Other Docker Desktop backends require their own validation.

Current Docker Desktop documentation supports per-user installation without
admin when WSL2 prerequisites are already enabled. Detect capabilities rather
than assuming the installed edition has that path. See [Docker permissions](https://docs.docker.com/desktop/setup/install/windows-permission-requirements/)
and [WSL integration](https://docs.docker.com/desktop/features/wsl/).

## Consumer migration

Prefer existing role switches. Split Git identity from credential utilities,
Bun from Node, image and video tools from desktop bundles, and editor feature
selection from unconditional plugin setup. If a split is too broad for the
first version, disable the whole bundled feature in the Windows profile and
record the missing capability here.

When changing shared defaults, inventory downstream consumers and explicitly
re-enable their existing selections. Update the consumer schema, override
normalization, examples, and documentation together when adding new switches.
Preserve existing macOS and Arch profile behavior during that migration.

## Work before VM access

1. Fix and regression-test Neovim Go installation and activation gating.
2. Add explicit Windows and WSL profile selections with all optional tools above
   disabled, including AI CLIs; do not expose an incomplete profile as supported.
3. Implement Ubuntu package mappings, binary Neovim installation, and remaining
   editor gates. Validate Linux behavior in disposable Ubuntu environments.
4. Draft the manual bootstrap, launcher, and PowerShell helper interface, with
   the local path as the primary contract.
5. Validate templates, syntax, selection overrides, and bootstrap error paths.

No further user decision blocks this draft. Initial choices are WezTerm, direct
user-scope host installation, an existing Ubuntu distro, opt-in host Docker
integration, and no automatic elevation or distro upgrade.

## VM acceptance checks

- Fresh standard Windows user; WSL available and absent; Store available and
  blocked; an existing corporate browser or editor; paths containing spaces.
- Ubuntu 24.04 and 26.04; Linux sudo available and absent; no network listeners
  or remote-management services required for the manual local flow.
- First apply, second apply, interrupted apply, and feature enable/disable with
  optional tools already installed. No unexpected UAC prompts in default mode.
- No default AI CLI or overlay installation, language SDKs, mail/sync daemons,
  ImageMagick/FFmpeg, Podman, or Ubuntu Docker daemon.
- Terminal Unicode, fonts, keyboard handling, clipboard, tmux, image rendering
  when enabled, URL/file opening, VS Code, VPN/proxy/certificates, and Docker
  bind mounts.
- Optional GlazeWM/Zebar runtime, WebView2, current-user startup, elevated
  application behavior, multi-monitor layouts, DPI, and shortcut conflicts.
