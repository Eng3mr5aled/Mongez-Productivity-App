package com.mongez.mongez

import android.app.Notification
import android.app.RemoteInput
import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel
import org.json.JSONArray
import org.json.JSONObject
import java.util.concurrent.ConcurrentHashMap

/**
 * Shared persistent rule store, Home Screen Widget state store,
 * VIP WhatsApp reply cache, and live event dispatcher.
 */
object MongezNativeStore {
    private const val PREFS_NAME = "mongez_shield_prefs"
    private const val KEY_MUTED_PACKAGES = "muted_packages"
    private const val KEY_VIP_KEYWORDS = "vip_keywords"
    private const val KEY_WA_VIP_CHATS = "wa_vip_chats"
    private const val KEY_WA_UPPER_PASSTHROUGH = "wa_upper_passthrough"
    private const val KEY_FOCUS_ACTIVE = "focus_active"
    private const val KEY_ANTI_PICKUP = "anti_pickup"
    private const val KEY_PENDING_QUARANTINE = "pending_quarantine_json"
    private const val KEY_PENDING_SHARED_NOTES = "pending_shared_notes_json"
    private const val KEY_PENDING_WA_MESSAGES = "pending_wa_messages_json"

    // Home Screen Widget state keys
    private const val KEY_W_TIMER_TEXT = "w_timer_text"
    private const val KEY_W_PHASE = "w_phase"
    private const val KEY_W_TASK = "w_task"
    private const val KEY_W_TASKS_JSON = "w_tasks_json"
    private const val KEY_W_TASKS_DONE = "w_tasks_done"
    private const val KEY_W_TASKS_TOTAL = "w_tasks_total"
    private const val KEY_W_IS_RUNNING = "w_is_running"
    private const val KEY_W_PROGRESS_PCT = "w_progress_pct"
    private const val KEY_W_STREAK_DAYS = "w_streak_days"
    private const val KEY_W_DEEP_MINS = "w_deep_mins"
    private const val KEY_W_MUTED_COUNT = "w_muted_count"
    private const val KEY_W_LATEST_VIP = "w_latest_vip"
    private const val KEY_W_WEEK_MASK = "w_week_mask"
    private const val KEY_W_EXAM_TITLE = "w_exam_title"
    private const val KEY_W_EXAM_DAYS = "w_exam_days"
    private const val KEY_W_EXAM_DONE = "w_exam_done"
    private const val KEY_W_EXAM_TOTAL = "w_exam_total"
    private const val KEY_W_RAIN_ACTIVE = "w_rain_active"
    private const val KEY_W_DND_ACTIVE = "w_dnd_active"
    private const val KEY_W_LANG_CODE = "w_lang_code"
    private const val KEY_W_END_EPOCH_MS = "w_end_epoch_ms"
    private const val KEY_W_OVERTIME_SECS = "w_overtime_secs"
    private const val KEY_SAVED_ALARMS = "saved_daily_alarms_json"
    private const val KEY_RECENT_WA_CHATS = "recent_wa_chats_json"

    data class SavedAlarm(val id: Int, val hour: Int, val minute: Int, val label: String)

    private val mainHandler = Handler(Looper.getMainLooper())

    @Volatile
    var eventSink: EventChannel.EventSink? = null

    /** Caches Android Notification RemoteInput reply actions per WhatsApp chat title (lowercase). */
    val waReplyActions = ConcurrentHashMap<String, Pair<Notification.Action, RemoteInput>>()

    private fun prefs(context: Context) =
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    fun saveRules(
        context: Context,
        mutedPackages: Set<String>,
        vipKeywords: Set<String>,
        waVipChats: Set<String>,
        focusActive: Boolean,
        antiPickupEnabled: Boolean,
        waUpperPassThroughChats: Set<String> = emptySet()
    ) {
        prefs(context).edit()
            .putStringSet(KEY_MUTED_PACKAGES, mutedPackages)
            .putStringSet(KEY_VIP_KEYWORDS, vipKeywords)
            .putStringSet(KEY_WA_VIP_CHATS, waVipChats)
            .putStringSet(KEY_WA_UPPER_PASSTHROUGH, waUpperPassThroughChats)
            .putBoolean(KEY_FOCUS_ACTIVE, focusActive)
            .putBoolean(KEY_ANTI_PICKUP, antiPickupEnabled)
            .apply()
    }

