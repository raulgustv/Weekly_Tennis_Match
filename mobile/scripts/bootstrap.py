"""Generate Flutter native runners without overwriting application source."""
from pathlib import Path
import shutil
import subprocess
import tempfile
import plistlib
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
flutter = shutil.which("flutter")
if not flutter:
    sys.exit("Install Flutter SDK and add flutter to PATH first.")
with tempfile.TemporaryDirectory() as tmp:
    project = Path(tmp) / "mtc_mobile"
    subprocess.run([flutter, "create", "--platforms=android,ios", "--project-name=mtc_mobile",
                    "--org=es.madridtenniscommunity", "--no-pub", str(project)], check=True)
    for name in ("android", "ios"):
        if not (ROOT / name).exists():
            shutil.copytree(project / name, ROOT / name)
        else:
            print(f"Preserving existing {name}/.")
    if not (ROOT / ".metadata").exists():
        shutil.copy2(project / ".metadata", ROOT / ".metadata")
manifest = ROOT / "android/app/src/main/AndroidManifest.xml"
content = manifest.read_text(encoding="utf-8")
if 'android.permission.INTERNET' not in content:
    content = re.sub(r'(<manifest[^>]*>)', r'\1\n    <uses-permission android:name="android.permission.INTERNET" />', content, count=1)
content = content.replace('android:label="mtc_mobile"', 'android:label="MTC"')
if "android:allowBackup=" not in content:
    content = content.replace("<application", '<application android:allowBackup="false"', 1)
manifest.write_text(content, encoding="utf-8")
plist = ROOT / "ios/Runner/Info.plist"
with plist.open("rb") as f:
    data = plistlib.load(f)
data["CFBundleDisplayName"] = "MTC"
with plist.open("wb") as f:
    plistlib.dump(data, f, sort_keys=False)
subprocess.run([flutter, "pub", "get"], cwd=ROOT, check=True)
print("Native runners ready. Run flutter analyze, flutter test and flutter run.")
