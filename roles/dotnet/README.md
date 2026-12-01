# .NET development

Opt-in .NET 10 environment for C# and F# on Arch Linux and macOS. Enable with
`dotfiles_roles: { dotnet: { enabled: true } }` in the consumer configuration,
or `-e dotfiles_dotnet_enabled=true`. No public profile enables it by default.
The role runs after `nvim`, and installs editor overlays only when `nvim_enabled`.

Installs:

- SDK 10, including C#, F#, MSBuild and `dotnet fsi`.
- Arch ASP.NET runtime/targeting pack and clang/zlib/OpenSSL for Native AOT.
  macOS uses keg-only `dotnet@10`, OpenSSL and Brotli.
- Per-user EasyDotnet, Roslyn language server (pinned prerelease),
  FsAutoComplete and Fantomas in `~/.dotnet/tools`; no root-owned tools.
- A shell snippet at `~/.local/config/shell/50-dotnet.zsh`, loaded by the shell role.
- easy-dotnet.nvim, dotnet-tree.nvim, F# LSP wiring, end-of-line code lenses,
  and C#/F#/SQL/JSON/XML Treesitter parsers. Existing DAP, Telescope, cmp and
  Conform configuration supplies debugging UI, completion and LSP formatting.

`dotnet_bootstrap_plugins_enabled: false` skips plugin/parser downloads.
Existing global tools are preserved. Override `dotnet_global_tools` to select
`version` on a fresh installation; changing a pin does not upgrade an existing
shim. Upgrade deliberately with `dotnet tool update --global PACKAGE --version VERSION`.
The two .NET plugin commits are pinned in `csharp.lua` and also recorded in the target's lazy lockfile.

Open a fresh shell after installation. Useful commands:

- `dotnet --info`, `dotnet tool list --global`, `dotnet fsi`
- `:Dotnet`, `:Dotnet testrunner`, `:Dotnet debug`
- `<A-N>` solution explorer; `<localleader>l` code lens, F# `<localleader>h` hints
- `:checkhealth easy-dotnet`, `:checkhealth dotnet-tree`

Roslyn belongs to easy-dotnet; do not enable another C# LSP alongside it.
F# uses FsAutoComplete and Fantomas. Cross-language rename/references remain
limited; rebuild C# dependencies before expecting F# to see their changes.
F# tests use the test runner; recovered in-file test mappings are C# only.
EasyDotnet supplies its own debugger. A `~/.dotnet/tools/netcoredbg` shim
exposes that same binary to dotnet-tree's `,d` action.
HTTPS certificate trust remains an explicit local choice. Native AOT uses
`dotnet publish -c Release -p:PublishAot=true`; RID and libraries follow the host.

Disabling the role removes its Neovim overlays on the next nvim role apply;
SDKs, global tools and shell snippets remain installed, like other toolchain roles.

Source: recovered `nvim-setup` configuration from the November 19 recovery.
The project idea, language notes and code map are intentionally not imported.
See upstream [easy-dotnet](https://github.com/GustavEikaas/easy-dotnet.nvim),
[dotnet-tree](https://github.com/alessandropietrobelli/dotnet-tree.nvim) and
[Arch .NET](https://wiki.archlinux.org/title/.NET) for current requirements.
