# Keep Shizuku API, Provider, and Kikite's Shizuku UserService + AIDL binder intact in release builds.
-keep class rikka.shizuku.** { *; }
-keep interface rikka.shizuku.** { *; }
-keep class rikka.sui.** { *; }
-keep class moe.shizuku.** { *; }
-keep interface moe.shizuku.** { *; }

-keep class com.pulsar.kikite.ShizukuInstallerService { *; }
-keep class com.pulsar.kikite.IShizukuInstallerService { *; }
-keep class com.pulsar.kikite.IShizukuInstallerService$** { *; }

# Keep audio_service classes intact for media notification and Android Auto MediaBrowserService.
-keep class com.ryanheise.audioservice.** { *; }

# Keep Kikite's ExoPlayer AudioSink visualizer tap hook intact under R8.
-keep class com.ryanheise.just_audio.KikiteAudioSinkHook { *; }
-keep interface com.ryanheise.just_audio.KikiteAudioSinkHook$** { *; }
