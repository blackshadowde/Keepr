-keep class net.sqlcipher.** { *; }
# Calls (LiveKit / WebRTC native code looks these up by name)
-keep class org.webrtc.** { *; }
-keep class io.livekit.** { *; }
-keep class com.cloudwebrtc.webrtc.** { *; }
-keep class com.hiennv.flutter_callkit_incoming.** { *; }
# Nearby (Bluetooth chat) uses Bouncy Castle's plain classes only
-dontwarn org.bouncycastle.**
