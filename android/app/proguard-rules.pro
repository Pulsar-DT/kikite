# Keep Shizuku API, Provider, and Kikite's Shizuku UserService + AIDL binder intact in release builds.
-keep class rikka.shizuku.** { *; }
-keep interface rikka.shizuku.** { *; }
-keep class rikka.sui.** { *; }
-keep class moe.shizuku.** { *; }
-keep interface moe.shizuku.** { *; }

-keep class com.kikite.kikite.ShizukuInstallerService { *; }
-keep class com.kikite.kikite.IShizukuInstallerService { *; }
-keep class com.kikite.kikite.IShizukuInstallerService$** { *; }
