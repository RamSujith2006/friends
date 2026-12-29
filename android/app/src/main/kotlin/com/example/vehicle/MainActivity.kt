package com.example.vehicle

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.ActivityCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "vanet_livetrack/notifications"
        private const val REQ_POST_NOTIF = 4201
    }

    private var pendingPermResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        FriendShareMonitorService.ensureChannels(this)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getPermission" -> {
                        result.success(
                            if (FriendShareMonitorService.hasNotificationPermission(this)) {
                                "granted"
                            } else {
                                "default"
                            }
                        )
                    }
                    "requestPermission" -> {
                        if (FriendShareMonitorService.hasNotificationPermission(this)) {
                            result.success("granted")
                        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            pendingPermResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                REQ_POST_NOTIF
                            )
                        } else {
                            result.success("granted")
                        }
                    }
                    "showNotification" -> {
                        val title = call.argument<String>("title") ?: "Friends Live Sharing"
                        val body = call.argument<String>("body") ?: ""
                        val tag = call.argument<String>("tag") ?: "vanet-share"
                        result.success(
                            FriendShareMonitorService.showShareNotification(
                                this,
                                title,
                                body,
                                tag
                            )
                        )
                    }
                    "startBackgroundMonitor" -> {
                        val dbUrl = call.argument<String>("dbUrl") ?: ""
                        val idToken = call.argument<String>("idToken") ?: ""
                        val emailKey = call.argument<String>("emailKey") ?: ""
                        val friendUid = call.argument<String>("friendUid") ?: ""
                        FriendShareMonitorService.saveConfigAndStart(
                            context = this,
                            dbUrl = dbUrl,
                            idToken = idToken,
                            emailKey = emailKey,
                            friendUid = friendUid
                        )
                        result.success(true)
                    }
                    "stopBackgroundMonitor" -> {
                        FriendShareMonitorService.stop(this)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_POST_NOTIF) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermResult?.success(if (granted) "granted" else "denied")
            pendingPermResult = null
        }
    }
}
