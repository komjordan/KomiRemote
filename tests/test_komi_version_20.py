"""Komi Remote 2.0.0 product version, distinct protocol 1.5.5, no RustDesk update."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
REPO = "https://github.com/komjordan/KomiRemote"


def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def package_version(lock, name):
    lines = lock.splitlines()
    for index, line in enumerate(lines):
        if line != "[[package]]":
            continue
        if lines[index + 1] == f'name = "{name}"':
            prefix = 'version = "'
            version = lines[index + 2]
            if version.startswith(prefix) and version.endswith('"'):
                return version[len(prefix) : -1]
    raise AssertionError(f"package {name} missing")


def first_cargo_version(toml):
    for line in toml.splitlines():
        parts = [part.strip() for part in line.split("=", 1)]
        if len(parts) == 2 and parts[0] == "version":
            return parts[1].strip('"')
    raise AssertionError("manifest has no version")


class KomiVersion20(unittest.TestCase):
    def test_product_2_0_0_build_above_93_and_protocol_1_5_5(self):
        pubspec = read("flutter/pubspec.yaml")
        match = re.search(r"(?m)^version: (\d+\.\d+\.\d+)\+(\d+)$", pubspec)
        self.assertIsNotNone(match)
        self.assertEqual(match.group(1), "2.0.0")
        self.assertGreater(int(match.group(2)), 93)
        self.assertEqual(match.group(2), "95")
        self.assertEqual(first_cargo_version(read("Cargo.toml")), "2.0.0")
        self.assertEqual(first_cargo_version(read("libs/portable/Cargo.toml")), "2.0.0")
        version_rs = read("src/komi_version.rs")
        self.assertIn('PROTOCOL_VERSION: &str = UPSTREAM_VERSION', version_rs)
        self.assertIn('UPSTREAM_VERSION: &str = "1.5.5"', version_rs)
        self.assertIn('KOMI_VERSION: &str = "2.0.0"', version_rs)
        self.assertIn("KOMI_BUILD: i64 = 95", version_rs)
        self.assertNotEqual("1.5.5", "2.0.0")

    def test_lockfiles_match_manifests(self):
        root_lock = read("Cargo.lock")
        portable_lock = read("libs/portable/Cargo.lock")
        self.assertEqual(package_version(root_lock, "rustdesk"), "2.0.0")
        self.assertEqual(package_version(root_lock, "rustdesk-portable-packer"), "2.0.0")
        self.assertEqual(package_version(portable_lock, "rustdesk-portable-packer"), "2.0.0")
        self.assertIn('include!(\\"komi_version.rs\\");', read("libs/hbb_common/src/lib.rs"))

    def test_peers_advertise_protocol_version(self):
        client = read("src/client.rs")
        self.assertIn("version: crate::PROTOCOL_VERSION.to_owned()", client)
        self.assertIn("version: crate::PROTOCOL_VERSION.to_string()", client)
        self.assertNotIn("version: crate::VERSION.to_owned()", client)
        self.assertNotIn("version: crate::VERSION.to_string()", client)
        mediator = read("src/rendezvous_mediator.rs")
        self.assertEqual(mediator.count("version: crate::PROTOCOL_VERSION.to_owned()"), 3)
        connection = read("src/server/connection.rs")
        self.assertIn("version: PROTOCOL_VERSION.to_owned()", connection)
        self.assertNotIn("version: VERSION.to_owned()", connection)

    def test_about_names_komi_remote_2_0_and_upstream(self):
        about = read("flutter/lib/desktop/pages/komi_about_page.dart")
        logic = read("flutter/lib/desktop/komi_about_logic.dart")
        badge = read("flutter/lib/desktop/widgets/komi_version_badge.dart")
        self.assertIn("KomiVersionBadge(", about)
        self.assertIn("komiVersionBadgeLabel", badge)
        self.assertIn("kKomiUpstreamVersion = '1.5.5'", logic)
        self.assertIn("Basé sur RustDesk", logic)
        self.assertNotIn("line('Version : 1.5.1')", about)
        mobile = read("flutter/lib/mobile/pages/settings_page.dart")
        self.assertGreaterEqual(mobile.count("Komi Remote 2.0"), 2)
        self.assertGreaterEqual(mobile.count("basé sur RustDesk 1.5.5 (AGPL-3.0)"), 2)

    def test_rustdesk_update_check_cannot_run(self):
        common = read("src/common.rs")
        self.assertGreaterEqual(common.count("if !crate::rustdesk_update_check_enabled()"), 3)
        self.assertIn("get_version_number(crate::VERSION)", common)
        updater = read("src/updater.rs")
        self.assertGreaterEqual(updater.count("if !crate::rustdesk_update_check_enabled()"), 2)
        self.assertIn(
            "if (isKomiRemote || bind.isCustomClient())",
            read("flutter/lib/common.dart"),
        )
        self.assertIn("!isKomiRemote &&", read("flutter/lib/desktop/pages/desktop_home_page.dart"))
        self.assertIn(
            "isKomiRemote || bind.isCustomClient() || updateUrl.isEmpty",
            read("flutter/lib/mobile/pages/connection_page.dart"),
        )
        self.assertIn("fn rustdesk_update_check_enabled() -> bool {\n    false\n}", read("src/komi_version.rs"))

    def test_source_and_legal_links_stay_on_the_published_repo(self):
        about = read("flutter/lib/desktop/komi_about_logic.dart")
        urls = dict(re.findall(r"const String (kKomi\w+Url) =\s*'([^']+)';", about))
        self.assertEqual(urls["kKomiWindowsSourceUrl"], REPO)
        self.assertEqual(urls["kKomiMacSourceUrl"], REPO)
        self.assertEqual(
            urls["kKomiLegalNoticesUrl"],
            f"{REPO}/blob/main/docs/komiremote/LEGAL-NOTICES-KOMIREMOTE.md",
        )
        self.assertNotIn("work/sync-upstream-1.5.5", about)
        workflow = read(".github/workflows/komiremote-macos-test.yml")
        self.assertNotIn("kKomiMacSourceUrl", workflow)
        self.assertNotIn("Point the About source link", workflow)
        mobile = read("flutter/lib/mobile/pages/settings_page.dart")
        self.assertIn(f"launchUrl(Uri.parse(kKomiSourceUrl))", mobile)
        self.assertIn("https://komjordan.fr/privacy.html", mobile)
        self.assertNotIn("https://rustdesk.com/privacy.html", mobile)
        self.assertNotIn("https://rustdesk.com/", mobile)

    def test_user_facing_docs_do_not_link_the_work_branch(self):
        forbidden = re.compile(r"https?://\S*(?:work/sync-upstream-1\.5\.5|komiremote-macos)")
        roots = [
            ROOT / "README.md",
            ROOT / "flutter" / "lib",
            ROOT / "docs" / "komiremote",
            ROOT / "flatpak",
            ROOT / "res",
        ]
        hits = []
        for root in roots:
            files = [root] if root.is_file() else root.rglob("*")
            for path in files:
                if not path.is_file() or path.suffix.lower() not in {".md", ".dart", ".xml", ".desktop", ".html"}:
                    continue
                text = path.read_text(encoding="utf-8", errors="ignore")
                if "work/sync-upstream-1.5.5" in text or forbidden.search(text):
                    hits.append(str(path.relative_to(ROOT)))
        self.assertEqual(hits, [])
        readme = read("README.md")
        self.assertIn(f'<a href="{REPO}">Komi Remote 2.0</a>', readme)
        self.assertIn("v1.5.1-komi.71", readme)
        self.assertIn("Numérotation Komi : **2.0.0+95**", readme)
        platforms = read("docs/komiremote/PLATFORMS.md")
        self.assertIn("Version Komi : 2.0.0+95", platforms)
        self.assertIn("komiremote-macos-test.yml", platforms)
        legal = read("docs/komiremote/LEGAL-NOTICES-KOMIREMOTE.md")
        self.assertIn("RustDesk OSS 1.5.5", legal)
        meta = read("flatpak/fr.komjordan.komiremote.metainfo.xml")
        self.assertIn('<release version="2.0.0" date="2027-01-02"/>', meta)
        self.assertIn('<url type="vcs-browser">https://github.com/komjordan/KomiRemote</url>', meta)


if __name__ == "__main__":
    unittest.main()
