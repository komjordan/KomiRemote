"""Prépare le portable Windows sans modifier le dossier compilé.

Le dossier de compilation (``rustdesk/``) garde ``rustdesk.exe`` et
``librustdesk.dll``. Seule la copie de préparation renomme ``rustdesk.exe``
en ``KomiRemote.exe``. ``libs/portable/src/main.rs`` extrait alors dans
``%LOCALAPPDATA%\\komiremote``, et non dans ``%LOCALAPPDATA%\\rustdesk``.

``generate.py`` est lancé en mode normal, sans ``--package`` : ce mode
injecterait une ressource PE ``RDPKG`` en plus de ``data.bin``. Brotli est
fourni par ``libs/portable/requirements.txt`` au moment de cet appel.
"""
from __future__ import annotations

import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys

FORBIDDEN_NAMES = (
    'usbmmidd_v2',
    'WindowInjection.dll',
    'RustDeskPrinterDriver',
    'printer_driver_adapter.dll',
    'NOT-STANDALONE.txt',
)
FORBIDDEN = frozenset(name.casefold() for name in FORBIDDEN_NAMES)
PACKER_NAME = 'rustdesk-portable-packer.exe'


class PrepareError(Exception):
    """Échec de préparation : le dossier compilé n'est pas modifié pour autant."""


def repo_root_from_script() -> Path:
    return Path(__file__).resolve().parents[2]


def _distinct(staging: Path, bundle: Path, output: Path) -> None:
    staging = staging.resolve()
    bundle = bundle.resolve()
    output = output.resolve()
    if staging == bundle or staging in bundle.parents or bundle in staging.parents:
        raise PrepareError('le dossier de préparation doit être distinct du bundle compilé')
    if output == staging or output == bundle or staging in output.parents or output in staging.parents:
        raise PrepareError('le dossier de sortie doit être distinct du bundle et de la préparation')
    root = repo_root_from_script()
    if staging == root or output == root:
        raise PrepareError('ni la préparation ni la sortie ne peuvent être la racine du dépôt')


def _reject_forbidden(root: Path) -> None:
    for dirpath, dirnames, filenames in os.walk(root):
        rel_dir = Path(dirpath).relative_to(root)
        for name in list(dirnames) + list(filenames):
            if name.casefold() in FORBIDDEN or (rel_dir / name).name.casefold() in FORBIDDEN:
                raise PrepareError(f'fichier interdit dans la préparation: {rel_dir / name}')


def _copy_bundle(bundle: Path, staging: Path) -> None:
    if staging.exists():
        shutil.rmtree(staging)
    staging.mkdir(parents=True)
    for dirpath, dirnames, filenames in os.walk(bundle):
        rel_dir = Path(dirpath).relative_to(bundle)
        target_dir = staging / rel_dir
        target_dir.mkdir(parents=True, exist_ok=True)
        for name in dirnames:
            src = Path(dirpath) / name
            if src.is_symlink():
                raise PrepareError(f'lien symbolique refusé: {rel_dir / name}')
        for name in filenames:
            src = Path(dirpath) / name
            if src.is_symlink():
                raise PrepareError(f'lien symbolique refusé: {rel_dir / name}')
            shutil.copy2(src, target_dir / name)


def stage_bundle(bundle: Path, staging: Path, licence: Path, notices: Path) -> Path:
    """Copie ``bundle`` dans un dossier neuf et y ajoute les mentions légales.

    ``bundle/rustdesk.exe`` reste en place. La copie est renommée
    ``KomiRemote.exe``.
    """
    bundle = bundle.resolve()
    staging = staging.resolve()
    if staging == bundle or staging in bundle.parents or bundle in staging.parents:
        raise PrepareError('le dossier de préparation doit être distinct du bundle compilé')
    exe = bundle / 'rustdesk.exe'
    dll = bundle / 'librustdesk.dll'
    if not exe.is_file() or exe.stat().st_size == 0:
        raise PrepareError(f'rustdesk.exe manquant ou vide: {exe}')
    if not dll.is_file() or dll.stat().st_size == 0:
        raise PrepareError(f'librustdesk.dll manquante ou vide: {dll}')
    if (bundle / 'KomiRemote.exe').exists():
        raise PrepareError('le dossier compilé ne doit pas déjà contenir KomiRemote.exe')
    for path in (licence, notices):
        if not path.is_file() or path.stat().st_size == 0:
            raise PrepareError(f'mention légale manquante ou vide: {path}')
    original = exe.read_bytes()
    _copy_bundle(bundle, staging)
    staged_exe = staging / 'rustdesk.exe'
    renamed = staging / 'KomiRemote.exe'
    if renamed.exists():
        raise PrepareError('la préparation contient déjà KomiRemote.exe')
    staged_exe.rename(renamed)
    if renamed.read_bytes() != original or not (bundle / 'rustdesk.exe').is_file():
        raise PrepareError('la copie renommée ne correspond plus à rustdesk.exe')
    if (bundle / 'rustdesk.exe').read_bytes() != original:
        raise PrepareError('le dossier compilé a été modifié')
    if not (staging / 'librustdesk.dll').is_file():
        raise PrepareError('librustdesk.dll absente de la préparation')
    legal = staging / 'legal'
    legal.mkdir(exist_ok=True)
    shutil.copyfile(licence, legal / 'GNU-AGPL-3.0.txt')
    shutil.copyfile(notices, legal / 'LEGAL-NOTICES-KOMIREMOTE.md')
    _reject_forbidden(staging)
    return renamed


