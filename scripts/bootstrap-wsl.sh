#!/usr/bin/env bash
# Minimal local bootstrap; all workstation decisions belong to Ansible.
set -euo pipefail
repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd -- "$repo_root"
export ANSIBLE_CONFIG="$repo_root/ansible.cfg"

case "$(uname -r | tr '[:upper:]' '[:lower:]')" in
  *microsoft*wsl2*) ;;
  *) echo 'Run this bootstrap inside an Ubuntu WSL2 distribution.' >&2; exit 1 ;;
esac
. /etc/os-release
if [[ "$ID" != ubuntu ]]; then
  echo 'This first draft supports Ubuntu WSL2 only.' >&2
  exit 1
fi

playbook_args=()
while (($#)); do
  case "$1" in
    --config-only)
      playbook_args+=(-e ubuntu_install_packages=false -e shell_change_login_shell=false -e nvim_bootstrap_plugins_enabled=false)
      ;;
    --skip-windows) playbook_args+=(-e windows_host_enabled=false) ;;
    --) shift; playbook_args+=("$@"); break ;;
    *) playbook_args+=("$1") ;;
  esac
  shift
done

if command -v ansible-playbook >/dev/null 2>&1; then
  ansible_bin="$(command -v ansible-playbook)"
  galaxy_bin="$(dirname -- "$ansible_bin")/ansible-galaxy"
else
  tool_dir="$HOME/.local/share/dotfiles/ansible-venv"
  if ! command -v python3 >/dev/null 2>&1; then
    echo 'Install Python first inside Ubuntu: sudo apt-get install python3 python3-venv' >&2
    exit 1
  fi
  if [[ ! -x "$tool_dir/bin/ansible-playbook" ]]; then
    mkdir -p -- "$(dirname -- "$tool_dir")"
    if ! python3 -m venv "$tool_dir"; then
      echo 'Ubuntu needs the venv package: sudo apt-get install python3-venv' >&2
      exit 1
    fi
    "$tool_dir/bin/python" -m pip install 'ansible-core>=2.18,<2.21'
  fi
  ansible_bin="$tool_dir/bin/ansible-playbook"
  galaxy_bin="$tool_dir/bin/ansible-galaxy"
fi
"$galaxy_bin" collection install -r collections/requirements.yml
exec "$ansible_bin" playbooks/windows.yml "${playbook_args[@]}"
