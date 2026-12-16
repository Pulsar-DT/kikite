package com.pulsar.kikite

import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.support.v4.media.MediaBrowserCompat
import android.support.v4.media.session.MediaControllerCompat
import android.support.v4.media.session.PlaybackStateCompat
import androidx.media.MediaBrowserServiceCompat
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Test
import org.junit.runner.RunWith
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicReference

@RunWith(AndroidJUnit4::class)
class AndroidAutoEmulatorTest {

    private val targetPkg: String
        get() = InstrumentationRegistry.getInstrumentation().targetContext.packageName
    private val serviceComponent: ComponentName
        get() = ComponentName(
            targetPkg,
            "com.ryanheise.audioservice.AudioService",
        )

    private fun launchMainActivityIfNeeded() {
        val ctx = InstrumentationRegistry.getInstrumentation().targetContext
        val intent = Intent(ctx, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        ctx.startActivity(intent)
        Thread.sleep(3500)
    }

    private fun runOnMainSync(block: () -> Unit) {
        val latch = CountDownLatch(1)
        val err = AtomicReference<Throwable?>()
        Handler(Looper.getMainLooper()).post {
            try {
                block()
            } catch (t: Throwable) {
                err.set(t)
            } finally {
                latch.countDown()
            }
        }
        assertTrue("Timed out on main thread", latch.await(15, TimeUnit.SECONDS))
        err.get()?.let { throw it }
    }

    private fun connectBrowser(rootHints: Bundle? = null): MediaBrowserCompat {
        val ctx = InstrumentationRegistry.getInstrumentation().targetContext
        val connectedLatch = CountDownLatch(1)
        val failed = AtomicReference<String?>()
        val browserRef = AtomicReference<MediaBrowserCompat>()

        runOnMainSync {
            val browser = MediaBrowserCompat(
                ctx,
                serviceComponent,
                object : MediaBrowserCompat.ConnectionCallback() {
                    override fun onConnected() {
                        connectedLatch.countDown()
                    }

                    override fun onConnectionFailed() {
                        failed.set("onConnectionFailed")
                        connectedLatch.countDown()
                    }

                    override fun onConnectionSuspended() {
                        failed.set("onConnectionSuspended")
                    }
                },
                rootHints,
            )
            browserRef.set(browser)
            browser.connect()
        }

        assertTrue(
            "Timed out connecting MediaBrowserCompat to $serviceComponent",
            connectedLatch.await(15, TimeUnit.SECONDS),
        )
        if (failed.get() != null) {
            fail("MediaBrowserCompat connection failed: ${failed.get()}")
        }
        return browserRef.get()
    }

    private fun subscribeChildren(
        browser: MediaBrowserCompat,
        parentId: String,
    ): List<MediaBrowserCompat.MediaItem> {
        val latch = CountDownLatch(1)
        val resultRef = AtomicReference<List<MediaBrowserCompat.MediaItem>>()
        val errRef = AtomicReference<String?>()

        runOnMainSync {
            browser.subscribe(
                parentId,
                object : MediaBrowserCompat.SubscriptionCallback() {
                    override fun onChildrenLoaded(
                        parentId: String,
                        children: MutableList<MediaBrowserCompat.MediaItem>,
                    ) {
                        resultRef.set(children.toList())
                        latch.countDown()
                    }

                    override fun onError(parentId: String) {
                        errRef.set("onError($parentId)")
                        latch.countDown()
                    }
                },
            )
        }

        assertTrue(
            "Timed out loading children for $parentId",
            latch.await(15, TimeUnit.SECONDS),
        )
        if (errRef.get() != null) {
            fail("subscribe($parentId) failed: ${errRef.get()}")
        }
        return resultRef.get() ?: emptyList()
    }

    @Test
    fun verifyManifestAndAutomotiveMetadata() {
        val ctx = InstrumentationRegistry.getInstrumentation().targetContext
        val pm = ctx.packageManager
        val appInfo = pm.getApplicationInfo(targetPkg, PackageManager.GET_META_DATA)
        val carMeta = appInfo.metaData?.getInt("com.google.android.gms.car.application", 0) ?: 0
        assertTrue("Missing automotive_app_desc meta-data", carMeta != 0)

        val services = pm.queryIntentServices(
            Intent("android.media.browse.MediaBrowserService").setPackage(targetPkg),
            0,
        )
        assertTrue(
            "MediaBrowserService not discoverable for $targetPkg",
            services.any { it.serviceInfo.name == "com.ryanheise.audioservice.AudioService" },
        )
    }

    @Test
    fun verifyAndroidAutoBrowseTreeExtrasRecentAndControls() {
        launchMainActivityIfNeeded()
        val browser = connectBrowser()
        try {
            assertEquals("root", browser.root)

            val extras = browser.extras
            assertNotNull("androidBrowsableRootExtras should not be null", extras)
            assertTrue(
                "SEARCH_SUPPORTED should be true",
                extras!!.getBoolean("android.media.browse.SEARCH_SUPPORTED", false),
            )
            assertTrue(
                "CONTENT_STYLE_SUPPORTED should be true",
                extras.getBoolean("android.media.browse.CONTENT_STYLE_SUPPORTED", false),
            )
            assertEquals(
                1,
                extras.getInt("android.media.browse.CONTENT_STYLE_BROWSABLE_HINT", -1),
            )
            assertEquals(
                1,
                extras.getInt("android.media.browse.CONTENT_STYLE_PLAYABLE_HINT", -1),
            )

            // Verify root browse tree categories.
            val rootChildren = subscribeChildren(browser, "root")
            assertEquals(
                listOf("kikite:for_you", "kikite:albums", "kikite:artists", "kikite:playlists"),
                rootChildren.map { it.mediaId },
            )
            assertEquals(
                listOf("For You", "Albums", "Artists", "Playlists"),
                rootChildren.map { it.description.title?.toString() },
            )

            // Verify each category loads cleanly without error or hang.
            val forYou = subscribeChildren(browser, "kikite:for_you")
            assertTrue("For You should have at least 1 item", forYou.isNotEmpty())
            subscribeChildren(browser, "kikite:albums")
            subscribeChildren(browser, "kikite:artists")
            subscribeChildren(browser, "kikite:playlists")

            // Verify MediaController custom actions & transport controls.
            val ctx = InstrumentationRegistry.getInstrumentation().targetContext
            val controller = MediaControllerCompat(ctx, browser.sessionToken)
            val state = controller.playbackState
            assertNotNull("PlaybackState should be published", state)
            val customActionNames = state.customActions.map { it.action }
            assertTrue(
                "Favorite custom action missing: $customActionNames",
                customActionNames.contains("kikite_toggle_favorite"),
            )
            assertTrue(
                "Start Mix custom action missing: $customActionNames",
                customActionNames.contains("kikite_start_mix"),
            )

            // Exercise repeat, shuffle, custom action, and search transport controls.
            controller.transportControls.setRepeatMode(PlaybackStateCompat.REPEAT_MODE_ONE)
            controller.transportControls.setRepeatMode(PlaybackStateCompat.REPEAT_MODE_NONE)
            controller.transportControls.setShuffleMode(PlaybackStateCompat.SHUFFLE_MODE_ALL)
            controller.transportControls.setShuffleMode(PlaybackStateCompat.SHUFFLE_MODE_NONE)
            controller.transportControls.sendCustomAction("kikite_toggle_favorite", null)
            controller.transportControls.playFromSearch("road trip", null)

            assertTrue("MediaBrowser should remain connected after controls", browser.isConnected)
        } finally {
            runOnMainSync { browser.disconnect() }
        }
    }

    @Test
    fun verifyAndroidAutoRecentMediaResumption() {
        launchMainActivityIfNeeded()
        val recentHints = Bundle().apply {
            putBoolean(MediaBrowserServiceCompat.BrowserRoot.EXTRA_RECENT, true)
        }
        val browser = connectBrowser(recentHints)
        try {
            assertEquals("recent", browser.root)
            val recentItems = subscribeChildren(browser, "recent")
            assertTrue(
                "recent root should return at least 1 playable item for media resumption",
                recentItems.isNotEmpty() && recentItems.first().isPlayable,
            )
        } finally {
            runOnMainSync { browser.disconnect() }
        }
    }

    @Test
    fun verifyMediaItemContentProviderFailsClosedForDisallowedUri() {
        val ctx = InstrumentationRegistry.getInstrumentation().targetContext
        val blockedRemote = Uri.parse(
            "content://$targetPkg.media/rest/getCoverArt.view?id=1#https://evil.example.invalid",
        )
        try {
            ctx.contentResolver.openFileDescriptor(blockedRemote, "r")?.close()
            fail("Expected SecurityException for non-allowlisted remote origin")
        } catch (_: SecurityException) {
            // Expected fail-closed behavior.
        }
    }
}
