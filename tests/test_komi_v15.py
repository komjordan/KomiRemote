import json
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]


def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def about_page():
    return read("flutter/lib/desktop/pages/komi_about_page.dart")


def about_logic():
    return read("flutter/lib/desktop/komi_about_logic.dart")


def about_urls():
    return dict(re.findall(r"const String (kKomi\w+Url) =\s*'([^']+)';", about_logic()))


class KomiV15About(unittest.TestCase):
    def test_licence_named_once_and_linked(self):
        logic = about_logic()
        page = about_page()
        self.assertIn("'Licence AGPL-3.0'", logic)
        self.assertIn("Licence GNU AGPL-3.0.", logic)
        self.assertNotIn("Voir la licence", logic)
        self.assertNotIn(": https://", page)
        self.assertIn("launchUrlString(link.url)", page)
        self.assertEqual(
            about_urls()["kKomiLicenceUrl"],
            "https://github.com/komjordan/KomiRemote/blob/main/LICENCE",
        )

    def test_order_licence_modified_source_then_build_date(self):
        page = about_page()
        logic = about_logic()
        order = [
            "kKomiAboutVersionLabel",
            "kKomiAboutBuildDateLabel",
            "kKomiAboutEngineLabel",
            "kKomiAboutFingerprintLabel",
        ]
        positions = [page.index(item) for item in order]
        self.assertEqual(positions, sorted(positions))
        links = [
            "kKomiAboutSourceLabel",
            "kKomiAboutLegalLabel",
            "kKomiAboutLicenceLabel",
        ]
        link_positions = [logic.index(item) for item in links]
        self.assertEqual(link_positions, sorted(link_positions))
        self.assertLess(page.index("_table("), page.index("_links("))
        self.assertLess(page.index("_links("), page.index("_footer("))
        self.assertNotIn("Éditeur :", page)
        self.assertNotIn("Fait avec cœur", page)

    def test_source_and_legal_links_use_the_published_repo(self):
        urls = about_urls()
        repo = "https://github.com/komjordan/KomiRemote"
        self.assertEqual(urls["kKomiWindowsSourceUrl"], repo)
        self.assertEqual(urls["kKomiMacSourceUrl"], repo)
        logic = about_logic()
        self.assertIn("Platform.isMacOS ? kKomiMacSourceUrl : kKomiWindowsSourceUrl", logic)
        self.assertNotIn("tree/komiremote-macos", logic)
        self.assertNotIn("work/sync-upstream-1.5.5", logic)
        workflow = read(".github/workflows/komiremote-macos-test.yml")
        self.assertNotIn("kKomiMacSourceUrl", workflow)
        self.assertNotIn("os.environ['GITHUB_SHA']", workflow)
        self.assertNotIn("tree/komiremote-macos", workflow)
        self.assertEqual(
            urls["kKomiLegalNoticesUrl"],
            f"{repo}/blob/main/docs/komiremote/LEGAL-NOTICES-KOMIREMOTE.md",
        )
        self.assertTrue((ROOT / "docs/komiremote/LEGAL-NOTICES-KOMIREMOTE.md").is_file())
        self.assertTrue((ROOT / "LICENCE").is_file())


class KomiV15Toolbar(unittest.TestCase):
    def test_expanded_handle_has_no_frame_or_shadow(self):
        bar = read("flutter/lib/desktop/widgets/remote_toolbar.dart")
        collapse = bar[bar.index("Widget _buildDraggableCollapse(") : bar.index("Widget _buildToolbar(")]
        self.assertIn("type: compact ? MaterialType.canvas : MaterialType.transparency", collapse)
        self.assertIn("elevation: compact ? _ToolbarTheme.elevation : 0", collapse)
        handle = bar[bar.index("class _DraggableShowHideState") :]
        handle = handle[: handle.index("\nclass ")]
        expanded = handle[handle.index("final axis = widget.isHorizontal") :]
        self.assertNotIn("Border.all", expanded)
        self.assertNotIn("BoxDecoration", expanded)
        self.assertNotIn("Divider", expanded)
        # The collapsed bar keeps its framed look.
        compact = handle[handle.index("if (widget.compact)") : handle.index("final axis = widget.isHorizontal")]
        self.assertIn("Border.all", compact)


