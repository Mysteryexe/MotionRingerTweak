"""Check that a release contains the correct architecture, layout and artwork."""
import hashlib
import io
from pathlib import Path
import plistlib
import subprocess
import sys
import tarfile

scheme = sys.argv[1]
assert scheme in ("rootless", "rootful")
rootless = scheme == "rootless"
prefix = "var/jb/" if rootless else ""
arch = "iphoneos-arm64" if rootless else "iphoneos-arm"
control = dict(line.split(": ", 1) for line in Path("control").read_text().splitlines())
version = control["Version"]
deb = Path("packages") / f'{control["Package"]}_{version}_{arch}.deb'
for field, value in [("Architecture", arch), ("Version", version), ("Package", control["Package"])]:
    assert subprocess.check_output(["dpkg-deb", "-f", deb, field], text=True).strip() == value, field
with tarfile.open(fileobj=io.BytesIO(subprocess.check_output(["dpkg-deb", "--fsys-tarfile", deb]))) as tar:
    files = {member.name.removeprefix("./"): tar.extractfile(member).read() for member in tar if member.isfile()}
assert files and all(p.startswith(prefix+"Library/") for p in files), list(files)
bundle = prefix + "Library/PreferenceBundles/MotionRingerPrefs.bundle/"
tweak = prefix + "Library/MobileSubstrate/DynamicLibraries/MotionRinger"
assert b"com.apple.springboard" in files[tweak + ".plist"]
assert files[tweak + ".dylib"] and files[bundle + "MotionRingerPrefs"]
for binary in [files[tweak + '.dylib'], files[bundle + 'MotionRingerPrefs']]:
    assert binary.startswith(bytes.fromhex('cafebabe00000002')), 'expected a dual-architecture Mach-O'
    assert not any(marker in binary for marker in (b'/home/', b'/media/', b'/Users/')), 'build paths in package'
assert files[prefix + "Library/PreferenceLoader/Preferences/MotionRinger.plist"]
assert plistlib.loads(files[bundle+"Info.plist"])["CFBundleShortVersionString"] == version
assert len(plistlib.loads(files[bundle+"Root.plist"])["items"]) >= 7
links = plistlib.loads(files[bundle+"Links.plist"])
assert {link["image"] for link in links} == {"mysteryexe", "hub", "duck", "paypal", "reo"}
for link in links:
    name = link["image"] + ".webp"
    assert files[bundle+name] == (Path("Preferences/Resources") / name).read_bytes()
    assert link["url"].startswith("https://")
print(f"PASS {scheme}: {deb}  sha256={hashlib.sha256(deb.read_bytes()).hexdigest()}")
