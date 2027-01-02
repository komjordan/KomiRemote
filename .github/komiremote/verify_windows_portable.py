"""Vérifie la charge utile du portable Windows KomiRemote.

Lit ``libs/portable/data.bin`` (en-tête ``rustdesk``, noms, brotli, MD5
hexadécimal sur 32 octets, point d'entrée). Compare les octets décompressés
au dossier de préparation. Contrôle que ``KomiRemote.exe`` embarque ce
``data.bin`` une seule fois et ne contient pas de ressource PE ``RDPKG``.

Dépendance : ``brotli``, déjà listée dans ``libs/portable/requirements.txt``.
Les DLL de build ne sont comparées que si elles sont passées en argument
(parcours de compilation, pas le parcours SignPath qui n'a plus ces fichiers).
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import struct
import sys

import brotli

FORBIDDEN_NAMES = (
    'usbmmidd_v2',
    'WindowInjection.dll',
    'RustDeskPrinterDriver',
    'printer_driver_adapter.dll',
    'NOT-STANDALONE.txt',
)
FORBIDDEN = frozenset(name.casefold() for name in FORBIDDEN_NAMES)
REQUIRED_LEGAL = (
    'legal/GNU-AGPL-3.0.txt',
    'legal/LEGAL-NOTICES-KOMIREMOTE.md',
)
EXPECTED_ENTRY = './KomiRemote.exe'
IDENTIFIER = b'rustdesk'
RT_RCDATA = 10
RT_VERSION = 16
VS_FIXEDFILEINFO = 0xFEEF04BD


class VerifyError(Exception):
    """La charge utile ne correspond pas au contrat du portable."""


def _is_dangerous(path: str) -> bool:
    if not path or '\x00' in path or ':' in path:
        return True
    if path.startswith(('/', '\\')):
        return True
    return any(part == '..' for part in path.replace('\\', '/').split('/'))


def _normalize_rel(path: str) -> str:
    if _is_dangerous(path):
        raise VerifyError(f'chemin dangereux: {path!r}')
    rel = path.replace('\\', '/')
    while rel.startswith('./'):
        rel = rel[2:]
    if not rel or rel.endswith('/'):
        raise VerifyError(f'chemin vide: {path!r}')
    return rel


def _forbidden(rel: str) -> bool:
    return any(part.casefold() in FORBIDDEN for part in rel.split('/'))


def parse_data_bin(blob: bytes) -> tuple[list[tuple[str, bytes, bytes]], str]:
    """Retourne les entrées ``(nom, brotli, md5)`` et le point d'entrée."""
    if len(blob) < 16 or not blob.startswith(IDENTIFIER):
        raise VerifyError("en-tête data.bin invalide (attendu b'rustdesk')")
    pos = len(IDENTIFIER)
    entries: list[tuple[str, bytes, bytes]] = []
    seen: set[str] = set()
    while True:
        if pos + len(IDENTIFIER) > len(blob):
            raise VerifyError('data.bin tronqué avant la fin')
        if blob[pos:pos + len(IDENTIFIER)] == IDENTIFIER:
            pos += len(IDENTIFIER)
            break
        if pos + 4 > len(blob):
            raise VerifyError('longueur de nom tronquée')
        name_len = int.from_bytes(blob[pos:pos + 4], 'big')
        pos += 4
        if name_len <= 0 or name_len > 4096 or pos + name_len > len(blob):
            raise VerifyError(f'longueur de nom invalide: {name_len}')
        try:
            name = blob[pos:pos + name_len].decode('utf-8')
        except UnicodeError as exc:
            raise VerifyError('nom non UTF-8') from exc
        pos += name_len
        rel = _normalize_rel(name)
        key = rel.casefold()
        if key in seen:
            raise VerifyError(f'doublon: {rel}')
        seen.add(key)
        if _forbidden(rel):
            raise VerifyError(f'fichier interdit: {rel}')
        if pos + 4 > len(blob):
            raise VerifyError(f'longueur brotli tronquée: {rel}')
        comp_len = int.from_bytes(blob[pos:pos + 4], 'big')
        pos += 4
        if comp_len < 0 or pos + comp_len + 32 > len(blob):
            raise VerifyError(f'données brotli ou MD5 tronqués: {rel}')
        compressed = blob[pos:pos + comp_len]
        pos += comp_len
        md5_bytes = blob[pos:pos + 32]
        pos += 32
        entries.append((rel, compressed, md5_bytes))
    try:
        entry = blob[pos:].decode('utf-8')
    except UnicodeError as exc:
        raise VerifyError("point d'entrée non UTF-8") from exc
    return entries, entry


