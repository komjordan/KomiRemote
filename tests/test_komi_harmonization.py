import unittest
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
HOME = ROOT / "flutter/lib/desktop/pages/desktop_home_page.dart"
CONNECTION = ROOT / "flutter/lib/desktop/pages/connection_page.dart"
CONNECT_CARD = ROOT / "flutter/lib/desktop/widgets/komi_connect_card.dart"
PEERS = ROOT / "flutter/lib/common/widgets/peer_tab_page.dart"
PEER_TABS = ROOT / "flutter/lib/desktop/widgets/komi_peer_tabs.dart"
SETTINGS = ROOT / "flutter/lib/desktop/pages/desktop_setting_page.dart"
THEME = ROOT / "flutter/lib/common.dart"
UI_INTERFACE = ROOT / "src/ui_interface.rs"
FR = ROOT / "src/lang/fr.rs"
EN = ROOT / "src/lang/en.rs"


class KomiHarmonization(unittest.TestCase):
    def test_identity_sections_share_layout_and_action_button(self):
        source = HOME.read_text(encoding="utf-8")
        panel = (ROOT / "flutter/lib/desktop/widgets/komi_left_panel.dart").read_text(
            encoding="utf-8"
        )
        self.assertNotIn("_buildKomiIdentityBlock(", source)
        self.assertNotIn("_buildKomiIdentityAction(", source)
        self.assertIn("KomiLeftPanel(", source)
        self.assertIn("Border.all", panel)
        self.assertIn("BorderRadius.circular(10)", panel)
        self.assertNotIn("_kKomiIdentityAccentWidth", panel)
        self.assertNotIn("Icons.settings_outlined", panel)
        self.assertIn("width: 30", panel)
        self.assertIn("height: 30", panel)
        self.assertIn("color: MyTheme.accent", source)
        self.assertNotIn("suffixIcon: const Icon(Icons.edit_outlined", source)

    def test_connect_button_uses_komi_installer_palette(self):
        # Bouton extrait dans la carte. Le vert est MyTheme.accent, le texte
        # reste celui de l'installateur. Le bouton scindé est toujours actif :
        # l'opacité 0,55 ne s'applique pas à un état impossible.
        page = CONNECTION.read_text(encoding="utf-8")
        card = CONNECT_CARD.read_text(encoding="utf-8")
        theme = THEME.read_text(encoding="utf-8")
        self.assertIn("static const Color accent = Color(0xFF4FBB85)", theme)
        self.assertIn("const Color kKomiConnectButton = Color(0xFF4FBB85)", card)
        self.assertIn("const Color kKomiConnectButtonText = Color(0xFF10261B)", card)
        self.assertIn("color: kKomiConnectButton", card)
        self.assertIn("color: kKomiConnectButtonText", card)
        self.assertIn("borderRadius: BorderRadius.circular(10)", card)
        self.assertIn("KomiConnectSplitButton(", page)

    def test_peer_navigation_actions_use_komi_accent(self):
        source = PEERS.read_text(encoding="utf-8")
        tabs = PEER_TABS.read_text(encoding="utf-8")
        self.assertIn("Color _komiPeerActionColor", source)
        select_all = source.split("Widget selectAll(", 1)[1].split("Widget closeSelection(", 1)[0]
        self.assertIn("KomiToolIcon(", select_all)
        self.assertIn("fallback: _komiPeerActionColor(context)", select_all)
        self.assertRegex(source, r"isKomiRemote\s*\?\s*MyTheme\.accent")
        self.assertIn("_komiPeerActionColor(context", source)
        self.assertIn("accent: KomiPalette.of(context).accent", source)
        self.assertRegex(source, r"return active \? palette\.accent : palette\.muted")
        self.assertIn(
            "fallback: _komiDesktopToolColor(menuContext, active: true)",
            source,
        )
        self.assertIn("svgAsset: 'assets/checkbox-outline.svg'", source)
        self.assertIn(
            "fallback: _komiDesktopToolColor(context, active: false)",
            source,
        )
        # L'onglet sélectionné suit la surbrillance des menus. L'accent
        # historique ne reste que s'il contraste encore avec ce fond.
        self.assertIn("KomiMenuHighlight.of(context)", tabs)
        self.assertIn(
            "background = _hover ? colors.selectedHover : colors.selected",
            tabs,
        )
        self.assertIn("foreground = colors.onSelected", tabs)
        self.assertIn(
            "KomiMenuHighlight.contrastRatio(widget.accent, background) >= 3",
            tabs,
        )
        self.assertIn("const Color(0xFF4FBB85)", tabs)

    def test_about_is_simplified_and_has_horizontal_logo(self):
        source = SETTINGS.read_text(encoding="utf-8")
        page = (ROOT / "flutter/lib/desktop/pages/komi_about_page.dart").read_text(encoding="utf-8")
        logic = (ROOT / "flutter/lib/desktop/komi_about_logic.dart").read_text(encoding="utf-8")
        self.assertNotIn("line('Projet : Fork indépendant de RustDesk OSS')", source)
        self.assertNotIn("line('Projet : Fork indépendant de RustDesk OSS')", page)
        self.assertIn("const KomiAboutPage()", source)
        self.assertIn("KomiAboutLink(kKomiAboutSourceLabel, kKomiSourceUrl)", logic)
        self.assertNotIn('"Projet d\'origine"', source)
        self.assertNotIn('"Projet d\'origine"', page)
        self.assertIn("assets/icon.png", page)

    def test_printer_controls_are_hidden_only_for_komiremote(self):
        source = SETTINGS.read_text(encoding="utf-8")
        self.assertIn("if (isWindows &&\n        !isKomiRemote &&", source)
        self.assertIn("if (isWindows && !isKomiRemote)", source)
        self.assertIn("SettingsTabKey.printer", source)
        self.assertIn("kOptionEnableRemotePrinter", source)

    def test_ipc_loss_is_not_reported_as_server_unreachable(self):
        rust = UI_INTERFACE.read_text(encoding="utf-8")
        flutter = CONNECTION.read_text(encoding="utf-8")
        fr = FR.read_text(encoding="utf-8")
        en = EN.read_text(encoding="utf-8")
        self.assertIn("pub ipc_connected: bool", rust)
        self.assertIn("ipc_connected: true", rust)
        self.assertIn("ipc_connected: false", rust)
        self.assertIn("final ipcConnected = status['ipc_connected'] as bool? ?? false", flutter)
        self.assertIn("komi_status_service_unavailable", flutter)
        self.assertIn("État du service indisponible", fr)
        self.assertIn("Service status unavailable", en)
        self.assertIn("komi_status_rendezvous_unreachable", flutter)
        self.assertIn("Serveur ID/rendezvous inaccessible", fr)
        self.assertIn("ID/rendezvous server unreachable", en)


if __name__ == "__main__":
    unittest.main()
