"""Guards for the PR #15 review fixes (Sciter cfg, packages, runners, docs)."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]


def text(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def fn_block(source, name):
    marker = f"pub fn {name}"
    idx = source.find(marker)
    if idx < 0:
        raise AssertionError(f"missing {marker}")
    # Attributes above the function may span several lines.
    prelude_at = source.rfind("\n\n", 0, idx)
    start = 0 if prelude_at < 0 else prelude_at + 2
    nxt = source.find("\npub fn ", idx + len(marker))
    if nxt < 0:
        nxt = len(source)
    return source[start:nxt]


class SciterPillCfg(unittest.TestCase):
    def test_windows_sciter_can_hang_up_without_the_flutter_feature(self):
        lib = text("src/lib.rs")
        self.assertRegex(lib, r'#\[cfg\(target_os = "windows"\)\]\s*mod komi_pills;')
        pills = text("src/komi_pills.rs")
        cm = text("src/ui_cm_interface.rs")
        for call in (
            "ui_cm_interface::close_voice_call(item.id)",
            "ui_cm_interface::komi_video_call_hangup(item.id)",
            "ui_cm_interface::komi_pill_clients()",
            "ui_cm_interface::close(item.id)",
        ):
            self.assertIn(call, pills, call)

        voice = fn_block(cm, "close_voice_call")
        self.assertIn('target_os = "windows"', voice)
        self.assertIn('feature = "flutter"', voice)
        self.assertIn('Data::CloseVoiceCall("".to_owned())', voice)
        self.assertNotRegex(
            voice.split("pub fn close_voice_call", 1)[0],
            r"#\[cfg\(any\(target_os = \"android\", target_os = \"ios\", feature = \"flutter\"\)\)\]\s*$",
        )

        video = fn_block(cm, "komi_video_call")
        self.assertIn('target_os = "windows"', video)
        self.assertIn("Data::KomiVideoCallCmd", video)
        hangup = fn_block(cm, "komi_video_call_hangup")
        self.assertIn('#[cfg(target_os = "windows")]', hangup)
        self.assertIn('komi_video_call(id, "hangup", false)', hangup)
        self.assertNotIn("let _ = id", hangup)

        clients = fn_block(cm, "komi_pill_clients")
        self.assertIn('#[cfg(target_os = "windows")]', clients)
        close = fn_block(cm, "close")
        self.assertIn('target_os = "ios"', close)
        self.assertNotIn('feature = "flutter"', close)


class IosRunner(unittest.TestCase):
    def test_ios_job_uses_macos_15_and_keeps_its_toolchain(self):
        workflow = text(".github/workflows/komiremote-ios-test.yml")
        macos = text(".github/workflows/komiremote-macos-test.yml")
        self.assertNotIn("runs-on: macos-14", workflow)
        self.assertIn("runs-on: macos-15\n", workflow)
        self.assertIn("macos-14-arm64 is no longer offered", workflow)
        self.assertIn("os: macos-15,", macos)
        self.assertIn('FLUTTER_VERSION: "3.24.5"', workflow)
        self.assertIn("flutter-version: ${{ env.FLUTTER_VERSION }}", workflow)
        self.assertIn("nasm-2.16.03-macosx.zip", workflow)
        self.assertIn("nasm-2.16.03/nasm", workflow)
        self.assertIn("--triplet arm64-ios", workflow)
        self.assertIn('VCPKG_COMMIT_ID: 9e593bb18ea69cc5095e012465dcd675a822ed0d', workflow)
        self.assertIn('VCPKG_COMMIT_ID: 9e593bb18ea69cc5095e012465dcd675a822ed0d', macos)


class LinuxPackageNames(unittest.TestCase):
    def test_flutter_build_looks_for_the_deb_build_py_writes(self):
        build = text("build.py")
        self.assertIn("dpkg-deb -b tmpdeb komi-remote.deb;", build)
        self.assertIn("os.rename('komi-remote.deb', '../komi-remote-%s.deb' % version)", build)
        workflow = text(".github/workflows/flutter-build.yml")
        self.assertNotIn("rustdesk*??.deb", workflow)
        self.assertNotIn("rustdesk-*-${{ matrix.job.arch }}.deb", workflow)
        self.assertNotIn("rustdesk-*-riscv64.deb", workflow)
        self.assertNotIn("appimage/rustdesk.deb", workflow)
        self.assertIn("debs=(komi-remote*.deb)", workflow)
        self.assertIn("build.py did not produce a komi-remote deb", workflow)
        self.assertIn("build.py --package did not produce a komi-remote deb", workflow)
        self.assertIn("expected one komi-remote-*-${{ matrix.job.arch }}.deb", workflow)
        self.assertIn("debs=(komi-remote-*-riscv64.deb)", workflow)
        self.assertIn("if-no-files-found: error", workflow)
        self.assertIn("fail_on_unmatched_files: true", workflow)
        self.assertIn("name: komi-remote-${{ matrix.job.arch }}.deb", workflow)
        self.assertIn("path: komi-remote-*-${{ matrix.job.arch }}.deb", workflow)
        self.assertIn("komi-remote-*-${{ matrix.job.arch }}-sciter.deb", workflow)
        self.assertIn("appimage/komi-remote.deb", workflow)
        self.assertIn("appimage-builder did not produce a komi-remote AppImage", workflow)
        self.assertIn("./appimage/komi-remote-*.AppImage", workflow)
        self.assertIn("expected one komi-remote deb for flatpak", workflow)
        self.assertIn("rpmbuild did not produce a komi-remote rpm", workflow)
        self.assertIn("rpmbuild did not produce a komi-remote suse rpm", workflow)
        self.assertIn("files: |\n            komi-remote-*.deb\n            komi-remote-*.rpm", workflow)
        self.assertIn("res/komi-remote-*.pkg.tar.zst", workflow)
        self.assertIn("flatpak/komi-remote-${{ env.VERSION }}-${{ matrix.job.arch }}${{ matrix.job.suffix }}.flatpak", workflow)
        self.assertNotIn("rustdesk-*.rpm", workflow)
        self.assertNotIn("/usr/lib/rustdesk/libdrmtap.so.0", workflow)
        self.assertNotIn("/usr/share/rustdesk/", workflow)

    def test_appimage_recipes_open_the_komi_deb_and_pin_the_filename(self):
        for arch in ("x86_64", "aarch64"):
            recipe = text(f"appimage/AppImageBuilder-{arch}.yml")
            self.assertIn("bsdtar -zxvf komi-remote.deb", recipe)
            self.assertIn(f"file_name: komi-remote-1.5.1-{arch}.AppImage", recipe)
            self.assertIn("exec: usr/share/komiremote/komiremote", recipe)
            self.assertIn("$APPDIR/usr/share/komiremote/lib", recipe)
            self.assertNotIn("bsdtar -zxvf rustdesk.deb", recipe)
            self.assertNotIn("usr/share/rustdesk", recipe)


class WindowsFingerprintDocs(unittest.TestCase):
    def test_windows_ci_docs_require_two_fingerprints(self):
        ci = text("docs/komiremote/CI-WINDOWS-TEST.md")
        build = text("docs/komiremote/BUILD.md")
        validation = text("docs/komiremote/VALIDATION.md")
        self.assertIn("## Contrat actuel des empreintes", ci)
        self.assertIn("`engine_sha256` et `usbmmidd_sha256`", ci)
        self.assertIn("`printer_sha256`", ci)
        self.assertIn("`adapter_sha256` ne sont plus des inputs", ci)
        self.assertIn("deux archives (engine et USB)", ci)
        self.assertIn("deux digests approuvés requis (engine et USB)", ci)
        self.assertIn("portait encore sur quatre archives", ci)
        self.assertIn("quatre motifs de versions", ci)
        self.assertNotIn("SHA256 approuvés des **quatre** archives", ci)
        self.assertNotIn("quatre digests approuvés requis et provenance", ci)
        self.assertIn("`engine_sha256`, `usbmmidd_sha256`", build)
        self.assertIn("printer et adapter ne sont", build)
        self.assertNotIn("quatre empreintes approuvées", build)
        self.assertIn("**B1 maintenu, deux entrées**", validation)
        self.assertIn("ne sont plus utilisés", validation)
        self.assertNotIn("quatre SHA256 approuvés exigés", validation)
        self.assertIn("quatre ICO intégrés", validation)


class WindowsInstallerRequired(unittest.TestCase):
    def test_unsigned_job_fails_when_the_portable_installer_is_missing(self):
        workflow = text(".github/workflows/komiremote-windows-test.yml")
        platforms = text("docs/komiremote/PLATFORMS.md")
        self.assertNotIn("portable packer did not produce an installer", workflow)
        self.assertNotIn("if (-not (Test-Path $installer)) { exit 0 }", workflow)
        self.assertIn('if (-not (Test-Path $installer)) { throw "missing $installer" }', workflow)
        self.assertIn("test -s komiremote-test-output/KomiRemote-1.5.1-install.exe", workflow)
        self.assertIn("test -s komiremote-signpath-installer/KomiRemote-1.5.1-install.exe", workflow)
        self.assertIn('assert "KomiRemote-1.5.1-install.exe" in files', workflow)
        self.assertIn("base_dir='rustdesk'", workflow)
        self.assertIn("Le job échoue si `KomiRemote-1.5.1-install.exe` n’est pas produit.", platforms)
        pack = workflow.split("Pack portable installer after rustdesk.exe signing", 1)[1]
        pack = pack.split("- name:", 1)[0]
        self.assertIn("test -s komiremote-test-output/KomiRemote-1.5.1-install.exe", pack)
        self.assertNotIn("exit 0", pack)


class LinuxInstallPaths(unittest.TestCase):
    def test_packages_install_beside_rustdesk(self):
        specs = [
            "res/rpm-flutter.spec",
            "res/rpm-flutter-suse.spec",
            "res/rpm.spec",
            "res/rpm-suse.spec",
        ]
        for rel in specs:
            body = text(rel)
            self.assertIn("Name:       komi-remote", body, rel)
            self.assertIn("/usr/share/komiremote", body, rel)
            self.assertIn("/usr/bin/komiremote", body, rel)
            self.assertNotIn("/usr/lib/rustdesk", body, rel)
            self.assertNotIn("/etc/rustdesk", body, rel)
            for line in body.splitlines():
                if "/usr/share/rustdesk" in line or "/usr/bin/rustdesk" in line:
                    self.assertTrue(line.strip().startswith("#"), f"{rel}: {line}")
        for rel in ("res/rpm-flutter.spec", "res/rpm-flutter-suse.spec"):
            body = text(rel)
            self.assertIn("/usr/lib/komiremote/libdrmtap.so.0", body)
            self.assertIn("%global __requires_exclude_from ^/usr/lib/komiremote/.*$", body)
            self.assertIn("%global __provides_exclude_from ^/usr/lib/komiremote/.*$", body)
        pkgbuild = text("res/PKGBUILD")
        self.assertIn("pkgname=komi-remote", pkgbuild)
        self.assertIn('"${pkgdir}/usr/lib/komiremote/libdrmtap.so.0"', pkgbuild)
        self.assertIn("/usr/share/komiremote/komiremote", pkgbuild)
        self.assertNotIn("/usr/lib/rustdesk", pkgbuild)
        self.assertNotIn("/usr/share/rustdesk", pkgbuild)
        pacman = text("res/pacman_install")
        self.assertIn("/etc/systemd/system/komiremote.service", pacman)
        self.assertNotIn("rustdesk", pacman)
        ui = text("src/ui.rs")
        self.assertIn('"/usr/share/komiremote/libsciter-gtk.so"', ui)
        self.assertLess(ui.index('"", "/usr", "komiremote"'), ui.index('"", "/usr", "rustdesk"'))
        drm = text("libs/scrap/src/common/drmtap_dl.rs")
        self.assertIn("/usr/lib/komiremote", drm)
        self.assertNotIn("/usr/lib/rustdesk", drm)
        build = text("build.py")
        self.assertNotIn("/usr/share/rustdesk", build)
        self.assertIn(
            "mv komi-remote-%s-0-x86_64.pkg.tar.zst komi-remote-%s-manjaro-arch.pkg.tar.zst",
            build,
        )
        self.assertIn(
            "komi-remote-%s-0.x86_64.rpm ./komi-remote-%s-fedora28-centos8.rpm",
            build,
        )
        self.assertIn("komi-remote-%s-0.x86_64.rpm ./komi-remote-%s-suse.rpm", build)
        self.assertIn("build_deb_from_folder(version, 'sciter-stage')", build)
        self.assertIn("os.rename(staged_bin, staged_komi)", build)
        manifest = text("flatpak/rustdesk.json")
        self.assertIn('"id": "fr.komjordan.komiremote"', manifest)
        self.assertIn('"command": "komiremote"', manifest)
        self.assertIn("bsdtar -Oxf komi-remote.deb", manifest)
        self.assertIn("/app/share/komiremote/komiremote", manifest)
        self.assertNotIn("com.rustdesk.RustDesk", manifest)
        self.assertNotIn("share/rustdesk", manifest)
        meta = text("flatpak/fr.komjordan.komiremote.metainfo.xml")
        self.assertIn("<id>fr.komjordan.komiremote</id>", meta)
        workflow = text(".github/workflows/flutter-build.yml")
        self.assertIn("flatpak/komi-remote.deb", workflow)
        self.assertIn("fr.komjordan.komiremote", workflow)
        self.assertIn("grep -qx /usr/lib/komiremote/libdrmtap.so.0", workflow)
        self.assertIn('for f in komiremote lib/librustdesk.so', workflow)
        self.assertIn("/tmp/deb/usr/share/komiremote/$f", workflow)


def split_jobs(source):
    jobs = {}
    current = None
    buf = []
    in_jobs = False
    for line in source.splitlines(True):
        if not in_jobs:
            if line.startswith("jobs:"):
                in_jobs = True
            continue
        if line.strip() == "":
            if current:
                buf.append(line)
            continue
        if not line.startswith(" ") and not line.startswith("#"):
            break
        if re.match(r"^  [A-Za-z0-9_.-]+:\s*$", line):
            if current:
                jobs[current] = "".join(buf)
            current = line.strip()[:-1]
            buf = [line]
        elif current:
            buf.append(line)
    if current:
        jobs[current] = "".join(buf)
    return jobs


def is_windows_job(body):
    for line in body.splitlines():
        if line.strip().startswith("#"):
            continue
        if re.search(r"runs-on:.*windows", line):
            return True
        if re.search(r"\bos:\s*windows-", line):
            return True
    return False


def step_block(job, name):
    marker = f"- name: {name}\n"
    idx = job.index(marker)
    rest = job[idx:]
    nxt = rest.find("\n      - name:", len(marker))
    block = rest if nxt < 0 else rest[:nxt]
    return block.strip() + "\n"


# A command word, not a mention inside echo/choco/apt package lists on the same line
# unless unzip or 7z is what the shell actually executes.
UNZIP_OR_7Z = re.compile(r"(?:^|[;&|`(])\s*(?:unzip|7z)(?:\.exe)?\b")


class WindowsSciterUnzip(unittest.TestCase):
    def test_i686_sciter_job_puts_unzip_on_path_before_the_build(self):
        workflow = text(".github/workflows/flutter-build.yml")
        jobs = split_jobs(workflow)
        flutter = jobs["build-for-windows-flutter"]
        sciter = jobs["build-for-windows-sciter"]
        self.assertIn("i686-pc-windows-msvc", sciter)
        self.assertIn("os: windows-2022", sciter)
        name = "Ensure unzip is on PATH for flutter-action"
        self.assertEqual(step_block(flutter, name), step_block(sciter, name))
        block = step_block(sciter, name)
        self.assertIn('git_unzip="/c/Program Files/Git/usr/bin"', block)
        self.assertIn("choco install unzip -y --no-progress", block)
        self.assertIn('echo "/c/ProgramData/chocolatey/bin" >> "$GITHUB_PATH"', block)
        self.assertIn("exit 1", block)
        self.assertNotIn("|| true", block)
        build_at = sciter.index("- name: Build rustdesk")
        self.assertLess(sciter.index(f"- name: {name}"), build_at)
        self.assertLess(build_at, sciter.index("unzip usbmmidd_v2.zip"))
        build = sciter[build_at:]
        build = build.split("\n      - name:", 1)[0]
        self.assertIn("unzip usbmmidd_v2.zip", build)
        self.assertNotIn("|| true", build.split("unzip usbmmidd_v2.zip", 1)[0])
        unzip_line = next(line for line in build.splitlines() if "unzip usbmmidd_v2.zip" in line)
        self.assertNotIn("||", unzip_line)

    def test_windows_jobs_that_call_unzip_or_7z_install_it_first(self):
        for path in sorted((ROOT / ".github/workflows").glob("*.yml")):
            source = text(path.relative_to(ROOT))
            for name, body in split_jobs(source).items():
                if not is_windows_job(body):
                    continue
                invocations = []
                for lineno, line in enumerate(body.splitlines(), 1):
                    stripped = line.strip()
                    if stripped.startswith("#"):
                        continue
                    if "|| true" in line and re.search(r"\b(unzip|7z)(?:\.exe)?\b", line):
                        self.fail(f"{path.name}:{name}:{lineno} masks unzip/7z: {stripped}")
                    if UNZIP_OR_7Z.search(line):
                        invocations.append(lineno)
                if not invocations:
                    continue
                step_lines = [
                    lineno
                    for lineno, line in enumerate(body.splitlines(), 1)
                    if "Ensure unzip is on PATH for flutter-action" in line
                ]
                self.assertTrue(step_lines, f"{path.name}:{name} calls unzip or 7z")
                self.assertLess(step_lines[0], invocations[0], f"{path.name}:{name}")


class FlatpakMetainfoUrls(unittest.TestCase):
    def test_metainfo_uses_komi_urls_and_drops_rustdesk_links(self):
        import xml.dom.minidom as m

        meta_path = ROOT / "flatpak/fr.komjordan.komiremote.metainfo.xml"
        meta = text("flatpak/fr.komjordan.komiremote.metainfo.xml")
        m.parse(str(meta_path))
        self.assertIn('url="https://komjordan.fr/komi.html"', text("res/PKGBUILD"))
        self.assertIn('<url type="homepage">https://komjordan.fr/komi.html</url>', meta)
        self.assertIn(
            '<url type="bugtracker">https://github.com/komjordan/KomiRemote/issues</url>',
            meta,
        )
        self.assertIn(
            '<url type="vcs-browser">https://github.com/komjordan/KomiRemote</url>',
            meta,
        )
        for kind in ("donation", "faq", "help", "translate", "contribute", "contact"):
            self.assertNotIn(f'type="{kind}"', meta)
        for leftover in (
            "https://rustdesk.com",
            "github.com/rustdesk/rustdesk",
            "https://ko-fi.com/rustdesk",
        ):
            self.assertNotIn(leftover, meta)
        # No Komi page in the repo replaces faq, help, donation, translate,
        # contribute or contact. privacy.html and the update manifest stay out.
        self.assertNotIn("privacy.html", meta)
        self.assertNotIn("komi-version.json", meta)

    def test_packaged_desktop_and_icons_stay_komi_beside_rustdesk(self):
        desktop = text("res/komiremote.desktop")
        self.assertIn("Name=Komi Remote", desktop)
        self.assertIn("Exec=komiremote %u", desktop)
        self.assertIn("Icon=komiremote", desktop)
        self.assertNotIn("rustdesk", desktop)
        link = text("res/komiremote-link.desktop")
        self.assertIn("Name=Komi Remote", link)
        self.assertIn("Exec=komiremote %u", link)
        self.assertIn("Icon=komiremote", link)
        self.assertIn("x-scheme-handler/komiremote", link)
        self.assertIn("x-scheme-handler/rustdesk", link)
        self.assertNotIn("Exec=rustdesk", link)
        self.assertNotIn("TryExec=rustdesk", link)
        manifest = text("flatpak/rustdesk.json")
        self.assertIn('"rename-desktop-file": "komiremote.desktop"', manifest)
        self.assertIn('"rename-icon": "komiremote"', manifest)
        self.assertNotIn("rustdesk.desktop", manifest)
        self.assertNotIn("com.rustdesk.RustDesk", manifest)
        for arch in ("x86_64", "aarch64"):
            recipe = text(f"appimage/AppImageBuilder-{arch}.yml")
            self.assertIn("name: Komi Remote", recipe)
            self.assertIn("icon: komiremote", recipe)
            self.assertIn("apps/komiremote.png", recipe)
            self.assertIn("apps/komiremote.svg", recipe)
            self.assertNotIn("apps/rustdesk.png", recipe)
            self.assertNotIn("rustdesk.desktop", recipe)
        for rel in (
            "res/PKGBUILD",
            "res/rpm.spec",
            "res/rpm-suse.spec",
            "res/rpm-flutter.spec",
            "res/rpm-flutter-suse.spec",
            "res/pacman_install",
            "build.py",
        ):
            body = text(rel)
            self.assertIn("komiremote.desktop", body, rel)
            self.assertNotIn("rustdesk.desktop", body, rel)
            self.assertNotIn("rustdesk.service", body, rel)


if __name__ == "__main__":
    unittest.main()
