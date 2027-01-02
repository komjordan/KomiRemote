"""Workflow test filters must match a test that exists.

Flutter --plain-name is a case-sensitive substring. Flutter --name is a
regular expression. Several filters on one command must all match, which is
how `flutter test` combines them. Names are read from the Dart source, so a
name built only by interpolation can differ at runtime.
"""

from pathlib import Path
import re
import shlex
import unittest

import yaml

ROOT = Path(__file__).resolve().parents[1]
WORKFLOWS = ROOT / ".github" / "workflows"
UPSTREAM_REPOSITORY = "rustdesk/rustdesk"
UPSTREAM_GUARD = "${{ github.repository == 'rustdesk/rustdesk' }}"
TAG_PATTERNS = [
    "v[0-9]+.[0-9]+.[0-9]+",
    "[0-9]+.[0-9]+.[0-9]+",
    "v[0-9]+.[0-9]+.[0-9]+-[0-9]+",
    "[0-9]+.[0-9]+.[0-9]+-[0-9]+",
]
REMOVED_MANIFEST_FILTER = "macOS reads optional mac_* fields"
VALUE_OPTIONS = {
    "--concurrency",
    "--coverage-path",
    "--dart-define",
    "--file-reporter",
    "--reporter",
    "--shard-index",
    "--test-randomize-ordering-seed",
    "--timeout",
    "--total-shards",
}


def load_workflow(path):
    return yaml.load(path.read_text(encoding="utf-8"), Loader=yaml.BaseLoader)


def _ident_char(char):
    return char.isalnum() or char == "_"


def _skip_ws(source, index):
    while index < len(source) and source[index] in " \t\r\n":
        index += 1
    return index


def _read_string(source, index, raw):
    quote = source[index]
    triple = source.startswith(quote * 3, index)
    delimiter = quote * 3 if triple else quote
    index += len(delimiter)
    chars = []
    escapes = {
        "n": "\n",
        "r": "\r",
        "t": "\t",
        "'": "'",
        '"': '"',
        "\\": "\\",
        "$": "$",
    }
    while index < len(source):
        if not raw and source[index] == "\\":
            if index + 1 >= len(source):
                break
            chars.append(escapes.get(source[index + 1], source[index + 1]))
            index += 2
            continue
        if source.startswith(delimiter, index):
            return "".join(chars), index + len(delimiter)
        chars.append(source[index])
        index += 1
    return "".join(chars), index


def _skip_string(source, index):
    raw = False
    if source[index] == "r" and index + 1 < len(source) and source[index + 1] in "'\"":
        raw = True
        index += 1
    _, index = _read_string(source, index, raw)
    return index


def _keyword_at(source, index):
    if index > 0 and _ident_char(source[index - 1]):
        return None
    for word in ("testWidgets", "test", "group"):
        if not source.startswith(word, index):
            continue
        end = index + len(word)
        if end < len(source) and _ident_char(source[end]):
            continue
        return word
    return None


def _read_name(source, index):
    parts = []
    while True:
        index = _skip_ws(source, index)
        if index < len(source) and source[index] == "/" and index + 1 < len(source) and source[index + 1] == "/":
            newline = source.find("\n", index)
            index = len(source) if newline < 0 else newline + 1
            continue
        raw = False
        if index < len(source) and source[index] == "r" and index + 1 < len(source) and source[index + 1] in "'\"":
            raw = True
            index += 1
        if index >= len(source) or source[index] not in "'\"":
            break
        text, index = _read_string(source, index, raw)
        parts.append(text)
    if not parts:
        return None, index
    return "".join(parts), index


