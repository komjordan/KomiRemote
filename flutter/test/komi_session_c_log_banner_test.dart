import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/desktop/komi_connection_log.dart';
import 'package:flutter_hbb/desktop/komi_connection_log_view.dart';
import 'package:flutter_hbb/desktop/widgets/komi_portable_banner.dart';
import 'package:flutter_test/flutter_test.dart';

late Directory _preparedDir;
late KomiConnectionLog _preparedLog;
late KomiConnectionLog _emptyLog;
late KomiConnectionLog _pollLog;

void main() {
  test('french journal copy matches the mockup and stays plain', () {
    final copy = komiLogCopyForLocale(
      'fr_FR',
      translate: (_) => 'Journal de connexion',
    );
    expect(copy.title, 'Journal des connexions');
    expect(copy.all, 'Toutes');
    expect(copy.incoming, 'Entrantes');
    expect(copy.outgoing, 'Sortantes');
    expect(copy.incomingOne, 'Entrante');
    expect(copy.outgoingOne, 'Sortante');
    expect(copy.collapse, 'Réduire');
    expect(copy.expand, 'Développer');
    expect(copy.columnDirection, 'Sens');
    expect(copy.columnPeer, 'Poste / ID');
    expect(copy.columnWhen, 'Date et heure');
    expect(copy.columnDuration, 'Durée');
    expectPlainFrench(<String>[
      copy.title,
      copy.all,
      copy.incoming,
      copy.outgoing,
      copy.collapse,
      copy.expand,
      copy.columnDirection,
      copy.columnPeer,
      copy.columnWhen,
      copy.columnDuration,
      copy.empty,
      copy.inProgress,
      copy.interrupted,
    ]);
  });

  test('other languages keep translated labels and english columns', () {
    final english = komiLogCopyForLocale('en_US', translate: (key) {
      if (key == 'komi_connection_log') return 'Connection log';
      if (key == 'komi_log_collapse') return 'Collapse';
      if (key == 'komi_log_expand') return 'Show log';
      return key;
    });
    expect(english.title, 'Connection log');
    expect(english.collapse, 'Collapse');
    expect(english.expand, 'Show log');
    expect(english.columnDirection, 'Direction');

    final german = komiLogCopyForLocale('de', translate: (key) => key);
    expect(german.title, kKomiLogCopyEn.title);
    expect(german.columnPeer, 'Computer / ID');
    expect(komiLogCopyForLocale('fr-CA').title, kKomiLogTitleFr);
  });

  test('peer column groups the id and skips a duplicate name', () {
    expect(
      komiLogPeerParts('PC Bureau', '123456701').title,
      'PC Bureau',
    );
    expect(komiLogPeerParts('PC Bureau', '123456701').id, '123 456 701');
    expect(komiLogPeerParts('', '123456702').title, '123 456 702');
    expect(komiLogPeerParts('', '123456702').id, isEmpty);
    expect(komiLogPeerParts('123 456 703', '123456703').id, isEmpty);
    expect(komiLogPeerParts('Poste salon', 'bureau-1').id, 'bureau-1');
  });

  test('journal columns follow the 900 and 1400 mockups', () {
    expect(kKomiLogColumnFlexNarrow, <int>[23, 29, 28, 20]);
    expect(kKomiLogColumnFlexWide, <int>[18, 36, 26, 20]);
    expect(komiLogCardIsNarrow(799), isTrue);
    expect(komiLogCardIsNarrow(800), isFalse);
    expect(komiLogColumnFlex(616), kKomiLogColumnFlexNarrow);
    expect(komiLogColumnFlex(1084), kKomiLogColumnFlexWide);
    expect(komiLogPeerIdGap(616), kKomiLogPeerIdGapNarrow);
    expect(komiLogPeerIdGap(1084), kKomiLogPeerIdGapWide);
    expect(kKomiLogPeerIdGapNarrow, 6);
    expect(kKomiLogPeerIdGapWide, 7);
  });

  test('duration label uses the persistent seconds', () {
    const copy = kKomiLogCopyFr;
    final open = KomiConnectionLogEntry(
      id: 'open',
      direction: KomiConnectionDirection.incoming,
      peerId: '1',
      peerName: 'Salon',
      startedAt: DateTime.utc(2027, 1, 2, 8, 15),
    );
    expect(komiLogDurationLabel(open, copy), 'En cours');
    final interrupted = KomiConnectionLogEntry(
      id: 'stopped',
      direction: KomiConnectionDirection.outgoing,
      peerId: '3',
      peerName: 'Atelier',
      startedAt: DateTime.utc(2027, 1, 2, 10, 24),
      interrupted: true,
    );
    expect(interrupted.inProgress, isFalse);
    expect(interrupted.endedAt, isNull);
    expect(interrupted.durationSeconds, isNull);
    expect(komiLogDurationLabel(interrupted, copy), 'Interrompue');
    expect(komiLogDurationLabel(interrupted, kKomiLogCopyEn), 'Interrupted');
    final closed = KomiConnectionLogEntry(
      id: 'closed',
      direction: KomiConnectionDirection.outgoing,
      peerId: '2',
      peerName: 'Bureau',
      startedAt: DateTime.utc(2027, 1, 2, 8, 42),
      endedAt: DateTime.utc(2027, 1, 2, 9, 6, 12),
      durationSeconds: 24 * 60 + 12,
    );
    expect(komiLogDurationLabel(closed, copy), '24 min 12 s');
    expect(
      komiFormatLogDuration(8 * 60 + 5),
      '8 min 05 s',
    );
  });

  test('windows path boundary ignores case, slashes and the long prefix', () {
    expect(
      komiWindowsPathIsInside(
        r'\\?\C:\Program Files\KomiRemote\KomiRemote.exe',
        r'C:/Program Files/KomiRemote',
      ),
      isTrue,
    );
    expect(
      komiWindowsPathIsInside(
        r'C:\Program Files\KomiRemote2\KomiRemote.exe',
        r'C:\Program Files\KomiRemote',
      ),
      isFalse,
    );
    expect(
      komiNormalizeWindowsPath('C:\\Program Files\\\\KomiRemote\\'),
      r'c:\program files\komiremote',
    );
  });

  test('current binary is installed only when it is the installed copy', () {
    final installed = _facts(
      current: r'C:\Program Files\KomiRemote\KomiRemote.exe',
      registered: r'C:\Program Files\KomiRemote',
      directory: r'C:\Program Files\KomiRemote',
      exe: r'C:\Program Files\KomiRemote\KomiRemote.exe',
      file: true,
      service: true,
    );
    expect(komiCurrentBinaryIsInstalled(installed), isTrue);

    final portableBesideInstall = _facts(
      current: r'D:\Telechargements\KomiRemote.exe',
      registered: r'C:\Program Files\KomiRemote',
      directory: r'C:\Program Files\KomiRemote',
      exe: r'C:\Program Files\KomiRemote\KomiRemote.exe',
      file: true,
      service: true,
    );
    expect(komiCurrentBinaryIsInstalled(portableBesideInstall), isFalse);

    final packerOnInstalledBinary = _facts(
      current: r'C:\Program Files\KomiRemote\KomiRemote.exe',
      registered: r'C:\Program Files\KomiRemote',
      directory: r'C:\Program Files\KomiRemote',
      exe: r'C:\Program Files\KomiRemote\KomiRemote.exe',
      file: true,
      service: true,
      portableRuntimeName: 'KomiRemote.exe',
    );
    expect(komiCurrentBinaryIsInstalled(packerOnInstalledBinary), isTrue);

    final packerBesideInstall = _facts(
      current: r'D:\Telechargements\KomiRemote.exe',
      registered: r'C:\Program Files\KomiRemote',
      directory: r'C:\Program Files\KomiRemote',
      exe: r'C:\Program Files\KomiRemote\KomiRemote.exe',
      file: true,
      service: true,
      portableRuntimeName: 'KomiRemote.exe',
    );
    expect(komiCurrentBinaryIsInstalled(packerBesideInstall), isFalse);

    final inheritedRegistryOnly = _facts(
      current: r'C:\Program Files\KomiRemote\KomiRemote.exe',
      registered: r'C:\Program Files\KomiRemote',
      directory: r'C:\Program Files\KomiRemote',
      exe: r'C:\Program Files\KomiRemote\KomiRemote.exe',
      file: true,
      service: false,
      portableRuntimeName: 'KomiRemote.exe',
    );
    expect(komiCurrentBinaryIsInstalled(inheritedRegistryOnly), isTrue);

    final copiedWithoutService = _facts(
      current: r'C:\Program Files\KomiRemote\KomiRemote.exe',
      registered: '',
      directory: r'C:\Program Files\KomiRemote',
      exe: r'C:\Program Files\KomiRemote\KomiRemote.exe',
      file: true,
      service: false,
    );
    expect(komiCurrentBinaryIsInstalled(copiedWithoutService), isFalse);

    final serviceWithoutRegistry = _facts(
      current: r'C:\Program Files\KomiRemote\KomiRemote.exe',
      registered: '',
      directory: r'C:\Program Files\KomiRemote',
      exe: r'C:\Program Files\KomiRemote\KomiRemote.exe',
      file: true,
      service: true,
    );
    expect(komiCurrentBinaryIsInstalled(serviceWithoutRegistry), isTrue);

    final freshPortable = _facts(
      current: r'C:\Users\Alex\Downloads\KomiRemote.exe',
      registered: '',
      directory: r'C:\Program Files\KomiRemote',
      exe: r'C:\Program Files\KomiRemote\KomiRemote.exe',
      file: false,
      service: false,
    );
    expect(komiCurrentBinaryIsInstalled(freshPortable), isFalse);
  });

  test('missing install facts fall back to the previous file check', () {
    final legacy = komiInstallFactsFromJson(
      '',
      currentExecutable: r'D:\KomiRemote.exe',
      portableRuntimeName: '',
      legacyInstallFileExists: true,
    );
    expect(legacy.available, isFalse);
    expect(komiCurrentBinaryIsInstalled(legacy), isTrue);

    final broken = komiInstallFactsFromJson(
      '{not json',
      currentExecutable: r'D:\KomiRemote.exe',
      portableRuntimeName: '',
      legacyInstallFileExists: false,
    );
    expect(broken.available, isFalse);
    expect(komiCurrentBinaryIsInstalled(broken), isFalse);

    final inheritedWithoutFacts = komiInstallFactsFromJson(
      '',
      currentExecutable: r'C:\Program Files\KomiRemote\KomiRemote.exe',
      portableRuntimeName: 'KomiRemote.exe',
      legacyInstallFileExists: true,
    );
    expect(inheritedWithoutFacts.available, isFalse);
    expect(komiCurrentBinaryIsInstalled(inheritedWithoutFacts), isFalse);

    final parsed = komiInstallFactsFromJson(
      jsonEncode(<String, Object>{
        'registeredLocation': r'C:\Program Files\KomiRemote',
        'installDirectory': r'C:\Program Files\KomiRemote',
        'installExe': r'C:\Program Files\KomiRemote\KomiRemote.exe',
        'installFileExists': true,
        'serviceInstalled': false,
      }),
      currentExecutable: r'C:\Program Files\KomiRemote\KomiRemote.exe',
      portableRuntimeName: '',
      legacyInstallFileExists: false,
    );
    expect(parsed.available, isTrue);
    expect(parsed.serviceInstalled, isFalse);
    expect(komiCurrentBinaryIsInstalled(parsed), isTrue);
  });

  test('help card choice shows the portable banner only for this binary', () {
    expect(
      komiWindowsHelpCardChoice(
        isKomiRemote: true,
        installationDisabled: false,
        legacyInstalled: true,
        serviceInstalled: true,
        serviceStopped: false,
        outgoingOnly: false,
        binaryInstalled: false,
      ),
      KomiHelpCardChoice.portableBanner,
    );
    expect(
      komiWindowsHelpCardChoice(
        isKomiRemote: true,
        installationDisabled: false,
        legacyInstalled: false,
        serviceInstalled: false,
        serviceStopped: false,
        outgoingOnly: false,
        binaryInstalled: false,
      ),
      KomiHelpCardChoice.portableBanner,
    );
    expect(
      komiWindowsHelpCardChoice(
        isKomiRemote: true,
        installationDisabled: false,
        legacyInstalled: true,
        serviceInstalled: false,
        serviceStopped: false,
        outgoingOnly: false,
        binaryInstalled: true,
      ),
      KomiHelpCardChoice.daemonInstall,
    );
    expect(
      komiWindowsHelpCardChoice(
        isKomiRemote: true,
        installationDisabled: false,
        legacyInstalled: true,
        serviceInstalled: true,
        serviceStopped: false,
        outgoingOnly: false,
        binaryInstalled: true,
      ),
      KomiHelpCardChoice.none,
    );
    expect(
      komiWindowsHelpCardChoice(
        isKomiRemote: true,
        installationDisabled: true,
        legacyInstalled: false,
        serviceInstalled: false,
        serviceStopped: false,
        outgoingOnly: false,
        binaryInstalled: false,
      ),
      KomiHelpCardChoice.none,
    );
    expect(
      komiWindowsHelpCardChoice(
        isKomiRemote: false,
        installationDisabled: false,
        legacyInstalled: false,
        serviceInstalled: false,
        serviceStopped: false,
        outgoingOnly: true,
        binaryInstalled: false,
      ),
      KomiHelpCardChoice.systemInstall,
    );
    expect(
      komiWindowsHelpCardChoice(
        isKomiRemote: false,
        installationDisabled: false,
        legacyInstalled: true,
        serviceInstalled: false,
        serviceStopped: false,
        outgoingOnly: false,
        binaryInstalled: false,
      ),
      KomiHelpCardChoice.daemonInstall,
    );
    expect(
      komiWindowsHelpCardChoice(
        isKomiRemote: true,
        installationDisabled: false,
        legacyInstalled: true,
        serviceInstalled: false,
        serviceStopped: true,
        outgoingOnly: false,
        binaryInstalled: true,
      ),
      KomiHelpCardChoice.none,
    );
    expect(
      komiWindowsHelpCardChoice(
        isKomiRemote: true,
        installationDisabled: false,
        legacyInstalled: false,
        serviceInstalled: false,
        serviceStopped: false,
        outgoingOnly: false,
        binaryInstalled: false,
        hideHelpCards: true,
      ),
      KomiHelpCardChoice.none,
    );
    expect(
      komiWindowsHelpCardChoice(
        isKomiRemote: true,
        installationDisabled: false,
        legacyInstalled: true,
        serviceInstalled: false,
        serviceStopped: false,
        outgoingOnly: false,
        binaryInstalled: true,
        hideHelpCards: true,
      ),
      KomiHelpCardChoice.daemonInstall,
    );
  });

  test('french portable banner uses the mockup sentence', () {
    final french = komiPortableCopyForLocale(
      'fr',
      translate: (_) => 'RustDesk n’est pas installé.',
    );
    expect(french.title, kKomiPortableTitleFr);
    expect(french.message, kKomiPortableBannerFr);
    expect(french.action, 'Installer');
    expectPlainFrench(<String>[french.title, french.message, french.action]);

    final german = komiPortableCopyForLocale('de_DE', translate: (key) {
      if (key == 'install_tip') {
        return 'RustDesk ist nicht installiert.';
      }
      if (key == 'Install') return 'Installieren';
      return key;
    });
    expect(german.title, kKomiPortableTitleEn);
    expect(german.message, 'Komi Remote ist nicht installiert.');
    expect(german.message.contains('RustDesk'), isFalse);
    expect(german.action, 'Installieren');

    final missing = komiPortableCopyForLocale('en', translate: (key) => key);
    expect(missing.message, kKomiPortableBannerEn);
    expect(missing.action, 'Install');
  });

  group('journal widgets', () {
    setUp(() async {
      _preparedDir = await Directory.systemTemp.createTemp('komi_log_view_');
      // The open row belongs to this log. The lock stays held, so a reload
      // keeps it in progress instead of treating it as an abandoned session.
      const owner = 'view-test-owner';
      _preparedLog = KomiConnectionLog(
        directory: _preparedDir,
        ownerToken: owner,
      );
      await _preparedLog.begin(
        direction: KomiConnectionDirection.outgoing,
        peerId: '1',
        peerName: 'Verrou',
      );
      await _writeJournal(_preparedDir, openOwnerToken: owner);
      await _preparedLog.load();

      final emptyDir = await Directory.systemTemp.createTemp('komi_log_empty_');
      addTearDown(() async {
        if (await emptyDir.exists()) await emptyDir.delete(recursive: true);
      });
      _emptyLog = KomiConnectionLog(directory: emptyDir);
      await _emptyLog.load();

      final pollDir = await Directory.systemTemp.createTemp('komi_log_poll_');
      addTearDown(() async {
        if (await pollDir.exists()) await pollDir.delete(recursive: true);
      });
      _pollLog = KomiConnectionLog(directory: pollDir);
      await _pollLog.load();
    });

    tearDown(() async {
      _preparedLog.stopPolling();
      _emptyLog.stopPolling();
      _pollLog.stopPolling();
      _preparedLog.dispose();
      _emptyLog.dispose();
      _pollLog.dispose();
      if (await _preparedDir.exists()) {
        await _preparedDir.delete(recursive: true);
      }
    });

    testWidgets('journal table filters the persistent log and collapses',
        (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        final log = _preparedLog;
        expect(log.entries, hasLength(3));

        await tester.pumpWidget(_app(
          KomiConnectionLogBand(log: log, copy: kKomiLogCopyFr, poll: false),
        ));

        expect(find.text('Journal des connexions'), findsOneWidget);
        expect(find.byIcon(Icons.event_note_outlined), findsNothing);
        final logIcon = tester.widget<KomiConnectionLogIcon>(
          find.byType(KomiConnectionLogIcon),
        );
        expect(logIcon.color, KomiPalette.dark.accent);
        expect(logIcon.size, 18);
        expect(find.text('Sens'), findsOneWidget);
        expect(find.text('Poste / ID'), findsOneWidget);
        expect(find.text('Date et heure'), findsOneWidget);
        expect(find.text('Durée'), findsOneWidget);
        expect(find.text('Toutes'), findsOneWidget);
        expect(find.text('Entrantes'), findsOneWidget);
        expect(find.text('Sortantes'), findsOneWidget);
        expect(find.text('Réduire'), findsNothing);
        expect(find.byTooltip('Réduire'), findsOneWidget);
        expect(find.bySemanticsLabel('Réduire'), findsOneWidget);
        _expectCount(tester, '3');
        _expectColumns(tester, kKomiLogColumnFlexNarrow);
        expect(_peerIdGap(tester), kKomiLogPeerIdGapNarrow);
        expect(find.text('PC Bureau'), findsOneWidget);
        expect(find.text('123 456 701'), findsOneWidget);
        expect(find.text('Portable Sarah'), findsOneWidget);
        expect(find.text('123 456 702'), findsOneWidget);
        expect(find.text('24 min 12 s'), findsOneWidget);
        expect(find.text('8 min 05 s'), findsOneWidget);
        expect(find.text('En cours'), findsOneWidget);
        expect(find.text('Sortante'), findsNWidgets(2));
        expect(find.text('Entrante'), findsOneWidget);
        expect(
          tester.widget<Text>(find.text('Sortante').first).style?.color,
          KomiPalette.dark.accent,
        );
        expect(
          tester.widget<Text>(find.text('Entrante')).style?.color,
          KomiPalette.dark.incoming,
        );
        expect(
          tester.widget<Text>(find.text('Toutes')).style?.color,
          KomiPalette.dark.text,
        );
        expect(
          tester.widget<Text>(find.text('Entrantes')).style?.color,
          KomiPalette.dark.muted,
        );

        await tester.tap(find.text('Entrantes'));
        await tester.pump();
        expect(find.text('Portable Sarah'), findsOneWidget);
        expect(find.text('PC Bureau'), findsNothing);
        expect(find.text('PC Salon'), findsNothing);
        _expectCount(tester, '1');
        expect(
          tester.widget<Text>(find.text('Entrantes')).style?.color,
          KomiPalette.dark.text,
        );

        await tester.tap(find.byTooltip('Réduire'));
        await tester.pump();
        expect(find.text('Sens'), findsNothing);
        expect(find.text('Entrantes'), findsNothing);
        expect(find.text('Développer'), findsNothing);
        expect(find.byTooltip('Développer'), findsOneWidget);
        expect(find.bySemanticsLabel('Développer'), findsOneWidget);
        _expectCount(tester, '1');
        expect(find.text('Portable Sarah'), findsNothing);

        await tester.tap(find.text('Journal des connexions'));
        await tester.pump();
        expect(find.text('Sens'), findsOneWidget);
        expect(find.text('Développer'), findsNothing);
        expect(find.byTooltip('Réduire'), findsOneWidget);
        expect(find.text('Réduire'), findsNothing);
        expect(find.text('Portable Sarah'), findsOneWidget);

        await tester.tap(find.byTooltip('Réduire'));
        await tester.pump();
        await tester.tap(find.byTooltip('Développer'));
        await tester.pump();
        expect(find.byTooltip('Réduire'), findsOneWidget);
        expect(find.text('Poste / ID'), findsOneWidget);
      } finally {
        semantics.dispose();
      }
    });

    testWidgets('wide journal keeps the collapse word and wide columns',
        (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final log = _preparedLog;
      await tester.pumpWidget(_app(
        KomiConnectionLogBand(log: log, copy: kKomiLogCopyFr, poll: false),
      ));

      expect(find.byKey(const Key('komi-log-count')), findsNothing);
      expect(find.text('Réduire'), findsOneWidget);
      expect(find.byTooltip('Réduire'), findsNothing);
      expect(find.byIcon(Icons.keyboard_arrow_down), findsOneWidget);
      _expectColumns(tester, kKomiLogColumnFlexWide);
      expect(_peerIdGap(tester), kKomiLogPeerIdGapWide);

      await tester.tap(find.text('Réduire'));
      await tester.pump();
      expect(find.text('Développer'), findsOneWidget);
      expect(find.text('Sens'), findsNothing);
      expect(find.byIcon(Icons.keyboard_arrow_up), findsOneWidget);

      await tester.tap(find.text('Développer'));
      await tester.pump();
      expect(find.text('Réduire'), findsOneWidget);
      expect(find.text('PC Bureau'), findsOneWidget);
    });

    testWidgets('empty persistent journal keeps the column headers',
        (tester) async {
      final log = _emptyLog;
      await tester.pumpWidget(_app(
        KomiConnectionLogBand(log: log, copy: kKomiLogCopyFr, poll: false),
      ));
      expect(log.entries, isEmpty);
      expect(find.text('Aucune connexion enregistrée'), findsOneWidget);
      expect(find.text('Durée'), findsOneWidget);
      _expectCount(tester, '0');
    });

    testWidgets('journal poll stops when the view is removed', (tester) async {
      final log = _pollLog;
      await tester.pumpWidget(_app(
        KomiConnectionLogBand(log: log, copy: kKomiLogCopyFr),
      ));
      expect(log.debugPollingActive, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(log.debugPollingActive, isFalse);
    });
  });

  testWidgets('portable banner shows the mockup text and installs',
      (tester) async {
    var installs = 0;
    await tester.pumpWidget(_app(
      SizedBox(
        width: 280,
        child: KomiPortableBanner(
          copy: kKomiPortableCopyFr,
          onInstall: () => installs++,
        ),
      ),
    ));
    expect(find.text(kKomiPortableTitleFr), findsOneWidget);
    expect(find.text(kKomiPortableBannerFr), findsOneWidget);
    expect(find.text('Installer'), findsOneWidget);
    expect(find.byIcon(Icons.install_desktop_outlined), findsOneWidget);
    final title = tester.widget<Text>(find.text(kKomiPortableTitleFr));
    expect(title.textAlign, TextAlign.center);
    expect(title.style?.fontSize, 12);
    expect(title.style?.color, KomiPalette.dark.muted);
    final outer = tester.widgetList<Padding>(find.byType(Padding)).firstWhere(
          (padding) => padding.child is DecoratedBox,
        );
    expect(outer.padding, const EdgeInsets.fromLTRB(12, 12, 12, 12));
    final button = tester.getSize(find.byType(ElevatedButton));
    expect(button.width, 150);
    expect(button.height, 40);
    final box = tester.widget<DecoratedBox>(
      find
          .ancestor(
            of: find.text(kKomiPortableBannerFr),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    final decoration = box.decoration as BoxDecoration;
    expect(decoration.color, KomiPalette.dark.card);
    expect(decoration.borderRadius, BorderRadius.circular(10));
    final side = (decoration.border! as Border).top;
    expect(side.color.red, 0x4F);
    expect(side.color.green, 0xBB);
    expect(side.color.blue, 0x85);
    expect(side.color.opacity, closeTo(0.55, 0.02));
    await tester.tap(find.text('Installer'));
    expect(installs, 1);
  });

  testWidgets('portable banner follows the light palette', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(brightness: Brightness.light),
      home: Scaffold(
        body: KomiPortableBanner(
          copy: kKomiPortableCopyFr,
          onInstall: () {},
        ),
      ),
    ));
    final icon =
        tester.widget<Icon>(find.byIcon(Icons.install_desktop_outlined));
    expect(icon.color, KomiPalette.light.accent);
    expect(icon.size, 20);
  });
}

