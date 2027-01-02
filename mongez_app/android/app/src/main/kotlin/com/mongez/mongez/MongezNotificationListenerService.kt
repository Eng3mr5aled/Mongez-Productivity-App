package com.mongez.mongez

import android.app.Notification
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.util.Log

/**
 * Real Android NotificationListenerService (v6.0):
 * 1. Captures messages from VIP WhatsApp chats & groups into Mongez's viewer + caches RemoteInput.
 * 2. Honors per-chat/group `waUpperPassThroughChats` independently (Mitigation D10):
 *    - Allowed chats/groups stay natively visible in Samsung's upper notification shade!
 *    - Never cancels WhatsApp FLAG_GROUP_SUMMARY while any pass-through chat/group is active.
 *    - Uses normalized exact / word-boundary matching to prevent false-positive substring matches.
 * 3. Intercepts, silences, and quarantines notifications from muted packages.
 */
class MongezNotificationListenerService : NotificationListenerService() {

    companion object {
        private const val TAG = "MongezNotifListener"

        fun matchesChatName(rawTitle: String, cleanChat: String, rule: String): Boolean {
            val target = rule.trim().lowercase()
            if (target.isEmpty()) return false
            val normClean = cleanChat.trim().lowercase()
            val normRaw = rawTitle.trim().lowercase()
            if (normClean == target || normRaw == target) return true
            // Word-boundary match so "Ali" never accidentally matches "Khalid"
            val escaped = Regex.escape(target)
            val pattern = Regex("(^|[\\s:()\\-·])$escaped($|[\\s:()\\-·])")
            return pattern.containsMatchIn(normClean) || pattern.containsMatchIn(normRaw)
        }
    }

    override fun onListenerConnected() {
        super.onListenerConnected()
        try {
            activeNotifications?.forEach { sbn ->
                val pkg = sbn?.packageName ?: return@forEach
                if (pkg == "com.whatsapp" || pkg == "com.whatsapp.w4b") {
                    val isSummary = (sbn.notification.flags and Notification.FLAG_GROUP_SUMMARY) != 0
                    val title = sbn.notification?.extras?.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim().orEmpty()
                    if (!isSummary && title.isNotEmpty()) {
                        MongezNativeStore.recordRecentWaChat(applicationContext, title)
                    }
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "onListenerConnected scan failed: ${e.message}")
        }
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null) return
        val pkg = sbn.packageName ?: return

        if (pkg == applicationContext.packageName || pkg == "android" || pkg == "com.android.systemui") {
            return
        }
        if (!sbn.isClearable) return

        val extras = sbn.notification?.extras
        val title = extras?.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim().orEmpty()
        val text = extras?.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString()?.trim()
            ?: extras?.getCharSequence(Notification.EXTRA_TEXT)?.toString()?.trim().orEmpty()

        val isWhatsApp = pkg == "com.whatsapp" || pkg == "com.whatsapp.w4b"
        val passThroughChats = MongezNativeStore.getWaUpperPassThroughChats(applicationContext)

        if (isWhatsApp) {
            val isSummary = (sbn.notification.flags and Notification.FLAG_GROUP_SUMMARY) != 0
            // Mitigation D10: Never cancel WhatsApp's group summary when any upper pass-through rule exists!
            if (isSummary) {
                if (passThroughChats.isNotEmpty()) return
            } else if (title.isNotEmpty() && text.isNotEmpty()) {
                MongezNativeStore.recordRecentWaChat(applicationContext, title)
                val cleanChat = MongezNativeStore.cleanWaChatTitle(title)
                val senderName = if (title.contains(':')) {
                    title.substringAfter(':').trim().ifEmpty { cleanChat }
                } else {
                    cleanChat
                }

                val watchedChats = MongezNativeStore.getWaVipChats(applicationContext)
                val isUpperAllowed = passThroughChats.any { matchesChatName(title, cleanChat, it) }
                val isWatchedVip = watchedChats.any { matchesChatName(title, cleanChat, it) }

                if (isUpperAllowed || isWatchedVip) {
                    var canReply = false
                    sbn.notification?.actions?.forEach { action ->
                        val remoteInput = action.remoteInputs?.firstOrNull()
                        if (remoteInput != null) {
                            MongezNativeStore.waReplyActions[cleanChat.lowercase()] = Pair(action, remoteInput)
                            MongezNativeStore.waReplyActions[title.lowercase()] = Pair(action, remoteInput)
                            canReply = true
                        }
                    }

                    val waPayload = mapOf<String, Any>(
                        "type" to "wa_vip_message",
                        "id" to "wa_${sbn.postTime}_${title.hashCode()}_${text.hashCode()}",
                        "chatName" to cleanChat,
                        "sender" to senderName,
                        "body" to text.take(400),
                        "canReply" to canReply,
                        "receivedAt" to sbn.postTime
                    )
                    MongezNativeStore.emitOrQueueWaMessage(applicationContext, waPayload)

                    // Only cancel the upper banner if user did NOT enable Upper Shade Pass-Through!
                    if (!isUpperAllowed && MongezNativeStore.getMutedPackages(applicationContext).contains(pkg)) {
                        try {
                            cancelNotification(sbn.key)
                        } catch (e: Exception) {
                            Log.w(TAG, "cancelNotification failed: ${e.message}")
                        }
                    }
                    return
                }
            }
        }

        // 2. Standard Per-App Mute & Quarantine Engine
        val muted = MongezNativeStore.getMutedPackages(applicationContext)
        if (!muted.contains(pkg)) return

        val combined = "$title $text".lowercase()
        val vipKeywords = MongezNativeStore.getVipKeywords(applicationContext)
        for (kw in vipKeywords) {
            val clean = kw.trim().lowercase()
            if (clean.isNotEmpty() && combined.contains(clean)) {
                return
            }
        }

        val appLabel = try {
            val info = packageManager.getApplicationInfo(pkg, 0)
            packageManager.getApplicationLabel(info).toString()
        } catch (_: Exception) {
            pkg
        }

        try {
            cancelNotification(sbn.key)
        } catch (e: Exception) {
            Log.w(TAG, "cancelNotification failed: ${e.message}")
        }

        val payload = mapOf<String, Any>(
            "type" to "quarantined",
            "id" to "q_${sbn.postTime}_${pkg.hashCode()}",
            "packageName" to pkg,
            "appLabel" to appLabel,
            "sender" to title,
            "bodyPreview" to text.take(220),
            "receivedAt" to sbn.postTime
        )
        MongezNativeStore.emitOrQueueQuarantined(applicationContext, payload)
    }
}
