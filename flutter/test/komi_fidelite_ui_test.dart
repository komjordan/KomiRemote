import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/desktop/komi_settings_layout.dart';
import 'package:flutter_hbb/desktop/widgets/transfer_job_view.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const path = r'C:\Users\komitest\Documents\Envoi Atelier\Archive-projet.bin';

  test('a transfer title prefers the file name and keeps the path', () {
    expect(transferJobDisplayName('Archive-projet.bin', path),
        'Archive-projet.bin');
    expect(transferJobTooltip('Archive-projet.bin', path), path);
    expect(
      transferJobDisplayName('',
          '/home/komi-fidelite-home/Documents/Envoi Atelier/Inventaire.csv'),
      'Inventaire.csv',
    );
    expect(transferJobDisplayName('notes.txt', 'notes.txt'), 'notes.txt');
    expect(transferJobTooltip('notes.txt', 'notes.txt'), isNull);
    expect(
      transferJobDisplayName(r'C:\Atelier\Sauvegardes\', ''),
      'Sauvegardes',
    );
  });

  testWidgets('the visible transfer title is the file name', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 160,
          child:
              TransferJobTitle(fileName: 'Archive-projet.bin', jobName: path),
        ),
      ),
    ));
    expect(find.text('Archive-projet.bin'), findsOneWidget);
    expect(find.textContaining('...'), findsNothing);
    expect(find.textContaining(r'Users'), findsNothing);
    expect(find.byTooltip(path), findsOneWidget);
  });

  testWidgets('percent and speed stay apart at every width', (tester) async {
    for (final width in [72.0, 160.0, 280.0, 640.0]) {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: const TransferProgressReadout(
                percentText: '51%',
                speedText: '13.38 MB/s',
                percent: 0.51,
                progressColor: Color(0xFF4FBB85),
                backgroundColor: Color(0xFF2A2D33),
              ),
            ),
          ),
        ),
      ));
      await tester.pump();
      final percent = tester.getRect(find.text('51%'));
      final speed = tester.getRect(find.text('13.38 MB/s'));
      expect(percent.overlaps(speed), isFalse, reason: 'width $width');
      expect(speed.left - percent.right, greaterThanOrEqualTo(8),
          reason: 'width $width');
      expect(percent.left, lessThan(speed.left), reason: 'width $width');
    }
  });

  testWidgets('settings cards grow on a wide window and shrink on a small one',
      (tester) async {
    tester.view.physicalSize = const Size(1600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    // The route may add its own ColoredBox. Measure the card probe only.
    const probe = Key('komi-settings-card-probe');

    Future<Size> slot(double width) async {
      await tester.pumpWidget(MaterialApp(
        home: Center(
          child: SizedBox(
            width: width,
            height: 40,
            child: const KomiSettingsCardSlot(
              child: SizedBox(
                height: 20,
                child: ColoredBox(
                  key: probe,
                  color: Color(0xFF4FBB85),
                ),
              ),
            ),
          ),
        ),
      ));
      return tester.getSize(find.byKey(probe));
    }

    final wide = await slot(1200);
    expect(wide.width, kKomiSettingsCardMaxWidth);
    expect(kKomiSettingsCardMaxWidth, 980);
    final wideBox = tester.getRect(find.byKey(probe));
    final wideSlot = tester.getRect(find.byType(KomiSettingsCardSlot));
    expect(wideBox.center.dx, closeTo(wideSlot.center.dx, 1));
    final narrow = await slot(420);
    expect(narrow.width, 420);
    expect(narrow.width, lessThan(540));
  });

  test('the desktop pages use the new transfer, host and update copy', () {
    final transfer =
        File('lib/desktop/pages/file_manager_page.dart').readAsStringSync();
    expect(transfer, contains('TransferJobTitle('));
    expect(transfer, contains('TransferProgressReadout('));
    expect(transfer, isNot(contains('TextOverflowPosition.start')));

    final host = File('lib/desktop/pages/server_page.dart').readAsStringSync();
    expect(host, contains('text: "Audio Input"'));
    expect(host, isNot(contains('text: "Audio input"')));
    expect(host, contains("text: 'Video input'"));
    expect(host, contains('translate("On")'));
    expect(host, contains('translate("Off")'));
    expect(host, contains('translate("Port forward")'));
    expect(host, isNot(contains('"ON"')));
    expect(host, isNot(contains('"OFF"')));

    final fr = File('../src/lang/fr.rs').readAsStringSync();
    expect(fr, contains('("Audio Input", "Entrée audio")'));
    expect(fr, contains('("Video input", "Entrée vidéo")'));
    expect(fr, contains('("Port forward", "Redirection de port")'));
    expect(fr, contains('("On", "Activé")'));
    expect(fr, contains('("Off", "Désactivé")'));

    final settings =
        File('lib/desktop/pages/desktop_setting_page.dart').readAsStringSync();
    expect(settings, contains('KomiSettingsCardSlot('));
    expect(settings, contains('const KomiAboutPage()'));
    expect(settings, contains('KomiSettingsBody('));
    expect(settings, contains('KomiSettingsNavTile('));
    expect(settings, isNot(contains('Fait avec cœur')));
    expect(settings, isNot(contains('Éditeur : Axel')));
    expect(settings, isNot(contains('_kCardFixedWidth')));

    final about =
        File('lib/desktop/pages/komi_about_page.dart').readAsStringSync();
    expect(about, contains('komiCheckForUpdateNow'));
    expect(about, contains('kKomiAboutUpdateLabel'));
    final aboutLogic =
        File('lib/desktop/komi_about_logic.dart').readAsStringSync();
    expect(aboutLogic, contains('Rechercher une mise à jour'));

    final update = File('lib/desktop/komi_update.dart').readAsStringSync();
    expect(update, contains('komiCheckForUpdateNow'));
    expect(update, contains('komiFetchLatestRelease'));
    expect(update, contains('..followRedirects = false'));
    expect(update, contains('komiIsAllowedUpdateUri'));
    expect(update, contains('LaunchMode.externalApplication'));
    expect(update, isNot(contains('Process.run')));
    expect(update, isNot(contains('Process.start')));

    final readme = File('../README.md').readAsStringSync();
    expect(readme, contains('depuis la page À propos'));
    expect(readme, contains('komjordan/KomiRemote'));
  });
}