void _expectCount(WidgetTester tester, String value) {
  final count = tester.widget<Text>(find.byKey(const Key('komi-log-count')));
  expect(count.data, value);
  expect(count.style?.fontSize, 11);
  expect(count.style?.fontWeight, FontWeight.w400);
  expect(count.style?.color, KomiPalette.dark.muted);
  final title = tester.getRect(find.text('Journal des connexions'));
  final countRect = tester.getRect(find.byKey(const Key('komi-log-count')));
  expect(countRect.left, greaterThan(title.right));
  expect(countRect.left - title.right, closeTo(8, 1));
  if (find.text('Toutes').evaluate().isNotEmpty) {
    final filters = tester.getRect(find.text('Toutes'));
    expect(countRect.right, lessThan(filters.left));
  }
}

void _expectColumns(WidgetTester tester, List<int> flex) {
  final header =
      find.ancestor(of: find.text('Sens'), matching: find.byType(Row)).first;
  final headerFlex = tester
      .widgetList<Expanded>(
        find.descendant(of: header, matching: find.byType(Expanded)),
      )
      .map((cell) => cell.flex)
      .toList();
  expect(headerFlex, flex);

  final rows = find.ancestor(
    of: find.text('Sortante').first,
    matching: find.byType(Row),
  );
  List<int>? rowFlex;
  for (var i = 0; i < rows.evaluate().length; i++) {
    final values = tester
        .widgetList<Expanded>(
          find.descendant(of: rows.at(i), matching: find.byType(Expanded)),
        )
        .map((cell) => cell.flex)
        .toList();
    if (values.length == 4) {
      rowFlex = values;
      break;
    }
  }
  expect(rowFlex, flex);
}

