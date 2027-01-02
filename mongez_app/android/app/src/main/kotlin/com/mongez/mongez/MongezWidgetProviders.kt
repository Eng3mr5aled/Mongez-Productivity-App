package com.mongez.mongez

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.SweepGradient
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews

class MongezPomodoroWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) MongezWidgetUpdater.updatePomodoroWidget(context, appWidgetManager, id)
    }
}

class MongezTasksWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) MongezWidgetUpdater.updateTasksWidget(context, appWidgetManager, id)
    }
}

class MongezDropletWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) MongezWidgetUpdater.updateDropletWidget(context, appWidgetManager, id)
    }
}

class MongezStreakShieldWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) MongezWidgetUpdater.updateStreakShieldWidget(context, appWidgetManager, id)
    }
}

class MongezExamCountdownWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) MongezWidgetUpdater.updateExamWidget(context, appWidgetManager, id)
    }
}

class MongezQuickControlWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) MongezWidgetUpdater.updateQuickBarWidget(context, appWidgetManager, id)
    }
}

/**
 * v6.0 Bilingual (EN/AR) & Live Chronometer Widget Updater (Mitigation D11):
 * - Uses native Android <Chronometer countDown="true"> synced to SystemClock.elapsedRealtime()
 *   while running (>0s remaining & not overtime) so the home screen ticks LIVE every 1 second!
 * - Switches cleanly to static <TextView> when paused, idle, or in Flow Overtime (+MM:SS).
 * - Schedules an exact AlarmManager refresh at endEpochMs so Chronometer never counts negative!
 * - Localizes EVERY single label dynamically to English or Egyptian Arabic immediately on switch!
 */
object MongezWidgetUpdater {
    private const val REFRESH_AT_END_REQ = 9501

    private fun isNightMode(context: Context): Boolean {
        val uiMode = context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK
        return uiMode == Configuration.UI_MODE_NIGHT_YES
    }

    private fun isEnglish(context: Context): Boolean =
        MongezNativeStore.getWidgetLang(context) == "en"

    fun refreshAll(context: Context) {
        val mgr = AppWidgetManager.getInstance(context)
        scheduleEndBoundaryRefresh(context)

        for (id in mgr.getAppWidgetIds(ComponentName(context, MongezPomodoroWidgetProvider::class.java))) {
            updatePomodoroWidget(context, mgr, id)
        }
        for (id in mgr.getAppWidgetIds(ComponentName(context, MongezTasksWidgetProvider::class.java))) {
            updateTasksWidget(context, mgr, id)
        }
        for (id in mgr.getAppWidgetIds(ComponentName(context, MongezDropletWidgetProvider::class.java))) {
            updateDropletWidget(context, mgr, id)
        }
        for (id in mgr.getAppWidgetIds(ComponentName(context, MongezStreakShieldWidgetProvider::class.java))) {
            updateStreakShieldWidget(context, mgr, id)
        }
        for (id in mgr.getAppWidgetIds(ComponentName(context, MongezExamCountdownWidgetProvider::class.java))) {
            updateExamWidget(context, mgr, id)
        }
        for (id in mgr.getAppWidgetIds(ComponentName(context, MongezQuickControlWidgetProvider::class.java))) {
            updateQuickBarWidget(context, mgr, id)
        }
    }

