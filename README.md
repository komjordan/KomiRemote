<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="flutter/assets/logo_dark.png">
    <img src="flutter/assets/logo_light.png" alt="Komi Remote" width="420">
  </picture>
</p>

<p align="center">
  <b>Komi Remote 2.0</b> : bureau à distance multiplateforme open source (Windows, Linux, macOS, Android, iOS), basé sur RustDesk OSS 1.5.5.<br>
  <sub>Open-source cross-platform remote desktop client based on RustDesk OSS 1.5.5 (GNU AGPL-3.0).</sub><br><br>
  <strong>Version actuelle : <a href="https://github.com/komjordan/KomiRemote">Komi Remote 2.0</a></strong><br>
  <sub>Code source à la racine du dépôt.</sub><br><br>
  <a href="https://github.com/komjordan/KomiRemote/releases">Téléchargements</a> ·
  <a href="https://komjordan.fr/komi.html">komjordan.fr</a> ·
  <a href="docs/komiremote/PLATFORMS.md">Plateformes</a> ·
  <a href="docs/komiremote/LEGAL-NOTICES-KOMIREMOTE.md">Mentions légales</a> ·
  <a href="LICENCE">AGPL-3.0</a>
</p>

---

## Aperçu

Komi Remote 2.0 reprend le moteur de bureau à distance de RustDesk OSS (base upstream 1.5.5) et propose une interface épurée en français et en anglais, sans compte obligatoire :

- interface de bureau repensée en thème sombre et en thème clair, avec accès direct aux paramètres et aux postes récents ;
- barre flottante de session, en mode minimal ou complet, sur ordinateur comme sur mobile ;
- journal local des connexions entrantes et sortantes (horodatage et durée, sans aucun mot de passe stocké) ;
- transfert de fichiers bidirectionnel, presse-papiers partagé, appel vidéo et partage de caméra en session ;
- enregistrement de session, avec confirmation une fois le fichier sauvegardé ;
- approbation manuelle des connexions entrantes par défaut, et nom de connexion personnalisé ;
- vérification manuelle des mises à jour depuis la page À propos, via les releases GitHub (`komjordan/KomiRemote`), sans téléchargement ni installation silencieuse.

## Captures réelles (Komi Remote 2.0)

### Accueil (thème sombre)

<p align="center">
  <img src="docs/komiremote/screenshots/home-dark.png" alt="Komi Remote 2.0, accueil sombre avec journal de connexion" width="70%">
</p>

### Session distante (barre flottante dépliée)

<p align="center">
  <img src="docs/komiremote/screenshots/session-toolbar-expanded.png" alt="Komi Remote 2.0, session distante Windows 11 avec la barre flottante dépliée" width="80%">
</p>

### Paramètres

<p align="center">
  <img src="docs/komiremote/screenshots/settings-dark.png" alt="Komi Remote 2.0, paramètres" width="70%">
</p>

## Téléchargement et plateformes

Les binaires et les paquets se téléchargent sur les [Releases GitHub](https://github.com/komjordan/KomiRemote/releases). La page [komjordan.fr/komi.html](https://komjordan.fr/komi.html) indique, lorsqu'ils sont publiés, la taille, la date et l'empreinte SHA-256.

La version 2.0.0 est une préversion (prerelease), parce que le binaire Windows n'est pas signé tant que SignPath est en attente. Les APK Android sont signés.

Vérifiez l'empreinte SHA-256 avant de lancer l'exécutable Windows, et comparez le résultat à l'empreinte publiée dans le fichier SHA256SUMS de la release :

```powershell
Get-FileHash .\KomiRemote-2.0.0-windows-x64-unsigned.exe -Algorithm SHA256
```

Tant que `KomiRemote.exe` n'est pas signé, Windows SmartScreen peut afficher un avertissement. Choisissez « Informations complémentaires », puis « Exécuter quand même ».

| Plateforme | Format | État |
| --- | --- | --- |
| Windows (x64, x86, ARM64) | Exécutable portable `KomiRemote.exe` | Supporté (contrôleur et hôte), non signé |
| Linux (x86_64, ARM64) | Paquet `.deb` | Supporté (contrôleur et hôte) |
| macOS (Apple Silicon, Intel) | Paquet `.dmg` | Supporté (contrôleur et hôte) |
| Android (ARM64, ARMv7, x86_64) | Paquet `.apk` signé | Supporté (contrôleur et hôte) |
| iOS | Contrôleur `.ipa` (sideload / AltStore) | Contrôleur uniquement |

Base upstream : RustDesk **1.5.5**. Numérotation Komi : **2.0.0+95**. Le code source actuel est à la racine du dépôt : <https://github.com/komjordan/KomiRemote>. La première version portable publiée correspond au tag historique [`v1.5.1-komi.71`](https://github.com/komjordan/KomiRemote/tree/v1.5.1-komi.71). La branche `main` contient les évolutions suivantes, dont le journal de connexion, les appels vidéo et la barre de session.

Les procédures de compilation et d'installation sont dans [docs/komiremote/PLATFORMS.md](docs/komiremote/PLATFORMS.md) et [docs/komiremote/BUILD.md](docs/komiremote/BUILD.md).

## Licence, attribution et usage responsable

**Licence GNU AGPL-3.0.** Komi Remote est une version modifiée de [RustDesk](https://github.com/rustdesk/rustdesk) (base OSS 1.5.5), distribuée sous licence [GNU AGPL-3.0](LICENCE). Le texte intégral est dans [`LICENCE`](LICENCE).

Ce projet n'est ni affilié à, ni approuvé, ni soutenu par RustDesk ou Purslane Tech Pte. Ltd. Le nom RustDesk est cité uniquement pour indiquer l'origine du code. Détails : [mentions légales Komi Remote](docs/komiremote/LEGAL-NOTICES-KOMIREMOTE.md).

- Copyright © Purslane Tech Pte. Ltd. et contributeurs RustDesk (code d'origine : <https://github.com/rustdesk/rustdesk>).
- Modifications Komi Remote © 2026 Axel KAMGAING KOM.

Ce programme est fourni **sans aucune garantie**. Les licences des dépendances tierces restent applicables.

**Usage responsable.** N'utilisez Komi Remote que sur des appareils pour lesquels vous disposez d'une autorisation explicite. Tout accès non autorisé est interdit, de même que toute prise de contrôle ou toute atteinte à la vie privée. Les auteurs ne sont pas responsables d'une utilisation abusive.
