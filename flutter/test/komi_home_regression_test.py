"""Source-level guards for the -5 home changes; run with Python unittest.

These supplement, not replace, Flutter tests and desktop accessibility QA.
"""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
HOME = ROOT / 'flutter/lib/desktop/pages/desktop_home_page.dart'
NAME = ROOT / 'flutter/lib/desktop/komi_device_name.dart'
CONNECTION = ROOT / 'flutter/lib/desktop/pages/connection_page.dart'


class AutomaticNameTests(unittest.TestCase):
    def test_home_never_reads_or_writes_legacy_name(self):
        home = HOME.read_text(encoding='utf-8')
        for obsolete in ('kOptionKomiDeviceName', '_saveDeviceName',
                         '_deviceNameController', '_deviceNameFocusNode',
                         '_deviceNameSaveTimer'):
            self.assertFalse(obsolete in home, obsolete)
        self.assertNotIn('komiAutomaticDeviceName', home)
        self.assertIn('KomiLeftPanel(', home)
        self.assertIn('_syncSessionDisplayName', home)
        self.assertIn('kKomiDisplayNameOption', home)
        self.assertIn("kOptionKomiDeviceName = 'komi-device-name'", NAME.read_text())

    def test_custom_name_field_keeps_the_hostname_visible(self):
        home = HOME.read_text(encoding='utf-8')
        panel = (ROOT / 'flutter/lib/desktop/widgets/komi_left_panel.dart').read_text(
            encoding='utf-8')
        logic = (ROOT / 'flutter/lib/desktop/widgets/komi_left_panel_logic.dart').read_text(
            encoding='utf-8')
        names = NAME.read_text(encoding='utf-8')
        self.assertNotIn('Widget _buildDeviceNameDisplay(', home)
        self.assertNotIn('komiAutomaticDeviceName', home)
        self.assertNotIn('kOptionKomiDeviceName', home)
        self.assertIn('KomiLeftPanel(', home)
        self.assertIn("translate('komi_home_device_name')", panel)
        self.assertIn('KomiCurrentMachineNameLine(', panel)
        self.assertIn('if (_confirmedAlias == null)', panel)
        self.assertIn('komiVisibleMachineName(hostname: hostname)', panel)
        self.assertIn('Platform.localHostname', panel)
        self.assertNotIn('kOptionKomiDeviceName', panel)
        self.assertNotIn('mainSetLocalOption', panel)
        self.assertNotIn('mainSetOption', panel)
        self.assertNotIn('text: _machineName', panel)
        self.assertNotIn('text: hostname', panel)
        self.assertIn('String komiVisibleMachineName(', names)
        self.assertIn(
            'Choisissez un nom facile à retenir, utilisable à la place de votre ID.',
            logic)
        self.assertIn("'current': 'Nom actuel'", logic)
        self.assertIn('Créer ce nom', logic)


class PresentationTests(unittest.TestCase):
    def test_install_card_uses_theme_surface_and_foreground(self):
        home = HOME.read_text(encoding='utf-8')
        card = home.split('Widget buildInstallCard(')[1].split('void initState()')[0]
        self.assertTrue('color: cardColors.surface' in card)
        self.assertTrue('cardColors.onSurface' in card)
        self.assertIn('seedColor: cardColors.secondary', card)
        self.assertRegex(card, r'backgroundColor:\s*const Color\(0xFF4FBB85\)')
        self.assertRegex(card, r'foregroundColor:\s*const Color\(0xFF10261B\)')
        self.assertFalse('0xFF171F1C' in card)
        self.assertIn('onTap: onPressed', card)

    def test_connection_help_is_localized_and_does_not_replace_parser(self):
        connection = CONNECTION.read_text()
        self.assertTrue("translate('komi_connection_help')" in connection)
        self.assertTrue("translate('komi_connection_help_title')" in connection)
        self.assertIn('getConnectionPageTitle(context, false)', connection)
        self.assertIn('inputFormatters: [IDTextInputFormatter()]', connection)
        self.assertIn('var id = _idController.id;', connection)

    def test_new_keys_have_nonempty_english_and_french_resources(self):
        for language in ('en', 'fr'):
            resource = (ROOT / 'src/lang' / (language + '.rs')).read_text()
            for key in ('komi_home_device_name',
                        'komi_connection_help_title', 'komi_connection_help'):
                self.assertEqual(resource.count('("' + key + '",'), 1, key)
                self.assertNotIn('("' + key + '", "")', resource)
            self.assertNotIn('komi_home_device_name_help', resource)
            self.assertIn('("komi_device_name", "Alias")', resource)
        en = (ROOT / 'src/lang/en.rs').read_text()
        fr = (ROOT / 'src/lang/fr.rs').read_text()
        self.assertNotIn('not available yet', en)
        self.assertNotIn('ne sont pas encore disponibles', fr)


if __name__ == '__main__':
    unittest.main()
