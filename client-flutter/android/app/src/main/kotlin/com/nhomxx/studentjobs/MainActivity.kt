package com.nhomxx.studentjobs

import android.content.Intent
import android.os.Bundle
import com.nhomxx.parttime.Compact
import com.nhomxx.parttime.Session
import com.nhomxx.parttime.PhotoStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val photos = PhotoStore(this)
    private val workspaceRequest = 6401
    private var pending: MethodChannel.Result? = null

    override fun attachBaseContext(base: android.content.Context) {
        super.attachBaseContext(Compact.wrap(base))
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Launching from an installer and then the home screen can create a
        // second Flutter host above the dashboard in the same Android task.
        if (!isTaskRoot) finish()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "hakijob/workspace")
            .setMethodCallHandler { call, result ->
                when {
                    isFinishing -> result.success("closed")
                    call.method == "map" -> {
                        val lat = call.argument<Double>("lat")
                        val lon = call.argument<Double>("lon")
                        if (lat == null || lon == null || lat !in -90.0..90.0 || lon !in -180.0..180.0) {
                            result.error("invalid", "Invalid coordinates", null)
                        } else try {
                            val uri = android.net.Uri.parse("https://www.google.com/maps/search/")
                                .buildUpon().appendQueryParameter("api", "1")
                                .appendQueryParameter("query", "$lat,$lon").build()
                            startActivity(Intent(Intent.ACTION_VIEW, uri))
                            result.success(null)
                        } catch (_: android.content.ActivityNotFoundException) {
                            result.error("no_browser", "Browser unavailable", null)
                        }
                    }
                    call.method == "policy" -> {
                        val url = android.net.Uri.parse(call.argument<String>("url").orEmpty())
                        if (url.scheme !in setOf("https", "http") || url.path !in setOf("/privacy", "/terms", "/delete-account")) {
                            result.error("invalid", "Invalid URL", null)
                        } else try {
                            startActivity(Intent(Intent.ACTION_VIEW, url))
                            result.success(null)
                        } catch (_: android.content.ActivityNotFoundException) {
                            result.error("no_browser", "Browser unavailable", null)
                        }
                    }
                    call.method in setOf("readPhoto", "pickPhoto", "deletePhoto") -> {
                        val owner = call.argument<Int>("userId")
                        if (owner == null || owner <= 0) {
                            result.error("owner", "Missing user", null)
                            return@setMethodCallHandler
                        }
                        val key = "student:$owner"
                        val reply = PhotoStore.Callback { bytes, failed ->
                            if (failed) result.error("photo", "Cannot process photo", null)
                            else result.success(bytes)
                        }
                        when (call.method) {
                            "readPhoto" -> photos.read(key, reply)
                            "deletePhoto" -> photos.save(key, null, reply)
                            else -> photos.pick(512) { bytes, failed ->
                                if (bytes == null) reply.done(null, failed)
                                else photos.save(key, bytes, reply)
                            }
                        }
                    }
                    call.method != "open" -> result.notImplemented()
                    pending != null -> result.error("busy", "Workspace already open", null)
                    else -> {
                        pending = result
                        try {
                            Session.launch(
                                this, workspaceRequest,
                                call.argument<String>("role").orEmpty(),
                                call.argument<String>("fullName").orEmpty(),
                                call.argument<String>("email").orEmpty(),
                                call.argument<String>("token").orEmpty(),
                                call.argument<String>("baseUrl").orEmpty(),
                                call.argument<Boolean>("dark") == true
                            )
                        } catch (_: RuntimeException) {
                            pending = null
                            result.error("launch_failed", "Cannot open workspace", null)
                        }
                    }
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (photos.result(requestCode, resultCode, data)) return
        if (requestCode != workspaceRequest) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = pending
        pending = null
        result?.success(when (resultCode) {
            Session.LOGGED_OUT -> "logout"
            Session.EXPIRED -> "expired"
            else -> "closed"
        })
    }
}