class KomiV15Recording(unittest.TestCase):
    def test_stop_shows_saved_dialog(self):
        model = read("flutter/lib/models/model.dart")
        rec = model[model.index("class RecordingModel") : model.index("class ElevationModel")]
        self.assertIn("final stopped = _start && !status;", rec)
        self.assertIn("bind.mainVideoSaveDirectory(root: false)", rec)
        self.assertIn("SelectableText(dir)", rec)
        self.assertIn("dialogButton('komi_open_folder'", rec)
        self.assertIn("dialogButton('komi_ok'", rec)
        self.assertIn("launchUrl(Uri.file(dir))", rec)
        self.assertIn("isDesktop", rec)

    def test_translations(self):
        fr = read("src/lang/fr.rs")
        en = read("src/lang/en.rs")
        for key, fr_text, en_text in [
            ("komi_recording_saved_to", "Enregistrement sauvegardé dans :", "Recording saved to:"),
            ("komi_open_folder", "Ouvrir le dossier", "Open folder"),
            ("komi_ok", "OK", "OK"),
            ("komi_update_available", "Nouvelle version de Komi Remote disponible ({})", "New Komi Remote version available ({})"),
            ("komi_update_download", "Télécharger", "Download"),
            ("komi_update_later", "Plus tard", "Later"),
        ]:
            self.assertIn(f'("{key}", "{fr_text}")', fr)
            self.assertIn(f'("{key}", "{en_text}")', en)


class KomiV15Update(unittest.TestCase):
    def test_update_check_is_https_only_and_throttled(self):
        logic = read("flutter/lib/desktop/komi_update_logic.dart")
        self.assertIn("kKomiUpdateApiHost = 'api.github.com'", logic)
        self.assertIn("kKomiUpdateWebHost = 'github.com'", logic)
        self.assertIn("kKomiUpdateManifestUrl = 'https://api.github.com/repos/komjordan/KomiRemote/releases/latest'", logic)
        self.assertIn("komiParseGithubRelease", logic)
        self.assertIn("uri.scheme == 'https'", logic)
        self.assertIn("Duration(hours: 24)", logic)
        upd = read("flutter/lib/desktop/komi_update.dart")
        self.assertIn("..followRedirects = false", upd)
        self.assertIn(".timeout(kKomiUpdateTimeout)", upd)
        self.assertIn("LaunchMode.externalApplication", upd)
        self.assertNotIn("Process.run", upd)
        self.assertNotIn("Process.start", upd)
        self.assertNotIn("File(", upd)
        home = read("flutter/lib/desktop/pages/desktop_home_page.dart")
        self.assertIn("komiScheduleUpdateCheck();", home)

    def test_current_version_matches_pubspec(self):
        logic = read("flutter/lib/desktop/komi_update_logic.dart")
        version = re.search(r"kKomiCurrentVersion = '([\d.]+)'", logic).group(1)
        build = re.search(r"kKomiCurrentBuild = (\d+);", logic).group(1)
        self.assertRegex(read("flutter/pubspec.yaml"), rf"(?m)^version: {re.escape(version)}\+{build}$")
        self.assertEqual(version, "2.0.0")
        self.assertGreater(int(build), 93)
        self.assertEqual(int(build), 95)


class KomiV15Logos(unittest.TestCase):
    def test_brand_assets_keep_expected_formats(self):
        manifest = json.loads(read("docs/komiremote/assets-manifest.json"))
        sources = {item["target"]: item["source"] for item in manifest}
        self.assertEqual(sources["flutter/assets/icon.svg"], "svg/komiremote-icon.svg")
        self.assertEqual(sources["flutter/assets/logo_light.png"], "png/komiremote-wordmark-light-bg-1600.png")
        self.assertEqual(sources["flutter/assets/logo_dark.png"], "png/komiremote-wordmark-dark-bg-1600.png")
        for rel in ("res/icon.ico", "res/tray-icon.ico", "flutter/assets/icon.ico",
                    "flutter/windows/runner/resources/app_icon.ico"):
            self.assertEqual((ROOT / rel).read_bytes()[:4], b"\x00\x00\x01\x00", rel)
        for rel in ("res/32x32.png", "res/64x64.png", "res/128x128.png", "res/128x128@2x.png",
                    "res/icon.png", "flutter/assets/icon.png", "flutter/assets/logo.png"):
            self.assertEqual((ROOT / rel).read_bytes()[:8], b"\x89PNG\r\n\x1a\n", rel)
        self.assertIn("<svg", read("res/scalable.svg"))


if __name__ == "__main__":
    unittest.main()
