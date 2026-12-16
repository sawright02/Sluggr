# The text recognition plugin refers to language packs this app leaves out.
# Only Latin script is used.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# ML Kit creates these by reflection, so the shrinker can't see that their
# constructors are used. Without this, scanning fails in release builds only.
-keep class * implements com.google.firebase.components.ComponentRegistrar {
    <init>();
}
