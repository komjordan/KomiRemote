"""Regression guards for the PR 15 review fixes."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]


def text(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


class ProtobufFieldNumbers(unittest.TestCase):
    def test_os_login_stays_on_34_and_komi_fields_use_the_reserved_range(self):
        proto = text("libs/base/protos/message.proto")
        union = proto[proto.index("message Message {") :]
        self.assertRegex(union, r"OSLogin os_login = 34;")
        self.assertRegex(union, r"KomiVideoCall komi_video_call = 1000;")
        self.assertRegex(union, r"KomiCallCameraFrame komi_call_camera_frame = 1001;")
        self.assertNotRegex(union, r"KomiVideoCall komi_video_call = 34;")
        self.assertNotRegex(union, r"KomiCallCameraFrame komi_call_camera_frame = 35;")
        self.assertNotRegex(union, r"OSLogin os_login = 36;")
        self.assertIn("Numbers 1000-1999 are reserved for KomiRemote.", proto)


class PullRequestCi(unittest.TestCase):
    def test_pr_workflows_cancel_in_progress(self):
        for name in ("ci.yml", "flutter-ci.yml", "pr-evidence-check.yml"):
            body = text(f".github/workflows/{name}")
            self.assertIn("cancel-in-progress: true", body, name)

    def test_windows_flutter_jobs_put_unzip_on_path(self):
        flutter_build = text(".github/workflows/flutter-build.yml")
        windows_job = flutter_build[flutter_build.index("build-for-windows-flutter:") :]
        self.assertIn("Ensure unzip is on PATH for flutter-action", windows_job)
        self.assertIn("Git/usr/bin", windows_job)
        self.assertLess(
            windows_job.index("Ensure unzip is on PATH for flutter-action"),
            windows_job.index("subosito/flutter-action"),
        )
        komi = text(".github/workflows/komiremote-windows-test.yml")
        windows_job = komi[komi.index("\n  windows:") :]
        self.assertIn("Ensure unzip is on PATH for flutter-action", windows_job)
        self.assertIn("Git/usr/bin", windows_job)
        self.assertLess(
            windows_job.index("Ensure unzip is on PATH for flutter-action"),
            windows_job.index("subosito/flutter-action"),
        )


class WindowsPackageAndSigning(unittest.TestCase):
    def test_windows_workflow_drops_printer_inputs_and_payload(self):
        workflow = text(".github/workflows/komiremote-windows-test.yml")
        fetch = text(".github/komiremote/fetch_assets.py")
        for banned in (
            "printer_sha256",
            "adapter_sha256",
            "rustdesk_printer_driver_v4-1.4",
            "PRINTER_SHA256",
            "ADAPTER_SHA256",
        ):
            self.assertNotIn(banned, workflow)
            self.assertNotIn(banned, fetch)
        self.assertIn("test ! -e rustdesk/printer_driver_adapter.dll", workflow)
        self.assertIn("KomiRemote does not ship the remote printer payload", text(".github/komiremote/assemble.py"))

    def test_missing_printer_dll_does_not_stop_the_server(self):
        service = text("src/server/printer_service.rs")
        server = text("src/server.rs")
        self.assertIn('bail!("{} not found"', service)
        init = server[server.index("printer_service::init") :]
        self.assertIn("printer service init failed", init)
        self.assertNotIn("return", init[: init.index("printer service init failed") + 80])

    def test_remote_printer_crate_is_still_called(self):
        cargo = text("Cargo.toml")
        self.assertIn('remote_printer = { path = "libs/remote_printer" }', cargo)
        for rel in (
            "src/platform/windows.rs",
            "src/core_main.rs",
            "src/flutter_ffi.rs",
            "src/platform/windows/verified_update.rs",
        ):
            self.assertIn("remote_printer::", text(rel), rel)

    def test_signpath_requires_five_secrets_and_signs_exe_before_installer(self):
        workflow = text(".github/workflows/komiremote-windows-test.yml")
        ready = workflow[workflow.index("id: signpath-ready") : workflow.index("Sign rustdesk.exe before")]
        for secret in (
            "SIGNPATH_API_TOKEN",
            "SIGNPATH_ORGANIZATION_ID",
            "SIGNPATH_PROJECT_SLUG",
            "SIGNPATH_SIGNING_POLICY_SLUG",
            "SIGNPATH_ARTIFACT_CONFIGURATION_SLUG",
        ):
            self.assertIn(secret, ready)
        self.assertIn("$signPathReady = -not [string]::IsNullOrWhiteSpace($env:SIGNPATH_API_TOKEN)", workflow)
        self.assertIn("SIGNPATH_ARTIFACT_CONFIGURATION_SLUG", workflow[workflow.index("$signPathReady") :])
        self.assertLess(
            workflow.index("Sign rustdesk.exe before the portable executable is built"),
            workflow.index("Pack portable KomiRemote.exe after rustdesk.exe signing"),
        )
        self.assertLess(
            workflow.index("Pack portable KomiRemote.exe after rustdesk.exe signing"),
            workflow.index("Verify the portable payload"),
        )
        self.assertLess(
            workflow.index("Verify the portable payload"),
            workflow.index("Sign KomiRemote.exe after it is built"),
        )
        self.assertLess(
            workflow.index("Verify the SignPath portable payload"),
            workflow.index("Submit KomiRemote.exe to SignPath Foundation"),
        )
        self.assertIn("signpath-exe:", workflow)
        self.assertIn("pack-signed-installer:", workflow)
        self.assertIn("signpath-installer:", workflow)
        self.assertLess(workflow.index("signpath-exe:"), workflow.index("pack-signed-installer:"))
        self.assertLess(workflow.index("pack-signed-installer:"), workflow.index("signpath-installer:"))


class ManualPlatformWorkflows(unittest.TestCase):
    def test_linux_appimage_is_pinned_and_required(self):
        workflow = text(".github/workflows/komiremote-linux-test.yml")
        self.assertIn("4b4f99cae9291d78ba12dbdabca7c0a67c72aa61eb2e5d424089171a9485e96f", workflow)
        self.assertIn("sha256sum -c -", workflow)
        self.assertNotIn("continue-on-error: true", workflow)
        self.assertNotIn("if-no-files-found: warn", workflow)
        self.assertIn("if-no-files-found: error", workflow)

    def test_linux_install_replaces_runner_libunwind_before_gstreamer(self):
        workflow = text(".github/workflows/komiremote-linux-test.yml")
        install = workflow.split("Install Linux build dependencies", 1)[1]
        install = install.split("- name:", 1)[0]
        commands = [
            line.strip()
            for line in install.splitlines()
            if line.strip() and not line.strip().startswith("#")
        ]
        script = "\n".join(commands)
        self.assertLess(
            script.index("apt-get remove -y 'libunwind-[0-9]*-dev'"),
            script.index("apt-get install -y libunwind-dev"),
        )
        self.assertLess(
            script.index("apt-get install -y libunwind-dev"),
            script.index("libgstreamer1.0-dev"),
        )

    def test_android_builds_apks_once_and_always_deletes_signing_material(self):
        workflow = text(".github/workflows/komiremote-android-test.yml")
        self.assertEqual(workflow.count("flutter build apk --release --split-per-abi"), 1)
        self.assertEqual(workflow.count("flutter build apk --release)"), 1)
        self.assertIn('trap \'rm -f flutter/android/key.properties "$RUNNER_TEMP/komi-android.jks"\' EXIT', workflow)
        self.assertIn("if: always()", workflow)
        self.assertIn("Remove Android signing material", workflow)

    def test_apple_secrets_stay_off_job_env(self):
        for name in ("komiremote-macos-test.yml", "komiremote-ios-test.yml"):
            workflow = text(f".github/workflows/{name}")
            job_env = re.search(r"\n    env:\n(?:      .*\n)+", workflow)
            if job_env:
                self.assertNotIn("secrets.", job_env.group(0), name)
            self.assertIn("id: apple-ready", workflow)
            self.assertIn('echo "ready=true"', workflow)
            self.assertIn('echo "ready=false"', workflow)

    def test_macos_arm64_uses_flutter_3449(self):
        workflow = text(".github/workflows/komiremote-macos-test.yml")
        self.assertIn('FLUTTER_MACOS_ARM_VERSION: "3.44.9"', workflow)
        self.assertIn("bridge-arm64:", workflow)
        self.assertIn("apply_flutter_3.44_source_patches.sh", workflow)
        self.assertIn("16817", workflow)
        self.assertIn("153157", workflow)

    def test_ios_documents_flutter_3245_sdk_limit(self):
        workflow = text(".github/workflows/komiremote-ios-test.yml")
        platforms = text("docs/komiremote/PLATFORMS.md")
        self.assertIn("Flutter 3.24.5", workflow)
        self.assertIn("iOS 26", workflow)
        self.assertIn("Flutter 3.24.5", platforms)
        self.assertIn("SDK iOS 26", platforms)

    def test_komi_bridges_enforce_the_322_lockfile(self):
        for name in (
            "komiremote-windows-test.yml",
            "komiremote-linux-test.yml",
            "komiremote-android-test.yml",
            "komiremote-macos-test.yml",
            "komiremote-ios-test.yml",
        ):
            workflow = text(f".github/workflows/{name}")
            self.assertIn("flutter_3.22_bridge_pubspec.lock.diff", workflow, name)
            self.assertIn("flutter pub get --enforce-lockfile", workflow, name)


class ResidualNamesAndCompileGuards(unittest.TestCase):
    def test_flutter_dmg_and_drmtap_comment_use_komi_names(self):
        build = text("build.py")
        self.assertIn("app_bundle = 'KomiRemote.app'", build)
        self.assertNotIn("RustDesk Installer", build)
        self.assertIn("/usr/lib/komiremote/libdrmtap.so.0", build)
        self.assertNotIn("/usr/lib/rustdesk/libdrmtap.so.0", build)
        cargo = text("Cargo.toml")
        self.assertIn('name = "RustDesk"', cargo)

    def test_linux_and_android_compile_komi_config_and_connection_lifetime(self):
        lib = text("src/lib.rs")
        self.assertIn('target_os = "linux"', lib)
        self.assertIn('target_os = "android"', lib)
        self.assertIn("mod komi_config;", lib)
        connection = text("src/server/connection.rs")
        self.assertNotIn("impl Connection {", connection)
        self.assertIn("impl Connection<'_> {", connection)
        cargo = text("Cargo.toml")
        android = cargo[cargo.index("[target.'cfg(target_os = \"android\")'.dependencies]") :]
        self.assertIn('image = "0.24"', android.split("[", 1)[0] + android)
        self.assertIn("[target.'cfg(target_os = \"ios\")'.dependencies]", cargo)


if __name__ == "__main__":
    unittest.main()
