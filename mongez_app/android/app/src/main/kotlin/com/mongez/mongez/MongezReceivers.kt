package com.mongez.mongez

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import androidx.core.app.NotificationCompat

/**
 * Handles interactive Pause / Resume / Stop actions directly from
 * the Samsung upper notification shade.
 */
class MongezTimerActionReceiver : BroadcastReceiver() {
    companion object {
        const val ACTION_PAUSE = "com.mongez.mongez.ACTION_PAUSE"
        const val ACTION_RESUME = "com.mongez.mongez.ACTION_RESUME"
        const val ACTION_STOP = "com.mongez.mongez.ACTION_STOP"
    }

    override fun onReceive(context: Context, intent: Intent?) {
        val act = intent?.action ?: return
        val cmd = when (act) {
            ACTION_PAUSE -> "pause"
            ACTION_RESUME -> "resume"
            ACTION_STOP -> "stop"
            else -> return
        }
        MongezNativeStore.emitEventNow(
            mapOf(
                "type" to "notif_timer_action",
                "action" to cmd
            )
        )
    }
}

/**
 * Fires scheduled daily study alarms via Android AlarmManager
 * even when the Mongez app is closed in the background!
 */
class MongezAlarmReceiver : BroadcastReceiver() {
    companion object {
        const val CHANNEL_ID = "mongez_scheduled_alarm_channel"
        const val EXTRA_LABEL = "alarm_label"
        const val EXTRA_ID = "alarm_id"
    }

    override fun onReceive(context: Context, intent: Intent?) {
        val label = intent?.getStringExtra(EXTRA_LABEL) ?: "وقت المذاكرة في مُنجِز!"
        val id = intent?.getIntExtra(EXTRA_ID, 5100) ?: 5100

        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val ch = NotificationChannel(
                CHANNEL_ID,
                "Mongez Study Alarms",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                enableVibration(true)
            }
            nm.createNotificationChannel(ch)
        }

        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val pi = PendingIntent.getActivity(
            context,
            id,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val notif = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle("⏰ مُنجِز · $label")
            .setContentText("يلا نبدأ جلسة التركيز بتاعتك!")
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setAutoCancel(true)
            .setContentIntent(pi)
            .build()
        nm.notify(id, notif)

        // Ring native alarm tone & vibrate cleanly
        try {
            val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            val ring = RingtoneManager.getRingtone(context.applicationContext, uri)
            ring.audioAttributes = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ALARM)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            ring.play()
        } catch (_: Exception) {
        }

        try {
            val pattern = longArrayOf(0, 500, 250, 500, 250, 700)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vm = context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
                vm.defaultVibrator.vibrate(VibrationEffect.createWaveform(pattern, -1))
            } else {
                @Suppress("DEPRECATION")
                val vib = context.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    vib.vibrate(VibrationEffect.createWaveform(pattern, -1))
                } else {
                    @Suppress("DEPRECATION")
                    vib.vibrate(pattern, -1)
                }
            }
        } catch (_: Exception) {
        }
    }
}
