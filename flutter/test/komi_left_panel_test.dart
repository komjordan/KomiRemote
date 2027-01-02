import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
      expect(komiLeftCopy('available', french: true), 'Nom disponible');
      expect(komiLeftCopy('available', french: false), 'Name available');
      expect(kKomiLeftNameMaxLength, 16);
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
