-keep class net.sqlcipher.** { *; }
# Calls (LiveKit / WebRTC native code looks these up by name)
-keep class org.webrtc.** { *; }
-keep class io.livekit.** { *; }
-keep class com.cloudwebrtc.webrtc.** { *; }
-keep class com.hiennv.flutter_callkit_incoming.** { *; }
# Nearby (Bluetooth chat) uses Bouncy Castle's plain classes only
-dontwarn org.bouncycastle.**
# The Rust Matrix library calls these by name
-keep class org.matrix.rustsdk.Android { *; }
-keep class org.rustls.platformverifier.CertificateVerifier { *; }
-keep class org.rustls.platformverifier.StatusCode { *; }
-keep class org.rustls.platformverifier.VerificationResult { *; }
