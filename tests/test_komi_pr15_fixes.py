"""Guards for the PR #15 review fixes (Sciter cfg, packages, runners, docs)."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]


def text(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def fn_block(source, name):
    marker = f"pub fn {name}"
    idx = source.find(marker)
    if idx < 0:
        raise AssertionError(f"missing {marker}")
    # Attributes above the function may span several lines.
    prelude_at = source.rfind("\n\n", 0, idx)
    start = 0 if prelude_at < 0 else prelude_at + 2
    nxt = source.find("\npub fn ", idx + len(marker))
    if nxt < 0:
        nxt = len(source)
    return source[start:nxt]


class SciterPillCfg(unittest.TestCase):
    def test_windows_sciter_can_hang_up_without_the_flutter_feature(self):
        lib = text("src/lib.rs")
        self.assertRegex(lib, r'#\[cfg\(target_os = "windows"\)\]\s*mod komi_pills;')
        pills = text("src/komi_pills.rs")
        cm = text("src/ui_cm_interface.rs")
        for call in (
            "ui_cm_interface::close_voice_call(item.id)",
            "ui_cm_interface::komi_video_call_hangup(item.id)",
            "ui_cm_interface::komi_pill_clients()",
            "ui_cm_interface::close(item.id)",
        ):
            self.assertIn(call, pills, call)

        voice = fn_block(cm, "close_voice_call")
        self.assertIn('target_os = "windows"', voice)
        self.assertIn('feature = "flutter"', voice)
        self.assertIn('Data::CloseVoiceCall("".to_owned())', voice)
        self.assertNotRegex(
            voice.split("pub fn close_voice_call", 1)[0],
            r"#\[cfg\(any\(target_os = \"android\", target_os = \"ios\", feature = \"flutter\"\)\)\]\s*$",
        )

        video = fn_block(cm, "komi_video_call")
        self.assertIn('target_os = "windows"', video)
        self.assertIn("Data::KomiVideoCallCmd", video)
        hangup = fn_block(cm, "komi_video_call_hangup")
        self.assertIn('#[cfg(target_os = "windows")]', hangup)
        self.assertIn('komi_video_call(id, "hangup", false)', hangup)
        self.assertNotIn("let _ = id", hangup)

        clients = fn_block(cm, "komi_pill_clients")
        self.assertIn('#[cfg(target_os = "windows")]', clients)
        close = fn_block(cm, "close")
        self.assertIn('target_os = "ios"', close)
        self.assertNotIn('feature = "flutter"', close)


class IosRunner(unittest.TestCase):
    def test_ios_job_uses_macos_15_and_keeps_its_toolchain(self):
        workflow = text(".github/workflows/komiremote-ios-test.yml")
        macos = text(".github/workflows/komiremote-macos-test.yml")
        self.assertNotIn("runs-on: macos-14", workflow)
        self.assertIn("runs-on: macos-15\n", workflow)
        self.assertIn("macos-14-arm64 is no longer offered", workflow)
        self.assertIn("os: macos-15,", macos)
        self.assertIn('FLUTTER_VERSION: "3.24.5"', workflow)
        self.assertIn("flutter-version: ${{ env.FLUTTER_VERSION }}", workflow)
        self.assertIn("nasm-2.16.03-macosx.zip", workflow)
        self.assertIn("nasm-2.16.03/nasm", workflow)
        self.assertIn("--triplet arm64-ios", workflow)
        self.assertIn('VCPKG_COMMIT_ID: 9e593bb18ea69cc5095e012465dcd675a822ed0d', workflow)
        self.assertIn('VCPKG_COMMIT_ID: 9e593bb18ea69cc5095e012465dcd675a822ed0d', macos)


class LinuxPackageNames(unittest.TestCase):
    def test_flutter_build_looks_for_the_deb_build_py_writes(self):
        build = text("build.py")
        self.assertIn("dpkg-deb -b tmpdeb komi-remote.deb;", build)
        self.assertIn("os.rename('komi-remote.deb', '../komi-remote-%s.deb' % version)", build)
        workflow = text(".github/workflows/flutter-build.yml")
        self.assertNotIn("rustdesk*??.deb", workflow)
        self.assertNotIn("rustdesk-*-${{ matrix.job.arch }}.deb", workflow)
        self.assertNotIn("rustdesk-*-riscv64.deb", workflow)
        self.assertNotIn("appimage/rustdesk.deb", workflow)
        self.assertIn("debs=(komi-remote*.deb)", workflow)
        self.assertIn("build.py did not produce a komi-remote deb", workflow)
        self.assertIn("build.py --package did not produce a komi-remote deb", workflow)
        self.assertIn("expected one komi-remote-*-${{ matrix.job.arch }}.deb", workflow)
        self.assertIn("debs=(komi-remote-*-riscv64.deb)", workflow)
        self.assertIn("if-no-files-found: error", workflow)
        self.assertIn("fail_on_unmatched_files: true", workflow)
        self.assertIn("name: komi-remote-${{ matrix.job.arch }}.deb", workflow)
        self.assertIn("path: komi-remote-*-${{ matrix.job.arch }}.deb", workflow)
        self.assertIn("komi-remote-*-${{ matrix.job.arch }}-sciter.deb", workflow)
        self.assertIn("appimage/komi-remote.deb", workflow)
        self.assertIn("appimage-builder did not produce a komi-remote AppImage", workflow)
        self.assertIn("./appimage/komi-remote-*.AppImage", workflow)
        self.assertIn("expected one komi-remote deb for flatpak", workflow)
        self.assertIn("rpmbuild did not produce a rustdesk rpm", workflow)
        self.assertIn("rpmbuild did not produce a suse rpm", workflow)
        # RPM and Arch filenames still follow their spec/PKGBUILD Name until those files change.
        self.assertIn("files: |\n            komi-remote-*.deb\n            rustdesk-*.rpm", workflow)

    def test_appimage_recipes_open_the_komi_deb_and_pin_the_filename(self):
        for arch in ("x86_64", "aarch64"):
            recipe = text(f"appimage/AppImageBuilder-{arch}.yml")
            self.assertIn("bsdtar -zxvf komi-remote.deb", recipe)
            self.assertIn(f"file_name: komi-remote-1.5.1-{arch}.AppImage", recipe)
            self.assertNotIn("bsdtar -zxvf rustdesk.deb", recipe)


if __name__ == "__main__":
    unittest.main()