    fun getWaUpperPassThroughChats(context: Context): Set<String> =
        prefs(context).getStringSet(KEY_WA_UPPER_PASSTHROUGH, emptySet()) ?: emptySet()

    fun getMutedPackages(context: Context): Set<String> =
        prefs(context).getStringSet(KEY_MUTED_PACKAGES, emptySet()) ?: emptySet()

    fun getVipKeywords(context: Context): Set<String> =
        prefs(context).getStringSet(KEY_VIP_KEYWORDS, emptySet()) ?: emptySet()

    fun getWaVipChats(context: Context): Set<String> =
        prefs(context).getStringSet(KEY_WA_VIP_CHATS, emptySet()) ?: emptySet()

    fun isFocusActive(context: Context): Boolean =
        prefs(context).getBoolean(KEY_FOCUS_ACTIVE, false)

    fun isAntiPickupEnabled(context: Context): Boolean =
        prefs(context).getBoolean(KEY_ANTI_PICKUP, true)

    fun saveWidgetSnapshot(
        context: Context,
        timerText: String,
        phaseLabel: String,
        activeTask: String,
        tasks: List<String>,
        doneCount: Int,
        totalCount: Int,
        isRunning: Boolean = false,
        progressPct: Int = 0,
        streakDays: Int = 0,
        deepMinutes: Int = 0,
        mutedCount: Int = 0,
        latestVip: String = "💬 واتساب VIP · جاهز لرسائلك المهمة",
        weekMask: Int = 0,
        nextExamTitle: String = "",
        nextExamDays: Int = -1,
        nextExamDone: Int = 0,
        nextExamTotal: Int = 0,
        rainActive: Boolean = false,
        dndActive: Boolean = false,
        langCode: String = "ar",
        endEpochMs: Long = 0L,
        overtimeSeconds: Int = 0
    ) {
        val arr = JSONArray()
        for (t in tasks.take(4)) arr.put(t)
        prefs(context).edit()
            .putString(KEY_W_TIMER_TEXT, timerText)
            .putString(KEY_W_PHASE, phaseLabel)
            .putString(KEY_W_TASK, activeTask)
            .putString(KEY_W_TASKS_JSON, arr.toString())
            .putInt(KEY_W_TASKS_DONE, doneCount)
            .putInt(KEY_W_TASKS_TOTAL, totalCount)
            .putBoolean(KEY_W_IS_RUNNING, isRunning)
            .putInt(KEY_W_PROGRESS_PCT, progressPct.coerceIn(0, 100))
            .putInt(KEY_W_STREAK_DAYS, streakDays)
            .putInt(KEY_W_DEEP_MINS, deepMinutes)
            .putInt(KEY_W_MUTED_COUNT, mutedCount)
            .putString(KEY_W_LATEST_VIP, latestVip)
            .putInt(KEY_W_WEEK_MASK, weekMask)
            .putString(KEY_W_EXAM_TITLE, nextExamTitle)
            .putInt(KEY_W_EXAM_DAYS, nextExamDays)
            .putInt(KEY_W_EXAM_DONE, nextExamDone)
            .putInt(KEY_W_EXAM_TOTAL, nextExamTotal)
            .putBoolean(KEY_W_RAIN_ACTIVE, rainActive)
            .putBoolean(KEY_W_DND_ACTIVE, dndActive)
            .putString(KEY_W_LANG_CODE, langCode)
            .putLong(KEY_W_END_EPOCH_MS, endEpochMs)
            .putInt(KEY_W_OVERTIME_SECS, overtimeSeconds)
            .apply()
        MongezWidgetUpdater.refreshAll(context)
    }

    fun getWidgetLang(context: Context): String =
        prefs(context).getString(KEY_W_LANG_CODE, "ar") ?: "ar"

    fun getWidgetEndEpochMs(context: Context): Long =
        prefs(context).getLong(KEY_W_END_EPOCH_MS, 0L)

    fun getWidgetOvertimeSecs(context: Context): Int =
        prefs(context).getInt(KEY_W_OVERTIME_SECS, 0)

    fun getWidgetExamTitle(context: Context): String =
        prefs(context).getString(KEY_W_EXAM_TITLE, "") ?: ""

    fun getWidgetExamDays(context: Context): Int =
        prefs(context).getInt(KEY_W_EXAM_DAYS, -1)

    fun getWidgetExamDone(context: Context): Int =
        prefs(context).getInt(KEY_W_EXAM_DONE, 0)

