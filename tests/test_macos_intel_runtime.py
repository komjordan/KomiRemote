"""Intel macOS CI must not compile Homebrew LLVM or pkg-config from source."""
from pathlib import Path
import os
import re
import stat
import subprocess
import tempfile
import unittest
import yaml

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / ".github/scripts/install-macos-intel-runtime.sh"
CREATE_DMG_COMMIT = "a2b71d0fda6d0df2a86dc7f67082d4d73e84c59f"
CREATE_DMG_SHA256 = "36577b966f16c12dd78d5bb5107c2ae3d069b044226b6ebbffa6a434ce142d0a"
BREW_COMMAND = re.compile(r"(^|[^A-Za-z])brew([^A-Za-z]|$)")


def load_workflow(name):
    return yaml.load((ROOT / ".github/workflows" / name).read_text(), Loader=yaml.BaseLoader)


def brew_commands(run):
    found = []
    for line in run.splitlines():
        stripped = line.strip()
        if stripped.startswith("#"):
            continue
        if BREW_COMMAND.search(stripped):
            found.append(stripped)
    return found


def bash(body, env):
    result = subprocess.run(
        ["/bin/bash", "-c", f'source "{SCRIPT}"\n{body}'],
        capture_output=True,
        text=True,
        env=env,
    )
    return result


class IntelRuntimeWorkflow(unittest.TestCase):
    def test_both_macos_jobs_skip_homebrew_on_intel_and_keep_arm_bottles(self):
        cases = (
            ("flutter-build.yml", "build-for-macOS", "aarch64", "Install NASM", "Build rustdesk"),
            (
                "komiremote-macos-test.yml",
                "macos",
                "arm64",
                "Install checksum-pinned NASM 2.16.03",
                "Build KomiRemote.app with official build.py",
            ),
        )
        for filename, job_name, arm_arch, before_build, build_name in cases:
            workflow = load_workflow(filename)
            steps = workflow["jobs"][job_name]["steps"]
            names = [step.get("name", "") for step in steps]
            arm = next(step for step in steps if step.get("name", "").startswith("Install build runtime")
                       and "Intel" not in step.get("name", ""))
            intel = next(step for step in steps if step.get("name") == "Install build runtime for Intel")
            verify = next(step for step in steps if step.get("name") == "Verify Intel build runtime")
            self.assertEqual(arm["if"], "${{ matrix.job.arch != 'x86_64' }}")
            self.assertEqual(arm["timeout-minutes"], "15")
            self.assertIn("brew install llvm create-dmg", arm["run"])
            self.assertIn("brew install pkg-config", arm["run"])
            self.assertEqual(intel["if"], "${{ matrix.job.arch == 'x86_64' }}")
            self.assertEqual(intel["timeout-minutes"], "15")
            self.assertEqual(intel["run"].strip(), "bash .github/scripts/install-macos-intel-runtime.sh")
            self.assertEqual(verify["if"], "${{ matrix.job.arch == 'x86_64' }}")
            self.assertEqual(verify["timeout-minutes"], "5")
            self.assertEqual(
                verify["run"].strip(),
                "bash .github/scripts/install-macos-intel-runtime.sh --verify",
            )
            self.assertLess(names.index("Install build runtime for Intel"), names.index(before_build))
            self.assertLess(names.index("Verify Intel build runtime"), names.index(build_name))
            for step in steps:
                commands = brew_commands(step.get("run", ""))
                if not commands:
                    continue
                cond = step.get("if", "")
                excluded = (
                    "matrix.job.arch != 'x86_64'" in cond
                    or f"matrix.job.arch == '{arm_arch}'" in cond
                )
                self.assertTrue(excluded, f"{filename}:{step.get('name')}:{commands}")

    def test_installer_pins_create_dmg_and_does_not_call_homebrew(self):
        text = SCRIPT.read_text(encoding="utf-8")
        self.assertIn(CREATE_DMG_COMMIT, text)
        self.assertIn(CREATE_DMG_SHA256, text)
        self.assertIn("LIBCLANG_PATH=", text)
        self.assertIn('>> "$GITHUB_ENV"', text)
        self.assertIn("shasum -a 256 -c -", text)
        self.assertIn("chmod u+w,a+x", text)
        for line in text.splitlines():
            stripped = line.strip()
            if stripped.startswith("#"):
                continue
            self.assertIsNone(
                BREW_COMMAND.search(stripped),
                f"Homebrew command in installer: {stripped}",
            )

    def test_main_refuses_a_non_macos_host(self):
        result = bash("main", os.environ.copy())
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn("macOS", result.stderr)