def dart_test_names(source):
    """Return full test names, with group prefixes separated by spaces."""
    names = []
    groups = []
    pending_groups = []
    brace = 0
    index = 0
    length = len(source)
    while index < length:
        while groups and brace < groups[-1][1]:
            groups.pop()
        char = source[index]
        if char == "/" and index + 1 < length and source[index + 1] == "/":
            newline = source.find("\n", index)
            index = length if newline < 0 else newline + 1
            continue
        if char == "/" and index + 1 < length and source[index + 1] == "*":
            end = source.find("*/", index + 2)
            index = length if end < 0 else end + 2
            continue
        if char == "r" and index + 1 < length and source[index + 1] in "'\"" and not (
            index > 0 and _ident_char(source[index - 1])
        ):
            index = _skip_string(source, index)
            continue
        if char in "'\"":
            index = _skip_string(source, index)
            continue
        if char == "{":
            brace += 1
            if pending_groups:
                groups.append((pending_groups.pop(0), brace))
            index += 1
            continue
        if char == "}":
            brace -= 1
            index += 1
            continue
        keyword = _keyword_at(source, index)
        if keyword is None:
            index += 1
            continue
        cursor = _skip_ws(source, index + len(keyword))
        if cursor >= length or source[cursor] != "(":
            index += 1
            continue
        label, cursor = _read_name(source, cursor + 1)
        if label is None:
            index += len(keyword)
            continue
        if keyword == "group":
            pending_groups.append(label)
        else:
            prefix = " ".join(name for name, _depth in groups)
            names.append(f"{prefix} {label}".strip() if prefix else label)
        index = cursor
    return names


def _logical_lines(text):
    pending = []
    for line in text.splitlines():
        stripped = line.rstrip()
        if stripped.endswith("\\"):
            pending.append(stripped[:-1])
            continue
        pending.append(stripped)
        yield _strip_shell_comment(" ".join(pending))
        pending = []
    if pending:
        yield _strip_shell_comment(" ".join(pending))


def _strip_shell_comment(line):
    quote = None
    index = 0
    while index < len(line):
        char = line[index]
        if quote:
            if char == "\\" and quote != "'" and index + 1 < len(line):
                index += 2
                continue
            if char == quote:
                quote = None
            index += 1
            continue
        if char in "'\"":
            quote = char
            index += 1
            continue
        if char == "#":
            return line[:index]
        index += 1
    return line


def flutter_test_argvs(run):
    argvs = []
    for line in _logical_lines(run):
        if "flutter test" not in line and "dart test" not in line:
            continue
        try:
            tokens = shlex.split(line, posix=True)
        except ValueError as error:
            raise AssertionError(f"could not parse test command: {line}") from error
        for index, token in enumerate(tokens):
            if token not in ("flutter", "dart"):
                continue
            if index + 1 >= len(tokens) or tokens[index + 1] != "test":
                continue
            argv = []
            for item in tokens[index + 1 :]:
                if item in ("&&", "||", "|", ";"):
                    break
                argv.append(item.rstrip(";"))
            argvs.append([item for item in argv if item])
    return argvs


def name_filters(argv):
    plains = []
    regexes = []
    files = []
    index = 1
    while index < len(argv):
        arg = argv[index]
        if arg in ("--plain-name", "-N", "--name", "-n"):
            if index + 1 >= len(argv):
                raise AssertionError(f"missing value for {arg}")
            value = argv[index + 1]
            if arg in ("--plain-name", "-N"):
                plains.append(value)
            else:
                regexes.append(value)
            index += 2
            continue
        if arg.startswith("--plain-name=") or arg.startswith("--name="):
            key, value = arg.split("=", 1)
            if key == "--plain-name":
                plains.append(value)
            else:
                regexes.append(value)
            index += 1
            continue
        if arg.startswith("-"):
            if arg in VALUE_OPTIONS and index + 1 < len(argv) and not argv[index + 1].startswith("-"):
                index += 2
                continue
            index += 1
            continue
        if arg.endswith(".dart"):
            files.append(arg)
        index += 1
    return plains, regexes, files


def filters_match(name, plains, regexes):
    if any(plain not in name for plain in plains):
        return False
    for pattern in regexes:
        if re.search(pattern, name) is None:
            return False
    return True


def _working_directory(workflow, job, step):
    def from_node(node):
        defaults = node.get("defaults") if isinstance(node, dict) else None
        run = defaults.get("run") if isinstance(defaults, dict) else None
        if isinstance(run, dict):
            return run.get("working-directory")
        return None

    return step.get("working-directory") or from_node(job) or from_node(workflow)


