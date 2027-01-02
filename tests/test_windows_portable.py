"""Fixtures factices : aucun binaire Windows n'est exécuté."""
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import struct
import sys
import tempfile
import unittest

import brotli

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / '.github/komiremote'))


def load(name):
    spec = importlib.util.spec_from_file_location(
        name, ROOT / '.github/komiremote' / (name + '.py'))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


PREPARE = load('prepare_windows_portable')
VERIFY = load('verify_windows_portable')


def write_blob(path: Path, files: dict[str, bytes], entry: str = './KomiRemote.exe') -> bytes:
    """Même format que libs/portable/generate.py, y compris un doublon volontaire."""
    blob = bytearray(b'rustdesk')
    for name, content in files.items():
        compressed = brotli.compress(content)
        raw = name.encode('utf-8')
        digest = hashlib.md5(content).hexdigest().encode('ascii')
        blob += len(raw).to_bytes(4, 'big')
        blob += raw
        blob += len(compressed).to_bytes(4, 'big')
        blob += compressed
        blob += digest
    blob += b'rustdesk'
    blob += entry.encode('utf-8')
    path.write_bytes(blob)
    return bytes(blob)


def pe_with_resource(section: bytes, resource_rva: int = 0x1000) -> bytes:
    dos = bytearray(0x80)
    dos[0:2] = b'MZ'
    struct.pack_into('<I', dos, 0x3C, 0x80)
    pe = bytearray(b'PE\0\0')
    pe += struct.pack('<HHIIIHH', 0x8664, 1, 0, 0, 0, 240, 0x22)
    opt = bytearray(240)
    struct.pack_into('<H', opt, 0, 0x20B)
    struct.pack_into('<I', opt, 108, 16)
    struct.pack_into('<II', opt, 128, resource_rva, len(section))
    struct.pack_into('<I', opt, 60, 0x200)
    pe += opt
    pe += struct.pack(
        '<8sIIIIIIHHI', b'.rsrc\0\0\0', len(section), resource_rva,
        len(section), 0x200, 0, 0, 0, 0, 0x40000040)
    blob = bytes(dos) + bytes(pe)
    if len(blob) > 0x200:
        raise AssertionError(f'en-tête PE trop grand: {len(blob):#x}')
    return blob.ljust(0x200, b'\0') + section


def resource_section(type_id: int, entry_name, payload: bytes) -> bytes:
    """Arbre type → nom → langue, avec les données à l'offset 0x68."""
    buf = bytearray(0x68 + len(payload))

    def put_dir(off, named, ids):
        struct.pack_into('<IIHHHH', buf, off, 0, 0, 0, 0, named, ids)

    def put_entry(off, name, child, name_is_offset, child_is_dir):
        name_field = (0x80000000 | name) if name_is_offset else name
        data_field = (0x80000000 | child) if child_is_dir else child
        struct.pack_into('<II', buf, off, name_field, data_field)

    named = 1 if isinstance(entry_name, str) else 0
    put_dir(0x00, 0, 1)
    put_entry(0x10, type_id, 0x18, False, True)
    put_dir(0x18, named, 0 if named else 1)
    if isinstance(entry_name, str):
        encoded = entry_name.encode('utf-16le')
        struct.pack_into('<H', buf, 0x58, len(entry_name))
        buf[0x5A:0x5A + len(encoded)] = encoded
        put_entry(0x28, 0x58, 0x30, True, True)
    else:
        put_entry(0x28, entry_name, 0x30, False, True)
    put_dir(0x30, 0, 1)
    put_entry(0x40, 0, 0x48, False, False)
    struct.pack_into('<IIII', buf, 0x48, 0x1000 + 0x68, len(payload), 0, 0)
    buf[0x68:0x68 + len(payload)] = payload
    return bytes(buf)


def fixed_version(major: int, minor: int, build: int, revision: int) -> bytes:
    ms = (major << 16) | minor
    ls = (build << 16) | revision
    return struct.pack('<IIII', 0xFEEF04BD, 0x00010000, ms, ls)


class PrepareTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(dir=os.environ.get('TMPDIR'))
        self.root = Path(self.tmp.name)
        self.bundle = self.root / 'rustdesk'
        self.bundle.mkdir()
        (self.bundle / 'rustdesk.exe').write_bytes(b'inner-runner')
        (self.bundle / 'librustdesk.dll').write_bytes(b'dll-bytes')
        (self.bundle / 'data').mkdir()
        (self.bundle / 'data' / 'app.so').write_bytes(b'app')
        self.licence = self.root / 'LICENCE'
        self.notices = self.root / 'NOTICES.md'
        self.licence.write_text('agpl-text', encoding='utf-8')
        self.notices.write_text('legal-text', encoding='utf-8')
        self.portable = self.root / 'libs/portable'
        self.portable.mkdir(parents=True)
        (self.portable / 'generate.py').write_text('# fixture, never executed\n', encoding='utf-8')
        self.staging = self.root / 'staging'
        self.output = self.root / 'out'

    def tearDown(self):
        self.tmp.cleanup()

    def test_staging_renames_only_the_copy_and_embeds_legal_notices(self):
        original = (self.bundle / 'rustdesk.exe').read_bytes()
        PREPARE.stage_bundle(self.bundle, self.staging, self.licence, self.notices)
        self.assertEqual((self.bundle / 'rustdesk.exe').read_bytes(), original)
        self.assertFalse((self.bundle / 'KomiRemote.exe').exists())
        self.assertFalse((self.staging / 'rustdesk.exe').exists())
        self.assertEqual((self.staging / 'KomiRemote.exe').read_bytes(), original)
        self.assertEqual((self.staging / 'librustdesk.dll').read_bytes(), b'dll-bytes')
        self.assertEqual((self.staging / 'legal/GNU-AGPL-3.0.txt').read_text(encoding='utf-8'), 'agpl-text')
        self.assertEqual(
            (self.staging / 'legal/LEGAL-NOTICES-KOMIREMOTE.md').read_text(encoding='utf-8'),
            'legal-text')
        self.assertEqual((self.staging / 'data/app.so').read_bytes(), b'app')

    def test_fresh_staging_drops_files_that_are_not_in_the_bundle(self):
        self.staging.mkdir()
        (self.staging / 'obsolete.txt').write_bytes(b'old')
        PREPARE.stage_bundle(self.bundle, self.staging, self.licence, self.notices)
        self.assertFalse((self.staging / 'obsolete.txt').exists())

    def test_forbidden_payload_is_rejected_and_the_bundle_stays_intact(self):
        cases = {
            'WindowInjection.dll': self.bundle / 'WindowInjection.dll',
            'usbmmidd_v2': self.bundle / 'usbmmidd_v2' / 'usbmmIdd.inf',
            'NOT-STANDALONE.txt': self.bundle / 'NOT-STANDALONE.txt',
            'printer dll': self.bundle / 'printer_driver_adapter.dll',
            'printer driver': self.bundle / 'drivers' / 'RustDeskPrinterDriver' / 'driver.sys',
        }
        for label, path in cases.items():
            with self.subTest(label=label):
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(b'forbidden')
                before = (self.bundle / 'rustdesk.exe').read_bytes()
                with self.assertRaises(PREPARE.PrepareError):
                    PREPARE.stage_bundle(self.bundle, self.staging, self.licence, self.notices)
                self.assertEqual((self.bundle / 'rustdesk.exe').read_bytes(), before)
                path.unlink()

    def test_packer_command_is_normal_mode_and_copies_a_non_empty_exe(self):
        calls = []

        def fake_run(cmd, check, cwd=None):
            calls.append((cmd, check, cwd))
            packer = self.root / 'libs/portable/target/release/rustdesk-portable-packer.exe'
            packer.parent.mkdir(parents=True)
            packer.write_bytes(b'packer-bytes')

        dest = PREPARE.prepare(
            self.bundle, self.staging, self.output,
            self.portable, self.licence, self.notices, self.root, run=fake_run)
        cmd, check, cwd = calls[0]
        self.assertTrue(check)
        self.assertNotIn('--package', cmd)
        self.assertEqual(cmd[cmd.index('-e') + 1], str(self.staging.resolve() / 'KomiRemote.exe'))
        self.assertEqual(dest.read_bytes(), b'packer-bytes')
        self.assertGreater(dest.stat().st_size, 0)
        self.assertTrue((self.bundle / 'rustdesk.exe').is_file())

    def test_repo_root_packer_is_accepted_when_it_is_the_only_one(self):
        def fake_run(cmd, check, cwd=None):
            packer = self.root / 'target/release/rustdesk-portable-packer.exe'
            packer.parent.mkdir(parents=True)
            packer.write_bytes(b'from-root')

        dest = PREPARE.prepare(
            self.bundle, self.staging, self.output,
            self.portable, self.licence, self.notices, self.root, run=fake_run)
        self.assertEqual(dest.read_bytes(), b'from-root')

    def test_empty_packer_is_rejected(self):
        def fake_run(cmd, check, cwd=None):
            packer = self.root / 'libs/portable/target/release/rustdesk-portable-packer.exe'
            packer.parent.mkdir(parents=True)
            packer.write_bytes(b'')

        with self.assertRaises(PREPARE.PrepareError):
            PREPARE.prepare(
                self.bundle, self.staging, self.output,
                self.portable, self.licence, self.notices, self.root, run=fake_run)


class VerifyTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(dir=os.environ.get('TMPDIR'))
        self.root = Path(self.tmp.name)
        self.staging = self.root / 'staging'
        self.files = {
            'KomiRemote.exe': b'inner-runner',
            'librustdesk.dll': b'dll-bytes',
            'legal/GNU-AGPL-3.0.txt': b'agpl-text',
            'legal/LEGAL-NOTICES-KOMIREMOTE.md': b'legal-text',
            'data/app.so': b'app',
        }
        for rel, content in self.files.items():
            path = self.staging / rel
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(content)
        self.blob_map = {'./' + rel: content for rel, content in self.files.items()}
        self.data_bin = self.root / 'data.bin'
        self.blob = write_blob(self.data_bin, self.blob_map)
        self.exe = self.root / 'KomiRemote.exe'
        self.exe.write_bytes(b'KOMI' + self.blob + b'TAIL')
        self.report = self.root / 'report.json'

    def tearDown(self):
        self.tmp.cleanup()

    def test_success_round_trip_matches_staging_and_records_the_digest(self):
        code = VERIFY.main([
            '--data-bin', str(self.data_bin),
            '--staging', str(self.staging),
            '--exe', str(self.exe),
            '--report', str(self.report),
            '--build-dll', str(self._dll_copy('cargo')),
            '--build-dll', str(self._dll_copy('flutter')),
            '--dll-sha256', hashlib.sha256(b'dll-bytes').hexdigest(),
        ])
        self.assertEqual(code, 0)
        report = json.loads(self.report.read_text(encoding='utf-8'))
        self.assertTrue(report['ok'])
        self.assertEqual(report['entry'], './KomiRemote.exe')
        self.assertEqual(report['data_bin_count_in_exe'], 1)
        self.assertFalse(report['rdpkg_resource'])
        self.assertIsNone(report['pe_file_version'])
        self.assertEqual(report['exe_sha256'], hashlib.sha256(self.exe.read_bytes()).hexdigest())
        self.assertEqual(report['dll_sha256'], hashlib.sha256(b'dll-bytes').hexdigest())
        self.assertEqual(report['file_count'], len(self.files))

    def _dll_copy(self, label: str) -> Path:
        path = self.root / label / 'librustdesk.dll'
        path.parent.mkdir()
        path.write_bytes(b'dll-bytes')
        return path

    def test_duplicate_entry_is_rejected(self):
        dup = bytearray(b'rustdesk')
        content = b'app'
        for name in ('./data/app.so', './data/app.so'):
            compressed = brotli.compress(content)
            raw = name.encode('utf-8')
            digest = hashlib.md5(content).hexdigest().encode('ascii')
            dup += len(raw).to_bytes(4, 'big') + raw
            dup += len(compressed).to_bytes(4, 'big') + compressed + digest
        dup += b'rustdesk' + b'./KomiRemote.exe'
        self.data_bin.write_bytes(dup)
        with self.assertRaises(VERIFY.VerifyError) as caught:
            VERIFY.verify(self.data_bin, self.staging, self.exe)
        self.assertIn('doublon', str(caught.exception))

    def test_wrong_entry_point_is_rejected(self):
        write_blob(self.data_bin, self.blob_map, entry='./rustdesk.exe')
        self.exe.write_bytes(b'KOMI' + self.data_bin.read_bytes() + b'TAIL')
        with self.assertRaises(VERIFY.VerifyError) as caught:
            VERIFY.verify(self.data_bin, self.staging, self.exe)
        self.assertIn('entrée', str(caught.exception))

    def test_data_bin_embedded_twice_is_rejected(self):
        self.exe.write_bytes(self.blob + self.blob)
        with self.assertRaises(VERIFY.VerifyError) as caught:
            VERIFY.verify(self.data_bin, self.staging, self.exe)
        self.assertIn('2 fois', str(caught.exception))

    def test_rdpkg_resource_is_rejected_even_when_data_bin_is_unique(self):
        section = resource_section(10, 'RDPKG', b'rc')
        self.exe.write_bytes(pe_with_resource(section) + self.blob)
        self.assertEqual(self.exe.read_bytes().count(self.blob), 1)
        self.assertTrue(VERIFY.inspect_pe(self.exe.read_bytes())[0])
        with self.assertRaises(VERIFY.VerifyError) as caught:
            VERIFY.verify(self.data_bin, self.staging, self.exe)
        self.assertIn('RDPKG', str(caught.exception))

    def test_version_resource_without_rdpkg_is_recorded(self):
        section = resource_section(16, 1, fixed_version(1, 5, 1, 93))
        pe = pe_with_resource(section)
        has_rdpkg, version = VERIFY.inspect_pe(pe)
        self.assertFalse(has_rdpkg)
        self.assertEqual(version, '1.5.1.93')
        self.exe.write_bytes(pe + self.blob)
        report = VERIFY.verify(self.data_bin, self.staging, self.exe)
        self.assertEqual(report['pe_file_version'], '1.5.1.93')
        self.assertFalse(report['rdpkg_resource'])

    def test_forbidden_staged_files_are_rejected(self):
        for rel, content in (
            ('WindowInjection.dll', b'inject'),
            ('usbmmidd_v2/usbmmIdd.inf', b'usb'),
        ):
            with self.subTest(rel=rel):
                path = self.staging / rel
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(content)
                mapping = dict(self.blob_map)
                mapping['./' + rel] = content
                write_blob(self.data_bin, mapping)
                self.exe.write_bytes(b'KOMI' + self.data_bin.read_bytes() + b'TAIL')
                with self.assertRaises(VERIFY.VerifyError) as caught:
                    VERIFY.verify(self.data_bin, self.staging, self.exe)
                self.assertIn('interdit', str(caught.exception))
                path.unlink()

    def test_dangerous_path_content_mismatch_and_dll_mismatch(self):
        blob = bytearray(b'rustdesk')
        raw = b'../escape'
        compressed = brotli.compress(b'x')
        digest = hashlib.md5(b'x').hexdigest().encode('ascii')
        blob += len(raw).to_bytes(4, 'big') + raw
        blob += len(compressed).to_bytes(4, 'big') + compressed + digest
        blob += b'rustdesk' + b'./KomiRemote.exe'
        self.data_bin.write_bytes(blob)
        with self.assertRaises(VERIFY.VerifyError) as caught:
            VERIFY.verify(self.data_bin, self.staging, self.exe)
        self.assertIn('dangereux', str(caught.exception))

        write_blob(self.data_bin, {**self.blob_map, './data/app.so': b'different'})
        self.exe.write_bytes(b'KOMI' + self.data_bin.read_bytes() + b'TAIL')
        with self.assertRaises(VERIFY.VerifyError) as caught:
            VERIFY.verify(self.data_bin, self.staging, self.exe)
        self.assertIn('différent', str(caught.exception))

        write_blob(self.data_bin, self.blob_map)
        self.exe.write_bytes(b'KOMI' + self.data_bin.read_bytes() + b'TAIL')
        other = self.root / 'other.dll'
        other.write_bytes(b'not-the-same')
        with self.assertRaises(VERIFY.VerifyError) as caught:
            VERIFY.verify(self.data_bin, self.staging, self.exe, build_dlls=[other])
        self.assertIn('SHA-256', str(caught.exception))

    def test_failure_report_is_written(self):
        write_blob(self.data_bin, self.blob_map, entry='./rustdesk.exe')
        code = VERIFY.main([
            '--data-bin', str(self.data_bin),
            '--staging', str(self.staging),
            '--exe', str(self.exe),
            '--report', str(self.report),
        ])
        self.assertEqual(code, 1)
        self.assertFalse(json.loads(self.report.read_text(encoding='utf-8'))['ok'])

    def test_forbidden_names_match_the_prepare_script(self):
        self.assertEqual(PREPARE.FORBIDDEN, VERIFY.FORBIDDEN)


if __name__ == '__main__':
    unittest.main()
