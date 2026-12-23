allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)

    // Inject a minimal, build-time AudioSink hook into :just_audio without
    // modifying ~/.pub-cache so Kikite can tap raw pre-volume ExoPlayer PCM
    // directly for its real-time visualizer (no RECORD_AUDIO, no AudioFlinger
    // deep-buffer stalls).
    if (project.name == "just_audio") {
        afterEvaluate {
            val androidExt =
                project.extensions.findByName("android") as? com.android.build.api.dsl.LibraryExtension
                    ?: return@afterEvaluate
            val origJavaDir = project.file("src/main/java")
            val patchedJavaDir = project.layout.buildDirectory.dir("kikite-patched-java").get().asFile

            val patchTask = project.tasks.register("patchJustAudioForKikiteTap") {
                inputs.dir(origJavaDir)
                outputs.dir(patchedJavaDir)
                doLast {
                    if (patchedJavaDir.exists()) {
                        patchedJavaDir.deleteRecursively()
                    }
                    origJavaDir.copyRecursively(patchedJavaDir, overwrite = true)

                    val pkgDir = java.io.File(patchedJavaDir, "com/ryanheise/just_audio")
                    val hookFile = java.io.File(pkgDir, "KikiteAudioSinkHook.java")
                    hookFile.writeText(
                        """
                        package com.ryanheise.just_audio;

                        import androidx.media3.exoplayer.audio.AudioSink;

                        public final class KikiteAudioSinkHook {
                            public interface Factory {
                                AudioSink wrap(AudioSink baseSink);
                            }

                            public interface SessionObserver {
                                void onSessionIdChanged(AudioSink sink, int audioSessionId);
                            }

                            public static volatile Factory factory;
                            public static volatile SessionObserver sessionObserver;

                            private KikiteAudioSinkHook() {}
                        }
                        """.trimIndent() + "\n"
                    )

                    val playerFile = java.io.File(pkgDir, "AudioPlayer.java")
                    var src = playerFile.readText()

                    val fieldTarget = "    private ExoPlayer player;"
                    check(src.contains(fieldTarget)) {
                        "Failed to locate ExoPlayer field in just_audio AudioPlayer.java"
                    }
                    src = src.replaceFirst(
                        fieldTarget,
                        fieldTarget + "\n    private androidx.media3.exoplayer.audio.AudioSink kikiteWrappedSink;"
                    )

                    val sessionTarget = "    private void setAudioSessionId(int audioSessionId) {"
                    check(src.contains(sessionTarget)) {
                        "Failed to locate setAudioSessionId in just_audio AudioPlayer.java"
                    }
                    src = src.replaceFirst(
                        sessionTarget,
                        """
                            private void setAudioSessionId(int audioSessionId) {
                                KikiteAudioSinkHook.SessionObserver kikiteObs = KikiteAudioSinkHook.sessionObserver;
                                if (kikiteObs != null && kikiteWrappedSink != null) {
                                    kikiteObs.onSessionIdChanged(kikiteWrappedSink, audioSessionId);
                                }
                        """.trimIndent()
                    )

                    val rendererTarget =
                        "                Renderer[] defaultRenderers = new DefaultRenderersFactory(context)\n" +
                            "                    .createRenderers(eventHandler, videoListener, audioListener, textOutput, metadataOutput);"
                    check(src.contains(rendererTarget)) {
                        "Failed to locate DefaultRenderersFactory in just_audio AudioPlayer.java"
                    }
                    src = src.replaceFirst(
                        rendererTarget,
                        """
                                        DefaultRenderersFactory kikiteRenderersFactory = new DefaultRenderersFactory(context) {
                                            @Override
                                            protected androidx.media3.exoplayer.audio.AudioSink buildAudioSink(
                                                    Context ctx,
                                                    boolean enableFloatOutput,
                                                    boolean enableAudioTrackPlaybackParams) {
                                                androidx.media3.exoplayer.audio.AudioSink base =
                                                    super.buildAudioSink(ctx, enableFloatOutput, enableAudioTrackPlaybackParams);
                                                KikiteAudioSinkHook.Factory hook = KikiteAudioSinkHook.factory;
                                                if (hook != null && base != null) {
                                                    androidx.media3.exoplayer.audio.AudioSink wrapped = hook.wrap(base);
                                                    if (wrapped != null) {
                                                        kikiteWrappedSink = wrapped;
                                                        return wrapped;
                                                    }
                                                }
                                                return base;
                                            }
                                        };
                                        Renderer[] defaultRenderers = kikiteRenderersFactory
                                            .createRenderers(eventHandler, videoListener, audioListener, textOutput, metadataOutput);
                        """.trimIndent()
                    )

                    playerFile.writeText(src)
                }
            }

            androidExt.sourceSets.getByName("main").java.setSrcDirs(listOf(patchedJavaDir))
            project.tasks.matching {
                it.name == "preBuild" ||
                    it.name.startsWith("compile") ||
                    it.name.startsWith("javaPreCompile") ||
                    it.name.startsWith("extract") ||
                    it.name.startsWith("lint")
            }.configureEach {
                if (name != "patchJustAudioForKikiteTap") {
                    dependsOn(patchTask)
                }
            }
        }
    }

    // Build-time stability patch for :audio_service (without touching ~/.pub-cache):
    // 1. Eliminates the synchronized(this) main-thread deadlock between
    //    AudioService.setMetadata() (slow content:// artwork load) and
    //    AudioService.buildNotification() (called on the Android main thread).
    // 2. Publishes track text metadata to MediaSession & notification immediately
    //    before loading artwork, guarded by a monotonic generation counter so
    //    stale artwork from an earlier track never overwrites the current song.
    // 3. Closes ParcelFileDescriptor in loadArtBitmap() and guards against null
    //    bitmaps in LruCache.put().
    // 4. Replaces leaking per-call Executors.newSingleThreadExecutor() in
    //    AudioServicePlugin with bounded, FIFO daemon executors and null-safe
    //    AudioService.instance checks.
    if (project.name == "audio_service") {
        afterEvaluate {
            val androidExt =
                project.extensions.findByName("android") as? com.android.build.api.dsl.LibraryExtension
                    ?: return@afterEvaluate
            val origJavaDir = project.file("src/main/java")
            val patchedJavaDir = project.layout.buildDirectory.dir("kikite-patched-java").get().asFile

            val patchTask = project.tasks.register("patchAudioServiceForKikite") {
                inputs.dir(origJavaDir)
                outputs.dir(patchedJavaDir)
                doLast {
                    if (patchedJavaDir.exists()) {
                        patchedJavaDir.deleteRecursively()
                    }
                    origJavaDir.copyRecursively(patchedJavaDir, overwrite = true)

                    val pkgDir = java.io.File(patchedJavaDir, "com/ryanheise/audioservice")

                    // --- Patch AudioService.java ---
                    val serviceFile = java.io.File(pkgDir, "AudioService.java")
                    var serviceSrc = serviceFile.readText()

                    val fieldsTarget =
                        "    private MediaMetadataCompat mediaMetadata;\n" +
                            "    private Bitmap artBitmap;"
                    check(serviceSrc.contains(fieldsTarget)) {
                        "Failed to locate mediaMetadata/artBitmap fields in AudioService.java"
                    }
                    serviceSrc = serviceSrc.replaceFirst(
                        fieldsTarget,
                        """
                            private volatile MediaMetadataCompat mediaMetadata;
                            private Bitmap artBitmap;
                            private String lastArtKey;
                            private final Object artLock = new Object();
                            private final java.util.concurrent.atomic.AtomicLong metadataGeneration = new java.util.concurrent.atomic.AtomicLong(0L);
                            private final Runnable updateNotificationRunnable = this::updateNotification;
                        """.trimIndent()
                    )

                    val loadArtStart =
                        "            Uri artUri = Uri.parse(artUriString);\n" +
                            "            boolean usesContentScheme = \"content\".equals(artUri.getScheme());\n" +
                            "            FileDescriptor fileDescriptor = null;\n" +
                            "            if (usesContentScheme) {"
                    check(serviceSrc.contains(loadArtStart)) {
                        "Failed to locate loadArtBitmap start in AudioService.java"
                    }
                    serviceSrc = serviceSrc.replaceFirst(
                        loadArtStart,
                        """
                                    Uri artUri = Uri.parse(artUriString);
                                    boolean usesContentScheme = "content".equals(artUri.getScheme());
                                    ParcelFileDescriptor parcelFileDescriptor = null;
                                    FileDescriptor fileDescriptor = null;
                                    try {
                                    if (usesContentScheme) {
                        """.trimIndent()
                    )

                    val pfdDeclTarget =
                        "                        ParcelFileDescriptor parcelFileDescriptor = getContentResolver().openFileDescriptor(artUri, \"r\");"
                    check(serviceSrc.contains(pfdDeclTarget)) {
                        "Failed to locate openFileDescriptor in AudioService.java"
                    }
                    serviceSrc = serviceSrc.replaceFirst(
                        pfdDeclTarget,
                        "                        parcelFileDescriptor = getContentResolver().openFileDescriptor(artUri, \"r\");"
                    )

                    val cachePutTarget =
                        "            artBitmapCache.put(artUriString, bitmap);\n" +
                            "            return bitmap;"
                    check(serviceSrc.contains(cachePutTarget)) {
                        "Failed to locate artBitmapCache.put in AudioService.java"
                    }
                    serviceSrc = serviceSrc.replaceFirst(
                        cachePutTarget,
                        """
                                    if (bitmap != null) {
                                        LruCache<String, Bitmap> cache = artBitmapCache;
                                        if (cache != null) {
                                            cache.put(artUriString, bitmap);
                                        }
                                    }
                                    return bitmap;
                                    } finally {
                                        if (parcelFileDescriptor != null) {
                                            try {
                                                parcelFileDescriptor.close();
                                            } catch (IOException ignored) {
                                            }
                                        }
                                    }
                        """.trimIndent()
                    )

                    val buildNotifTarget =
                        "        if (mediaMetadata != null) {\n" +
                            "            MediaDescriptionCompat description = mediaMetadata.getDescription();\n" +
                            "            if (description.getTitle() != null)\n" +
                            "                builder.setContentTitle(description.getTitle());\n" +
                            "            if (description.getSubtitle() != null)\n" +
                            "                builder.setContentText(description.getSubtitle());\n" +
                            "            if (description.getDescription() != null)\n" +
                            "                builder.setSubText(description.getDescription());\n" +
                            "            synchronized (this) {\n" +
                            "                if (artBitmap != null)\n" +
                            "                    builder.setLargeIcon(artBitmap);\n" +
                            "            }\n" +
                            "        }"
                    check(serviceSrc.contains(buildNotifTarget)) {
                        "Failed to locate buildNotification mediaMetadata block in AudioService.java"
                    }
                    serviceSrc = serviceSrc.replaceFirst(
                        buildNotifTarget,
                        """
                                MediaMetadataCompat currentMetadata = this.mediaMetadata;
                                if (currentMetadata != null) {
                                    MediaDescriptionCompat description = currentMetadata.getDescription();
                                    if (description.getTitle() != null)
                                        builder.setContentTitle(description.getTitle());
                                    if (description.getSubtitle() != null)
                                        builder.setContentText(description.getSubtitle());
                                    if (description.getDescription() != null)
                                        builder.setSubText(description.getDescription());
                                    Bitmap currentArt;
                                    synchronized (artLock) {
                                        currentArt = artBitmap;
                                    }
                                    if (currentArt != null)
                                        builder.setLargeIcon(currentArt);
                                }
                        """.trimIndent()
                    )

                    val destroyArtTarget =
                        "        mediaMetadata = null;\n" +
                            "        artBitmap = null;"
                    check(serviceSrc.contains(destroyArtTarget)) {
                        "Failed to locate onDestroy cleanup in AudioService.java"
                    }
                    serviceSrc = serviceSrc.replaceFirst(
                        destroyArtTarget,
                        """
                                metadataGeneration.incrementAndGet();
                                mediaMetadata = null;
                                synchronized (artLock) {
                                    artBitmap = null;
                                    lastArtKey = null;
                                }
                        """.trimIndent()
                    )

                    val setMetadataTarget =
                        "    synchronized void setMetadata(MediaMetadataCompat mediaMetadata) {\n" +
                            "        String artCacheFilePath = mediaMetadata.getString(\"artCacheFile\");\n" +
                            "        if (artCacheFilePath != null) {\n" +
                            "            // Load local files and network images, cached in files\n" +
                            "            artBitmap = loadArtBitmap(artCacheFilePath, null);\n" +
                            "            mediaMetadata = putArtToMetadata(mediaMetadata);\n" +
                            "        } else {\n" +
                            "            // Load content:// URIs\n" +
                            "            String artUri = mediaMetadata.getString(MediaMetadataCompat.METADATA_KEY_DISPLAY_ICON_URI);\n" +
                            "            if (artUri != null && artUri.startsWith(\"content:\")) {\n" +
                            "                String loadThumbnailUri = mediaMetadata.getString(\"loadThumbnailUri\");\n" +
                            "                artBitmap = loadArtBitmap(artUri, loadThumbnailUri);\n" +
                            "                mediaMetadata = putArtToMetadata(mediaMetadata);\n" +
                            "            } else {\n" +
                            "                artBitmap = null;\n" +
                            "            }\n" +
                            "        }\n" +
                            "        this.mediaMetadata = mediaMetadata;\n" +
                            "        mediaSession.setMetadata(mediaMetadata);\n" +
                            "        handler.removeCallbacksAndMessages(null);\n" +
                            "        handler.post(this::updateNotification);\n" +
                            "    }\n" +
                            "\n" +
                            "    private MediaMetadataCompat putArtToMetadata(MediaMetadataCompat mediaMetadata) {\n" +
                            "        return new MediaMetadataCompat.Builder(mediaMetadata)\n" +
                            "                .putBitmap(MediaMetadataCompat.METADATA_KEY_ALBUM_ART, artBitmap)\n" +
                            "                .putBitmap(MediaMetadataCompat.METADATA_KEY_DISPLAY_ICON, artBitmap)\n" +
                            "                .build();\n" +
                            "    }"
                    check(serviceSrc.contains(setMetadataTarget)) {
                        "Failed to locate setMetadata in AudioService.java"
                    }
                    serviceSrc = serviceSrc.replaceFirst(
                        setMetadataTarget,
                        """
                            void setMetadata(MediaMetadataCompat mediaMetadata) {
                                final long gen = metadataGeneration.incrementAndGet();
                                final String artCacheFilePath = mediaMetadata.getString("artCacheFile");
                                final String artUri = (artCacheFilePath == null)
                                        ? mediaMetadata.getString(MediaMetadataCompat.METADATA_KEY_DISPLAY_ICON_URI)
                                        : null;
                                final String loadThumbnailUri = (artUri != null && artUri.startsWith("content:"))
                                        ? mediaMetadata.getString("loadThumbnailUri")
                                        : null;
                                final String artKey = (artCacheFilePath != null)
                                        ? artCacheFilePath
                                        : ((artUri != null && artUri.startsWith("content:")) ? artUri : null);

                                Bitmap cachedArt = null;
                                if (artKey != null && artBitmapCache != null) {
                                    cachedArt = artBitmapCache.get(artKey);
                                }

                                Bitmap initialArt;
                                synchronized (artLock) {
                                    if (cachedArt != null) {
                                        artBitmap = cachedArt;
                                        lastArtKey = artKey;
                                        initialArt = cachedArt;
                                    } else if (artKey == null) {
                                        artBitmap = null;
                                        lastArtKey = null;
                                        initialArt = null;
                                    } else if (artKey.equals(lastArtKey) && artBitmap != null) {
                                        initialArt = artBitmap;
                                    } else {
                                        artBitmap = null;
                                        lastArtKey = artKey;
                                        initialArt = null;
                                    }
                                }

                                // Publish track metadata immediately so the media notification
                                // updates without blocking on artwork I/O or holding this monitor.
                                MediaMetadataCompat immediateMetadata = (initialArt != null)
                                        ? putArtToMetadata(mediaMetadata, initialArt)
                                        : mediaMetadata;
                                if (metadataGeneration.get() != gen) {
                                    return;
                                }
                                this.mediaMetadata = immediateMetadata;
                                MediaSessionCompat session = this.mediaSession;
                                if (session != null) {
                                    session.setMetadata(immediateMetadata);
                                }
                                handler.removeCallbacks(updateNotificationRunnable);
                                handler.post(updateNotificationRunnable);

                                if (artKey == null || cachedArt != null) {
                                    return;
                                }

                                // Load artwork completely outside any monitor lock.
                                Bitmap loadedArt = (artCacheFilePath != null)
                                        ? loadArtBitmap(artCacheFilePath, null)
                                        : loadArtBitmap(artUri, loadThumbnailUri);
                                if (metadataGeneration.get() != gen) {
                                    return;
                                }
                                synchronized (artLock) {
                                    if (metadataGeneration.get() != gen) {
                                        return;
                                    }
                                    artBitmap = loadedArt;
                                    lastArtKey = artKey;
                                }
                                MediaMetadataCompat finalMetadata = (loadedArt != null)
                                        ? putArtToMetadata(mediaMetadata, loadedArt)
                                        : mediaMetadata;
                                if (metadataGeneration.get() != gen) {
                                    return;
                                }
                                this.mediaMetadata = finalMetadata;
                                MediaSessionCompat activeSession = this.mediaSession;
                                if (activeSession != null) {
                                    activeSession.setMetadata(finalMetadata);
                                }
                                handler.removeCallbacks(updateNotificationRunnable);
                                handler.post(updateNotificationRunnable);
                            }

                            private MediaMetadataCompat putArtToMetadata(MediaMetadataCompat mediaMetadata, Bitmap bitmap) {
                                return new MediaMetadataCompat.Builder(mediaMetadata)
                                        .putBitmap(MediaMetadataCompat.METADATA_KEY_ALBUM_ART, bitmap)
                                        .putBitmap(MediaMetadataCompat.METADATA_KEY_DISPLAY_ICON, bitmap)
                                        .build();
                            }
                        """.trimIndent()
                    )

                    serviceFile.writeText(serviceSrc)

                    // --- Patch AudioServicePlugin.java ---
                    val pluginFile = java.io.File(pkgDir, "AudioServicePlugin.java")
                    var pluginSrc = pluginFile.readText()

                    val handlerFieldsTarget =
                        "        private final Handler handler = new Handler(Looper.getMainLooper());\n" +
                            "        private List<MethodInvocation> methodInvocationQueue = new LinkedList<MethodInvocation>();"
                    check(pluginSrc.contains(handlerFieldsTarget)) {
                        "Failed to locate AudioHandlerInterface fields in AudioServicePlugin.java"
                    }
                    pluginSrc = pluginSrc.replaceFirst(
                        handlerFieldsTarget,
                        """
                                private final Handler handler = new Handler(Looper.getMainLooper());
                                private final java.util.concurrent.ExecutorService mediaItemExecutor =
                                        Executors.newSingleThreadExecutor(r -> {
                                            Thread t = new Thread(r, "AudioService-MediaItem");
                                            t.setDaemon(true);
                                            return t;
                                        });
                                private final java.util.concurrent.ExecutorService queueExecutor =
                                        Executors.newSingleThreadExecutor(r -> {
                                            Thread t = new Thread(r, "AudioService-Queue");
                                            t.setDaemon(true);
                                            return t;
                                        });
                                private List<MethodInvocation> methodInvocationQueue = new LinkedList<MethodInvocation>();
                        """.trimIndent()
                    )

                    val setMediaItemCaseTarget =
                        "                case \"setMediaItem\": {\n" +
                            "                    Executors.newSingleThreadExecutor().execute(() -> {\n" +
                            "                        try {\n" +
                            "                            Map<?, ?> rawMediaItem = (Map<?, ?>)args.get(\"mediaItem\");\n" +
                            "                            MediaMetadataCompat mediaMetadata = createMediaMetadata(rawMediaItem);\n" +
                            "                            AudioService.instance.setMetadata(mediaMetadata);\n" +
                            "                            handler.post(() -> result.success(null));\n" +
                            "                        } catch (Exception e) {\n" +
                            "                            handler.post(() -> {\n" +
                            "                                result.error(\"UNEXPECTED_ERROR\", \"Unexpected error\", Log.getStackTraceString(e));\n" +
                            "                            });\n" +
                            "                        }\n" +
                            "                    });\n" +
                            "                    break;\n" +
                            "                }"
                    check(pluginSrc.contains(setMediaItemCaseTarget)) {
                        "Failed to locate setMediaItem case in AudioServicePlugin.java"
                    }
                    pluginSrc = pluginSrc.replaceFirst(
                        setMediaItemCaseTarget,
                        """
                                        case "setMediaItem": {
                                            mediaItemExecutor.execute(() -> {
                                                try {
                                                    AudioService service = AudioService.instance;
                                                    if (service == null) {
                                                        handler.post(() -> result.success(null));
                                                        return;
                                                    }
                                                    Map<?, ?> rawMediaItem = (Map<?, ?>)args.get("mediaItem");
                                                    MediaMetadataCompat mediaMetadata = createMediaMetadata(rawMediaItem);
                                                    service.setMetadata(mediaMetadata);
                                                    handler.post(() -> result.success(null));
                                                } catch (Exception e) {
                                                    handler.post(() -> {
                                                        result.error("UNEXPECTED_ERROR", "Unexpected error", Log.getStackTraceString(e));
                                                    });
                                                }
                                            });
                                            break;
                                        }
                        """.trimIndent()
                    )

                    val setQueueCaseTarget =
                        "                case \"setQueue\": {\n" +
                            "                    Executors.newSingleThreadExecutor().execute(() -> {\n" +
                            "                        try {\n" +
                            "                            @SuppressWarnings(\"unchecked\") List<Map<?, ?>> rawQueue = (List<Map<?, ?>>) args.get(\"queue\");\n" +
                            "                            List<MediaSessionCompat.QueueItem> queue = raw2queue(rawQueue);\n" +
                            "                            AudioService.instance.setQueue(queue);\n" +
                            "                            handler.post(() -> result.success(null));\n" +
                            "                        } catch (Exception e) {\n" +
                            "                            handler.post(() -> {\n" +
                            "                                result.error(\"UNEXPECTED_ERROR\", \"Unexpected error\", Log.getStackTraceString(e));\n" +
                            "                            });\n" +
                            "                        }\n" +
                            "                    });\n" +
                            "                    break;\n" +
                            "                }"
                    check(pluginSrc.contains(setQueueCaseTarget)) {
                        "Failed to locate setQueue case in AudioServicePlugin.java"
                    }
                    pluginSrc = pluginSrc.replaceFirst(
                        setQueueCaseTarget,
                        """
                                        case "setQueue": {
                                            queueExecutor.execute(() -> {
                                                try {
                                                    AudioService service = AudioService.instance;
                                                    if (service == null) {
                                                        handler.post(() -> result.success(null));
                                                        return;
                                                    }
                                                    @SuppressWarnings("unchecked") List<Map<?, ?>> rawQueue = (List<Map<?, ?>>) args.get("queue");
                                                    List<MediaSessionCompat.QueueItem> queue = raw2queue(rawQueue);
                                                    service.setQueue(queue);
                                                    handler.post(() -> result.success(null));
                                                } catch (Exception e) {
                                                    handler.post(() -> {
                                                        result.error("UNEXPECTED_ERROR", "Unexpected error", Log.getStackTraceString(e));
                                                    });
                                                }
                                            });
                                            break;
                                        }
                        """.trimIndent()
                    )

                    val setStateCallTarget =
                        "                    AudioService.instance.setState("
                    check(pluginSrc.contains(setStateCallTarget)) {
                        "Failed to locate setState call in AudioServicePlugin.java"
                    }
                    pluginSrc = pluginSrc.replaceFirst(
                        setStateCallTarget,
                        "                    if (AudioService.instance != null) AudioService.instance.setState("
                    )

                    val destroyHandlerTarget =
                        "        private void destroy() {\n" +
                            "            if (silenceAudioTrack != null)\n" +
                            "                silenceAudioTrack.release();\n" +
                            "        }"
                    check(pluginSrc.contains(destroyHandlerTarget)) {
                        "Failed to locate AudioHandlerInterface.destroy in AudioServicePlugin.java"
                    }
                    pluginSrc = pluginSrc.replaceFirst(
                        destroyHandlerTarget,
                        """
                                private void destroy() {
                                    mediaItemExecutor.shutdownNow();
                                    queueExecutor.shutdownNow();
                                    if (silenceAudioTrack != null)
                                        silenceAudioTrack.release();
                                }
                        """.trimIndent()
                    )

                    pluginFile.writeText(pluginSrc)
                }
            }

            androidExt.sourceSets.getByName("main").java.setSrcDirs(listOf(patchedJavaDir))
            project.tasks.matching {
                it.name == "preBuild" ||
                    it.name.startsWith("compile") ||
                    it.name.startsWith("javaPreCompile") ||
                    it.name.startsWith("extract") ||
                    it.name.startsWith("lint")
            }.configureEach {
                if (name != "patchAudioServiceForKikite") {
                    dependsOn(patchTask)
                }
            }
        }
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
