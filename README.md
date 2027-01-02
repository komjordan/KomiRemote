<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="flutter/assets/logo_dark.png">
    <img src="flutter/assets/logo_light.png" alt="KomiRemote" width="420">
  </picture>
</p>

<p align="center">
  <b>KomiRemote 2.0</b> - bureau a distance multiplateforme open source (Windows, Linux, macOS, Android, iOS), base sur RustDesk OSS 1.5.5.<br>
  <sub>Open-source cross-platform remote desktop client based on RustDesk OSS 1.5.5 (GNU AGPL-3.0).</sub><br><br>
  <a href="https://github.com/komjordan/KomiRemote/releases">Releases GitHub</a> ·
  <a href="https://komjordan.fr/komi.html">Page de telechargement</a> ·
  <a href="docs/komiremote/PLATFORMS.md">Plateformes</a> ·
  <a href="docs/komiremote/LEGAL-NOTICES-KOMIREMOTE.md">Mentions legales</a> ·
  <a href="LICENCE">AGPL-3.0</a>
</p>

---

## Apercu

KomiRemote 2.0 reprend le moteur de bureau a distance de RustDesk OSS (base upstream 1.5.5) et propose une interface epuree en francais et en anglais, sans compte obligatoire :

- interface bureau repensée en theme sombre et theme clair, avec acces direct aux parametres et aux postes recents ;
- barre flottante de session minimaliste et repliable, sur ordinateur comme sur mobile ;
- journal local des connexions entrantes et sortantes (horodatage et duree, sans aucun mot de passe stocke) ;
- transfert de fichiers bidirectionnel, presse-papiers partage, appel video et partage de camera en session ;
- approbation manuelle des connexions entrantes par defaut et nom de connexion personnalise ;
- verification manuelle des mises a jour via les releases GitHub (`komjordan/KomiRemote`), sans installation silencieuse.

## Captures reelles (KomiRemote 2.0)

### Accueil (theme sombre et theme clair)

<p align="center">
  <img src="docs/komiremote/screenshots/home-dark.png" alt="KomiRemote 2.0 accueil sombre avec journal de connexion" width="49%">
  <img src="docs/komiremote/screenshots/home-light.png" alt="KomiRemote 2.0 accueil clair" width="49%">
</p>

### Session distante (barre flottante) et transfert de fichiers

<p align="center">
  <img src="docs/komiremote/screenshots/session-toolbar.png" alt="KomiRemote 2.0 session distante Windows 11 avec barre flottante" width="49%">
  <img src="docs/komiremote/screenshots/file-transfer.png" alt="KomiRemote 2.0 transfert de fichiers Linux vers Windows" width="49%">
</p>

### Parametres

<p align="center">
  <img src="docs/komiremote/screenshots/settings-dark.png" alt="KomiRemote 2.0 parametres" width="70%">
</p>

## Telechargement et plateformes

Les binaires et paquets sont publies sur les [Releases GitHub](https://github.com/komjordan/KomiRemote/releases) et references sur [komjordan.fr/komi.html](https://komjordan.fr/komi.html) :

| Plateforme | Format | Etat |
| --- | --- | --- |
| Windows (x64, x86, ARM64) | Executable portable `KomiRemote.exe` | Supporte (controleur + hote) |
| Linux (x86_64, ARM64) | Paquet `.deb` | Supporte (controleur + hote) |
| macOS (Apple Silicon, Intel) | Paquet `.dmg` | Supporte (controleur + hote) |
| Android (ARM64, ARMv7, x86_64) | Paquet `.apk` signe | Supporte (controleur + hote) |
| iOS | Controleur `.ipa` (sideload / AltStore) | Controleur uniquement |

Voir [docs/komiremote/PLATFORMS.md](docs/komiremote/PLATFORMS.md) pour les details de compilation et d'installation par plateforme.

## Licence, attribution et usage responsable

**Licence GNU AGPL-3.0** : KomiRemote est une version modifiee de [RustDesk](https://github.com/rustdesk/rustdesk) (base OSS 1.5.5), distribuee sous licence [GNU AGPL-3.0](LICENCE). Ce projet n'est ni affilie a, ni approuve, ni soutenu par RustDesk ou Purslane Tech Pte. Ltd. Le nom RustDesk est cite uniquement pour indiquer l'origine du code. Voir [docs/komiremote/LEGAL-NOTICES-KOMIREMOTE.md](docs/komiremote/LEGAL-NOTICES-KOMIREMOTE.md).

**Usage responsable** : n'utilisez KomiRemote que sur des appareils pour lesquels vous disposez d'une autorisation explicite. Tout acces non autorise est interdit.
