# .NET SDK and per-user global tools. Also works with keg-only Homebrew .NET 10.
if [[ -d /usr/share/dotnet ]]; then
  export DOTNET_ROOT=/usr/share/dotnet
elif (( $+commands[brew] )); then
  _dotnet_prefix="$(brew --prefix dotnet@10 2>/dev/null)"
  if [[ -d "$_dotnet_prefix/libexec" ]]; then
    export DOTNET_ROOT="$_dotnet_prefix/libexec"
    path=("$_dotnet_prefix/bin" $path)
    # Homebrew Native AOT linker dependencies.
    _dotnet_brew_prefix="$(brew --prefix)"
    export LIBRARY_PATH="$_dotnet_brew_prefix/lib${LIBRARY_PATH:+:$LIBRARY_PATH}"
    unset _dotnet_brew_prefix
  fi
  unset _dotnet_prefix
fi
if [[ -n ${DOTNET_ROOT:-} ]]; then
  typeset -U path
  path+=("$HOME/.dotnet/tools")
  export PATH
  export DOTNET_CLI_TELEMETRY_OPTOUT=1
fi
