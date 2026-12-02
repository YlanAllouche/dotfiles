"""Local draft checks. No Windows processes, WSL targets or package installs."""
import base64
import io
import os
from pathlib import Path
import platform
import runpy
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

import yaml

ROOT = Path(__file__).resolve().parents[1]


class WindowsDraftTests(unittest.TestCase):
    def test_optional_profile_features_are_off(self):
        profile = yaml.safe_load((ROOT / "vars/profiles/windows-wsl.yml").read_text())
        disabled = """golang java dotnet r_lang python_dev ecmascript identity
            media pim email share_sync llm llm_opencode llm_claudecode cloud
            cloud_aws cloud_fly cloud_terraform oci oci_docker oci_podman
            oci_docker_compose oci_docker_service oci_minikube android_dev
            browser_personal browser_bitwarden tty_glab tty_newsboat""".split()
        for name in disabled:
            with self.subTest(feature=name):
                self.assertIs(profile[f"{name}_enabled"], False)
        for name in ("nvim_images_enabled", "nvim_rust_enabled", "nvim_terraform_enabled",
                     "appearance_install_matugen", "appearance_generate_wallpapers", "shell_bun_enabled"):
            self.assertIs(profile[name], False)

    def test_url_stays_data_in_powershell(self):
        url = "https://example.test/a?q='; Write-Error hacked; #&unicode=é"
        with patch.object(sys, "argv", ["dotfiles-open", url]), patch("subprocess.run") as call:
            runpy.run_path(str(ROOT / "roles/wsl2/files/dotfiles-open"), run_name="__main__")
        args = call.call_args.args[0]
        script = base64.b64decode(args[-1]).decode("utf-16-le")
        self.assertIn(base64.b64encode(url.encode()).decode(), script)
        self.assertNotIn("Write-Error hacked", script)
        self.assertNotIn("shell", call.call_args.kwargs)

    def test_file_paths_are_translated_without_shell_parsing(self):
        target = "C:\\Users\\Someone Else\\notes 'draft'.md"
        with patch.object(sys, "argv", ["dotfiles-open", "notes 'draft'.md"]), \
                patch("subprocess.check_output", return_value=target + "\n") as translate, \
                patch("subprocess.run") as call:
            runpy.run_path(str(ROOT / "roles/wsl2/files/dotfiles-open"), run_name="__main__")
        self.assertEqual(translate.call_args.args[0][:2], ["wslpath", "-w"])
        script = base64.b64decode(call.call_args.args[0][-1]).decode("utf-16-le")
        self.assertIn(base64.b64encode(target.encode()).decode(), script)

    def test_large_unicode_clipboard_uses_stdin(self):
        content = ("é漢字 ' \" $() ;\n" * 10000).encode()
        with patch.object(sys, "argv", ["dotfiles-clipboard", "copy"]), \
                patch.object(sys, "stdin", io.TextIOWrapper(io.BytesIO(content), encoding="utf-8")), \
                patch("subprocess.run") as call:
            runpy.run_path(str(ROOT / "roles/wsl2/files/dotfiles-clipboard"), run_name="__main__")
        self.assertEqual(base64.b64decode(call.call_args.kwargs["input"]), content)
        self.assertLess(len(call.call_args.args[0][-1]), 4096)

    def test_bootstrap_rejects_non_wsl_before_mutation(self):
        if "microsoft" in platform.release().lower():
            self.skipTest("This negative test requires a non-WSL controller")
        result = subprocess.run(["bash", str(ROOT / "scripts/bootstrap-wsl.sh")],
                                capture_output=True, text=True, timeout=15)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Ubuntu WSL2", result.stderr)

    @unittest.skipUnless(shutil.which("ansible-playbook") and shutil.which("nvim"),
                         "Ansible and Neovim are required for template checks")
    def test_actual_templates_produce_disabled_features_and_valid_lua(self):
        with tempfile.TemporaryDirectory(prefix="dotfiles-template-check-") as directory:
            work = Path(directory)
            variables = yaml.safe_load((ROOT / "vars/profiles/windows-wsl.yml").read_text())
            variables.update(is_wsl=True, windows_wsl_distribution='Ubuntu Dév "work"')
            templates = {
                "features.lua": ROOT / "roles/nvim/templates/dotfiles_features.lua.j2",
                "wezterm.lua": ROOT / "roles/windows_host/templates/wezterm.lua.j2",
            }
            play = [{"hosts": "localhost", "connection": "local", "gather_facts": False,
                     "vars": variables, "tasks": [
                         {"ansible.builtin.template": {"src": str(src), "dest": str(work / name)}}
                         for name, src in templates.items()]}]
            playfile = work / "render.yml"
            playfile.write_text(yaml.safe_dump(play))
            environment = dict(os.environ, ANSIBLE_CONFIG=str(ROOT / "ansible.cfg"))
            result = subprocess.run(["ansible-playbook", "-i", "localhost,", str(playfile)],
                                    capture_output=True, text=True, env=environment, timeout=180)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            checker = work / "check.lua"
            checker.write_text('''
local path = os.getenv("DOTFILES_TEMPLATE_DIR")
local features = dofile(path .. "/features.lua")
for _, name in ipairs({"golang", "r_lang", "rust", "images", "terraform", "java", "dotnet"}) do
  assert(features[name] == false, name .. " must be disabled")
end
assert(features.wsl == true)
package.preload.wezterm = function() return { config_builder = function() return {} end } end
local config = dofile(path .. "/wezterm.lua")
assert(config.default_prog[3] == 'Ubuntu Dév "work"')
''')
            environment["DOTFILES_TEMPLATE_DIR"] = str(work)
            result = subprocess.run(["nvim", "--headless", "-u", "NONE", "-l", str(checker)],
                                    capture_output=True, text=True, env=environment, timeout=30)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    @unittest.skipUnless(shutil.which("ansible-playbook"), "Ansible is required")
    def test_failed_host_command_keeps_original_error(self):
        tasks = yaml.safe_load((ROOT / "roles/windows_host/tasks/main.yml").read_text())
        task = next(t for t in tasks if t.get("register") == "windows_host_result")
        task["ansible.builtin.command"]["argv"] = [
            sys.executable, "-c", "import sys; sys.stderr.write('host installation failure'); sys.exit(2)"
        ]
        task["ignore_errors"] = True
        with tempfile.TemporaryDirectory(prefix="dotfiles-host-error-check-") as directory:
            play = [{"hosts": "localhost", "connection": "local", "gather_facts": False,
                     "tasks": [task, {"ansible.builtin.assert": {"that": [
                         "windows_host_result.failed", "not windows_host_result.changed",
                         "windows_host_result.stderr == 'host installation failure'",
                         "windows_host_result.rc == 2",
                     ]}}]}]
            playfile = Path(directory) / "failure.yml"
            playfile.write_text(yaml.safe_dump(play))
            result = subprocess.run(["ansible-playbook", "-i", "localhost,", str(playfile)],
                                    capture_output=True, text=True, timeout=60,
                                    env=dict(os.environ, ANSIBLE_CONFIG=str(ROOT / "ansible.cfg")))
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == "__main__":
    unittest.main(verbosity=2)