def _decompress(rel: str, compressed: bytes, md5_bytes: bytes) -> bytes:
    try:
        recorded = md5_bytes.decode('ascii')
    except UnicodeError as exc:
        raise VerifyError(f'MD5 illisible: {rel}') from exc
    if not re.fullmatch(r'[0-9a-f]{32}', recorded):
        raise VerifyError(f'MD5 invalide: {rel}')
    try:
        plain = brotli.decompress(compressed)
    except brotli.error as exc:
        raise VerifyError(f'décompression brotli impossible: {rel}') from exc
    if hashlib.md5(plain).hexdigest() != recorded:
        raise VerifyError(f'MD5 différent du contenu décompressé: {rel}')
    return plain


def _staging_files(staging: Path) -> dict[str, bytes]:
    files: dict[str, bytes] = {}
    folded: set[str] = set()
    for dirpath, dirnames, filenames in os.walk(staging):
        rel_dir = Path(dirpath).relative_to(staging)
        for name in dirnames:
            src = Path(dirpath) / name
            rel = (rel_dir / name).as_posix()
            if src.is_symlink():
                raise VerifyError(f'lien symbolique refusé: {rel}')
            if _forbidden(rel):
                raise VerifyError(f'fichier interdit: {rel}')
        for name in filenames:
            src = Path(dirpath) / name
            rel = (rel_dir / name).as_posix()
            if src.is_symlink():
                raise VerifyError(f'lien symbolique refusé: {rel}')
            if _is_dangerous(rel):
                raise VerifyError(f'chemin dangereux: {rel!r}')
            if _forbidden(rel):
                raise VerifyError(f'fichier interdit: {rel}')
            key = rel.casefold()
            if key in folded:
                raise VerifyError(f'doublon dans la préparation: {rel}')
            folded.add(key)
            files[rel] = src.read_bytes()
    return files


def _u16(data: bytes, offset: int) -> int:
    return struct.unpack_from('<H', data, offset)[0]


def _u32(data: bytes, offset: int) -> int:
    return struct.unpack_from('<I', data, offset)[0]


def _pe_layout(data: bytes) -> dict | None:
    """Décrit le PE, ou ``None`` si le fichier n'est pas un PE.

    Un en-tête MZ/PE illisible est une erreur : on ne conclut pas à l'absence
    de ``RDPKG`` sans avoir pu lire la table des ressources.
    """
    if len(data) < 0x40 or data[:2] != b'MZ':
        return None
    e_lfanew = _u32(data, 0x3C)
    if e_lfanew <= 0 or e_lfanew + 24 > len(data):
        raise VerifyError('en-tête PE tronqué')
    if data[e_lfanew:e_lfanew + 4] != b'PE\0\0':
        raise VerifyError('signature PE absente')
    coff = e_lfanew + 4
    nsections = _u16(data, coff + 2)
    opt_size = _u16(data, coff + 16)
    opt = coff + 20
    if nsections > 96 or opt + opt_size > len(data):
        raise VerifyError('en-tête optionnel PE tronqué')
    magic = _u16(data, opt)
    if magic == 0x20B:
        dd_count_off, dd_off = opt + 108, opt + 112
    elif magic == 0x10B:
        dd_count_off, dd_off = opt + 92, opt + 96
    else:
        raise VerifyError(f'magic PE inconnu: {magic:#x}')
    if dd_count_off + 4 > opt + opt_size:
        raise VerifyError('NumberOfRvaAndSizes absent')
    dd_count = _u32(data, dd_count_off)
    sections = []
    base = opt + opt_size
    for index in range(nsections):
        off = base + index * 40
        if off + 40 > len(data):
            raise VerifyError('table de sections tronquée')
        sections.append((
            _u32(data, off + 12),
            _u32(data, off + 20),
            _u32(data, off + 16),
            _u32(data, off + 8),
        ))
    resource_rva = resource_size = 0
    if dd_count > 2:
        if dd_off + 24 > opt + opt_size:
            raise VerifyError('table de ressources déclarée mais tronquée')
        resource_rva = _u32(data, dd_off + 16)
        resource_size = _u32(data, dd_off + 20)
    return {
        'sections': sections,
        'resource_rva': resource_rva,
        'resource_size': resource_size,
    }


