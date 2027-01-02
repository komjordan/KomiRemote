#!/usr/bin/env python3
"""Compare two pubspec.lock files, allowing one quoting difference.

Parsed packages must match: names, dependency class, source, version, and
every description field. The only exception is double quotes around a git
`ref` or `resolved-ref` when the commit id is the same. Any other change,
including another field's quotes, fails.

One argument compares that working-tree file with `git show HEAD:<path>`.
Two arguments compare BASELINE and CANDIDATE. Run from the repo root.
"""
from __future__ import annotations

import subprocess
import sys
from pathlib import Path
import re

_COMMIT = re.compile(r'^[0-9a-fA-F]{40}$')
_PACKAGE = re.compile(r'[A-Za-z_][A-Za-z0-9_]*')
_KEY = re.compile(r'[A-Za-z_][A-Za-z0-9_-]*')
_REF_KEYS = frozenset(('ref', 'resolved-ref'))


class ParseError(Exception):
    pass


def normalize_git_ref(raw: str) -> str:
    """Return the commit id when quotes do not change it. Otherwise return raw."""
    if len(raw) >= 2 and raw[0] == '"' and raw[-1] == '"' and '"' not in raw[1:-1] and '\\' not in raw:
        inner = raw[1:-1]
        if _COMMIT.fullmatch(inner):
            return inner
        return raw
    if _COMMIT.fullmatch(raw):
        return raw
    return raw


def _split_field(line: str, indent: int, line_no: int) -> tuple[str, str | None]:
    if line[:indent] != ' ' * indent or (len(line) > indent and line[indent] == ' '):
        raise ParseError(f'line {line_no}: expected indent {indent}')
    body = line[indent:]
    if '\t' in line:
        raise ParseError(f'line {line_no}: tab is not a lockfile field')
    if body.endswith(':') and ': ' not in body:
        key = body[:-1]
        if not _KEY.fullmatch(key):
            raise ParseError(f'line {line_no}: bad key {key}')
        return key, None
    if ': ' not in body:
        raise ParseError(f'line {line_no}: expected key: value')
    key, value = body.split(': ', 1)
    if not _KEY.fullmatch(key):
        raise ParseError(f'line {line_no}: bad key {key}')
    return key, value


def parse_lock(text: str) -> tuple[tuple[str, ...], tuple[tuple[str, tuple], ...], tuple[str, ...]]:
    """Return (header lines, ordered packages, footer lines).

    A package value is an ordered tuple of (field, payload). A description
    payload is either a scalar string or a tuple of (key, value) pairs.
    Git ref values are stored without a redundant double-quote wrap.
    """
    lines = text.splitlines()
    try:
        start = lines.index('packages:')
    except ValueError as exc:
        raise ParseError('missing packages:') from exc
    header = tuple(lines[:start])
    i = start + 1
    packages: list[tuple[str, tuple]] = []
    seen: set[str] = set()
    while i < len(lines):
        line = lines[i]
        if not (line.startswith('  ') and not line.startswith('   ') and line.endswith(':')):
            break
        name = line[2:-1]
        if not _PACKAGE.fullmatch(name):
            raise ParseError(f'line {i + 1}: bad package name {name}')
        if name in seen:
            raise ParseError(f'duplicate package {name}')
        seen.add(name)
        i += 1
        fields: list[tuple[str, object]] = []
        field_names: set[str] = set()
        while i < len(lines) and lines[i].startswith('    ') and not lines[i].startswith('     '):
            key, value = _split_field(lines[i], 4, i + 1)
            if key in field_names:
                raise ParseError(f'duplicate field {key} in {name}')
            field_names.add(key)
            i += 1
            if value is None:
                nested: list[tuple[str, str]] = []
                nested_names: set[str] = set()
                while i < len(lines) and lines[i].startswith('      ') and not lines[i].startswith('       '):
                    nkey, nvalue = _split_field(lines[i], 6, i + 1)
                    if nvalue is None:
                        raise ParseError(f'line {i + 1}: nested maps are not a pubspec.lock field')
                    if nkey in nested_names:
                        raise ParseError(f'duplicate description field {nkey} in {name}')
                    nested_names.add(nkey)
                    if nkey in _REF_KEYS:
                        nvalue = normalize_git_ref(nvalue)
                    nested.append((nkey, nvalue))
                    i += 1
                if not nested:
                    raise ParseError(f'{name}.{key} has no entries')
                fields.append((key, tuple(nested)))
            else:
                fields.append((key, value))
        if not fields:
            raise ParseError(f'package {name} has no fields')
        packages.append((name, tuple(fields)))
    if not packages:
        raise ParseError('packages: is empty')
    return header, tuple(packages), tuple(lines[i:])


