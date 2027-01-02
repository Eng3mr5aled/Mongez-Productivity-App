package com.mongez.mongez

import android.app.AlarmManager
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
import java.util.Calendar

/**
 * Shared exact-alarm scheduler that:
 * 1. Persists alarms to MongezNativeStore so they survive device reboots.
 * 2. Uses setExactAndAllowWhileIdle when Exact Alarm permission is granted
 *    (Android 12/14/15+), with safe setAndAllowWhileIdle fallback if denied.
 * 3. Re-schedules the next day's occurrence automatically after each ring.
 */
object MongezAlarmScheduler {
    fun scheduleNext(context: Context, id: Int, hour: Int, minute: Int, label: String, persist: Boolean = true) {
        if (persist) {
            MongezNativeStore.saveScheduledAlarm(context, id, hour, minute, label)
        }
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, MongezAlarmReceiver::class.java).apply {
            putExtra(MongezAlarmReceiver.EXTRA_LABEL, label)
            putExtra(MongezAlarmReceiver.EXTRA_ID, id)
            putExtra(MongezAlarmReceiver.EXTRA_HOUR, hour)
            putExtra(MongezAlarmReceiver.EXTRA_MINUTE, minute)
        }
        val pi = PendingIntent.getBroadcast(
            context,
            id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val cal = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, hour)
            set(Calendar.MINUTE, minute)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            if (timeInMillis <= System.currentTimeMillis() + 1500L) {
                add(Calendar.DAY_OF_YEAR, 1)
            }
        }
        try {
            val canExact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || am.canScheduleExactAlarms()
            if (canExact) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, cal.timeInMillis, pi)
                } else {
                    am.setExact(AlarmManager.RTC_WAKEUP, cal.timeInMillis, pi)
                }
            } else {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, cal.timeInMillis, pi)
                } else {
                    am.set(AlarmManager.RTC_WAKEUP, cal.timeInMillis, pi)
                }
            }
        } catch (_: Exception) {
        }
    }

    fun cancel(context: Context, id: Int) {
        MongezNativeStore.removeScheduledAlarm(context, id)
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, MongezAlarmReceiver::class.java)
        val pi = PendingIntent.getBroadcast(
            context,
            id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        am.cancel(pi)
    }

    fun rescheduleAll(context: Context) {
        for (a in MongezNativeStore.getSavedAlarms(context)) {
            scheduleNext(context, a.id, a.hour, a.minute, a.label, persist = false)
        }
    }
}

/**
 * Handles interactive Pause / Resume / Stop actions directly from
 * the Samsung upper notification shade.
 */
class MongezTimerActionReceiver : BroadcastReceiver() {
    companion object {
        const val ACTION_PAUSE = "com.mongez.mongez.ACTION_PAUSE"
        const val ACTION_RESUME = "com.mongez.mongez.ACTION_RESUME"
        const val ACTION_STOP = "com.mongez.mongez.ACTION_STOP"
        const val ACTION_WIDGET_TOGGLE_TIMER = "com.mongez.mongez.ACTION_WIDGET_TOGGLE"
        const val ACTION_WIDGET_COMPLETE_TOP_TASK = "com.mongez.mongez.ACTION_WIDGET_COMPLETE_TOP_TASK"
        const val ACTION_WIDGET_TOGGLE_RAIN = "com.mongez.mongez.ACTION_WIDGET_TOGGLE_RAIN"
        const val ACTION_WIDGET_TOGGLE_DND = "com.mongez.mongez.ACTION_WIDGET_TOGGLE_DND"
        const val ACTION_STOP_ALARM = "com.mongez.mongez.ACTION_STOP_ALARM"
        const val ACTION_EXTEND_5 = "com.mongez.mongez.ACTION_EXTEND_5"
        const val ACTION_REDUCE_5 = "com.mongez.mongez.ACTION_REDUCE_5"
        const val ACTION_RESET_TIMER = "com.mongez.mongez.ACTION_RESET_TIMER"
        const val ACTION_WIDGET_REFRESH_AT_END = "com.mongez.mongez.ACTION_WIDGET_REFRESH_AT_END"
    }

    override fun onReceive(context: Context, intent: Intent?) {
        val act = intent?.action ?: return
        if (act == ACTION_STOP_ALARM) {
            MongezAlarmPlayer.stop(context)
            if (MongezNativeStore.eventSink != null) {
                MongezNativeStore.emitEventNow(
                    mapOf("type" to "notif_timer_action", "action" to "stop_alarm")
                )
            }
            return
        }
        if (act == ACTION_WIDGET_REFRESH_AT_END) {
            MongezWidgetUpdater.refreshAll(context)
            return
        }
        val cmd = when (act) {
            ACTION_PAUSE -> "pause"
            ACTION_RESUME -> "resume"
            ACTION_STOP -> "stop"
            ACTION_WIDGET_TOGGLE_TIMER -> "toggle_timer"
            ACTION_WIDGET_COMPLETE_TOP_TASK -> "complete_top_task"
            ACTION_WIDGET_TOGGLE_RAIN -> "toggle_rain"
            ACTION_WIDGET_TOGGLE_DND -> "toggle_dnd"
            ACTION_EXTEND_5 -> "extend_5"
            ACTION_REDUCE_5 -> "reduce_5"
            ACTION_RESET_TIMER -> "reset_timer"
            else -> return
        }
        if (MongezNativeStore.eventSink != null) {
            MongezNativeStore.emitEventNow(
                mapOf(
                    "type" to "notif_timer_action",
                    "action" to cmd
                )
            )
        } else {
            // Wake app gracefully if triggered from home widget while app was closed
            val launch = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
                putExtra("widget_action", cmd)
            }
            try {
                context.startActivity(launch)
            } catch (_: Exception) {
            }
        }
    }
}

/**
 * Fires scheduled daily study alarms via Android AlarmManager
 * even when the Mongez app is closed in the background, then
 * automatically queues tomorrow's exact occurrence!
 */
class MongezAlarmReceiver : BroadcastReceiver() {
    companion object {
        const val CHANNEL_ID = "mongez_scheduled_alarm_channel"
        const val EXTRA_LABEL = "alarm_label"
        const val EXTRA_ID = "alarm_id"
        const val EXTRA_HOUR = "alarm_hour"
        const val EXTRA_MINUTE = "alarm_minute"
    }

    override fun onReceive(context: Context, intent: Intent?) {
        val label = intent?.getStringExtra(EXTRA_LABEL) ?: "وقت المذاكرة في مُنجِز!"
        val id = intent?.getIntExtra(EXTRA_ID, 5100) ?: 5100
        val hour = intent?.getIntExtra(EXTRA_HOUR, -1) ?: -1
        val minute = intent?.getIntExtra(EXTRA_MINUTE, -1) ?: -1

        // Queue tomorrow's exact alarm automatically
        if (hour in 0..23 && minute in 0..59) {
            MongezAlarmScheduler.scheduleNext(context, id, hour, minute, label, persist = false)
        }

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

/**
 * Restores all scheduled Mongez daily study alarms and Home Screen Widgets
 * automatically after device restart, app update, or exact alarm permission grant.
 */
class MongezBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        if (action == Intent.ACTION_BOOT_COMPLETED ||
            action == Intent.ACTION_LOCKED_BOOT_COMPLETED ||
            action == Intent.ACTION_MY_PACKAGE_REPLACED ||
            action == AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED
        ) {
            MongezAlarmScheduler.rescheduleAll(context)
            MongezWidgetUpdater.refreshAll(context)
        }
    }
}