def _rva_to_offset(sections, rva: int) -> int:
    for va, raw_ptr, raw_size, virt_size in sections:
        span = max(virt_size, raw_size)
        if va <= rva < va + span:
            delta = rva - va
            if delta >= raw_size:
                raise VerifyError(f'RVA hors données brutes: {rva:#x}')
            return raw_ptr + delta
    raise VerifyError(f'RVA introuvable: {rva:#x}')


def _walk_resources(data: bytes, sections, res_off: int, res_size: int):
    names: list[tuple[int | None, str]] = []
    version = b''
    seen: set[int] = set()

    def walk(offset: int, level: int, type_id: int | None) -> None:
        nonlocal version
        if offset in seen:
            raise VerifyError('cycle dans la table des ressources')
        if level > 4 or offset < 0 or offset + 16 > res_size:
            raise VerifyError('répertoire de ressources tronqué')
        seen.add(offset)
        named = _u16(data, res_off + offset + 12)
        ids = _u16(data, res_off + offset + 14)
        total = named + ids
        if total > 10000 or offset + 16 + total * 8 > res_size:
            raise VerifyError('entrées de ressources tronquées')
        for index in range(total):
            entry = offset + 16 + index * 8
            name_field = _u32(data, res_off + entry)
            data_field = _u32(data, res_off + entry + 4)
            if name_field & 0x80000000:
                name_off = name_field & 0x7FFFFFFF
                if name_off + 2 > res_size:
                    raise VerifyError('nom de ressource tronqué')
                length = _u16(data, res_off + name_off)
                start = name_off + 2
                end = start + length * 2
                if length > 256 or end > res_size:
                    raise VerifyError('nom de ressource tronqué')
                try:
                    name: int | str = data[res_off + start:res_off + end].decode('utf-16le')
                except UnicodeError as exc:
                    raise VerifyError('nom de ressource illisible') from exc
            else:
                name = name_field
            next_type = type_id
            if level == 0 and isinstance(name, int):
                next_type = name
            if isinstance(name, str):
                names.append((next_type, name))
            child = data_field & 0x7FFFFFFF
            if data_field & 0x80000000:
                walk(child, level + 1, next_type)
            elif next_type == RT_VERSION and level >= 2:
                if child + 16 > res_size:
                    raise VerifyError('ressource version tronquée')
                data_rva = _u32(data, res_off + child)
                data_len = _u32(data, res_off + child + 4)
                file_off = _rva_to_offset(sections, data_rva)
                if data_len > len(data) or file_off + data_len > len(data):
                    raise VerifyError('ressource version hors fichier')
                version = data[file_off:file_off + data_len]

    if res_size:
        walk(0, 0, None)
    return names, version


def _file_version(blob: bytes) -> str | None:
    sig = struct.pack('<I', VS_FIXEDFILEINFO)
    idx = blob.find(sig)
    if idx < 0 or idx + 16 > len(blob):
        return None
    ms, ls = struct.unpack_from('<II', blob, idx + 8)
    return f'{(ms >> 16) & 0xFFFF}.{ms & 0xFFFF}.{(ls >> 16) & 0xFFFF}.{ls & 0xFFFF}'


def inspect_pe(data: bytes) -> tuple[bool, str | None]:
    """Retourne ``(contient RDPKG, version PE ou None)``."""
    layout = _pe_layout(data)
    if layout is None:
        return False, None
    if layout['resource_rva'] == 0 or layout['resource_size'] == 0:
        return False, None
    res_off = _rva_to_offset(layout['sections'], layout['resource_rva'])
    if res_off + layout['resource_size'] > len(data):
        raise VerifyError('section de ressources hors fichier')
    names, version_blob = _walk_resources(
        data, layout['sections'], res_off, layout['resource_size'])
    has_rdpkg = any(name == 'RDPKG' and type_id == RT_RCDATA for type_id, name in names)
    return has_rdpkg, _file_version(version_blob)