def packer_command(staging: Path, portable_root: Path) -> list[str]:
    """Mode normal : ``-f``, ``-o``, ``-e``. Jamais ``--package``."""
    return [
        sys.executable,
        str(portable_root / 'generate.py'),
        '-f', str(staging),
        '-o', str(portable_root),
        '-e', str(staging / 'KomiRemote.exe'),
    ]


def _find_packer(repo_root: Path, portable_root: Path) -> Path:
    candidates = [
        portable_root / 'target' / 'release' / PACKER_NAME,
        repo_root / 'target' / 'release' / PACKER_NAME,
    ]
    found = [path for path in candidates if path.is_file() and path.stat().st_size > 0]
    if not found:
        raise PrepareError(
            'rustdesk-portable-packer.exe introuvable ou vide '
            '(target/release ou libs/portable/target/release)'
        )
    found.sort(key=lambda path: path.stat().st_mtime)
    return found[-1]


def pack_portable(staging: Path, output: Path, portable_root: Path, repo_root: Path, run=None) -> Path:
    """Lance ``generate.py`` puis copie le packer vers ``output/KomiRemote.exe``."""
    if run is None:
        run = subprocess.run
    staging = staging.resolve()
    portable_root = portable_root.resolve()
    repo_root = repo_root.resolve()
    output = output.resolve()
    generate = portable_root / 'generate.py'
    if not generate.is_file():
        raise PrepareError(f'generate.py introuvable: {generate}')
    if not (staging / 'KomiRemote.exe').is_file():
        raise PrepareError('KomiRemote.exe absent de la préparation')
    cmd = packer_command(staging, portable_root)
    if '--package' in cmd:
        raise PrepareError('mode --package refusé')
    run(cmd, check=True, cwd=str(repo_root))
    packer = _find_packer(repo_root, portable_root)
    output.mkdir(parents=True, exist_ok=True)
    dest = output / 'KomiRemote.exe'
    shutil.copy2(packer, dest)
    if not dest.is_file() or dest.stat().st_size == 0:
        raise PrepareError('KomiRemote.exe produit est vide')
    print(f'portable: {dest} ({dest.stat().st_size} octets)')
    return dest


def prepare(bundle: Path, staging: Path, output: Path, portable_root: Path,
            licence: Path, notices: Path, repo_root: Path, run=None) -> Path:
    _distinct(staging, bundle, output)
    stage_bundle(bundle, staging, licence, notices)
    return pack_portable(staging, output, portable_root, repo_root, run=run)


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    root = repo_root_from_script()
    parser = argparse.ArgumentParser(description='Prépare le portable Windows KomiRemote')
    parser.add_argument('--bundle', type=Path, required=True, help='dossier compilé rustdesk/')
    parser.add_argument('--staging', type=Path, required=True, help='dossier de préparation neuf')
    parser.add_argument('--output', type=Path, required=True, help='dossier qui reçoit KomiRemote.exe')
    parser.add_argument('--portable-root', type=Path, default=root / 'libs' / 'portable')
    parser.add_argument('--licence', type=Path, default=root / 'LICENCE')
    parser.add_argument('--notices', type=Path, default=root / 'docs' / 'komiremote' / 'LEGAL-NOTICES-KOMIREMOTE.md')
    parser.add_argument('--repo-root', type=Path, default=root)
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    try:
        prepare(
            args.bundle, args.staging, args.output, args.portable_root,
            args.licence, args.notices, args.repo_root,
        )
    except (PrepareError, subprocess.CalledProcessError, OSError) as exc:
        print(exc, file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
