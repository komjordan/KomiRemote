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


if __name__ == "__main__":
    unittest.main()