double _peerIdGap(WidgetTester tester) {
  final row = find
      .ancestor(of: find.text('123 456 701'), matching: find.byType(Row))
      .first;
  final gap = tester.widget<SizedBox>(
    find.descendant(of: row, matching: find.byType(SizedBox)).first,
  );
  return gap.width!;
}

void expectPlainFrench(List<String> values) {
  for (final value in values) {
    expect(value.contains('!'), isFalse, reason: value);
    expect(value.contains('—'), isFalse, reason: value);
    expect(value.contains('–'), isFalse, reason: value);
  }
}

KomiInstallFacts _facts({
  required String current,
  required String registered,
  required String directory,
  required String exe,
  required bool file,
  required bool service,
  String portableRuntimeName = '',
}) {
  return komiInstallFactsFromJson(
    jsonEncode(<String, Object>{
      'registeredLocation': registered,
      'installDirectory': directory,
      'installExe': exe,
      'installFileExists': file,
      'serviceInstalled': service,
    }),
    currentExecutable: current,
    portableRuntimeName: portableRuntimeName,
    legacyInstallFileExists: file,
  );
}

Future<void> _writeJournal(Directory dir, {String? openOwnerToken}) async {
  final bureau = DateTime.utc(2027, 1, 2, 8, 42);
  final sarah = DateTime.utc(2027, 1, 2, 8, 15);
  final salon = DateTime.utc(2027, 1, 2, 9, 0);
  final payload = <String, Object>{
    'version': 1,
    'entries': <Map<String, Object>>[
      <String, Object>{
        'id': 'out-1',
        'direction': 'outgoing',
        'peerId': '123456701',
        'peerName': 'PC Bureau',
        'startedAt': bureau.toIso8601String(),
        'endedAt': bureau
            .add(const Duration(minutes: 24, seconds: 12))
            .toIso8601String(),
        'durationSeconds': 24 * 60 + 12,
      },
      <String, Object>{
        'id': 'in-1',
        'direction': 'incoming',
        'peerId': '123456702',
        'peerName': 'Portable Sarah',
        'startedAt': sarah.toIso8601String(),
        'endedAt':
            sarah.add(const Duration(minutes: 8, seconds: 5)).toIso8601String(),
        'durationSeconds': 8 * 60 + 5,
      },
      <String, Object>{
        'id': 'open-1',
        'direction': 'outgoing',
        'peerId': '123456703',
        'peerName': 'PC Salon',
        'startedAt': salon.toIso8601String(),
        if (openOwnerToken != null) 'ownerToken': openOwnerToken,
      },
    ],
  };
  await File('${dir.path}/$kKomiConnectionLogFileName')
      .writeAsString(jsonEncode(payload));
}

Widget _app(Widget child) {
  return MaterialApp(
    theme: ThemeData(brightness: Brightness.dark),
    home: Scaffold(body: child),
  );
}