def _resolve_dart(working_directory, relative):
    candidates = []
    if working_directory:
        candidates.append(ROOT / working_directory / relative)
    candidates.append(ROOT / relative)
    candidates.append(ROOT / "flutter" / relative)
    for candidate in candidates:
        if candidate.is_file():
            return candidate
    return None


def _dart_files_for(working_directory, files):
    if files:
        resolved = []
        missing = []
        for relative in files:
            path = _resolve_dart(working_directory, relative)
            if path is None:
                missing.append(relative)
            else:
                resolved.append(path)
        return resolved, missing
    base = ROOT / working_directory if working_directory else ROOT / "flutter"
    if not base.is_dir():
        return [], [str(base)]
    return sorted(base.rglob("*_test.dart")), []


def check_run(label, working_directory, run):
    problems = []
    for argv in flutter_test_argvs(run):
        plains, regexes, files = name_filters(argv)
        if not plains and not regexes:
            continue
        dart_files, missing = _dart_files_for(working_directory, files)
        for relative in missing:
            problems.append(f"{label}: missing test file {relative}")
        names = []
        for path in dart_files:
            names.extend(dart_test_names(path.read_text(encoding="utf-8")))
        try:
            matched = any(filters_match(name, plains, regexes) for name in names)
        except re.error as error:
            problems.append(f"{label}: bad --name pattern {regexes}: {error}")
            continue
        if not matched:
            shown = plains + regexes
            problems.append(f"{label}: no test matches {shown}")
    return problems


def _step_scripts(step):
    scripts = []
    if isinstance(step.get("run"), str):
        scripts.append(step["run"])
    with_block = step.get("with")
    if isinstance(with_block, dict):
        for value in with_block.values():
            if isinstance(value, str) and (
                "flutter test" in value or "dart test" in value or "--plain-name" in value or "--name" in value
            ):
                scripts.append(value)
    return scripts


def workflow_filter_problems():
    problems = []
    for path in sorted(WORKFLOWS.glob("*.yml")) + sorted(WORKFLOWS.glob("*.yaml")):
        workflow = load_workflow(path)
        for job_name, job in (workflow.get("jobs") or {}).items():
            if not isinstance(job, dict):
                continue
            for step in job.get("steps") or []:
                if not isinstance(step, dict):
                    continue
                label = f"{path.name}:{job_name}:{step.get('name', '')}"
                working_directory = _working_directory(workflow, job, step)
                for script in _step_scripts(step):
                    problems.extend(check_run(label, working_directory, script))
    return problems


class DartTestNameTests(unittest.TestCase):
    def test_groups_and_adjacent_strings(self):
        source = """
        group('outer', () {
          group('inner', () {
            test('plain', () {});
            test(
              'split '
              'name', () {});
          });
        });
        testWidgets('widget case', (tester) async {});
        // test('commented out', () {});
        """
        self.assertEqual(
            dart_test_names(source),
            ["outer inner plain", "outer inner split name", "widget case"],
        )

    def test_updater_file_exposes_its_test_names(self):
        source = (ROOT / "flutter/test/komi_update_logic_test.dart").read_text(encoding="utf-8")
        names = dart_test_names(source)
        self.assertIn("asset URL is preferred when it matches the platform", names)
        self.assertIn("only this repository on GitHub is allowed", names)
        self.assertIn("check runs at most once per 24h", names)
        self.assertGreaterEqual(len(names), 7)
        self.assertIn("platform: 'macos'", source)
        self.assertNotIn(REMOVED_MANIFEST_FILTER, source)


