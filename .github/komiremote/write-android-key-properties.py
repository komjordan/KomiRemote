"""Write flutter/android/key.properties from the environment. Never print secret values."""
import os
from pathlib import Path

required = (
    "ANDROID_KEYSTORE_PASSWORD",
    "ANDROID_KEY_PASSWORD",
    "ANDROID_KEY_ALIAS",
    "RUNNER_TEMP",
)
missing = [name for name in required if not os.environ.get(name)]
if missing:
    raise SystemExit("missing Android signing environment")

Path("flutter/android/key.properties").write_text(
    "storePassword={}\nkeyPassword={}\nkeyAlias={}\nstoreFile={}/komi-android.jks\n".format(
        os.environ["ANDROID_KEYSTORE_PASSWORD"],
        os.environ["ANDROID_KEY_PASSWORD"],
        os.environ["ANDROID_KEY_ALIAS"],
        os.environ["RUNNER_TEMP"],
    ),
    encoding="utf-8",
)
