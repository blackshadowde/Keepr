adb install -r build/app/outputs/flutter-apk/app-release.apk
PKG=$(adb shell pm list packages | tr -d '\r' | grep -iE 'vibe|keepr' | head -1 | cut -d: -f2); echo "pkg $PKG"
adb logcat -c; adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1
for i in $(seq 1 60); do adb logcat -d -s flutter | grep -q 'SCHECK DONE' && break; sleep 5; done
adb shell getprop ro.build.version.release
adb logcat -d -s flutter | grep SCHECK || adb logcat -d | grep -iE 'AndroidRuntime|flutter' | tail -60
