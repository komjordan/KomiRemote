# Plateformes Komi Remote

Base upstream : RustDesk 1.5.5 (`c8fcee54`). Version Komi : 1.5.1+93, identique sur toutes les plateformes.

Les workflows ci-dessous sont manuels. Ils publient des artefacts de test. Ils ne créent ni release, ni tag, ni publication Play Store ou App Store.

Ne pas lancer `flutter-build.yml`, `flutter-tag.yml` ou `flutter-nightly.yml` en mode publication.

## Windows

Workflow : `.github/workflows/komiremote-windows-test.yml`.

Le livrable principal est `KomiRemote.exe`. Au double-clic, il ouvre l’application en mode portable : les fichiers sont extraits dans `%LOCALAPPDATA%\komiremote`, pas dans `%LOCALAPPDATA%\rustdesk`. Le nom ne finit pas par `install.exe`, donc le lancement ne force pas `--install`. L’installation se fait ensuite depuis l’application.

Le dossier compilé garde `rustdesk.exe` et `librustdesk.dll`. Seule la copie de préparation, embarquée dans l’EXE, est renommée `KomiRemote.exe`. L’EXE contient aussi `legal/GNU-AGPL-3.0.txt` et `legal/LEGAL-NOTICES-KOMIREMOTE.md`.

Le job échoue si `KomiRemote.exe` n’est pas produit. Hors SignPath, cet exécutable est publié dans l’artefact `KomiRemote-windows-x64-unsigned-<sha>`, avec son SHA-256 et le rapport de vérification. Le ZIP du dossier préparé et les rapports sont dans l’artefact `KomiRemote-windows-x64-diagnostics-<sha>`.

Signature, dans cet ordre :

1. SignPath Foundation, seulement si les cinq secrets existent : `SIGNPATH_API_TOKEN`, `SIGNPATH_ORGANIZATION_ID`, `SIGNPATH_PROJECT_SLUG`, `SIGNPATH_SIGNING_POLICY_SLUG`, `SIGNPATH_ARTIFACT_CONFIGURATION_SLUG`. `rustdesk.exe` est signé d’abord. `KomiRemote.exe` est construit ensuite à partir de cet exe signé, vérifié, puis signé à son tour.
2. Sinon, variante OV/EV seulement si la variable `KOMI_ENABLE_OV_EV_SIGNING` vaut `true` et si `WINDOWS_SIGNING_CERTIFICATE_BASE64` et `WINDOWS_SIGNING_CERTIFICATE_PASSWORD` existent. `rustdesk.exe` est signé avant le packer, puis `KomiRemote.exe` est signé.
3. Sinon, le build reste non signé et `signing-summary.txt` l’indique.

Le portable n’embarque ni `usbmmidd_v2`, ni `WindowInjection.dll`, ni `rustdesk_printer_driver_v4-1.4`, ni `printer_driver_adapter.dll`. Komi n’installe pas l’imprimante. `printer_service` charge cette DLL à l’exécution ; si elle manque, l’initialisation échoue, le serveur journalise l’erreur et continue. Le chargement du processus n’exige pas la DLL. Le crate `remote_printer` reste, parce que le code Windows l’appelle encore.

SmartScreen peut encore avertir tant que la réputation du fichier ou du certificat ne s’est pas construite.

### Ce qu’Axel doit faire pour SignPath Foundation

Aucun compte n’a été créé et aucune demande n’a été envoyée.

1. Demander un certificat Open Source sur https://signpath.org/ pour le dépôt `komjordan/KomiRemote`.
2. Installer l’application GitHub SignPath sur ce dépôt.
3. Créer un projet SignPath, une politique de signature avec approbation manuelle, et une configuration d’artefact qui signe un exe. Le workflow soumet `rustdesk.exe`, puis `KomiRemote.exe`, en deux demandes.
4. Publier la politique de signature du projet.
5. Enregistrer les secrets GitHub nommés ci-dessus. Ne pas committer de certificat ni de jeton.
6. Relancer le workflow Windows et approuver manuellement la demande de signature.

