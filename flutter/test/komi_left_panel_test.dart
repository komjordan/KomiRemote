import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/desktop/komi_about_palette.dart';
import 'package:flutter_hbb/desktop/widgets/komi_left_panel_logic.dart';

void main() {
  group('largeur et couleurs du panneau', () {
    test('1400 est large, 900 est étroit, le mode entrant reste large', () {
      expect(komiLeftPanelWidthFor(1400), 280);
      expect(komiLeftPanelWidthFor(1100), 280);
      expect(komiLeftPanelWidthFor(1099), 260);
      expect(komiLeftPanelWidthFor(900), 260);
      expect(komiLeftPanelWidthFor(900, incomingOnly: true), 280);
    });

    test('les couleurs suivent la maquette C-final', () {
      expect(KomiLeftPalette.dark.panel, const Color(0xFF1E2126));
      expect(KomiLeftPalette.dark.card, const Color(0xFF25282E));
      expect(KomiLeftPalette.dark.line, const Color(0xFF353941));
      expect(KomiLeftPalette.dark.field, const Color(0xFF16181C));
      expect(KomiLeftPalette.light.panel, const Color(0xFFFFFFFF));
      expect(KomiLeftPalette.light.card, const Color(0xFFF1F2F4));
      expect(KomiLeftPalette.light.line, const Color(0xFFD9DDE2));
      expect(KomiLeftPalette.light.field, const Color(0xFFF6F7F9));
      expect(
          KomiLeftPalette.of(Brightness.dark).accent, const Color(0xFF4FBB85));
      expect(
          KomiLeftPalette.of(Brightness.light).accent, const Color(0xFF238454));
    });

    test('le dégradé du logo reprend À propos et reste lisible en clair', () {
      expect(KomiLogoZoneGradient.dark.top, KomiAboutPalette.dark.heroTop);
      expect(KomiLogoZoneGradient.dark.bottom, KomiAboutPalette.dark.heroBottom);
      expect(KomiLogoZoneGradient.dark.top, const Color(0xFF25302A));
      expect(KomiLogoZoneGradient.dark.bottom, const Color(0xFF23262B));
      expect(
          KomiLogoZoneGradient.of(Brightness.dark).top, const Color(0xFF25302A));
      final light = KomiLogoZoneGradient.of(Brightness.light);
      expect(light.top, KomiAboutPalette.light.heroTop);
      expect(light.bottom, KomiAboutPalette.light.heroBottom);
      expect(light.top, kKomiAboutGradientTopLight);
      expect(light.top, const Color(0xFFE4F5EC));
      expect(light.bottom, KomiLeftPalette.light.panel);
      final darkGradient = KomiLogoZoneGradient.dark.toLinear();
      expect(darkGradient.begin, Alignment.topCenter);
      expect(darkGradient.end, Alignment.bottomCenter);
      expect(darkGradient.colors, [
        KomiLogoZoneGradient.dark.top,
        KomiLogoZoneGradient.dark.bottom,
      ]);
      expect(
        _contrast(KomiLeftPalette.dark.text, KomiLogoZoneGradient.dark.top),
        greaterThan(4.5),
      );
      expect(
        _contrast(KomiLeftPalette.dark.accent, KomiLogoZoneGradient.dark.top),
        greaterThan(3),
      );
      expect(
        _contrast(KomiLeftPalette.light.text, light.top),
        greaterThan(4.5),
      );
      expect(
        _contrast(KomiLeftPalette.light.accent, light.top),
        greaterThan(3),
      );
      expect(light.top.computeLuminance(), greaterThan(0.7));
    });

    testWidgets('le bandeau du logo suit le thème, pas la section du nom',
        (tester) async {
      Future<LinearGradient> pump(Brightness brightness) async {
        final theme = ThemeData(brightness: brightness);
        await tester.pumpWidget(MaterialApp(
          theme: theme,
          darkTheme: theme,
          themeMode: brightness == Brightness.dark
              ? ThemeMode.dark
              : ThemeMode.light,
          themeAnimationDuration: Duration.zero,
          home: const Scaffold(
            body: KomiLogoZoneBackdrop(
              child: SizedBox(key: Key('logo-zone'), width: 280, height: 84),
            ),
          ),
        ));
        final box = tester.widget<DecoratedBox>(
          find.descendant(
            of: find.byType(KomiLogoZoneBackdrop),
            matching: find.byType(DecoratedBox),
          ),
        );
        return (box.decoration as BoxDecoration).gradient! as LinearGradient;
      }

      final dark = await pump(Brightness.dark);
      expect(dark.begin, Alignment.topCenter);
      expect(dark.end, Alignment.bottomCenter);
      expect(dark.colors, const [Color(0xFF25302A), Color(0xFF23262B)]);
      expect(tester.getSize(find.byKey(const Key('logo-zone'))).width, 280);

      final light = await pump(Brightness.light);
      expect(light.colors, const [Color(0xFFE4F5EC), Color(0xFFFFFFFF)]);
    });
  });

  group('libellés locaux', () {
    test('le français est choisi selon la langue, sans catalogue partagé', () {
      expect(komiLeftUsesFrench('fr'), isTrue);
      expect(komiLeftUsesFrench('fr_FR'), isTrue);
      expect(komiLeftUsesFrench('fr-CA'), isTrue);
      expect(komiLeftUsesFrench('FR'), isTrue);
      expect(komiLeftUsesFrench('en'), isFalse);
      expect(komiLeftUsesFrench('en_US'), isFalse);
      expect(
        komiLeftCopy('help', french: true),
        'Choisissez un nom facile à retenir, utilisable à la place de votre ID.',
      );
      expect(komiLeftCopy('address', french: true), 'Votre adresse / ID');
      expect(komiLeftCopy('create', french: true), 'Créer ce nom');
      expect(komiLeftCopy('current', french: true), 'Nom actuel');
      expect(komiLeftCopy('current', french: false), 'Current name');
      expect(komiLeftCopy('available', french: true), 'Nom disponible');
      expect(komiLeftCopy('available', french: false), 'Name available');
      expect(
        komiLeftCopy('manual', french: true),
        'Les connexions nécessitent une acceptation manuelle',
      );
      expect(
        komiLeftCopy('permanent', french: true),
        'Seul le mot de passe permanent est utilisé',
      );
      expect(kKomiLeftNameMaxLength, 16);
      expect(kKomiLeftPermanentPassword, 'use-permanent-password');
    });

    test(
        'aucun libellé français ne contient de point d’exclamation ni de tiret long',
        () {
      for (final copy in komiLeftFrenchCopies()) {
        expect(copy.contains('!'), isFalse, reason: copy);
        expect(copy.contains('—'), isFalse, reason: copy);
        expect(copy.contains('–'), isFalse, reason: copy);
        expect(copy.trim(), isNotEmpty);
      }
    });
  });

  group('états du nom', () {
    test('le champ vide ne promet rien', () {
      final view = _view(raw: '   ');
      expect(view.phase, KomiLeftNamePhase.idle);
      expect(view.status, isEmpty);
      expect(view.canCreate, isFalse);
      expect(view.length, 0);
    });

    test('un alias invalide ou réservé n’est jamais disponible', () {
      for (final raw in [
        'ab',
        '1atelier',
        'admin',
        'ADMIN',
        'komiremote',
        'a b'
      ]) {
        final view = _view(
          raw: raw,
          checkedAlias: normalizeKomiHomeAlias(raw),
          available: true,
        );
        expect(view.phase, KomiLeftNamePhase.invalid, reason: raw);
        expect(view.status, 'Nom invalide');
        expect(view.canCreate, isFalse);
      }
    });

    test('un alias valide non vérifié ne dit pas qu’il est disponible', () {
      final view = _view(raw: 'Atelier');
      expect(view.phase, KomiLeftNamePhase.idle);
      expect(view.status, isEmpty);
      expect(view.canCreate, isFalse);
      expect(view.length, 7);
    });

    test('le nom déjà enregistré bloque la création', () {
      final view = _view(
        raw: 'atelier',
        confirmedAlias: 'atelier',
        checkedAlias: 'atelier',
        available: true,
      );
      expect(view.phase, KomiLeftNamePhase.registered);
      expect(view.status, 'Nom déjà enregistré');
      expect(view.canCreate, isFalse);
      expect(view.operation, isNull);
    });

    test('un verrou ou un service absent empêche le statut disponible', () {
      final locked = _view(
        changeDisabled: true,
        checkedAlias: 'atelier',
        available: true,
      );
      expect(locked.phase, KomiLeftNamePhase.locked);
      expect(locked.status, 'Modification du nom désactivée');
      expect(locked.canCreate, isFalse);

      final offlineService = _view(
        serviceReady: false,
        checkedAlias: 'atelier',
        available: true,
      );
      expect(offlineService.phase, KomiLeftNamePhase.serviceUnavailable);
      expect(offlineService.status, 'Service de noms indisponible');
      expect(offlineService.canCreate, isFalse);
    });

    test('la vérification en cours masque une ancienne réponse', () {
      final view = _view(
        checking: true,
        checkingAlias: 'atelier',
        checkedAlias: 'atelier',
        available: true,
      );
      expect(view.phase, KomiLeftNamePhase.checking);
      expect(view.status, 'Vérification en cours');
      expect(view.canCreate, isFalse);
    });

    test('une erreur réelle n’est pas présentée comme une disponibilité', () {
      final view = _view(
        checkedAlias: 'atelier',
        available: true,
        errorText: '  Réponse non fiable  ',
      );
      expect(view.phase, KomiLeftNamePhase.error);
      expect(view.status, 'Réponse non fiable');
      expect(view.canCreate, isFalse);

      final emptyError = _view(
        checkedAlias: 'atelier',
        errorText: '   ',
      );
      expect(emptyError.phase, KomiLeftNamePhase.idle);
      expect(emptyError.status, isNot('Nom disponible'));
    });

    test(
        'disponible seulement si la réponse concerne cet alias et le serveur est joint',
        () {
      final offline = _view(
        checkedAlias: 'atelier',
        available: true,
        serverReady: false,
      );
      expect(offline.phase, KomiLeftNamePhase.offline);
      expect(offline.status, 'Connexion au serveur requise');
      expect(offline.canCreate, isFalse);

      final stale = _view(
        raw: 'atelier',
        checkedAlias: 'bureau',
        available: true,
      );
      expect(stale.phase, KomiLeftNamePhase.idle);
      expect(stale.status, isEmpty);

      final taken = _view(checkedAlias: 'atelier', available: false);
      expect(taken.phase, KomiLeftNamePhase.unavailable);
      expect(taken.status, 'Nom indisponible');
      expect(taken.canCreate, isFalse);

      final created = _view(checkedAlias: 'atelier', available: true);
      expect(created.phase, KomiLeftNamePhase.available);
      expect(created.status, 'Nom disponible');
      expect(created.canCreate, isTrue);
      expect(created.operation, 'register');

      final renamed = _view(
        confirmedAlias: 'bureau',
        checkedAlias: 'atelier',
        available: true,
      );
      expect(renamed.phase, KomiLeftNamePhase.available);
      expect(renamed.canCreate, isTrue);
      expect(renamed.operation, 'rename');
    });

    test('la version anglaise ne reprend pas le libellé français', () {
      final view = _view(
        french: false,
        checkedAlias: 'atelier',
        available: true,
      );
      expect(view.status, 'Name available');
    });
  });

  group('mot de passe à usage unique', () {
    test('le tiret du mode clic n’est pas un mot de passe', () {
      final view = komiLeftPasswordView(
        raw: '-',
        approveMode: 'click',
        verificationMethod: 'use-temporary-password',
        french: true,
      );
      expect(view.kind, KomiLeftPasswordKind.manualApproval);
      expect(view.hasSecret, isFalse);
      expect(view.secret, isNull);
      expect(
        view.status,
        'Les connexions nécessitent une acceptation manuelle',
      );
      expect(view.canReveal, isFalse);
      expect(view.canRefresh, isFalse);
      expect(view.canCopy, isFalse);
      expect(komiLeftMaskedPassword('-'), isEmpty);
      expect(komiLeftPasswordIsPlaceholder('  -  '), isTrue);
    });

    test('un secret encore présent en mode clic n’est pas affiché', () {
      final view = komiLeftPasswordView(
        raw: 'abcd1234',
        approveMode: 'click',
        verificationMethod: 'use-both-passwords',
        french: true,
      );
      expect(view.kind, KomiLeftPasswordKind.manualApproval);
      expect(view.secret, isNull);
      expect(view.canReveal, isFalse);
      expect(view.canRefresh, isFalse);
    });

    test('le mot de passe permanent seul remplace les points', () {
      final view = komiLeftPasswordView(
        raw: '-',
        approveMode: 'password',
        verificationMethod: kKomiLeftPermanentPassword,
        french: true,
      );
      expect(view.kind, KomiLeftPasswordKind.permanentOnly);
      expect(view.hasSecret, isFalse);
      expect(view.status, 'Seul le mot de passe permanent est utilisé');
      expect(view.canReveal, isFalse);
      expect(view.canRefresh, isFalse);
      expect(view.canCopy, isFalse);

      final stale = komiLeftPasswordView(
        raw: 'abcd1234',
        approveMode: 'password',
        verificationMethod: kKomiLeftPermanentPassword,
        french: false,
      );
      expect(stale.secret, isNull);
      expect(stale.status, 'Only the permanent password is used');
    });

    test('un vrai mot de passe donne des points visibles et les actions', () {
      final view = komiLeftPasswordView(
        raw: 'abcd1234',
        approveMode: 'password',
        verificationMethod: 'use-both-passwords',
        french: true,
      );
      expect(view.kind, KomiLeftPasswordKind.oneTime);
      expect(view.hasSecret, isTrue);
      expect(view.secret, 'abcd1234');
      expect(view.status, isEmpty);
      expect(view.canReveal, isTrue);
      expect(view.canRefresh, isTrue);
      expect(view.canCopy, isTrue);
      expect(komiLeftMaskedPassword(view.secret!), '••••••••');
      expect(komiLeftMaskedPassword(view.secret!).length, 8);
    });

    testWidgets(
        'le texte long prend la largeur et les boutons suivent sur une ligne compacte',
        (tester) async {
      const status = 'Les connexions nécessitent une acceptation manuelle';
      const actionsKey = Key('password-actions');
      // 232 is the 280 px card, 212 the 260 px card.
      for (final width in const [232.0, 212.0]) {
        await tester.pumpWidget(_passwordStatusHarness(
          width: width,
          status: status,
          actions: const Row(
            key: actionsKey,
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(width: 30, height: 30),
              SizedBox(width: 6),
              SizedBox(width: 30, height: 30),
              SizedBox(width: 6),
              SizedBox(width: 30, height: 30),
            ],
          ),
        ));

        expect(tester.takeException(), isNull);
        final text = tester.getRect(find.text(status));
        final actions = tester.getRect(find.byKey(actionsKey));
        expect(text.width, greaterThan(width - 8));
        expect(text.height, greaterThan(24));
        expect(text.left, lessThan(8));
        expect(actions.top, greaterThanOrEqualTo(text.bottom - 1));
        expect((actions.left - text.left).abs(), lessThan(2));
        expect(actions.width, kKomiLeftPasswordActionsWidth);
        expect(actions.right, lessThan(width - 40));
      }
    });

    testWidgets('un texte court place les boutons juste à côté',
        (tester) async {
      const status = 'Prêt';
      const actionsKey = Key('password-actions');
      await tester.pumpWidget(_passwordStatusHarness(
        width: 232,
        status: status,
        actions: const SizedBox(
          key: actionsKey,
          width: kKomiLeftPasswordActionsWidth,
          height: 30,
        ),
      ));

      expect(tester.takeException(), isNull);
      final text = tester.getRect(find.text(status));
      final actions = tester.getRect(find.byKey(actionsKey));
      expect(text.width, lessThan(80));
      expect(actions.left - text.right, inInclusiveRange(6, 12));
      expect((actions.center.dy - text.center.dy).abs(), lessThan(8));
    });

    test('un champ vide hors mode clic ne dessine pas un point', () {
      final view = komiLeftPasswordView(
        raw: '   ',
        approveMode: 'password',
        verificationMethod: 'use-temporary-password',
        french: true,
      );
      expect(view.kind, KomiLeftPasswordKind.unavailable);
      expect(view.status, 'Mot de passe à usage unique indisponible');
      expect(view.canReveal, isFalse);
      expect(view.canRefresh, isFalse);
      expect(komiLeftMaskedPassword(''), isEmpty);
    });
  });

  group('statut du nom et champ plat', () {
    test('un statut long ne reste pas coincé à côté du bouton', () {
      expect(
        komiLeftStatusFitsBesideButton(
          maxWidth: 232,
          statusWidth: 170,
          buttonWidth: 100,
        ),
        isFalse,
      );
      expect(
        komiLeftStatusFitsBesideButton(
          maxWidth: 232,
          statusWidth: 90,
          buttonWidth: 100,
        ),
        isTrue,
      );
      expect(
        komiLeftStatusFitsBesideButton(
          maxWidth: 232,
          statusWidth: 0,
          buttonWidth: 100,
        ),
        isTrue,
      );
    });

    test('le statut court reste à côté du bouton, le statut long passe dessous',
        () {
      // Roboto widths at the maquette sizes. 232 is the 280 px card, 212 the
      // 260 px card. The button reserve matches the panel measurement.
      const button = 72.1 + 28;
      const available = 76.9 + 19;
      expect(
        komiLeftStatusFitsBesideButton(
          maxWidth: 232,
          statusWidth: available,
          buttonWidth: button,
        ),
        isTrue,
      );
      expect(
        komiLeftStatusFitsBesideButton(
          maxWidth: 212,
          statusWidth: available,
          buttonWidth: button,
        ),
        isTrue,
      );
      expect(
        komiLeftStatusFitsBesideButton(
          maxWidth: 232,
          statusWidth: 142.7,
          buttonWidth: button,
        ),
        isFalse,
        reason: 'Service de noms indisponible',
      );
      expect(142.7 <= 212, isTrue);
      expect(156.2 <= 212, isTrue);
    });

    test('le décor du champ coupe le remplissage et les bordures du thème', () {
      const theme = InputDecorationTheme(
        filled: true,
        fillColor: Color(0xFF25282E),
        isDense: true,
        border: OutlineInputBorder(),
      );
      final effective = komiLeftFlatFieldDecoration.applyDefaults(theme);
      expect(effective.filled, isFalse);
      expect(effective.fillColor, const Color(0xFF25282E));
      expect(effective.border, InputBorder.none);
      expect(effective.enabledBorder, InputBorder.none);
      expect(effective.focusedBorder, InputBorder.none);
      expect(effective.disabledBorder, InputBorder.none);
      expect(effective.errorBorder, InputBorder.none);
      expect(effective.focusedErrorBorder, InputBorder.none);
    });

    testWidgets('le champ focalisé ou désactivé ne reprend pas le thème',
        (tester) async {
      const fill = Color(0xFF25282E);
      Future<void> pumpField({required bool enabled}) {
        return tester.pumpWidget(MaterialApp(
          theme: ThemeData(
            useMaterial3: false,
            inputDecorationTheme: const InputDecorationTheme(
              filled: true,
              fillColor: fill,
              border: OutlineInputBorder(),
            ),
          ),
          home: Scaffold(
            body: TextField(
              enabled: enabled,
              decoration: komiLeftFlatFieldDecoration,
            ),
          ),
        ));
      }

      await pumpField(enabled: true);
      await tester.tap(find.byType(TextField));
      await tester.pump();
      final focused =
          tester.widget<InputDecorator>(find.byType(InputDecorator));
      final focusedDecoration = focused.decoration.applyDefaults(
        Theme.of(tester.element(find.byType(TextField))).inputDecorationTheme,
      );
      expect(focusedDecoration.filled, isFalse);
      expect(focusedDecoration.focusedBorder, InputBorder.none);

      await pumpField(enabled: false);
      final disabled =
          tester.widget<InputDecorator>(find.byType(InputDecorator));
      final disabledDecoration = disabled.decoration.applyDefaults(
        Theme.of(tester.element(find.byType(TextField))).inputDecorationTheme,
      );
      expect(disabledDecoration.filled, isFalse);
      expect(disabledDecoration.disabledBorder, InputBorder.none);
    });
  });

  group('nom actuel du poste', () {
    const hostname = 'grok-bot-vm-529538318';

    testWidgets('le hostname reste utilisable à 1400 et 900, clair et sombre',
        (tester) async {
      // 232 is the text width of the 280 px card (1400). 212 is the 260 px card (900).
      for (final width in const [232.0, 212.0]) {
        for (final brightness in const [Brightness.dark, Brightness.light]) {
          final colors = KomiLeftPalette.of(brightness);
          await tester.pumpWidget(_machineNameHarness(
            width: width,
            brightness: brightness,
            machineName: hostname,
          ));
          expect(tester.takeException(), isNull);

          final line = find.textContaining('Nom actuel : $hostname');
          expect(line, findsOneWidget);
          final paragraph = tester.renderObject<RenderParagraph>(line);
          expect(paragraph.size.width, lessThanOrEqualTo(width));
          expect(paragraph.size.width, greaterThan(width - 2));

          final nameStyle = _nameSpan(tester, line).style;
          expect(nameStyle?.color, colors.text);
          expect(nameStyle?.fontWeight, FontWeight.w600);
          if (paragraph.didExceedMaxLines) {
            expect(find.byTooltip(hostname), findsOneWidget);
          } else {
            expect(find.byTooltip(hostname), findsNothing);
          }

          expect(find.byType(TextField), findsOneWidget);
          expect(find.text('0/16'), findsOneWidget);
          expect(find.text('Créer ce nom'), findsOneWidget);

          final field = tester.getRect(find.byType(TextField));
          final button = tester.getRect(find.text('Créer ce nom'));
          expect(field.top, greaterThan(paragraph.size.height));
          expect(button.top, greaterThan(field.bottom - 1));
          expect(button.right, lessThanOrEqualTo(width + 1));
          await tester.tap(find.byType(OutlinedButton));
          await tester.pump();
          expect(tester.takeException(), isNull);
        }
      }
    });

    testWidgets('saisir un nom laisse le hostname affiché et le champ éditable',
        (tester) async {
      await tester.pumpWidget(_machineNameHarness(
        width: 212,
        brightness: Brightness.light,
        machineName: hostname,
      ));
      await tester.tap(find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'atelier');
      await tester.pump();
      expect(find.text('atelier'), findsOneWidget);
      expect(find.textContaining('Nom actuel : $hostname'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('un nom trop long est coupé et l’infobulle donne le nom entier',
        (tester) async {
      final machineName = List.filled(48, 'a').join();
      for (final width in const [232.0, 212.0]) {
        for (final brightness in const [Brightness.dark, Brightness.light]) {
          await tester.pumpWidget(_machineNameHarness(
            width: width,
            brightness: brightness,
            machineName: machineName,
          ));
          expect(tester.takeException(), isNull);
          final line = find.textContaining('Nom actuel : $machineName');
          final paragraph = tester.renderObject<RenderParagraph>(line);
          expect(paragraph.didExceedMaxLines, isTrue);
          expect(paragraph.size.width, lessThanOrEqualTo(width));
          expect(find.byTooltip(machineName), findsOneWidget);
          expect(find.text('Créer ce nom'), findsOneWidget);
        }
      }
    });

    testWidgets('un nom court reste entier, sans infobulle', (tester) async {
      await tester.pumpWidget(_machineNameHarness(
        width: 212,
        brightness: Brightness.dark,
        machineName: 'pc',
      ));
      expect(tester.takeException(), isNull);
      final line = find.textContaining('Nom actuel : pc');
      expect(line, findsOneWidget);
      expect(
        tester.renderObject<RenderParagraph>(line).didExceedMaxLines,
        isFalse,
      );
      expect(find.byType(Tooltip), findsNothing);
      expect(find.text('Créer ce nom'), findsOneWidget);
    });

    testWidgets('le libellé anglais reste lisible en thème clair',
        (tester) async {
      await tester.pumpWidget(_machineNameHarness(
        width: 232,
        brightness: Brightness.light,
        machineName: hostname,
        french: false,
      ));
      expect(tester.takeException(), isNull);
      final line = find.textContaining('Current name : $hostname');
      expect(line, findsOneWidget);
      expect(find.text('Create this name'), findsOneWidget);
      final paragraph = tester.renderObject<RenderParagraph>(line);
      expect(paragraph.size.width, lessThanOrEqualTo(232));
      if (paragraph.didExceedMaxLines) {
        expect(find.byTooltip(hostname), findsOneWidget);
      } else {
        expect(find.byTooltip(hostname), findsNothing);
      }
    });
  });

  group('garde-fous de source', () {
    late final String panel;
    late final String home;
    late final String logic;
    late final String tab;
    late final String settings;

    setUpAll(() {
      panel =
          File('lib/desktop/widgets/komi_left_panel.dart').readAsStringSync();
      home =
          File('lib/desktop/pages/desktop_home_page.dart').readAsStringSync();
      logic = File('lib/desktop/widgets/komi_left_panel_logic.dart')
          .readAsStringSync();
      tab = File('lib/desktop/pages/desktop_tab_page.dart').readAsStringSync();
      settings = File('lib/desktop/pages/desktop_setting_page.dart')
          .readAsStringSync();
    });

    test('la carte ID a le soleil, la copie, et plus de roue dentée', () {
      expect(panel, contains('Icons.wb_sunny_outlined'));
      expect(panel, contains('MyTheme.changeDarkMode'));
      expect(panel, contains('Icons.content_copy_outlined'));
      expect(panel, contains("komiLeftCopy('copied'"));
      expect(panel, isNot(contains('Icons.settings_outlined')));
      expect(home, isNot(contains('Icons.settings_outlined')));
      expect(tab, contains('Icons.settings_outlined'));
      expect(tab, contains('DesktopTabPage.onAddSetting'));
      expect(settings, contains('changeId()'));
      expect(settings, contains('Nom de connexion personnalisé'));
    });

    test(
        'le nom est branché sur la logique réelle et le mot de passe reste masqué',
        () {
      expect(logic, contains('Nom disponible'));
      expect(panel, isNot(contains('Nom disponible')));
      expect(panel, contains('KomiNameManagement.configured()'));
      expect(panel, contains('management.availability'));
      expect(panel, contains('management.change'));
      expect(panel, contains('komiNameDialogOperation'));
      expect(panel, contains('komiActivePublicName.value = alias'));
      expect(panel, contains('isChangeIdDisabled()'));
      expect(panel, contains('bind.mainIsInstalled()'));
      expect(panel, contains('callMainCheckSuperUserPermission()'));
      expect(panel, contains('bind.mainGetUnlockPin()'));
      expect(panel, contains('Icons.alternate_email'));
      expect(panel, contains('kKomiLeftNameMaxLength'));
      expect(panel, contains('_revealPassword = false'));
      expect(panel, contains('komiLeftFlatFieldDecoration'));
      expect(panel, contains('komiLeftPasswordView('));
      expect(panel, contains('approveMode: model.approveMode'));
      expect(panel, contains('verificationMethod: model.verificationMethod'));
      expect(panel, contains('komiLeftMaskedPassword('));
      expect(panel, contains('view.canReveal'));
      expect(panel, contains('view.canRefresh'));
      expect(panel, contains('widget.onEditPassword'));
      expect(panel, contains('onDoubleTap: () => _copyPassword(view)'));
      expect(logic, contains("approveMode == 'click'"));
      expect(logic, contains('kKomiLeftPermanentPassword'));
      expect(logic, contains("value == '-'"));
      expect(panel, contains('Icons.visibility_outlined'));
      expect(panel, contains('Icons.visibility_off_outlined'));
      expect(panel, contains('Icons.refresh'));
      expect(panel, contains('bind.mainUpdateTemporaryPassword()'));
      expect(panel, contains('Icons.edit_outlined'));
      expect(panel, contains('if (view.hasSecret)'));
      expect(panel, contains('KomiLeftPasswordStatus('));
      expect(
        panel,
        isNot(contains(
            'Align(alignment: Alignment.centerRight, child: actions)')),
      );
      expect(panel, isNot(contains('obscureText: !revealed')));
      expect(panel, isNot(contains("fontFamily: 'monospace'")));
      expect(panel, isNot(contains('setApproveMode')));
      expect(panel, isNot(contains('setVerificationMethod')));
      expect(panel, contains('fontSize: 21'));
      expect(panel, contains('letterSpacing: -0.8'));
      expect(panel, contains('letterSpacing: revealed ? 0.4 : 4'));
      expect(panel, isNot(contains('debugPrint')));
      expect(panel, isNot(contains('print(')));
      for (final toast in RegExp(r'showToast\(([^;]*)\);').allMatches(panel)) {
        final call = toast.group(1)!;
        expect(call, isNot(contains('serverPasswd')));
        expect(call, isNot(contains('value')));
        expect(call, isNot(contains('password')));
        expect(call, isNot(contains('secret')));
      }
    });

    test('les cartes sont bordées et l’accueil ne garde que l’intégration', () {
      expect(panel, contains('Border.all'));
      expect(panel, contains('BorderRadius.circular(10)'));
      expect(panel, isNot(contains('_kKomiIdentityAccentWidth')));
      expect(panel, contains("Image.asset(\n          'assets/icon.png'"));
      expect(panel, contains("const TextSpan(text: 'Komi ')"));
      expect(panel, contains("text: 'Remote'"));
      expect(panel, contains('KomiLogoZoneBackdrop('));
      expect(panel, contains('child: _KomiBrand()'));
      final nameSection = panel.split('Widget _nameSection(').last;
      expect(nameSection.contains('KomiLogoZoneBackdrop'), isFalse);
      expect(nameSection.contains('KomiLogoZoneGradient'), isFalse);
      expect(home, contains('KomiLeftPanel('));
      expect(home, contains('showIdentity: !isOutgoingOnly'));
      expect(home, contains('SettingsTabKey.safety'));
      expect(home, contains('komiLeftPanelWidthFor'));
      expect(home, contains('KomiLeftPalette.of'));
      expect(home,
          contains('if (!isKomiRemote || isOutgoingOnly) buildTip(context)'));
      expect(home, isNot(contains('_buildDeviceNameDisplay')));
      expect(home, isNot(contains('_buildKomiIdentityBlock')));
      expect(home, isNot(contains('_buildKomiIdentityAction')));
      expect(home, isNot(contains('komiAutomaticDeviceName')));
      expect(home, isNot(contains('kOptionKomiDeviceName')));
      expect(panel, contains('komiVisibleMachineName(hostname: hostname)'));
      expect(panel, contains('Platform.localHostname'));
      expect(panel, contains('KomiCurrentMachineNameLine('));
      expect(panel, contains('if (_confirmedAlias == null)'));
      expect(panel, isNot(contains('kOptionKomiDeviceName')));
      expect(panel, isNot(contains('mainSetLocalOption')));
      expect(panel, isNot(contains('mainSetOption')));
      expect(panel, isNot(contains('text: _machineName')));
      expect(panel, isNot(contains('text: hostname')));
      expect(logic, contains("'current': 'Nom actuel'"));
      expect(home,
          contains('_syncSessionDisplayName(komiActivePublicName.value)'));
      expect(home, contains('_syncSessionDisplayName(confirmed)'));
      expect(home, contains('komiScheduleUpdateCheck()'));
      expect(home, contains('Widget buildHelpCards('));
      expect(home, contains('Widget buildInstallCard('));
      expect(home, contains('!isKomiRemote &&'));
      expect(home, contains('komiFooterVersionText()'));
      expect(home, contains("style: TextStyle(color: palette.muted, fontSize: 12)"));
      expect(home, isNot(contains('KomiRemote v\$')));
    });
  });
}

Widget _machineNameHarness({
  required double width,
  required Brightness brightness,
  required String machineName,
  bool french = true,
}) {
  final colors = KomiLeftPalette.of(brightness);
  final create = french ? 'Créer ce nom' : 'Create this name';
  return MaterialApp(
    theme: ThemeData(brightness: brightness, useMaterial3: false),
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              KomiCurrentMachineNameLine(
                name: machineName,
                french: french,
                labelColor: colors.muted,
                nameColor: colors.text,
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 40,
                child: Row(
                  children: [
                    Icon(Icons.alternate_email, size: 16, color: colors.muted),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: TextField(
                        decoration: komiLeftFlatFieldDecoration,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '0/16',
                      style: TextStyle(fontSize: 11, color: colors.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 11),
              Align(
                alignment: Alignment.centerRight,
                child: SizedBox(
                  height: 31,
                  child: OutlinedButton(
                    onPressed: () {},
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 31),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: Text(create),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

TextSpan _nameSpan(WidgetTester tester, Finder line) {
  final text = tester.widget<Text>(line);
  final span = text.textSpan! as TextSpan;
  return span.children!.last as TextSpan;
}

double _contrast(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final lighter = l1 > l2 ? l1 : l2;
  final darker = l1 > l2 ? l2 : l1;
  return (lighter + 0.05) / (darker + 0.05);
}

Widget _passwordStatusHarness({
  required double width,
  required String status,
  required Widget actions,
}) {
  return MaterialApp(
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: width,
          child: KomiLeftPasswordStatus(
            status: status,
            actionsWidth: kKomiLeftPasswordActionsWidth,
            style: const TextStyle(
              fontSize: 12,
              height: 1.35,
              fontWeight: FontWeight.w500,
            ),
            actions: actions,
          ),
        ),
      ),
    ),
  );
}

KomiLeftNameView _view({
  String raw = 'atelier',
  String? confirmedAlias,
  bool serviceReady = true,
  bool changeDisabled = false,
  bool serverReady = true,
  bool checking = false,
  String? checkingAlias,
  String? checkedAlias,
  bool? available,
  String? errorText,
  bool french = true,
}) {
  return komiLeftNameView(
    raw: raw,
    confirmedAlias: confirmedAlias,
    serviceReady: serviceReady,
    changeDisabled: changeDisabled,
    serverReady: serverReady,
    checking: checking,
    checkingAlias: checkingAlias,
    checkedAlias: checkedAlias,
    available: available,
    errorText: errorText,
    french: french,
  );
}
