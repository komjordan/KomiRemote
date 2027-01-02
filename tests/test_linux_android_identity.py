"""Static identity guards for the Linux and Android Komi packages."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]


def text(path):
    return (ROOT / path).read_text(encoding="utf-8")


class LinuxAndroidIdentity(unittest.TestCase):
    def test_linux_package_does_not_claim_rustdesk_paths(self):
        desktop = text("res/komiremote.desktop")
        self.assertIn("Name=Komi Remote", desktop)
        self.assertIn("Exec=komiremote %u", desktop)
        self.assertIn("Icon=komiremote", desktop)
        link = text("res/komiremote-link.desktop")
        self.assertIn("x-scheme-handler/komiremote", link)
        service = text("res/komiremote.service")
        self.assertIn("/usr/bin/komiremote --service", service)
        self.assertNotIn("/usr/bin/rustdesk", service)
        build = text("build.py")
        self.assertIn("Package: komi-remote", build)
        self.assertIn("usr/share/komiremote", build)
        self.assertIn("komiremote.desktop", build)
        self.assertNotIn("Conflicts: rustdesk", build)
        postinst = text("res/DEBIAN/postinst")
        self.assertIn("/usr/bin/komiremote", postinst)
        self.assertNotIn("/usr/bin/rustdesk", postinst)
        cmake = text("flutter/linux/CMakeLists.txt")
        self.assertIn('set(BINARY_NAME "komiremote")', cmake)
        self.assertIn('set(APPLICATION_ID "fr.komjordan.komiremote")', cmake)
        drm = text("libs/scrap/src/common/drmtap_dl.rs")
        self.assertIn("/usr/lib/komiremote/libdrmtap.so.0", drm)

    def test_android_identity_and_host_role(self):
        gradle = text("flutter/android/app/build.gradle")
        self.assertIn('applicationId "fr.komjordan.komiremote"', gradle)
        self.assertIn("keystorePropertiesFile.exists()", gradle)
        manifest = text("flutter/android/app/src/main/AndroidManifest.xml")
        self.assertIn('android:label="Komi Remote"', manifest)
        self.assertIn('android:scheme="komiremote"', manifest)
        self.assertNotIn('android:scheme="rustdesk"', manifest)
        self.assertIn("FOREGROUND_SERVICE_MEDIA_PROJECTION", manifest)
        self.assertIn("BIND_ACCESSIBILITY_SERVICE", manifest)
        home = text("flutter/lib/mobile/pages/home_page.dart")
        self.assertIn("if (isAndroid && !bind.isOutgoingOnly())", home)
        self.assertIn("ServerPage()", home)

    def test_komi_workflows_do_not_put_secrets_in_if(self):
        workflows = sorted((ROOT / ".github/workflows").glob("komiremote-*.yml"))
        self.assertGreaterEqual(len(workflows), 5)
        for path in workflows:
            for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
                stripped = line.strip()
                if stripped.startswith("if:") or stripped.startswith("- if:"):
                    self.assertNotIn(
                        "secrets.",
                        stripped,
                        f"{path.name}:{number} uses secrets in if; GitHub rejects that expression",
                    )

    def test_defaults_include_linux_and_android(self):
        common = text("src/common.rs")
        self.assertIn('target_os = "linux"', common)
        self.assertIn('target_os = "android"', common)
        config = text("src/komi_config.rs")
        self.assertIn('"approve-mode", "click"', config)
        self.assertIn('"custom-rendezvous-server", "217.154.20.200"', config)


if __name__ == "__main__":
    unittest.main()