    fun getWidgetExamTotal(context: Context): Int =
        prefs(context).getInt(KEY_W_EXAM_TOTAL, 0)

    fun getWidgetRainActive(context: Context): Boolean =
        prefs(context).getBoolean(KEY_W_RAIN_ACTIVE, false)

    fun getWidgetDndActive(context: Context): Boolean =
        prefs(context).getBoolean(KEY_W_DND_ACTIVE, false)

    fun getWidgetIsRunning(context: Context): Boolean =
        prefs(context).getBoolean(KEY_W_IS_RUNNING, false)

    fun getWidgetProgressPct(context: Context): Int =
        prefs(context).getInt(KEY_W_PROGRESS_PCT, 0)

    fun getWidgetStreakDays(context: Context): Int =
        prefs(context).getInt(KEY_W_STREAK_DAYS, 0)

    fun getWidgetDeepMinutes(context: Context): Int =
        prefs(context).getInt(KEY_W_DEEP_MINS, 0)

    fun getWidgetMutedCount(context: Context): Int =
        prefs(context).getInt(KEY_W_MUTED_COUNT, 0)

    fun getWidgetLatestVip(context: Context): String =
        prefs(context).getString(KEY_W_LATEST_VIP, "💬 واتساب VIP · جاهز لرسائلك المهمة")
            ?: "💬 واتساب VIP · جاهز لرسائلك المهمة"

    fun getWidgetWeekMask(context: Context): Int =
        prefs(context).getInt(KEY_W_WEEK_MASK, 0)

    /** Normalizes WhatsApp notification titles like "CSE Group (3 messages)" or "CSE Group: Ahmed" to clean chat name. */
    fun cleanWaChatTitle(raw: String): String {
        var t = raw.trim()
        // Strip trailing message count like " (3 messages)" or " (٣ رسائل)"
        t = t.replace(Regex("\\s*\\(\\d+[^)]*\\)\\s*$"), "").trim()
        // Strip group sender suffix "Group Name: Sender"
        val colonIdx = t.indexOf(':')
        if (colonIdx > 1) {
            t = t.substring(0, colonIdx).trim()
        }
        return t
    }

    @Synchronized
    fun recordRecentWaChat(context: Context, rawTitle: String) {
        val clean = cleanWaChatTitle(rawTitle)
        if (clean.isEmpty() || clean.equals("WhatsApp", ignoreCase = true)) return
        val existing = getRecentWaChats(context).filterNot { it.equals(clean, ignoreCase = true) }
        val updated = (listOf(clean) + existing).take(40)
        val arr = JSONArray()
        for (name in updated) arr.put(name)
        prefs(context).edit().putString(KEY_RECENT_WA_CHATS, arr.toString()).apply()
    }

    fun getRecentWaChats(context: Context): List<String> {
        val out = mutableListOf<String>()
        try {
            val arr = JSONArray(prefs(context).getString(KEY_RECENT_WA_CHATS, "[]"))
            for (i in 0 until arr.length()) {
                val s = arr.optString(i, "").trim()
                if (s.isNotEmpty()) out.add(s)
            }
        } catch (_: Exception) {
        }
        return out
    }

    fun getWidgetTimerText(context: Context): String =
        prefs(context).getString(KEY_W_TIMER_TEXT, "50:00") ?: "50:00"

    fun getWidgetPhase(context: Context): String =
        prefs(context).getString(KEY_W_PHASE, "READY") ?: "READY"

    fun getWidgetActiveTask(context: Context): String =
        prefs(context).getString(KEY_W_TASK, "اضغط لبدء جلسة التركيز") ?: "اضغط لبدء جلسة التركيز"

    fun getWidgetTasks(context: Context): Triple<List<String>, Int, Int> {
        val p = prefs(context)
        val done = p.getInt(KEY_W_TASKS_DONE, 0)
        val total = p.getInt(KEY_W_TASKS_TOTAL, 0)
        val out = mutableListOf<String>()
        try {
            val arr = JSONArray(p.getString(KEY_W_TASKS_JSON, "[]"))
            for (i in 0 until arr.length()) out.add(arr.getString(i))
        } catch (_: Exception) {
        }
        return Triple(out, done, total)
    }

