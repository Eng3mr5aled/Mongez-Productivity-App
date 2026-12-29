package com.mongez.mongez

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

/**
 * Android Home Screen Widget #1: Live Pomodoro Timer & Active Task
 */
class MongezPomodoroWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) {
            MongezWidgetUpdater.updatePomodoroWidget(context, appWidgetManager, id)
        }
    }
}

/**
 * Android Home Screen Widget #2: Today's Engineering Tasks Summary
 */
class MongezTasksWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) {
            MongezWidgetUpdater.updateTasksWidget(context, appWidgetManager, id)
        }
    }
}

object MongezWidgetUpdater {
    fun refreshAll(context: Context) {
        val mgr = AppWidgetManager.getInstance(context)

        val pomoIds = mgr.getAppWidgetIds(
            ComponentName(context, MongezPomodoroWidgetProvider::class.java)
        )
        for (id in pomoIds) {
            updatePomodoroWidget(context, mgr, id)
        }

        val taskIds = mgr.getAppWidgetIds(
            ComponentName(context, MongezTasksWidgetProvider::class.java)
        )
        for (id in taskIds) {
            updateTasksWidget(context, mgr, id)
        }
    }

    fun updatePomodoroWidget(context: Context, mgr: AppWidgetManager, appWidgetId: Int) {
        val views = RemoteViews(context.packageName, R.layout.widget_pomodoro)
        views.setTextViewText(R.id.widget_timer_text, MongezNativeStore.getWidgetTimerText(context))
        views.setTextViewText(R.id.widget_phase_badge, MongezNativeStore.getWidgetPhase(context))
        views.setTextViewText(R.id.widget_active_task, MongezNativeStore.getWidgetActiveTask(context))

        val launch = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val pi = PendingIntent.getActivity(
            context,
            201,
            launch,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        views.setOnClickPendingIntent(R.id.widget_pomo_root, pi)
        mgr.updateAppWidget(appWidgetId, views)
    }

    fun updateTasksWidget(context: Context, mgr: AppWidgetManager, appWidgetId: Int) {
        val views = RemoteViews(context.packageName, R.layout.widget_tasks)
        val (tasks, done, total) = MongezNativeStore.getWidgetTasks(context)
        views.setTextViewText(R.id.widget_tasks_count, "$done/$total")

        val slots = intArrayOf(
            R.id.widget_task_1,
            R.id.widget_task_2,
            R.id.widget_task_3,
            R.id.widget_task_4
        )
        if (tasks.isEmpty()) {
            views.setTextViewText(slots[0], "• اضغط لفتح مهامك في مُنجِز")
            for (i in 1 until slots.size) views.setTextViewText(slots[i], "")
        } else {
            for (i in slots.indices) {
                views.setTextViewText(
                    slots[i],
                    if (i < tasks.size) "• ${tasks[i]}" else ""
                )
            }
        }

        val launch = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra("open_tab", 1)
        }
        val pi = PendingIntent.getActivity(
            context,
            202,
            launch,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        views.setOnClickPendingIntent(R.id.widget_tasks_root, pi)
        mgr.updateAppWidget(appWidgetId, views)
    }
}
