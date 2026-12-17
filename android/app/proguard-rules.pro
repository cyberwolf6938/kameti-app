# WorkManager (pulled in by Google Mobile Ads) builds its Room database by
# reflection: <Name>_Impl next to <Name>. R8 full mode renamed/stripped these
# and the app crashed on launch in androidx.startup.InitializationProvider.
-keep class * extends androidx.room.RoomDatabase { *; }
-keep class androidx.work.impl.** { *; }
-keep class androidx.room.** { *; }
