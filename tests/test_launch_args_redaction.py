"""Launch arguments must not be printed with their secret values."""
from pathlib import Path
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[1]


def text(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


class LaunchArgRedaction(unittest.TestCase):
    def test_launch_logs_use_the_redactor(self):
        main = text("flutter/lib/main.dart")
        self.assertIn('debugPrint("launch args: ${redactLaunchArgs(args)}");', main)
        self.assertNotIn('debugPrint("launch args: $args")', main)
        self.assertNotIn("debugPrint('launch args: $args')", main)
        ui = text("src/ui.rs")
        self.assertIn("crate::launch_args::redact_launch_args(args)", ui)
        self.assertNotIn('log::error!("Wrong command: {:?}", args);', ui)
        windows = text("flutter/windows/runner/main.cpp")
        self.assertNotIn("args_str", windows)
        self.assertIn("Do not print command_line_arguments", windows)

    def test_no_raw_launch_arg_dump_remains(self):
        roots = [
            ROOT / "flutter" / "lib",
            ROOT / "src",
            ROOT / "flutter" / "linux",
            ROOT / "flutter" / "windows",
            ROOT / "flutter" / "macos",
        ]
        suffixes = {".dart", ".rs", ".cc", ".cpp", ".h", ".mm", ".m", ".swift"}
        raw = (
            'debugPrint("launch args: $args")',
            "debugPrint('launch args: $args')",
            'print("launch args: $args")',
            'log::error!("Wrong command: {:?}", args);',
        )
        for root in roots:
            for path in root.rglob("*"):
                if path.suffix not in suffixes or not path.is_file():
                    continue
                body = path.read_text(encoding="utf-8", errors="replace")
                for needle in raw:
                    self.assertNotIn(
                        needle,
                        body,
                        f"{path.relative_to(ROOT)} still logs raw launch arguments",
                    )

    def test_logged_argument_dumps_are_redacted(self):
        common = text("flutter/lib/common.dart")
        self.assertIn("redactLoggedArguments(initialLink)", common)
        self.assertIn("redactLoggedArguments(uri)", common)
        self.assertNotIn('print("initialLink: $initialLink")', common)
        for rel in (
            "flutter/lib/desktop/pages/remote_tab_page.dart",
            "flutter/lib/desktop/pages/view_camera_tab_page.dart",
            "flutter/lib/desktop/pages/file_manager_tab_page.dart",
            "flutter/lib/desktop/pages/port_forward_tab_page.dart",
            "flutter/lib/desktop/pages/terminal_tab_page.dart",
            "flutter/lib/desktop/pages/desktop_home_page.dart",
            "flutter/lib/mobile/pages/server_page.dart",
        ):
            body = text(rel)
            self.assertNotIn("${call.arguments}", body, rel)
            self.assertNotIn(",$arguments", body, rel)
            self.assertIn("redactLoggedArguments(", body, rel)

    def test_rust_redactor_unit_tests(self):
        binary = Path("/tmp/komi_launch_args_test")
        compiled = subprocess.run(
            [
                "rustc",
                "--edition",
                "2021",
                "--test",
                "src/launch_args.rs",
                "-o",
                str(binary),
            ],
            cwd=ROOT,
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertEqual(
            compiled.returncode,
            0,
            compiled.stdout + compiled.stderr,
        )
        ran = subprocess.run(
            [str(binary)],
            cwd=ROOT,
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertEqual(ran.returncode, 0, ran.stdout + ran.stderr)
        self.assertIn("ok", ran.stdout)
