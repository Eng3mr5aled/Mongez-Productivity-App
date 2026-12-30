package com.mongez.mongez

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import androidx.core.app.NotificationCompat

/**
 * Persistent Foreground Service providing:
 * 1. Live Samsung Top Status Bar & Notification Shade Chronometer Countdown (native OS ticking!)
 *    with interactive Pause / Stop buttons right in the notification.
 * 2. Real Social Media App Lock (800ms UsageEvents watcher) that immediately intercepts
 *    blocked apps during Deep Focus and pulls the user straight back to Mongez's Deep Focus Vault!
 */
class MongezFocusForegroundService : Service() {

    companion object {
        const val CHANNEL_ID = "mongez_focus_live_channel"
        const val ALERT_CHANNEL_ID = "mongez_nudge_channel"
        const val NOTIF_ID = 4091
        const val NUDGE_NOTIF_ID = 4092

        const val EXTRA_TITLE = "title"
        const val EXTRA_SUBTITLE = "subtitle"
        const val EXTRA_END_EPOCH_MS = "end_epoch_ms"
        const val EXTRA_TOTAL_SECONDS = "total_seconds"
        const val EXTRA_ELAPSED_SECONDS = "elapsed_seconds"
        const val EXTRA_IS_RUNNING = "is_running"
    }

    private val handler = Handler(Looper.getMainLooper())
    private var lastBlockedPkg: String = ""
    private var lastRedirectAt: Long = 0L

    private val appLockWatcher = object : Runnable {
        override fun run() {
            enforceAppLock()
            handler.postDelayed(this, 850)
        }
    }