def _sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def _check_dlls(staging: Path, build_dlls: list[Path], digests: list[str]) -> str | None:
    if not build_dlls and not digests:
        return None
    staged = staging / 'librustdesk.dll'
    if not staged.is_file() or staged.stat().st_size == 0:
        raise VerifyError('librustdesk.dll absente de la préparation')
    found = [_sha256(staged.read_bytes())]
    for path in build_dlls:
        if not path.is_file() or path.stat().st_size == 0:
            raise VerifyError(f'DLL de build absente ou vide: {path}')
        found.append(_sha256(path.read_bytes()))
    for digest in digests:
        text = digest.strip().lower()
        if not re.fullmatch(r'[a-f0-9]{64}', text):
            raise VerifyError('SHA-256 de DLL invalide')
        found.append(text)
    if len(set(found)) != 1:
        raise VerifyError('SHA-256 de librustdesk.dll différents: ' + ', '.join(found))
    return found[0]


def verify(data_bin: Path, staging: Path, exe: Path, build_dlls: list[Path] | None = None,
           dll_sha256: list[str] | None = None) -> dict:
    blob = data_bin.read_bytes()
    exe_bytes = exe.read_bytes()
    if not blob or not exe_bytes:
        raise VerifyError('data.bin ou KomiRemote.exe vide')
    entries, entry = parse_data_bin(blob)
    if entry.replace('\\', '/') != EXPECTED_ENTRY:
        raise VerifyError(f"point d'entrée inattendu: {entry!r}")
    decoded: dict[str, bytes] = {}
    for rel, compressed, md5_bytes in entries:
        decoded[rel] = _decompress(rel, compressed, md5_bytes)
    for rel in REQUIRED_LEGAL:
        if rel not in decoded:
            raise VerifyError(f'fichier légal absent: {rel}')
    staged = _staging_files(staging)
    if set(decoded) != set(staged):
        missing = sorted(set(staged) - set(decoded))
        extra = sorted(set(decoded) - set(staged))
        raise VerifyError(f'fichiers différents de la préparation (absents={missing}, en trop={extra})')
    for rel, plain in decoded.items():
        if plain != staged[rel]:
            raise VerifyError(f'contenu différent de la préparation: {rel}')
    count = exe_bytes.count(blob)
    if count != 1:
        raise VerifyError(f'data.bin apparaît {count} fois dans KomiRemote.exe')
    has_rdpkg, version = inspect_pe(exe_bytes)
    if has_rdpkg:
        raise VerifyError('ressource PE RDPKG présente')
    dll_digest = _check_dlls(staging, list(build_dlls or []), list(dll_sha256 or []))
    return {
        'ok': True,
        'entry': EXPECTED_ENTRY,
        'file_count': len(decoded),
        'files': sorted(decoded),
        'exe_sha256': _sha256(exe_bytes),
        'exe_size': len(exe_bytes),
        'data_bin_sha256': _sha256(blob),
        'data_bin_count_in_exe': count,
        'rdpkg_resource': False,
        'pe_file_version': version,
        'dll_sha256': dll_digest,
    }


def write_report(path: Path, payload: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, indent=2, sort_keys=True) + '\n', encoding='utf-8')


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description='Vérifie le portable Windows KomiRemote')
    parser.add_argument('--data-bin', type=Path, required=True)
    parser.add_argument('--staging', type=Path, required=True)
    parser.add_argument('--exe', type=Path, required=True)
    parser.add_argument('--report', type=Path, required=True)
    parser.add_argument('--build-dll', type=Path, action='append', default=[])
    parser.add_argument('--dll-sha256', action='append', default=[])
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    report: dict = {'ok': False}
    try:
        report = verify(args.data_bin, args.staging, args.exe, args.build_dll, args.dll_sha256)
    except VerifyError as exc:
        report['error'] = str(exc)
        write_report(args.report, report)
        print(exc, file=sys.stderr)
        return 1
    write_report(args.report, report)
    print(
        f"vérifié: {report['file_count']} fichiers, "
        f"sha256={report['exe_sha256']}, version={report['pe_file_version']}"
    )
    return 0


if __name__ == '__main__':
    sys.exit(main())
