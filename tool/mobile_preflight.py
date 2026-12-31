"""Read-only source checks for Startrail. No device, SDK or network required."""
import json
import plistlib
import struct
import subprocess
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
APP = "dev.roadwhite.startrail"
ANDROID = "{http://schemas.android.com/apk/res/android}"


def check(ok, message):
    if not ok:
        raise SystemExit(f"FAIL: {message}")


def icon(path, pixels):
    # Require RGB without tRNS. Inspect chunks, not a substring in compressed data.
    with path.open("rb") as stream:
        check(stream.read(8) == b"\x89PNG\r\n\x1a\n", path)
        first = True
        while True:
            header = stream.read(8)
            check(len(header) == 8, path)
            size, tag = struct.unpack(">I4s", header)
            check(tag != b"tRNS", path)
            if first:
                check(tag == b"IHDR" and size == 13, path)
                w, h, depth, color = struct.unpack(">IIBB", stream.read(10))
                check(w == h == pixels and color == 2 and depth == 8, path)
                size -= 10
                first = False
            stream.seek(size, 1)
            check(len(stream.read(4)) == 4, path)
            if tag == b"IEND":
                break


def ios():
    runner = ROOT / "ios/Runner"
    project = (ROOT / "ios/Runner.xcodeproj/project.pbxproj").read_text()
    info = plistlib.loads((runner / "Info.plist").read_bytes())
    check(info["CFBundleDisplayName"] == "星轨", "iOS name")
    check(info["CFBundleIdentifier"] == "$(PRODUCT_BUNDLE_IDENTIFIER)", "bundle")
    check(project.count(f"PRODUCT_BUNDLE_IDENTIFIER = {APP};") == 3, "Runner IDs")
    check(not any(k.endswith("UsageDescription") for k in info), "review iOS permissions")
    scenes = info["UIApplicationSceneManifest"]["UISceneConfigurations"]
    scene = scenes["UIWindowSceneSessionRoleApplication"][0]
    check(scene["UISceneDelegateClassName"] == "$(PRODUCT_MODULE_NAME).SceneDelegate"
          and "FlutterSceneDelegate" in (runner / "SceneDelegate.swift").read_text()
          and "SceneDelegate.swift in Sources" in project, "scene")
    check("ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;" in project, "AppIcon")
    assets = runner / "Assets.xcassets/AppIcon.appiconset"
    slots = json.loads((assets / "Contents.json").read_text())["images"]
    check(len(slots) == 19, "review icon slots")
    for slot in slots:
        x, y = slot["size"].split("x")
        check(x == y, slot)
        icon(assets / slot["filename"], float(x) * int(slot["scale"][:-1]))
    print("iOS: identity, scene, permissions and 19 icon references OK")


def android():
    app = ROOT / "android/app"
    gradle = (app / "build.gradle.kts").read_text()
    for name in ("namespace", "applicationId"):
        check(f'{name} = "{APP}"' in gradle, name)
    src = app / "src"
    main = src / "main"
    activity = main / "kotlin" / APP.replace(".", "/") / "MainActivity.kt"
    check(f"package {APP}" in activity.read_text(), "activity")
    for variant in ("main", "debug", "profile", "release"):
        path = src / variant / "AndroidManifest.xml"
        if variant == "release" and not path.exists():
            continue
        manifest = ET.parse(path)
        permissions = {p.get(ANDROID + "name") for p in manifest.getroot()
                       if p.tag.startswith("uses-permission")}
        expected = {"android.permission.INTERNET"} if variant in ("debug", "profile") else set()
        check(permissions == expected, f"review {variant} permissions")
        if variant == "main":
            node = manifest.find("application")
            check(node.get(ANDROID + "label") == "星轨", "Android name")
            check(node.get(ANDROID + "icon") == "@mipmap/ic_launcher", "Android icon")
            check(node.find("activity").get(ANDROID + "name") == ".MainActivity", "entry")
    for density, px in zip(("mdpi", "hdpi", "xhdpi", "xxhdpi", "xxxhdpi"), (48, 72, 96, 144, 192)):
        icon(main / f"res/mipmap-{density}/ic_launcher.png", px)
    print("Android: identity, source permissions and 5 icons OK")
    if 'signingConfig = signingConfigs.getByName("debug")' in gradle:
        print("WARNING: debug signing configured. Do not distribute.")


if __name__ == "__main__":
    ios()
    android()
    files = subprocess.check_output(["git", "ls-files", "-z"], cwd=ROOT).decode().split("\0")
    for name in filter(None, files):
        path = ROOT / name
        check(path.suffix.lower() not in {".jks", ".keystore", ".p12", ".p8", ".pem",
              ".mobileprovision", ".apk", ".ipa", ".aab"} and
              path.name not in ("key.properties", ".env") and
              path.stat().st_size < 5 * 1024 * 1024, f"review tracked file {name}")
    print(f"Checked {len(files)-1} tracked paths. Build and device checks still required.")
