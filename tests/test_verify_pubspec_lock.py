"""The pubspec.lock check allows git-ref quotes and nothing else."""
from pathlib import Path
import importlib.util
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / '.github/scripts/verify_pubspec_lock.py'
LOCK = ROOT / 'flutter/pubspec.lock'
COMMIT = '27d0a46fcff13153b46e0777fe92ff03a5834286'
OTHER = 'ab' * 20


def load_script():
    spec = importlib.util.spec_from_file_location('verify_pubspec_lock', SCRIPT)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def package_span(text, name):
    marker = f'  {name}:\n'
    start = text.index(marker)
    cursor = start + len(marker)
    while cursor < len(text):
        line_end = text.find('\n', cursor)
        line_end = len(text) if line_end < 0 else line_end + 1
        line = text[cursor:line_end]
        if line.startswith('  ') and not line.startswith('    ') and line.rstrip('\n').endswith(':'):
            return start, cursor
        if line.strip('\n') and not line.startswith(' '):
            return start, cursor
        cursor = line_end
    return start, len(text)


class PubspecLockCompare(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.mod = load_script()
        cls.text = LOCK.read_text(encoding='utf-8')

    def test_checked_in_lock_matches_itself(self):
        self.assertIsNone(self.mod.compare_locks(self.text, self.text))
        self.assertIn('  desktop_multi_window:\n', self.text)
        self.assertIn(f'      ref: {COMMIT}\n', self.text)
        self.assertIn(f'      resolved-ref: {COMMIT}\n', self.text)

    def test_double_quotes_around_the_same_git_commit_pass(self):
        plain = (
            f'      ref: {COMMIT}\n'
            f'      resolved-ref: {COMMIT}\n'
        )
        quoted = (
            f'      ref: "{COMMIT}"\n'
            f'      resolved-ref: "{COMMIT}"\n'
        )
        self.assertIn(plain, self.text)
        candidate = self.text.replace(plain, quoted, 1)
        self.assertIsNone(self.mod.compare_locks(self.text, candidate))
        self.assertIsNone(self.mod.compare_locks(candidate, self.text))

    def test_changed_ref_fails(self):
        candidate = self.text.replace(f'      ref: {COMMIT}\n', f'      ref: {OTHER}\n', 1)
        message = self.mod.compare_locks(self.text, candidate)
        self.assertIsNotNone(message)
        self.assertIn('package changed: desktop_multi_window', message)
        self.assertIn(f'ref: {COMMIT} -> {OTHER}', message)

    def test_changed_resolved_ref_fails_even_when_quoted(self):
        candidate = self.text.replace(
            f'      resolved-ref: {COMMIT}\n',
            f'      resolved-ref: "{OTHER}"\n',
            1,
        )
        message = self.mod.compare_locks(self.text, candidate)
        self.assertIsNotNone(message)
        self.assertIn('package changed: desktop_multi_window', message)
        self.assertIn(f'resolved-ref: {COMMIT} -> {OTHER}', message)

    def test_added_package_fails(self):
        block = (
            '  zz_lock_probe:\n'
            '    dependency: transitive\n'
            '    description:\n'
            '      name: zz_lock_probe\n'
            '      sha256: "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"\n'
            '      url: "https://pub.dev"\n'
            '    source: hosted\n'
            '    version: "0.0.1"\n'
        )
        candidate = self.text.replace('sdks:\n', block + 'sdks:\n', 1)
        message = self.mod.compare_locks(self.text, candidate)
        self.assertEqual(message, 'added packages: zz_lock_probe')

    def test_removed_package_fails(self):
        start, end = package_span(self.text, 'desktop_multi_window')
        candidate = self.text[:start] + self.text[end:]
        self.assertNotIn('rustdesk_desktop_multi_window', candidate)
        self.assertIn('  device_info_plus:\n', candidate)
        message = self.mod.compare_locks(self.text, candidate)
        self.assertEqual(message, 'removed packages: desktop_multi_window')

    def test_sha256_quoting_is_not_ignored(self):
        quoted = '      sha256: "95a1cb2ca1464f44f14769329fbf15987d20ab6c88f8fc5d359bd362be625f29"'
        plain = '      sha256: 95a1cb2ca1464f44f14769329fbf15987d20ab6c88f8fc5d359bd362be625f29'
        self.assertIn(quoted, self.text)
        message = self.mod.compare_locks(self.text, self.text.replace(quoted, plain, 1))
        self.assertIsNotNone(message)
        self.assertIn('a field other than git ref quoting changed', message)

    def test_version_change_fails(self):
        start, end = package_span(self.text, 'desktop_multi_window')
        block = self.text[start:end]
        self.assertIn('    version: "0.1.0"\n', block)
        candidate = self.text[:start] + block.replace('    version: "0.1.0"\n', '    version: "0.1.1"\n', 1) + self.text[end:]
        message = self.mod.compare_locks(self.text, candidate)
        self.assertIsNotNone(message)
        self.assertIn('package changed: desktop_multi_window', message)
        self.assertIn('a field other than git ref quoting changed', message)

    def test_cli_accepts_quotes_and_rejects_an_added_package(self):
        quoted = self.text.replace(
            f'      ref: {COMMIT}\n      resolved-ref: {COMMIT}\n',
            f'      ref: "{COMMIT}"\n      resolved-ref: "{COMMIT}"\n',
            1,
        )
        added = self.text.replace(
            'sdks:\n',
            '  zz_lock_probe:\n'
            '    dependency: transitive\n'
            '    description: dart\n'
            '    source: sdk\n'
            '    version: "0.0.1"\n'
            'sdks:\n',
            1,
        )
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            base = root / 'base.lock'
            ok_path = root / 'quoted.lock'
            bad_path = root / 'added.lock'
            base.write_text(self.text, encoding='utf-8')
            ok_path.write_text(quoted, encoding='utf-8')
            bad_path.write_text(added, encoding='utf-8')
            passed = subprocess.run(
                [sys.executable, str(SCRIPT), str(base), str(ok_path)],
                capture_output=True,
                text=True,
            )
            self.assertEqual(passed.returncode, 0, passed.stderr)
            self.assertEqual(passed.stderr, '')
            failed = subprocess.run(
                [sys.executable, str(SCRIPT), str(base), str(bad_path)],
                capture_output=True,
                text=True,
            )
            self.assertEqual(failed.returncode, 1)
            self.assertIn('added packages: zz_lock_probe', failed.stderr)

    def test_cli_compares_the_working_tree_lock_with_head(self):
        result = subprocess.run(
            [sys.executable, str(SCRIPT), 'flutter/pubspec.lock'],
            cwd=ROOT,
            capture_output=True,
            text=True,
        )
        self.assertEqual(result.returncode, 0, result.stderr)


class WorkflowWiring(unittest.TestCase):
    def test_macos_intel_and_windows_use_the_script_and_keep_strict_diffs(self):
        macos = (ROOT / '.github/workflows/komiremote-macos-test.yml').read_text(encoding='utf-8')
        windows = (ROOT / '.github/workflows/komiremote-windows-test.yml').read_text(encoding='utf-8')
        self.assertIn('git diff --exit-code -- Cargo.lock flutter/pubspec.yaml\n', macos)
        self.assertIn('python3 .github/scripts/verify_pubspec_lock.py flutter/pubspec.lock\n', macos)
        self.assertIn('git diff --exit-code -- Cargo.lock\n', macos)
        self.assertNotIn('git diff --exit-code -- Cargo.lock flutter/pubspec.lock', macos)
        self.assertIn('git diff --exit-code -- Cargo.lock flutter/pubspec.yaml\n', windows)
        self.assertIn('python .github/scripts/verify_pubspec_lock.py flutter/pubspec.lock\n', windows)
        self.assertNotIn('git diff --exit-code -- Cargo.lock flutter/pubspec.lock', windows)
        for name in (
            'komiremote-linux-test.yml',
            'komiremote-android-test.yml',
            'komiremote-ios-test.yml',
            'flutter-build.yml',
            'bridge.yml',
        ):
            text = (ROOT / '.github/workflows' / name).read_text(encoding='utf-8')
            self.assertNotIn('git diff --exit-code -- Cargo.lock flutter/pubspec.lock', text, name)
            self.assertNotIn('verify_pubspec_lock.py', text, name)


if __name__ == '__main__':
    unittest.main()
