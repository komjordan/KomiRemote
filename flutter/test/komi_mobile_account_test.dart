import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _stay = r'(?:(?!SettingsSection\s*\()[\s\S])*?';

// The guarded entry is the next construct. A later entry does not count.
final _account = RegExp(
  r"if\s*\(\s*!bind\.isDisableAccount\(\)\s*&&\s*!isKomiRemote\s*\)\s*"
  r"SettingsSection\s*\(\s*title:\s*Text\s*\(\s*translate\(\s*'Account'\s*\)\s*\)"
  "${_stay}translate\\(\\s*'Login'\\s*\\)"
  "${_stay}translate\\(\\s*'Logout'\\s*\\)"
  "${_stay}loginDialog\\(\\)"
  "${_stay}logOutConfirmDialog\\(\\)",
);
final _deploy = RegExp(
  r"if\s*\(\s*isAndroid\s*&&\s*!bind\.isOutgoingOnly\(\)\s*&&\s*!isKomiRemote\s*\)\s*"
  r"SettingsTile\s*\(\s*title:\s*Text\s*\(\s*translate\(\s*'Deploy'\s*\)\s*\)"
  r"(?:(?!SettingsTile\s*[\(.])[\s\S])*?showDeployDialog\(\)",
);
final _powered = RegExp(
  r"if\s*\(\s*bind\.isCustomClient\(\)\s*&&\s*!isKomiRemote\s*\)\s*"
  r"Align\s*\(\s*alignment:\s*Alignment\.center\s*,\s*"
  r"child:\s*loadPowered\s*\(\s*context\s*\)",
);
final _needsDeploy = RegExp(
  r"if\s*\(\s*isAndroid\s*&&\s*!isKomiRemote\s*\)\s*\{\s*"
  r"platformFFI\.registerEventHandler\(\s*'android_needs_deploy'\s*,\s*"
  r"'android_needs_deploy'(?:(?!\})[\s\S])*?showDeployPromptDialog\(\)",
);

void main() {
  test('each Komi condition guards the next removed entry', () {
    expect(
        _account.hasMatch("if (!bind.isDisableAccount() && !isKomiRemote)\n"
            "SettingsSection(title: Text(translate('Other'))),\n"
            "if (!bind.isDisableAccount())\n"
            "SettingsSection(title: Text(translate('Account'))),"),
        isFalse);
    final settings = _read('lib/mobile/pages/settings_page.dart');
    _once(settings, _account, 'Account');
    _once(settings, RegExp(r"translate\(\s*'Account'\s*\)"), 'Account label');
    _once(settings, RegExp(r"translate\(\s*'Login'\s*\)"), 'Login label');
    _once(settings, RegExp(r"translate\(\s*'Logout'\s*\)"), 'Logout label');
    _once(settings, _deploy, 'Deploy');
    _once(settings, RegExp(r"translate\(\s*'Deploy'\s*\)"), 'Deploy label');
    _once(settings, _powered, 'powered by');
    _once(settings, RegExp(r'loadPowered\s*\('), 'powered by call');
    final mainSrc = _read('lib/main.dart');
    _once(mainSrc, _needsDeploy, 'android_needs_deploy');
    _once(mainSrc, RegExp(r"registerEventHandler\(\s*'android_needs_deploy'"),
        'android_needs_deploy call');
  });

  test('deploy dialogs return before they show or post', () {
    final dialog = _read('lib/mobile/widgets/deploy_dialog.dart');
    _once(
        dialog,
        _returnsBefore('showDeployPromptDialog', r'gFFI\.dialogManager\.show'),
        'showDeployPromptDialog');
    _once(dialog, _returnsBefore('showDeployDialog', r'mainDeployDevice'),
        'showDeployDialog');
  });

  test('mobile home keeps Connection and Android ServerPage', () {
    final home = _read('lib/mobile/pages/home_page.dart');
    _once(
        home,
        RegExp(r'void\s+initPages\(\)\s*\{[\s\S]*?'
            r'_pages\.add\(\s*ConnectionPage\([\s\S]*?'
            r'_pages\.add\(\s*SettingsPage\('),
        'ConnectionPage');
    _once(
        home,
        RegExp(r'void\s+initPages\(\)\s*\{[\s\S]*?'
            r'if\s*\(\s*isAndroid\s*&&\s*!bind\.isOutgoingOnly\(\)\s*\)\s*\{'
            r'[^}]*ServerPage\(\)[^}]*\}\s*_pages\.add\(\s*SettingsPage\('),
        'ServerPage');
    _once(
        home,
        RegExp(r'BottomNavigationBarItem\(\s*icon:\s*page\.icon\s*,\s*'
            r'label:\s*page\.title\s*\)'),
        'bottom tab');
    _once(
        _read('lib/mobile/pages/connection_page.dart'),
        RegExp(r'class\s+ConnectionPage\b(?:(?!\nclass\s)[\s\S])*?'
            r'final\s+title\s*=\s*translate\(\s*"Connection"\s*\)'),
        'Connection title');
  });
}

String _read(String path) => File(path).readAsStringSync();

void _once(String source, RegExp pattern, String label) {
  expect(pattern.allMatches(source), hasLength(1), reason: label);
}

RegExp _returnsBefore(String name, String later) =>
    RegExp('void\\s+$name\\s*\\(\\s*\\)\\s*\\{'
        '(?:\\s|//[^\\n]*\\n|/\\*[\\s\\S]*?\\*/)*'
        'if\\s*\\(\\s*isKomiRemote\\s*\\)\\s*return\\s*;'
        '(?:(?!\\nvoid\\s)[\\s\\S])*?'
        '$later');
