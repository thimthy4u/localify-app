#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
command -v flutter >/dev/null || { echo 'Install Flutter and add it to PATH first.'; exit 1; }
# Generate Android scaffolding without replacing the supplied application files.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
flutter create --platforms=android --org com.thim --project-name localify "$tmp/localify"
cp -rn "$tmp/localify/android" .
cp -n "$tmp/localify/.metadata" . || true
cp -n "$tmp/localify/.gitignore" . || true
python3 - <<'PY'
from pathlib import Path
p=Path('android/app/src/main/AndroidManifest.xml')
s=p.read_text()
s=s.replace('<application', '''<uses-permission android:name="android.permission.READ_MEDIA_AUDIO" />
    <uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" android:maxSdkVersion="32" />
    <uses-permission android:name="android.permission.WAKE_LOCK" />
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE" />
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK" />
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
    <application''',1) if 'READ_MEDIA_AUDIO' not in s else s
s=s.replace('android:label="localify"','android:label="Localify"')
s=s.replace('android:name=".MainActivity"','android:name="com.ryanheise.audioservice.AudioServiceActivity"')
if 'com.ryanheise.audioservice.AudioService"' not in s:
 s=s.replace('</application>', '''<service android:name="com.ryanheise.audioservice.AudioService" android:foregroundServiceType="mediaPlayback" android:exported="true">
            <intent-filter><action android:name="android.media.browse.MediaBrowserService" /></intent-filter>
        </service>
        <receiver android:name="com.ryanheise.audioservice.MediaButtonReceiver" android:exported="true">
            <intent-filter><action android:name="android.intent.action.MEDIA_BUTTON" /></intent-filter>
        </receiver>
    </application>''')
p.write_text(s)
PY
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
