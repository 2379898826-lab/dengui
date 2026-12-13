# The C bridge exports Java_ai_dengui_android_NativeBridge_* by name.
# Keep this contract when the AAR is embedded in a minified host.
-keepclasseswithmembernames class ai.dengui.android.NativeBridge {
    native <methods>;
}