    override fun onCreate() {
        super.onCreate()
        createChannels()
        handler.postDelayed(appLockWatcher, 850)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val title = intent?.getStringExtra(EXTRA_TITLE) ?: "مُنجِز · تركيز عميق"
        val subtitle = intent?.getStringExtra(EXTRA_SUBTITLE) ?: "الموبايل في الأمان"
        val endEpochMs = intent?.getLongExtra(EXTRA_END_EPOCH_MS, 0L) ?: 0L
        val totalSecs = intent?.getIntExtra(EXTRA_TOTAL_SECONDS, 3000) ?: 3000
        val elapsedSecs = intent?.getIntExtra(EXTRA_ELAPSED_SECONDS, 0) ?: 0
        val isRunning = intent?.getBooleanExtra(EXTRA_IS_RUNNING, true) ?: true

        val openIntent = Intent(this, MainActivity::class.java).apply {
            this.flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val openPending = PendingIntent.getActivity(
            this,
            0,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val pauseIntent = Intent(this, MongezTimerActionReceiver::class.java).apply {
            action = if (isRunning) MongezTimerActionReceiver.ACTION_PAUSE else MongezTimerActionReceiver.ACTION_RESUME
        }
        val pausePending = PendingIntent.getBroadcast(
            this,
            10,
            pauseIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val stopIntent = Intent(this, MongezTimerActionReceiver::class.java).apply {
            action = MongezTimerActionReceiver.ACTION_STOP
        }
        val stopPending = PendingIntent.getBroadcast(
            this,
            11,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val builder = NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle(title)
            .setContentText(subtitle)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setCategory(NotificationCompat.CATEGORY_PROGRESS)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .setContentIntent(openPending)
            .addAction(
                android.R.drawable.ic_media_pause,
                if (isRunning) "إيقاف مؤقت" else "استكمال",
                pausePending
            )
            .addAction(
                android.R.drawable.ic_menu_close_clear_cancel,
                "إنهاء",
                stopPending
            )

        // Live OS Chronometer countdown shown directly in Samsung upper status bar & notification card!
        if (isRunning && endEpochMs > System.currentTimeMillis()) {
            builder
                .setShowWhen(true)
                .setWhen(endEpochMs)
                .setUsesChronometer(true)
                .setChronometerCountDown(true)
        }
        if (totalSecs > 0) {
            builder.setProgress(totalSecs, elapsedSecs.coerceIn(0, totalSecs), false)
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(NOTIF_ID, builder.build(), ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(NOTIF_ID, builder.build())
        }
        return START_STICKY
    }

    /**
     * Real Social Media App Lock using UsageEvents (instant foreground transition detection).
     * Immediately redirects user straight to Mongez Deep Focus Vault when a blocked app opens!
     */
    private fun enforceAppLock() {
        if (!MongezNativeStore.isFocusActive(this) || !MongezNativeStore.isAntiPickupEnabled(this)) {
            return
        }
        val muted = MongezNativeStore.getMutedPackages(this)
        if (muted.isEmpty()) return

        val topPkg = detectCurrentForegroundPackage() ?: return
        if (topPkg == packageName) {
            lastBlockedPkg = ""
            return
        }

        if (muted.contains(topPkg)) {
            val now = System.currentTimeMillis()
            if (topPkg != lastBlockedPkg || (now - lastRedirectAt) > 2200L) {
                lastBlockedPkg = topPkg
                lastRedirectAt = now

                val label = try {
                    packageManager.getApplicationLabel(packageManager.getApplicationInfo(topPkg, 0)).toString()
                } catch (_: Exception) {
                    topPkg
                }

                MongezNativeStore.emitBlockedAppOpened(label)

                // Immediately bring Mongez Deep Focus Vault straight to the foreground!
                try {
                    val lockIntent = Intent(this, MainActivity::class.java).apply {
                        addFlags(
                            Intent.FLAG_ACTIVITY_NEW_TASK or
                                Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                                Intent.FLAG_ACTIVITY_SINGLE_TOP
                        )
                        putExtra("open_vault", true)
                        putExtra("blocked_app", label)
                    }
                    startActivity(lockIntent)
                } catch (_: Exception) {
                    showLockFallbackNotification(label)
                }
            }
        }
    }

    private fun detectCurrentForegroundPackage(): String? {
        return try {
            val usm = getSystemService(Context.USAGE_STATS_SERVICE) as? UsageStatsManager ?: return null
            val now = System.currentTimeMillis()
            val events = usm.queryEvents(now - 6_000L, now)
            val event = UsageEvents.Event()
            var latestPkg: String? = null
            var latestTime = 0L
            while (events.hasNextEvent()) {
                events.getNextEvent(event)
                val isForeground = event.eventType == UsageEvents.Event.ACTIVITY_RESUMED ||
                    @Suppress("DEPRECATION")
                    (event.eventType == UsageEvents.Event.MOVE_TO_FOREGROUND)
                if (isForeground && event.timeStamp >= latestTime) {
                    latestTime = event.timeStamp
                    latestPkg = event.packageName
                }
            }
            latestPkg
        } catch (_: Exception) {
            null
        }
    }

    private fun showLockFallbackNotification(appLabel: String) {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val openIntent = Intent(this, MainActivity::class.java).apply {
            putExtra("open_vault", true)
            putExtra("blocked_app", appLabel)
        }
        val pending = PendingIntent.getActivity(
            this,
            1,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val notif = NotificationCompat.Builder(this, ALERT_CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_lock_lock)
            .setContentTitle("تطبيق $appLabel مقفول أثناء التركيز!")
            .setContentText("ارجع لصفحة التركيز العميق في مُنجِز يا هندسة.")
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setFullScreenIntent(pending, true)
            .setAutoCancel(true)
            .setContentIntent(pending)
            .build()
        nm.notify(NUDGE_NOTIF_ID, notif)
    }

    private fun createChannels() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    "Mongez Live Pomodoro Timer",
                    NotificationManager.IMPORTANCE_DEFAULT
                ).apply {
                    setSound(null, null)
                    enableVibration(false)
                    description = "Shows live countdown timer in Samsung top notification bar"
                }
            )
            nm.createNotificationChannel(
                NotificationChannel(
                    ALERT_CHANNEL_ID,
                    "Mongez App Lock Shield",
                    NotificationManager.IMPORTANCE_HIGH
                )
            )
        }
    }

    override fun onDestroy() {
        handler.removeCallbacks(appLockWatcher)
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