## Linux

Workflow : `.github/workflows/komiremote-linux-test.yml`.

Le paquet s’appelle `komi-remote`. Le binaire, le service et les fichiers desktop s’appellent `komiremote`. Les chemins `/usr/bin/rustdesk` et `/usr/share/rustdesk` ne sont pas utilisés, pour coexister avec un RustDesk installé.

Le workflow produit un `.deb` amd64 et arm64, tente un démarrage sous Xvfb, et construit une AppImage x86_64. `appimage-builder-1.1.0-x86_64.AppImage` est téléchargé puis vérifié par SHA256 avant exécution. Une AppImage absente fait échouer le job. Le Flatpak n’est pas produit : le runtime et le bac à sable de capture d’écran demandent une validation séparée. Les métadonnées Flatpak upstream restent dans `flatpak/` et ne sont pas le paquet Komi.

Wayland n’est pas exercé sur le runner Xvfb.

## Android

Workflow : `.github/workflows/komiremote-android-test.yml`.

- `applicationId` : `fr.komjordan.komiremote`
- libellé : Komi Remote
- schéma : `komiremote`
- rôles : contrôleur et hôte

Secrets attendus, uniquement s’il faut un APK release signé :

- `ANDROID_KEYSTORE_BASE64`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_PASSWORD`

Sans ces secrets, les APK sont signés debug et nommés `DEBUG-SIGNED`. Le keystore et `key.properties` ne doivent jamais être committés. Pas de publication Google Play.

## macOS

Workflow : `.github/workflows/komiremote-macos-test.yml`.

Deux DMG, Apple Silicon et Intel. Signature ad hoc. Le correctif de lancement arm64 et l’entitlement `disable-library-validation` restent en place.

Apple Silicon compile avec Flutter 3.44.9, comme upstream 1.5.5. Flutter 3.24.5 plante dans `attributedSubstringForProposedRange` (RustDesk #16817, Flutter #153157). Le correctif Komi 89 traite le lancement ad hoc et `disable-library-validation`, pas ce crash. Intel reste sur Flutter 3.24.5.

Secrets Apple, ignorés tant qu’ils sont absents :

- `MACOS_DEVELOPER_ID_CERTIFICATE_BASE64`
- `MACOS_DEVELOPER_ID_CERTIFICATE_PASSWORD`
- `MACOS_DEVELOPER_ID_IDENTITY`
- `MACOS_NOTARY_KEY_BASE64`
- `MACOS_NOTARY_KEY_ID`
- `MACOS_NOTARY_ISSUER_ID`

Sans compte Apple Developer, ne pas créer ces secrets. Le build reste ad hoc et non notarisé.

## iOS

Workflow : `.github/workflows/komiremote-ios-test.yml`.

Contrôleur seulement. Build `--no-codesign`. L’artefact ne s’installe pas sur un iPhone.

Secrets Apple, ignorés tant qu’ils sont absents :

- `IOS_DISTRIBUTION_CERTIFICATE_BASE64`
- `IOS_DISTRIBUTION_CERTIFICATE_PASSWORD`
- `IOS_PROVISIONING_PROFILE_BASE64`
- `APP_STORE_CONNECT_KEY_BASE64`
- `APP_STORE_CONNECT_KEY_ID`
- `APP_STORE_CONNECT_ISSUER_ID`

Depuis le 28 avril 2026, un envoi App Store Connect exige Xcode 26 et le SDK iOS 26. À partir d’avril 2027, Apple demandera le SDK iOS 27. Le workflow actuel utilise Flutter 3.24.5, qui ne vise pas ces SDK. Une mise à jour de Flutter sera nécessaire avant tout envoi App Store ou TestFlight. Ce dépôt ne fait pas cet envoi.

## CI planifiée

`flutter-nightly.yml` et `update-webpki-roots.yml` n’ont plus de déclencheur `schedule`. Un lancement manuel de `update-webpki-roots.yml` ne peut toujours pas créer de pull request tant que le réglage GitHub « Allow GitHub Actions to create and approve pull requests » reste désactivé.
