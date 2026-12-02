# Aturan R8 untuk build release.
#
# AGP 9 menjalankan R8 "full mode". Tanpa aturan ini R8 membuang/mengacak
# class ML Kit yang dimuat lewat refleksi, sehingga deteksi wajah gagal di
# build release (NullPointerException ... getClass() on a null object).

# ML Kit (deteksi wajah) + komponen internal Google Play services
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_** { *; }
-keep class com.google.android.gms.vision.** { *; }
-keep class com.google.android.odml.** { *; }

# Plugin Flutter ML Kit
-keep class com.google_mlkit_commons.** { *; }
-keep class com.google_mlkit_face_detection.** { *; }

-dontwarn com.google.mlkit.**
-dontwarn com.google.android.gms.internal.mlkit_vision_**
