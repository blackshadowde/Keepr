#!/bin/sh
# Nearby's engine in a simulation on a plain JVM, no phone needed: phones in
# a line, lost frames, crossing handshakes, store and forward, sync, and
# (with BITCHAT set to a bitchat-android checkout) Keepr's Noise against
# bitchat's own library. Needs java, a Kotlin compiler (Gradle's lib folder
# has one) and a Bouncy Castle jar.
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
SRC=$HERE/../../android/app/src/main/kotlin/app/vibe/chat/nearby
L=${GRADLE_LIB:-/opt/gradle-8.14.3/lib}
BC=${BCPROV:-/usr/share/java/bcprov-1.77.jar}
OUT=${TMPDIR:-/tmp}/nearby_sim
rm -rf "$OUT"; mkdir -p "$OUT/ss/android/util"
KCP="$L/kotlin-compiler-embeddable-2.0.21.jar:$L/kotlin-stdlib-2.0.21.jar:$L/kotlin-reflect-2.0.21.jar:$L/kotlin-script-runtime-2.0.21.jar:$L/kotlin-daemon-embeddable-2.0.21.jar:$L/trove4j-1.0.20200330.jar:$L/annotations-24.0.1.jar:$L/kotlinx-coroutines-core-jvm-1.6.4.jar"
CP="$L/kotlin-stdlib-2.0.21.jar:$BC"
EXTRA=$HERE/NoInterop.kt
if [ -n "$BITCHAT" ]; then
  echo 'package android.util; public final class Log { public static int d(String a,String b){return 0;} public static int i(String a,String b){return 0;} public static int w(String a,String b){return 0;} public static int e(String a,String b){return 0;} public static int e(String a,String b,Throwable t){return 0;} public static int w(String a,String b,Throwable t){return 0;} public static int v(String a,String b){return 0;} }' > "$OUT/ss/android/util/Log.java"
  javac -nowarn -d "$OUT/ssout" "$OUT/ss/android/util/Log.java" $(find "$BITCHAT/app/src/main/java/com/bitchat/android/noise/southernstorm" -name "*.java" ! -name package-info.java)
  CP="$CP:$OUT/ssout"
  EXTRA=$HERE/Interop.kt
fi
java -cp "$KCP" org.jetbrains.kotlin.cli.jvm.K2JVMCompiler -nowarn -no-stdlib -cp "$CP" -d "$OUT/out" \
  "$SRC/NearbyCrypto.kt" "$SRC/NearbyWire.kt" "$SRC/NearbyMesh.kt" "$HERE/MeshTest.kt" "$EXTRA"
java -cp "$OUT/out:$CP" app.keepr.chat.nearby.MeshTestKt
