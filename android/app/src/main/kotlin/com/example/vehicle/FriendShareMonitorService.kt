package com.example.vehicle

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import org.json.JSONObject
import java.io.BufferedReader
import java.io.InputStreamReader
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledFuture
import java.util.concurrent.TimeUnit

class FriendShareMonitorService : Service() {
    companion object {
        const val PREFS_NAME = "vanet_monitor_prefs"
        const val KEY_DB_URL = "db_url"
        const val KEY_ID_TOKEN = "id_token"
        const val KEY_EMAIL_KEY = "email_key"
        const val KEY_FRIEND_UID = "friend_uid"
        const val KEY_NOTIFIED_KEYS = "notified_keys"
        const val KEY_ACTIVE = "monitor_active"

        const val ALERT_CHANNEL_ID = "vanet_location_alerts"
        const val SERVICE_CHANNEL_ID = "vanet_monitor_service"
        private const val SERVICE_NOTIF_ID = 9001
        private const val FRESHNESS_MS = 120_000L

        fun saveConfigAndStart(
            context: Context,
            dbUrl: String,
            idToken: String,
            emailKey: String,
            friendUid: String
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit()
                .putString(KEY_DB_URL, dbUrl.trimEnd('/'))
                .putString(KEY_ID_TOKEN, idToken)
                .putString(KEY_EMAIL_KEY, emailKey)
                .putString(KEY_FRIEND_UID, friendUid)
                .putBoolean(KEY_ACTIVE, true)
                .apply()

            if (!hasLocationPermission(context)) {
                return
            }

            val intent = Intent(context, FriendShareMonitorService::class.java)
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(intent)
                } else {
                    context.startService(intent)
                }
            } catch (_: Exception) {
            }
        }

        fun stop(context: Context) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit()
                .putBoolean(KEY_ACTIVE, false)
                .remove(KEY_ID_TOKEN)
                .remove(KEY_EMAIL_KEY)
                .remove(KEY_FRIEND_UID)
                .remove(KEY_NOTIFIED_KEYS)
                .apply()
            try {
                context.stopService(Intent(context, FriendShareMonitorService::class.java))
            } catch (_: Exception) {
            }
        }

        fun hasLocationPermission(context: Context): Boolean {
            val fine = ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.ACCESS_FINE_LOCATION
            ) == PackageManager.PERMISSION_GRANTED
            val coarse = ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.ACCESS_COARSE_LOCATION
            ) == PackageManager.PERMISSION_GRANTED
            return fine || coarse
        }

        fun hasNotificationPermission(context: Context): Boolean {
            return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                ContextCompat.checkSelfPermission(
                    context,
                    Manifest.permission.POST_NOTIFICATIONS
                ) == PackageManager.PERMISSION_GRANTED
            } else {
                NotificationManagerCompat.from(context).areNotificationsEnabled()
            }
        }

        fun ensureChannels(context: Context) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

            val alertChannel = NotificationChannel(
                ALERT_CHANNEL_ID,
                "Friend Location Sharing",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Alerts when a friend starts sharing live location"
                enableVibration(true)
                enableLights(true)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }
            manager.createNotificationChannel(alertChannel)

            val serviceChannel = NotificationChannel(
                SERVICE_CHANNEL_ID,
                "Background Sharing Monitor",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Keeps live friend notifications active in the background"
                setShowBadge(false)
            }
            manager.createNotificationChannel(serviceChannel)
        }

        fun showShareNotification(
            context: Context,
            title: String,
            body: String,
            tag: String
        ): Boolean {
            if (!hasNotificationPermission(context)) return false
            ensureChannels(context)

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pendingFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
            val pendingIntent = PendingIntent.getActivity(
                context,
                tag.hashCode(),
                launchIntent,
                pendingFlags
            )

            val notification = NotificationCompat.Builder(context, ALERT_CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_stat_share)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(NotificationCompat.BigTextStyle().bigText(body))
                .setCategory(NotificationCompat.CATEGORY_MESSAGE)
                .setDefaults(NotificationCompat.DEFAULT_ALL)
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                .setAutoCancel(true)
                .setContentIntent(pendingIntent)
                .build()

            return try {
                NotificationManagerCompat.from(context).notify(tag.hashCode(), notification)
                true
            } catch (_: SecurityException) {
                false
            }
        }
    }

    private val executor = Executors.newSingleThreadScheduledExecutor()
    private var pollTask: ScheduledFuture<*>? = null
    private var wakeLock: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        ensureChannels(this)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (!prefs.getBoolean(KEY_ACTIVE, false) || !hasLocationPermission(this)) {
            stopSelf()
            return START_NOT_STICKY
        }

        val notification = buildServiceNotification()
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    SERVICE_NOTIF_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION
                )
            } else {
                startForeground(SERVICE_NOTIF_ID, notification)
            }
        } catch (_: Exception) {
            stopSelf()
            return START_NOT_STICKY
        }

        acquireWakeLock()
        startPollingLoop()
        return START_STICKY
    }

    override fun onDestroy() {
        pollTask?.cancel(true)
        pollTask = null
        releaseWakeLock()
        executor.shutdownNow()
        super.onDestroy()
    }

    private fun buildServiceNotification(): Notification {
        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val pendingIntent = PendingIntent.getActivity(this, 0, launchIntent, pendingFlags)

        return NotificationCompat.Builder(this, SERVICE_CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_share)
            .setContentTitle("Friends Live Sharing")
            .setContentText("Listening for live location updates in background")
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setContentIntent(pendingIntent)
            .build()
    }

    private fun acquireWakeLock() {
        try {
            if (wakeLock == null) {
                val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                wakeLock = pm.newWakeLock(
                    PowerManager.PARTIAL_WAKE_LOCK,
                    "FriendsLiveSharing::ShareMonitor"
                ).apply { setReferenceCounted(false) }
            }
            if (wakeLock?.isHeld == false) {
                wakeLock?.acquire(10 * 60 * 60 * 1000L) // 10 hours cap
            }
        } catch (_: Exception) {
        }
    }

    private fun releaseWakeLock() {
        try {
            if (wakeLock?.isHeld == true) wakeLock?.release()
        } catch (_: Exception) {
        }
    }

    private fun startPollingLoop() {
        if (pollTask != null && pollTask?.isCancelled == false) return
        pollTask = executor.scheduleWithFixedDelay(
            { checkFriendSharingNow() },
            2,
            10,
            TimeUnit.SECONDS
        )
    }

    private fun fetchJsonObject(urlString: String): JSONObject? {
        var conn: HttpURLConnection? = null
        return try {
            val url = URL(urlString)
            conn = (url.openConnection() as HttpURLConnection).apply {
                requestMethod = "GET"
                connectTimeout = 6000
                readTimeout = 6000
            }
            if (conn.responseCode != HttpURLConnection.HTTP_OK) return null
            val text = BufferedReader(InputStreamReader(conn.inputStream)).use { it.readText() }
            if (text.isBlank() || text == "null") null else JSONObject(text)
        } catch (_: Exception) {
            null
        } finally {
            conn?.disconnect()
        }
    }

    private fun checkFriendSharingNow() {
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (!prefs.getBoolean(KEY_ACTIVE, false)) return

        val dbUrl = prefs.getString(KEY_DB_URL, "")?.trim().orEmpty()
        val idToken = prefs.getString(KEY_ID_TOKEN, "")?.trim().orEmpty()
        val myEmailKey = prefs.getString(KEY_EMAIL_KEY, "")?.trim().orEmpty()
        val myFriendUid = prefs.getString(KEY_FRIEND_UID, "")?.trim().orEmpty()
        if (dbUrl.isEmpty() || myFriendUid.isEmpty()) return

        val authSuffix = if (idToken.isNotEmpty()) "?auth=$idToken" else ""
        val friendsObj = fetchJsonObject("$dbUrl/friends/$myFriendUid.json$authSuffix")
            ?: (if (idToken.isNotEmpty()) fetchJsonObject("$dbUrl/friends/$myFriendUid.json") else null)
            ?: return

        val friendEmailKeys = mutableMapOf<String, String>()
        val fKeys = friendsObj.keys()
        while (fKeys.hasNext()) {
            val k = fKeys.next()
            val entry = friendsObj.optJSONObject(k) ?: continue
            val emailKey = entry.optString("emailKey", "").trim()
            val name = entry.optString("name", "").trim()
            if (emailKey.isNotEmpty()) {
                friendEmailKeys[emailKey] = name
            }
        }
        if (friendEmailKeys.isEmpty()) return

        val locObj = fetchJsonObject("$dbUrl/locations.json$authSuffix")
            ?: (if (idToken.isNotEmpty()) fetchJsonObject("$dbUrl/locations.json") else null)
            ?: return

        val nowMs = System.currentTimeMillis()
        val activeNow = mutableSetOf<String>()
        val previouslyNotified = prefs.getStringSet(KEY_NOTIFIED_KEYS, emptySet())
            ?.toMutableSet() ?: mutableSetOf()

        val lKeys = locObj.keys()
        while (lKeys.hasNext()) {
            val normKey = lKeys.next()
            if (normKey == myEmailKey) continue
            if (!friendEmailKeys.containsKey(normKey)) continue

            val valObj = locObj.optJSONObject(normKey) ?: continue
            val sharing = valObj.optBoolean("sharingEnabled", false)
            val isOnline = valObj.optBoolean("isOnline", true)
            val updatedAt = valObj.optLong("updatedAt", 0L)
            val isFresh = updatedAt > 0L && kotlin.math.abs(nowMs - updatedAt) <= FRESHNESS_MS

            val hasShareFields = valObj.has("shareToAll") || valObj.has("sharedToUids")
            val allowedForMe = if (!hasShareFields) {
                true
            } else {
                val shareToAll = valObj.optBoolean("shareToAll", false)
                val sharedMap = valObj.optJSONObject("sharedToUids")
                val sharedToMe = sharedMap?.optBoolean(myFriendUid, false) == true
                shareToAll || sharedToMe
            }

            if (sharing && allowedForMe && isOnline && isFresh) {
                activeNow.add(normKey)
                if (!previouslyNotified.contains(normKey)) {
                    val rawName = valObj.optString("name", "").trim()
                    val fallbackName = friendEmailKeys[normKey].orEmpty()
                    val displayName = when {
                        rawName.isNotEmpty() -> rawName
                        fallbackName.isNotEmpty() -> fallbackName
                        else -> "Friend"
                    }
                    val peerUid = valObj.optString("friendUid", "").trim()
                    val body = if (peerUid.isNotEmpty()) {
                        "UID: $peerUid is now sharing live location with you."
                    } else {
                        "Your friend is now sharing live location with you."
                    }
                    showShareNotification(
                        context = this,
                        title = "$displayName started sharing location",
                        body = body,
                        tag = "share-$normKey"
                    )
                }
            }
        }

        prefs.edit().putStringSet(KEY_NOTIFIED_KEYS, activeNow).apply()
    }
}
