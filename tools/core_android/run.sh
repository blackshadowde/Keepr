#!/usr/bin/env bash
# Installs the test app on the running emulator and waits for its answer.
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb logcat -c
adb shell monkey -p app.keepr.chat -c android.intent.category.LAUNCHER 1 >/dev/null
for _ in $(seq 120); do
  adb logcat -d | grep -q 'REACH DONE' && break
  sleep 2
done
adb logcat -d > /tmp/log.txt
ok=0
echo "--- why, when it failed"
grep -E 'InvalidCertificate|FATAL EXCEPTION|JavaVM has|native verifier' /tmp/log.txt |
  grep -oE 'url: "[^"]*"|InvalidCertificate\([^ ]*|FATAL.*|JavaVM has.*|failed to call.*' | sort | uniq -c
echo "--- result"
grep -oE 'REACH .*' /tmp/log.txt
grep -q 'REACH DONE' /tmp/log.txt || ok=1
grep -q 'REACH FAILED' /tmp/log.txt && ok=1
# a bad certificate must be refused, and because of the certificate
for h in expired.badssl.com self-signed.badssl.com wrong.host.badssl.com; do
  if grep -q "https://$h/.*InvalidCertificate" /tmp/log.txt; then
    echo "refused as it should be: $h"
  else
    echo "NOT refused for its certificate: $h"; ok=1
  fi
done
exit $ok
