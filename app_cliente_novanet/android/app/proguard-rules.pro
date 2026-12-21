-keep class com.google.mlkit.vision.text.chinese.** { *; }
-keep class com.google.mlkit.vision.text.devanagari.** { *; }
-keep class com.google.mlkit.vision.text.japanese.** { *; }
-keep class com.google.mlkit.vision.text.korean.** { *; }
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# Tuya SmartLife 7.11.0: reflection, native entry points and JSON models.
-keepattributes Exceptions,InnerClasses,EnclosingMethod,*Annotation*,Signature
-keepattributes SourceFile,LineNumberTable
-keepclasseswithmembernames class * { native <methods>; }
-keep class com.thingclips.** { *; }
-keep class com.alibaba.fastjson.** { *; }
-dontwarn com.alibaba.fastjson.**
-keep class javax.jmdns.** { *; }
-dontwarn javax.jmdns.**
-keep class chip.** { *; }
-dontwarn chip.**
-keep class matter.** { *; }
-keep class org.json.** { *; }
-keepclassmembers class * {
    public <init>(org.json.JSONObject);
    public void onEvent*(**);
}
-keepclassmembers class * implements java.io.Serializable {
    static final long serialVersionUID;
    private static final java.io.ObjectStreamField[] serialPersistentFields;
    private void writeObject(java.io.ObjectOutputStream);
    private void readObject(java.io.ObjectInputStream);
    java.lang.Object writeReplace();
    java.lang.Object readResolve();
}