def _description(fields: tuple) -> object:
    for key, value in fields:
        if key == 'description':
            return value
    return None


def _ref_map(description: object) -> dict[str, str]:
    if not isinstance(description, tuple):
        return {}
    return {key: value for key, value in description if key in _REF_KEYS}


def compare_locks(baseline: str, candidate: str) -> str | None:
    """Return None when the lockfiles match, otherwise a short failure reason."""
    base = parse_lock(baseline)
    cand = parse_lock(candidate)
    if base == cand:
        return None
    messages: list[str] = []
    if base[0] != cand[0]:
        messages.append('lockfile header changed')
    if base[2] != cand[2]:
        messages.append('lockfile section after packages changed')
    base_names = [name for name, _fields in base[1]]
    cand_names = [name for name, _fields in cand[1]]
    added = [name for name in cand_names if name not in set(base_names)]
    removed = [name for name in base_names if name not in set(cand_names)]
    if added:
        messages.append('added packages: ' + ', '.join(added))
    if removed:
        messages.append('removed packages: ' + ', '.join(removed))
    if not added and not removed and base_names != cand_names:
        messages.append('package order changed')
    base_map = dict(base[1])
    cand_map = dict(cand[1])
    for name in base_names:
        if name not in cand_map or base_map[name] == cand_map[name]:
            continue
        messages.append(f'package changed: {name}')
        before = _ref_map(_description(base_map[name]))
        after = _ref_map(_description(cand_map[name]))
        for key in ('ref', 'resolved-ref'):
            if before.get(key) != after.get(key):
                messages.append(f'  {key}: {before.get(key)} -> {after.get(key)}')
        if base_map[name] != cand_map[name] and before == after:
            messages.append('  a field other than git ref quoting changed')
    if not messages:
        messages.append('pubspec.lock changed')
    return '\n'.join(messages)


def _git_baseline(path: Path) -> str:
    rel = path.as_posix()
    result = subprocess.run(
        ['git', 'show', f'HEAD:{rel}'],
        check=False,
        capture_output=True,
    )
    if result.returncode != 0:
        err = result.stderr.decode('utf-8', 'replace').strip()
        raise ParseError(f'git show HEAD:{rel} failed: {err}')
    return result.stdout.decode('utf-8')


def main(argv: list[str]) -> int:
    if len(argv) == 2:
        path = Path(argv[1])
        baseline = _git_baseline(path)
        candidate = path.read_text(encoding='utf-8')
        label = path.as_posix()
    elif len(argv) == 3:
        baseline = Path(argv[1]).read_text(encoding='utf-8')
        candidate = Path(argv[2]).read_text(encoding='utf-8')
        label = argv[2]
    else:
        print(
            'usage: verify_pubspec_lock.py CANDIDATE\n'
            '       verify_pubspec_lock.py BASELINE CANDIDATE',
            file=sys.stderr,
        )
        return 2
    diff = compare_locks(baseline, candidate)
    if diff:
        print(f'pubspec.lock dependency check failed: {label}', file=sys.stderr)
        print(diff, file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    try:
        sys.exit(main(sys.argv))
    except ParseError as exc:
        print(f'pubspec.lock parse error: {exc}', file=sys.stderr)
        sys.exit(1)
