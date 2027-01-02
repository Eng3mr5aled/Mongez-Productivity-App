package com.mongez.mongez

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.Ringtone
import android.media.RingtoneManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.util.Log
import androidx.core.app.NotificationCompat

/**
 * Process-level singleton alarm player (v6.0 — Mitigation D9).
 * Decoupled from MainActivity instance lifecycle so the upper notification's
 * "Stop Alarm" BroadcastReceiver action ALWAYS silences both Ringtone & Vibrator
 * immediately even if MainActivity is backgrounded or destroyed, and an
 * elapsedRealtime watchdog guarantees an alarm can never stay stuck ringing!
 */
object MongezAlarmPlayer {
    private const val TAG = "MongezAlarmPlayer"
    private const val CHANNEL_ID = "mongez_active_alarm_channel"
    private const val NOTIF_ID = 9411
    private const val WATCHDOG_REQ_CODE = 9412

    @Volatile
    private var activeRingtone: Ringtone? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private var stopRunnable: Runnable? = null

    @Synchronized
    fun start(
        context: Context,
        useSystemRingtone: Boolean,
        vibrate: Boolean,
        title: String,
        body: String,
        autoStopMs: Long = 20_000L
    ) {
        val appCtx = context.applicationContext
        stop(appCtx)

        if (useSystemRingtone) {
            try {
                val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                    ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                val ring = RingtoneManager.getRingtone(appCtx, uri)
                ring.audioAttributes = AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
                ring.play()
                activeRingtone = ring
            } catch (e: Exception) {
                Log.w(TAG, "Failed starting system ringtone: ${e.message}")
            }
        }

        if (vibrate) {
            try {
                val pattern = longArrayOf(0, 450, 250, 450, 250, 600)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    val vm = appCtx.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
                    vm.defaultVibrator.vibrate(VibrationEffect.createWaveform(pattern, 0))
                } else {
                    @Suppress("DEPRECATION")
                    val vib = appCtx.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        vib.vibrate(VibrationEffect.createWaveform(pattern, 0))
                    } else {
                        @Suppress("DEPRECATION")
                        vib.vibrate(pattern, 0)
                    }
                }
            } catch (e: Exception) {
                Log.w(TAG, "Failed starting vibration: ${e.message}")
            }
        }

        postAlarmNotification(appCtx, title, body)
        scheduleWatchdog(appCtx, autoStopMs)
    }

    @Synchronized
    fun stop(context: Context) {
        val appCtx = context.applicationContext
        stopRunnable?.let { mainHandler.removeCallbacks(it) }
        stopRunnable = null
        cancelWatchdog(appCtx)

        try {
            activeRingtone?.stop()
        } catch (e: Exception) {
            Log.w(TAG, "Failed stopping ringtone: ${e.message}")
        }
        activeRingtone = null

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vm = appCtx.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
                vm.defaultVibrator.cancel()
            } else {
                @Suppress("DEPRECATION")
                val vib = appCtx.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
                vib.cancel()
            }
        } catch (e: Exception) {
            Log.w(TAG, "Failed cancelling vibration: ${e.message}")
        }

        try {
            val nm = appCtx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.cancel(NOTIF_ID)
        } catch (e: Exception) {
            Log.w(TAG, "Failed cancelling alarm notification: ${e.message}")
        }
    }

    private fun postAlarmNotification(context: Context, title: String, body: String) {
        try {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val ch = NotificationChannel(
                    CHANNEL_ID,
                    "Mongez Active Alarm",
                    NotificationManager.IMPORTANCE_HIGH
                )
                nm.createNotificationChannel(ch)
            }

            val openIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
            val openPi = PendingIntent.getActivity(
                context,
                NOTIF_ID,
                openIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val stopIntent = Intent(context, MongezTimerActionReceiver::class.java).apply {
                action = MongezTimerActionReceiver.ACTION_STOP_ALARM
            }
            val stopPi = PendingIntent.getBroadcast(
                context,
                NOTIF_ID + 1,
                stopIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val lang = MongezNativeStore.getWidgetLang(context)
            val stopLabel = if (lang == "en") "Stop Alarm" else "إيقاف المنبّه"

            val notif = NotificationCompat.Builder(context, CHANNEL_ID)
                .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
                .setContentTitle(title)
                .setContentText(body)
                .setPriority(NotificationCompat.PRIORITY_MAX)
                .setCategory(NotificationCompat.CATEGORY_ALARM)
                .setAutoCancel(true)
                .setContentIntent(openPi)
                .setDeleteIntent(stopPi)
                .addAction(android.R.drawable.ic_menu_close_clear_cancel, stopLabel, stopPi)
                .build()
            nm.notify(NOTIF_ID, notif)
        } catch (e: Exception) {
            Log.w(TAG, "Failed posting alarm notification: ${e.message}")
        }
    }

    private fun scheduleWatchdog(context: Context, delayMs: Long) {
        val r = Runnable { stop(context) }
        stopRunnable = r
        mainHandler.postDelayed(r, delayMs)

        // ElapsedRealtime AlarmManager backup survives Doze/screen-off!
        try {
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(context, MongezTimerActionReceiver::class.java).apply {
                action = MongezTimerActionReceiver.ACTION_STOP_ALARM
            }
            val pi = PendingIntent.getBroadcast(
                context,
                WATCHDOG_REQ_CODE,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val triggerAt = SystemClock.elapsedRealtime() + delayMs
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                am.setAndAllowWhileIdle(AlarmManager.ELAPSED_REALTIME_WAKEUP, triggerAt, pi)
            } else {
                am.set(AlarmManager.ELAPSED_REALTIME_WAKEUP, triggerAt, pi)
            }
        } catch (e: Exception) {
            Log.w(TAG, "Watchdog alarm fallback failed: ${e.message}")
        }
    }

    private fun cancelWatchdog(context: Context) {
        try {
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(context, MongezTimerActionReceiver::class.java).apply {
                action = MongezTimerActionReceiver.ACTION_STOP_ALARM
            }
            val pi = PendingIntent.getBroadcast(
                context,
                WATCHDOG_REQ_CODE,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            am.cancel(pi)
        } catch (_: Exception) {
        }
    }
}
