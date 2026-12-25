#!/usr/bin/env bash
# Installs the test app on the running emulator and waits for its answer.
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb logcat -c
adb shell monkey -p app.keepr.chat -c android.intent.category.LAUNCHER 1 >/dev/null
for _ in $(seq 90); do
  adb logcat -d | grep -q 'REACH DONE' && break
  sleep 2
done
adb logcat -d > /tmp/log.txt
echo "--- why, when it failed"
grep -iE 'platform-?verif|certificate|http_client|homeserver_config|AndroidRuntime|FATAL|JavaVM' /tmp/log.txt | cut -c1-700 | head -80
echo "--- result"
grep 'REACH' /tmp/log.txt
grep -q 'REACH DONE' /tmp/log.txt && ! grep -q 'REACH FAILED' /tmp/log.txt
