package com.mongez.mongez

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
import android.widget.RemoteViews

/**
 * Widget #1: Aura Center-Orb Stadium Pill (4x1) — Dark & Light Adaptive!
 */
class MongezPomodoroWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) MongezWidgetUpdater.updatePomodoroWidget(context, appWidgetManager, id)
    }
}

/**
 * Widget #2: Aura Asymmetric 1+2 Bento Dashboard (4x2) — Dark & Light Adaptive!
 */
class MongezTasksWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) MongezWidgetUpdater.updateTasksWidget(context, appWidgetManager, id)
    }
}

/**
 * Widget #3: Wabi Liquid-Glass Droplet Focus Orb (2x2) — Dark & Light Adaptive!
 */
class MongezDropletWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) MongezWidgetUpdater.updateDropletWidget(context, appWidgetManager, id)
    }
}

/**
 * Widget #4: Aura Squircle Streak, 7-Day Activity Dots & VIP Shield (4x2) — Dark & Light Adaptive!
 */
class MongezStreakShieldWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) MongezWidgetUpdater.updateStreakShieldWidget(context, appWidgetManager, id)
    }
}

/**
 * Widget #5 (v5.0): Exam Countdown & Syllabus Steps Card (4x2) — Dark & Light Adaptive!
 */
class MongezExamCountdownWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) MongezWidgetUpdater.updateExamWidget(context, appWidgetManager, id)
    }
}

/**
 * Widget #6 (v5.0): Focus + Rain Audio + DND Quick Control Bar (4x1) — Dark & Light Adaptive!
 */
class MongezQuickControlWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) MongezWidgetUpdater.updateQuickBarWidget(context, appWidgetManager, id)
    }
}

object MongezWidgetUpdater {
    private fun isNightMode(context: Context): Boolean {
        val uiMode = context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK
        return uiMode == Configuration.UI_MODE_NIGHT_YES
    }

    fun refreshAll(context: Context) {
        val mgr = AppWidgetManager.getInstance(context)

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

    fun updatePomodoroWidget(context: Context, mgr: AppWidgetManager, appWidgetId: Int) {
        val views = RemoteViews(context.packageName, R.layout.widget_pomodoro)
        val isRunning = MongezNativeStore.getWidgetIsRunning(context)
        val progress = MongezNativeStore.getWidgetProgressPct(context)
        val dark = isNightMode(context)

        views.setTextViewText(R.id.widget_timer_text, MongezNativeStore.getWidgetTimerText(context))
        views.setTextViewText(R.id.widget_phase_badge, MongezNativeStore.getWidgetPhase(context))
        views.setTextViewText(R.id.widget_active_task, MongezNativeStore.getWidgetActiveTask(context))
        views.setTextViewText(R.id.widget_play_orb, if (isRunning) "⏸" else "▶")
        views.setImageViewBitmap(
            R.id.widget_pomo_ring,
            renderProgressRing(progress / 100f, "#7C5CFF", "#4FC3F7", 140, dark = dark)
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

        views.setTextViewText(R.id.widget_tasks_count, "$done/$total")
        views.setImageViewBitmap(
            R.id.widget_score_ring,
            renderProgressRing(pct, "#FFFFFF", "#2CE5A7", 156, centerText = "${(pct * 100).toInt()}%", dark = true)
        )

        val slots = intArrayOf(R.id.widget_task_1, R.id.widget_task_2, R.id.widget_task_3, R.id.widget_task_4)
        if (tasks.isEmpty()) {
            views.setTextViewText(slots[0], "• اضغط لفتح مهامك في مُنجِز")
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

        views.setTextViewText(R.id.widget_droplet_phase, MongezNativeStore.getWidgetPhase(context))
        views.setTextViewText(R.id.widget_droplet_time, MongezNativeStore.getWidgetTimerText(context))
        views.setTextViewText(R.id.widget_droplet_action, if (isRunning) "⏸ شغال" else "▶ ابدأ")
        views.setImageViewBitmap(
            R.id.widget_droplet_ring,
            renderProgressRing(progress / 100f, "#4FC3F7", "#7C5CFF", 240, strokeWidth = 14f, dark = dark)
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

        views.setTextViewText(R.id.widget_streak_badge, "🔥 ${streak}d")
        views.setTextViewText(R.id.widget_deep_mins, "${mins}m تركيز اليوم")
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

        if (title.isEmpty() || days < 0) {
            views.setTextViewText(R.id.widget_exam_title, "اضغط لإضافة امتحانك القادم")
            views.setTextViewText(R.id.widget_exam_days, "جاهز")
            views.setTextViewText(R.id.widget_exam_chapters, "مُنجِز · خطة المنهج التلقائية")
            views.setImageViewBitmap(R.id.widget_exam_steps_bar, renderExamSteps(0, 6, dark = dark))
        } else {
            views.setTextViewText(R.id.widget_exam_title, title)
            views.setTextViewText(R.id.widget_exam_days, "$days يوم")
            views.setTextViewText(R.id.widget_exam_chapters, "$done / $total شابتر منجز")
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
        views.setTextViewText(R.id.widget_quick_time, MongezNativeStore.getWidgetTimerText(context))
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
        strokeWidth: Float = 13f,
        centerText: String? = null,
        dark: Boolean = true
    ): Bitmap {
        val bmp = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val pad = strokeWidth + 6f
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
        val w = 420
        val h = 44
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
                canvas.drawCircle(cx, cy, 16f, paint)
                paint.color = if (i == 6) Color.parseColor("#4FC3F7") else Color.parseColor("#2CE5A7")
                canvas.drawCircle(cx, cy, 10f, paint)
            } else {
                paint.color = if (dark) Color.parseColor("#2EFFFFFF") else Color.parseColor("#261C1B1A")
                canvas.drawCircle(cx, cy, 8f, paint)
            }
        }
        return bmp
    }

    private fun renderExamSteps(done: Int, total: Int, dark: Boolean = true): Bitmap {
        val w = 420
        val h = 36
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val count = total.coerceIn(1, 10)
        val doneScaled = ((done.toFloat() / total.coerceAtLeast(1)) * count).toInt().coerceIn(0, count)
        val gap = 10f
        val segW = (w - gap * (count - 1)) / count.toFloat()
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        for (i in 0 until count) {
            val left = i * (segW + gap)
            val rect = RectF(left, 8f, left + segW, h - 8f)
            paint.color = when {
                i < doneScaled -> Color.parseColor(if (dark) "#2CE5A7" else "#058458")
                i == doneScaled -> Color.parseColor(if (dark) "#7C5CFF" else "#5B3BE8")
                else -> Color.parseColor(if (dark) "#2EFFFFFF" else "#261C1B1A")
            }
            canvas.drawRoundRect(rect, 10f, 10f, paint)
        }
        return bmp
    }
}