class LibclangSearch(unittest.TestCase):
    def search(self, developer, clt, apps):
        env = os.environ.copy()
        env.update(DEVELOPER=str(developer), CLT=str(clt), APPS=str(apps))
        result = bash(
            'dir="$(find_libclang_dir "$DEVELOPER" "$CLT" "$APPS" || true)"\nprintf \'%s\' "$dir"\n',
            env,
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        return result.stdout

    def test_prefers_selected_xcode_then_other_xcode_then_command_line_tools(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            selected = root / "selected/Toolchains/XcodeDefault.xctoolchain/usr/lib"
            selected.mkdir(parents=True)
            (selected / "libclang.dylib").write_bytes(b"selected")
            other = root / "apps/Xcode_26.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/lib"
            other.mkdir(parents=True)
            (other / "libclang.dylib").write_bytes(b"other")
            clt = root / "clt"
            clt.mkdir()
            (clt / "libclang.dylib").write_bytes(b"clt")
            self.assertEqual(self.search(root / "selected", clt, root / "apps"), str(selected))

            empty = root / "empty-developer"
            empty.mkdir()
            self.assertEqual(self.search(empty, clt, root / "apps"), str(other))

            no_apps = root / "no-apps"
            no_apps.mkdir()
            self.assertEqual(self.search(empty, clt, no_apps), str(clt))

            bare = root / "bare-clt"
            lib = bare / "usr/lib"
            lib.mkdir(parents=True)
            (lib / "libclang.dylib").write_bytes(b"bare")
            self.assertEqual(self.search(bare, clt, root / "apps"), str(lib))

            missing = root / "missing"
            missing.mkdir()
            self.assertEqual(self.search(empty, missing, no_apps), "")

    def test_publish_rejects_a_file_that_is_not_mach_o_x86_64(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            libdir = root / "lib"
            libdir.mkdir()
            (libdir / "libclang.dylib").write_text("not a library\n", encoding="utf-8")
            env_file = root / "github.env"
            env_file.write_text("", encoding="utf-8")
            env = os.environ.copy()
            env.update(LIBDIR=str(libdir), GITHUB_ENV=str(env_file))
            result = bash('publish_libclang "$LIBDIR"\n', env)
            self.assertNotEqual(result.returncode, 0, result.stdout)
            self.assertIn("not a Mach-O library", result.stderr)
            self.assertEqual(env_file.read_text(encoding="utf-8"), "")


class CreateDmgAndPkgConfig(unittest.TestCase):
    def test_pinned_create_dmg_is_writable_and_sed_can_edit_it(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            env_file = root / "github.env"
            path_file = root / "github.path"
            env_file.write_text("", encoding="utf-8")
            path_file.write_text("", encoding="utf-8")
            env = os.environ.copy()
            env.update(RUNNER_TEMP=str(root), GITHUB_ENV=str(env_file), GITHUB_PATH=str(path_file))
            result = bash("install_create_dmg\n", env)
            self.assertEqual(result.returncode, 0, result.stderr)
            installed = root / "create-dmg/bin/create-dmg"
            support = root / "create-dmg/share/create-dmg/support/template.applescript"
            self.assertTrue(installed.is_file())
            self.assertTrue(support.is_file())
            self.assertFalse((root / "create-dmg/bin/.this-is-the-create-dmg-repo").exists())
            self.assertIn("CDMG_VERSION='1.3.0'", installed.read_text(encoding="utf-8"))
            mode = installed.stat().st_mode
            self.assertTrue(mode & stat.S_IWUSR)
            self.assertTrue(mode & stat.S_IXUSR)
            path_line = path_file.read_text(encoding="utf-8").strip()
            self.assertEqual(path_line, str(root / "create-dmg/bin"))

            env["PATH"] = path_line + os.pathsep + env.get("PATH", "")
            edited = bash("verify_create_dmg\n", env)
            self.assertEqual(edited.returncode, 0, edited.stderr)
            self.assertIn("CDMG_VERSION='1.3.0'", installed.read_text(encoding="utf-8"))

            installed.chmod(0o555)
            denied = bash("verify_create_dmg\n", env)
            self.assertNotEqual(denied.returncode, 0, denied.stdout)
            installed.chmod(0o755)

    def test_pkg_config_uses_the_existing_tool_or_pkgconf_and_fails_closed(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            tools = root / "tools"
            tools.mkdir()
            for name in ("mkdir", "ln"):
                os.symlink(f"/bin/{name}" if Path(f"/bin/{name}").exists() else f"/usr/bin/{name}", tools / name)

            def run_install(path, runner):
                path_file = root / "github.path"
                path_file.write_text("", encoding="utf-8")
                env = os.environ.copy()
                env.update(PATH=path, RUNNER_TEMP=str(runner), GITHUB_PATH=str(path_file))
                result = bash("install_pkg_config\n", env)
                return result, path_file.read_text(encoding="utf-8")

            present = root / "present"
            present.mkdir()
            pkg = present / "pkg-config"
            pkg.write_text("#!/bin/sh\nprintf '0.29.2\\n'\n", encoding="utf-8")
            pkg.chmod(0o755)
            result, written = run_install(f"{present}{os.pathsep}{tools}", root / "run-present")
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("already installed", result.stdout)
            self.assertIn("0.29.2", result.stdout)
            self.assertEqual(written, "")

            conf = root / "conf"
            conf.mkdir()
            pkgconf = conf / "pkgconf"
            pkgconf.write_text("#!/bin/sh\nprintf 'pkgconf 2.0\\n'\n", encoding="utf-8")
            pkgconf.chmod(0o755)
            result, written = run_install(f"{conf}{os.pathsep}{tools}", root / "run-conf")
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("pkgconf", result.stdout)
            link_dir = Path(written.strip())
            self.assertEqual((link_dir / "pkg-config").readlink(), pkgconf)
            linked = subprocess.run([str(link_dir / "pkg-config"), "--version"], capture_output=True, text=True)
            self.assertEqual(linked.returncode, 0, linked.stderr)
            self.assertIn("pkgconf 2.0", linked.stdout)

            result, written = run_install(str(tools), root / "run-missing")
            self.assertNotEqual(result.returncode, 0, result.stdout)
            self.assertIn("Refusing to compile", result.stderr)
            self.assertEqual(written, "")


if __name__ == "__main__":
    unittest.main()
