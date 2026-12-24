# Flutter local notifications (R8 / ProGuard keep rules)
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-dontwarn com.dexterous.flutterlocalnotifications.**

# Preserve generic signatures and Gson TypeToken metadata in release builds
-keepattributes Signature,InnerClasses,EnclosingMethod
-keep class com.google.gson.** { *; }
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
-keep class * implements com.google.gson.TypeAdapter
-keep class * implements com.google.gson.InstanceCreator
-keep class * implements com.google.gson.JsonDeserializer
-keep class * implements com.google.gson.JsonSerializer

# Vosk / JNA native bindings
-keep class org.vosk.** { *; }
-keep class com.sun.jna.** { *; }

# JNA includes desktop-only AWT helpers. Android/Vosk does not use them.
# Suppress only these four unavailable Java SE classes reported by R8.
-dontwarn java.awt.Component
-dontwarn java.awt.GraphicsEnvironment
-dontwarn java.awt.HeadlessException
-dontwarn java.awt.Window