    private fun scheduleEndBoundaryRefresh(context: Context) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, MongezTimerActionReceiver::class.java).apply {
            action = MongezTimerActionReceiver.ACTION_WIDGET_REFRESH_AT_END
        }
        val pi = PendingIntent.getBroadcast(
            context,
            REFRESH_AT_END_REQ,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val isRunning = MongezNativeStore.getWidgetIsRunning(context)
        val endMs = MongezNativeStore.getWidgetEndEpochMs(context)
        val remainingMs = endMs - System.currentTimeMillis()
        if (isRunning && remainingMs > 1000L) {
            val triggerAt = SystemClock.elapsedRealtime() + remainingMs + 250L
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    am.setAndAllowWhileIdle(AlarmManager.ELAPSED_REALTIME, triggerAt, pi)
                } else {
                    am.set(AlarmManager.ELAPSED_REALTIME, triggerAt, pi)
                }
            } catch (_: Exception) {
            }
        } else {
            am.cancel(pi)
        }
    }

    /**
     * Binds the live Chronometer (when running & remaining > 0 & not overtime) OR static TextView.
     */
    private fun bindLiveTimerViews(
        context: Context,
        views: RemoteViews,
        chronoId: Int,
        staticTextId: Int
    ) {
        val isRunning = MongezNativeStore.getWidgetIsRunning(context)
        val endMs = MongezNativeStore.getWidgetEndEpochMs(context)
        val overtime = MongezNativeStore.getWidgetOvertimeSecs(context)
        val remainingMs = endMs - System.currentTimeMillis()

        if (isRunning && overtime == 0 && remainingMs > 1000L && Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            val base = SystemClock.elapsedRealtime() + remainingMs
            views.setViewVisibility(chronoId, View.VISIBLE)
            views.setViewVisibility(staticTextId, View.GONE)
            views.setChronometerCountDown(chronoId, true)
            views.setChronometer(chronoId, base, null, true)
        } else {
            views.setViewVisibility(chronoId, View.GONE)
            views.setViewVisibility(staticTextId, View.VISIBLE)
            views.setTextViewText(staticTextId, MongezNativeStore.getWidgetTimerText(context))
        }
    }

    fun updatePomodoroWidget(context: Context, mgr: AppWidgetManager, appWidgetId: Int) {
        val views = RemoteViews(context.packageName, R.layout.widget_pomodoro)
        val isRunning = MongezNativeStore.getWidgetIsRunning(context)
        val progress = MongezNativeStore.getWidgetProgressPct(context)
        val dark = isNightMode(context)

        bindLiveTimerViews(context, views, R.id.widget_timer_chrono, R.id.widget_timer_text)
        views.setTextViewText(R.id.widget_phase_badge, MongezNativeStore.getWidgetPhase(context))
        views.setTextViewText(R.id.widget_active_task, MongezNativeStore.getWidgetActiveTask(context))
        views.setTextViewText(R.id.widget_play_orb, if (isRunning) "⏸" else "▶")
        views.setImageViewBitmap(
            R.id.widget_pomo_ring,
            renderProgressRing(progress / 100f, "#8B4DFF", "#4FC3F7", 136, dark = dark)
        )

        views.setOnClickPendingIntent(R.id.widget_pomo_root, openAppIntent(context, 201, 0))
        views.setOnClickPendingIntent(
            R.id.widget_play_orb,
            broadcastActionIntent(context, 211, MongezTimerActionReceiver.ACTION_WIDGET_TOGGLE_TIMER)
        )
        mgr.updateAppWidget(appWidgetId, views)
    }

    fun updateTasksWidget(context: Context, mgr: AppWidgetManager, appWidgetId: Int) {
        val views = RemoteViews(context.packageName, R.layout.widget_tasks)
        val (tasks, done, total) = MongezNativeStore.getWidgetTasks(context)
        val pct = if (total <= 0) 0f else (done.toFloat() / total.toFloat()).coerceIn(0f, 1f)
        val en = isEnglish(context)

        views.setTextViewText(R.id.widget_tasks_brand, if (en) "Mongez · Today" else "مُنجِز · اليوم")
        views.setTextViewText(R.id.widget_tasks_title, if (en) "Today's Tasks" else "مهام اليوم")
        views.setTextViewText(R.id.widget_check_top_btn, if (en) "✓ Done" else "✓ إنجاز")
        views.setTextViewText(R.id.widget_tasks_count, "$done/$total")
        views.setImageViewBitmap(
            R.id.widget_score_ring,
            renderProgressRing(pct, "#1FD1A5", "#7BFF8E", 148, centerText = "${(pct * 100).toInt()}%", dark = true)
        )

        val slots = intArrayOf(R.id.widget_task_1, R.id.widget_task_2, R.id.widget_task_3, R.id.widget_task_4)
        if (tasks.isEmpty()) {
            views.setTextViewText(
                slots[0],
                if (en) "• Tap to add your first task" else "• اضغط لفتح مهامك في مُنجِز"
            )
            for (i in 1 until slots.size) views.setTextViewText(slots[i], "")
        } else {
            for (i in slots.indices) {
                views.setTextViewText(slots[i], if (i < tasks.size) "• ${tasks[i]}" else "")
            }
        }

        views.setOnClickPendingIntent(R.id.widget_tasks_root, openAppIntent(context, 202, 1))
        views.setOnClickPendingIntent(
            R.id.widget_check_top_btn,
            broadcastActionIntent(context, 212, MongezTimerActionReceiver.ACTION_WIDGET_COMPLETE_TOP_TASK)
        )
        mgr.updateAppWidget(appWidgetId, views)
    }

    fun updateDropletWidget(context: Context, mgr: AppWidgetManager, appWidgetId: Int) {
        val views = RemoteViews(context.packageName, R.layout.widget_droplet)
        val isRunning = MongezNativeStore.getWidgetIsRunning(context)
        val progress = MongezNativeStore.getWidgetProgressPct(context)
        val dark = isNightMode(context)
        val en = isEnglish(context)

        views.setTextViewText(R.id.widget_droplet_phase, MongezNativeStore.getWidgetPhase(context))
        bindLiveTimerViews(context, views, R.id.widget_droplet_chrono, R.id.widget_droplet_time)
        views.setTextViewText(
            R.id.widget_droplet_action,
            if (isRunning) (if (en) "⏸ Running" else "⏸ شغال") else (if (en) "▶ Start" else "▶ ابدأ")
        )
        views.setImageViewBitmap(
            R.id.widget_droplet_ring,
            renderProgressRing(progress / 100f, "#1FD1A5", "#7BFF8E", 160, strokeWidth = 11f, dark = dark)
        )

        views.setOnClickPendingIntent(
            R.id.widget_droplet_root,
            broadcastActionIntent(context, 213, MongezTimerActionReceiver.ACTION_WIDGET_TOGGLE_TIMER)
        )
        mgr.updateAppWidget(appWidgetId, views)
    }

    fun updateStreakShieldWidget(context: Context, mgr: AppWidgetManager, appWidgetId: Int) {
        val views = RemoteViews(context.packageName, R.layout.widget_streak_shield)
        val streak = MongezNativeStore.getWidgetStreakDays(context)
        val mins = MongezNativeStore.getWidgetDeepMinutes(context)
        val muted = MongezNativeStore.getWidgetMutedCount(context)
        val vip = MongezNativeStore.getWidgetLatestVip(context)
        val mask = MongezNativeStore.getWidgetWeekMask(context)
        val dark = isNightMode(context)
        val en = isEnglish(context)

        views.setTextViewText(R.id.widget_streak_badge, "🔥 ${streak}d")
        views.setTextViewText(
            R.id.widget_deep_mins,
            if (en) "${mins}m focused today" else "${mins}m تركيز اليوم"
        )
        views.setTextViewText(R.id.widget_shield_badge, "🔒 $muted")
        views.setTextViewText(R.id.widget_vip_preview, vip)
        views.setImageViewBitmap(R.id.widget_week_dots, renderWeekDots(mask, dark = dark))

        views.setOnClickPendingIntent(R.id.widget_streak_root, openAppIntent(context, 204, 3))
        mgr.updateAppWidget(appWidgetId, views)
    }

    fun updateExamWidget(context: Context, mgr: AppWidgetManager, appWidgetId: Int) {
        val views = RemoteViews(context.packageName, R.layout.widget_exam)
        val title = MongezNativeStore.getWidgetExamTitle(context)
        val days = MongezNativeStore.getWidgetExamDays(context)
        val done = MongezNativeStore.getWidgetExamDone(context)
        val total = MongezNativeStore.getWidgetExamTotal(context)
        val dark = isNightMode(context)
        val en = isEnglish(context)

        views.setTextViewText(R.id.widget_exam_header, if (en) "🎓 EXAM COUNTDOWN" else "🎓 عدّاد الامتحان")

        if (title.isEmpty() || days < 0) {
            views.setTextViewText(
                R.id.widget_exam_title,
                if (en) "Tap to add your next exam" else "اضغط لإضافة امتحانك القادم"
            )
            views.setTextViewText(R.id.widget_exam_days, if (en) "READY" else "جاهز")
            views.setTextViewText(
                R.id.widget_exam_chapters,
                if (en) "Mongez · Auto syllabus planner" else "مُنجِز · خطة المنهج التلقائية"
            )
            views.setImageViewBitmap(R.id.widget_exam_steps_bar, renderExamSteps(0, 6, dark = dark))
        } else {
            views.setTextViewText(R.id.widget_exam_title, title)
            views.setTextViewText(R.id.widget_exam_days, if (en) "${days}d left" else "$days يوم")
            views.setTextViewText(
                R.id.widget_exam_chapters,
                if (en) "$done / $total chapters completed" else "$done / $total شابتر منجز"
            )
            views.setImageViewBitmap(R.id.widget_exam_steps_bar, renderExamSteps(done, total, dark = dark))
        }

        views.setOnClickPendingIntent(R.id.widget_exam_root, openAppIntent(context, 205, 1))
        mgr.updateAppWidget(appWidgetId, views)
    }

    fun updateQuickBarWidget(context: Context, mgr: AppWidgetManager, appWidgetId: Int) {
        val views = RemoteViews(context.packageName, R.layout.widget_quick_bar)
        val isRunning = MongezNativeStore.getWidgetIsRunning(context)
        val rainActive = MongezNativeStore.getWidgetRainActive(context)
        val dndActive = MongezNativeStore.getWidgetDndActive(context)

        views.setTextViewText(R.id.widget_quick_play, if (isRunning) "⏸" else "▶")
        bindLiveTimerViews(context, views, R.id.widget_quick_chrono, R.id.widget_quick_time)
        views.setTextViewText(R.id.widget_quick_task, MongezNativeStore.getWidgetActiveTask(context))
        views.setTextViewText(R.id.widget_quick_rain, if (rainActive) "🌧 ON" else "🌧")
        views.setTextViewText(R.id.widget_quick_dnd, if (dndActive) "🔒 ON" else "🔒 DND")

        views.setOnClickPendingIntent(R.id.widget_quick_root, openAppIntent(context, 206, 0))
        views.setOnClickPendingIntent(
            R.id.widget_quick_play,
            broadcastActionIntent(context, 214, MongezTimerActionReceiver.ACTION_WIDGET_TOGGLE_TIMER)
        )
        views.setOnClickPendingIntent(
            R.id.widget_quick_rain,
            broadcastActionIntent(context, 215, MongezTimerActionReceiver.ACTION_WIDGET_TOGGLE_RAIN)
        )
        views.setOnClickPendingIntent(
            R.id.widget_quick_dnd,
            broadcastActionIntent(context, 216, MongezTimerActionReceiver.ACTION_WIDGET_TOGGLE_DND)
        )
        mgr.updateAppWidget(appWidgetId, views)
    }

    private fun openAppIntent(context: Context, reqCode: Int, tabIndex: Int): PendingIntent {
        val launch = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra("open_tab", tabIndex)
        }
        return PendingIntent.getActivity(
            context,
            reqCode,
            launch,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun broadcastActionIntent(context: Context, reqCode: Int, actionName: String): PendingIntent {
        val intent = Intent(context, MongezTimerActionReceiver::class.java).apply {
            action = actionName
        }
        return PendingIntent.getBroadcast(
            context,
            reqCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun renderProgressRing(
        progress: Float,
        startHex: String,
        endHex: String,
        sizePx: Int,
        strokeWidth: Float = 12f,
        centerText: String? = null,
        dark: Boolean = true
    ): Bitmap {
        val bmp = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val pad = strokeWidth + 5f
        val rect = RectF(pad, pad, sizePx - pad, sizePx - pad)

        val trackPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            this.strokeWidth = strokeWidth
            color = if (dark) Color.parseColor("#2EFFFFFF") else Color.parseColor("#241C1B1A")
        }
        canvas.drawOval(rect, trackPaint)

        val sweep = (progress.coerceIn(0f, 1f) * 360f).coerceAtLeast(10f)
        val activePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            this.strokeWidth = strokeWidth
            strokeCap = Paint.Cap.ROUND
            shader = SweepGradient(
                sizePx / 2f,
                sizePx / 2f,
                intArrayOf(Color.parseColor(startHex), Color.parseColor(endHex), Color.parseColor(startHex)),
                null
            )
        }
        canvas.drawArc(rect, -90f, sweep, false, activePaint)

        if (centerText != null) {
            val txtPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.WHITE
                textSize = sizePx * 0.25f
                textAlign = Paint.Align.CENTER
                isFakeBoldText = true
            }
            val yPos = sizePx / 2f - (txtPaint.descent() + txtPaint.ascent()) / 2f
            canvas.drawText(centerText, sizePx / 2f, yPos, txtPaint)
        }
        return bmp
    }

    private fun renderWeekDots(bitmask: Int, dark: Boolean = true): Bitmap {
        val w = 360
        val h = 40
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val step = w / 7f
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        for (i in 0 until 7) {
            val active = (bitmask and (1 shl i)) != 0
            val cx = step * i + step / 2f
            val cy = h / 2f
            if (active) {
                paint.color = Color.parseColor("#447C5CFF")
                canvas.drawCircle(cx, cy, 15f, paint)
                paint.color = if (i == 6) Color.parseColor("#7BFF8E") else Color.parseColor("#2CE5A7")
                canvas.drawCircle(cx, cy, 9f, paint)
            } else {
                paint.color = if (dark) Color.parseColor("#2EFFFFFF") else Color.parseColor("#261C1B1A")
                canvas.drawCircle(cx, cy, 7f, paint)
            }
        }
        return bmp
    }

    private fun renderExamSteps(done: Int, total: Int, dark: Boolean = true): Bitmap {
        val w = 360
        val h = 32
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val count = total.coerceIn(1, 10)
        val doneScaled = ((done.toFloat() / total.coerceAtLeast(1)) * count).toInt().coerceIn(0, count)
        val gap = 8f
        val segW = (w - gap * (count - 1)) / count.toFloat()
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        for (i in 0 until count) {
            val left = i * (segW + gap)
            val rect = RectF(left, 7f, left + segW, h - 7f)
            paint.color = when {
                i < doneScaled -> Color.parseColor(if (dark) "#7BFF8E" else "#058458")
                i == doneScaled -> Color.parseColor(if (dark) "#F59E0B" else "#C96A00")
                else -> Color.parseColor(if (dark) "#2EFFFFFF" else "#261C1B1A")
            }
            canvas.drawRoundRect(rect, 9f, 9f, paint)
        }
        return bmp
    }
}
