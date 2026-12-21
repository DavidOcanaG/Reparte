"""Ajustes tras `flutter create` (permisos, versiones mínimas, nombre)."""
import pathlib, re

root = pathlib.Path(__file__).resolve().parent.parent

def edit(path, fn):
    p = root / path
    if not p.exists():
        print('skip', path); return
    s = p.read_text(); n = fn(s)
    if n != s:
        p.write_text(n); print('patched', path)

# iOS: ML Kit necesita iOS 15.5+
def podfile(s):
    if re.search(r"^platform :ios", s, re.M):
        return re.sub(r"^platform :ios.*$", "platform :ios, '15.5'", s, flags=re.M)
    s2 = re.sub(r"^# platform :ios.*$", "platform :ios, '15.5'", s, flags=re.M)
    return s2 if s2 != s else "platform :ios, '15.5'\n" + s
edit('ios/Podfile', podfile)
edit('ios/Runner.xcodeproj/project.pbxproj',
     lambda s: re.sub(r'IPHONEOS_DEPLOYMENT_TARGET = [\d.]+;', 'IPHONEOS_DEPLOYMENT_TARGET = 15.5;', s))

def plist(s):
    add = {
        'NSCameraUsageDescription': 'Para hacer la foto al ticket.',
        'NSPhotoLibraryUsageDescription': 'Para elegir la foto de un ticket.',
    }
    for k, v in add.items():
        if k not in s:
            i = s.rfind('</dict>')
            s = s[:i] + f'\t<key>{k}</key>\n\t<string>{v}</string>\n' + s[i:]
    s = re.sub(r'(<key>CFBundleDisplayName</key>\s*<string>)[^<]*', r'\1Reparte', s)
    return s
edit('ios/Runner/Info.plist', plist)

# Android: Firebase pide minSdk 23 e Internet
for g in ('android/app/build.gradle.kts', 'android/app/build.gradle'):
    edit(g, lambda s: re.sub(r'minSdk(Version)?\s*=?\s*flutter\.minSdkVersion', 'minSdk = 23', s))

def manifest(s):
    if 'android.permission.INTERNET' not in s:
        s = s.replace('<application', '<uses-permission android:name="android.permission.INTERNET"/>\n    <application', 1)
    return re.sub(r'android:label="[^"]*"', 'android:label="Reparte"', s, count=1)
edit('android/app/src/main/AndroidManifest.xml', manifest)

edit('web/index.html', lambda s: re.sub(r'<title>.*?</title>', '<title>Reparte · divide la cuenta</title>', s))
edit('web/manifest.json', lambda s: s.replace('"name": "reparte"', '"name": "Reparte"').replace('"short_name": "reparte"', '"short_name": "Reparte"'))
