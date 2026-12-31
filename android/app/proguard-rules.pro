# ML Kit (texto recognition / commons) — ignora warnings de classes de dependência.
-dontwarn com.google.mlkit.**

# Keep rules mínimas para o plugin de reconhecimento de texto (reflection/serialization).
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.** { *; }