class FilterMatchTests(unittest.TestCase):
    def test_plain_name_and_regex_follow_flutter(self):
        names = ["asset URL is preferred when it matches the platform"]
        self.assertTrue(filters_match(names[0], ["asset URL"], []))
        self.assertFalse(filters_match(names[0], [REMOVED_MANIFEST_FILTER], []))
        self.assertTrue(filters_match(names[0], [], [r"asset URL"]))
        self.assertFalse(filters_match(names[0], [], [r"^macOS reads"]))
        self.assertTrue(filters_match(names[0], ["asset URL", "platform"], []))
        self.assertFalse(filters_match(names[0], ["asset URL", REMOVED_MANIFEST_FILTER], []))

    def test_removed_manifest_filter_matches_no_updater_test(self):
        names = dart_test_names(
            (ROOT / "flutter/test/komi_update_logic_test.dart").read_text(encoding="utf-8")
        )
        self.assertFalse(any(filters_match(name, [REMOVED_MANIFEST_FILTER], []) for name in names))


class WorkflowFilterTests(unittest.TestCase):
    def test_workflow_filters_match_existing_tests(self):
        self.assertEqual(workflow_filter_problems(), [])

    def test_scanner_rejects_the_removed_macos_filter(self):
        run = (
            "flutter pub get --enforce-lockfile\n"
            "flutter test --timeout 60s test/komi_update_logic_test.dart "
            f'--plain-name "{REMOVED_MANIFEST_FILTER}"\n'
        )
        problems = check_run("komiremote-macos-test.yml", "flutter", run)
        self.assertEqual(len(problems), 1)
        self.assertIn(REMOVED_MANIFEST_FILTER, problems[0])

    def test_macos_job_runs_the_full_updater_file(self):
        workflow = load_workflow(WORKFLOWS / "komiremote-macos-test.yml")
        steps = [
            step
            for step in workflow["jobs"]["macos"]["steps"]
            if "komi_update_logic_test.dart" in step.get("run", "")
        ]
        self.assertEqual(len(steps), 1)
        step = steps[0]
        self.assertEqual(step["working-directory"], "flutter")
        self.assertIn(
            "flutter test --timeout 60s test/komi_update_logic_test.dart\n",
            step["run"],
        )
        self.assertNotIn("--plain-name", step["run"])
        self.assertNotIn("--name", step["run"])
        self.assertEqual(check_run("macos", "flutter", step["run"]), [])
        for path in WORKFLOWS.glob("*.yml"):
            self.assertNotIn(REMOVED_MANIFEST_FILTER, path.read_text(encoding="utf-8"), path.name)


class UpstreamTagWorkflowTests(unittest.TestCase):
    def test_legacy_tag_jobs_publish_only_on_upstream(self):
        for filename in ("flutter-tag.yml", "fdroid.yml"):
            workflow = load_workflow(WORKFLOWS / filename)
            self.assertEqual(set(workflow["on"]), {"workflow_dispatch", "push"}, filename)
            self.assertEqual(workflow["on"]["push"]["tags"], TAG_PATTERNS, filename)
            jobs = workflow["jobs"]
            self.assertGreaterEqual(len(jobs), 1, filename)
            for job_name, job in jobs.items():
                self.assertEqual(job.get("if"), UPSTREAM_GUARD, f"{filename}:{job_name}")

        tag = load_workflow(WORKFLOWS / "flutter-tag.yml")["jobs"]["run-flutter-tag-build"]
        self.assertTrue(tag["uses"].endswith("/flutter-build.yml"))
        self.assertEqual(tag["secrets"], "inherit")
        self.assertEqual(tag["with"]["upload-artifact"], "true")
        self.assertEqual(tag["with"]["upload-tag"], "${{ github.ref_name }}")
        self.assertEqual(tag["with"]["publish-update-metadata"], UPSTREAM_GUARD)

        fdroid = load_workflow(WORKFLOWS / "fdroid.yml")["jobs"]["update-fdroid-version-file"]
        release = next(
            step
            for step in fdroid["steps"]
            if str(step.get("uses", "")).startswith("softprops/action-gh-release@")
        )
        self.assertEqual(release["with"]["tag_name"], "fdroid-version")
        self.assertIn("rustdesk-version.txt", release["with"]["files"])
        generate = next(step["run"] for step in fdroid["steps"] if "run" in step)
        self.assertIn("rustdesk-version.txt", generate)
        self.assertIn(UPSTREAM_REPOSITORY, UPSTREAM_GUARD)


if __name__ == "__main__":
    unittest.main()