    @Synchronized
    fun saveScheduledAlarm(context: Context, id: Int, hour: Int, minute: Int, label: String) {
        val current = getSavedAlarms(context).filter { it.id != id } + SavedAlarm(id, hour, minute, label)
        val arr = JSONArray()
        for (a in current) {
            arr.put(JSONObject().apply {
                put("id", a.id)
                put("hour", a.hour)
                put("minute", a.minute)
                put("label", a.label)
            })
        }
        prefs(context).edit().putString(KEY_SAVED_ALARMS, arr.toString()).apply()
    }

    @Synchronized
    fun removeScheduledAlarm(context: Context, id: Int) {
        val current = getSavedAlarms(context).filter { it.id != id }
        val arr = JSONArray()
        for (a in current) {
            arr.put(JSONObject().apply {
                put("id", a.id)
                put("hour", a.hour)
                put("minute", a.minute)
                put("label", a.label)
            })
        }
        prefs(context).edit().putString(KEY_SAVED_ALARMS, arr.toString()).apply()
    }

    fun getSavedAlarms(context: Context): List<SavedAlarm> {
        val out = mutableListOf<SavedAlarm>()
        try {
            val arr = JSONArray(prefs(context).getString(KEY_SAVED_ALARMS, "[]"))
            for (i in 0 until arr.length()) {
                val o = arr.getJSONObject(i)
                out.add(
                    SavedAlarm(
                        id = o.getInt("id"),
                        hour = o.getInt("hour"),
                        minute = o.getInt("minute"),
                        label = o.optString("label", "مُنجِز")
                    )
                )
            }
        } catch (_: Exception) {
        }
        return out
    }

    fun emitOrQueueQuarantined(context: Context, payload: Map<String, Any>) {
        emitOrQueue(context, KEY_PENDING_QUARANTINE, payload)
    }

    fun emitOrQueueSharedNote(context: Context, payload: Map<String, Any>) {
        emitOrQueue(context, KEY_PENDING_SHARED_NOTES, payload)
    }

    fun emitOrQueueWaMessage(context: Context, payload: Map<String, Any>) {
        emitOrQueue(context, KEY_PENDING_WA_MESSAGES, payload)
    }

    fun emitEventNow(payload: Map<String, Any>) {
        val sink = eventSink ?: return
        mainHandler.post {
            try {
                sink.success(payload)
            } catch (_: Exception) {
            }
        }
    }

    fun emitBlockedAppOpened(appLabel: String) {
        emitEventNow(
            mapOf(
                "type" to "blocked_app_opened",
                "appLabel" to appLabel
            )
        )
    }

    fun drainPendingQuarantined(context: Context): List<Map<String, Any>> =
        drainQueue(context, KEY_PENDING_QUARANTINE)

    fun drainPendingSharedNotes(context: Context): List<Map<String, Any>> =
        drainQueue(context, KEY_PENDING_SHARED_NOTES)

    fun drainPendingWaMessages(context: Context): List<Map<String, Any>> =
        drainQueue(context, KEY_PENDING_WA_MESSAGES)

    private fun emitOrQueue(context: Context, queueKey: String, payload: Map<String, Any>) {
        val sink = eventSink
        if (sink != null) {
            mainHandler.post {
                try {
                    sink.success(payload)
                } catch (_: Exception) {
                    appendToQueue(context, queueKey, payload)
                }
            }
        } else {
            appendToQueue(context, queueKey, payload)
        }
    }

    @Synchronized
    private fun appendToQueue(context: Context, key: String, payload: Map<String, Any>) {
        val p = prefs(context)
        val arr = try {
            JSONArray(p.getString(key, "[]"))
        } catch (_: Exception) {
            JSONArray()
        }
        val obj = JSONObject()
        for ((k, v) in payload) obj.put(k, v)
        arr.put(obj)
        val trimmed = JSONArray()
        val start = maxOf(0, arr.length() - 150)
        for (i in start until arr.length()) trimmed.put(arr.get(i))
        p.edit().putString(key, trimmed.toString()).apply()
    }

    @Synchronized
    private fun drainQueue(context: Context, key: String): List<Map<String, Any>> {
        val p = prefs(context)
        val raw = p.getString(key, "[]") ?: "[]"
        p.edit().putString(key, "[]").apply()
        val out = mutableListOf<Map<String, Any>>()
        try {
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) {
                val obj = arr.getJSONObject(i)
                val map = mutableMapOf<String, Any>()
                val keys = obj.keys()
                while (keys.hasNext()) {
                    val k = keys.next()
                    map[k] = obj.get(k)
                }
                out.add(map)
            }
        } catch (_: Exception) {
        }
        return out
    }
}
