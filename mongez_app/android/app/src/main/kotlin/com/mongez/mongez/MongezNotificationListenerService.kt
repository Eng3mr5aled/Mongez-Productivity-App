package com.mongez.mongez

import android.app.Notification
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification

/**
 * Real Android NotificationListenerService:
 * 1. Captures messages from user-selected VIP WhatsApp chats into Mongez's built-in viewer
 *    (and caches Android's RemoteInput action so the user can reply without opening WhatsApp!).
 * 2. Intercepts, silences, cancels, and quarantines notifications from muted packages.
 */
class MongezNotificationListenerService : NotificationListenerService() {

    override fun onListenerConnected() {
        super.onListenerConnected()
        // Auto-discover active WhatsApp chats & groups already sitting in the notification shade!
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
        } catch (_: Exception) {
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

        // 1. Check VIP WhatsApp Chats Reader (works for WhatsApp & WhatsApp Business)
        val isWhatsApp = pkg == "com.whatsapp" || pkg == "com.whatsapp.w4b"
        if (isWhatsApp && title.isNotEmpty() && text.isNotEmpty()) {
            // Skip WhatsApp summary notifications like "5 messages from 2 chats"
            val isSummary = (sbn.notification.flags and Notification.FLAG_GROUP_SUMMARY) != 0
            if (!isSummary) {
                // Always record the chat/group title for 1-tap selection inside Mongez!
                MongezNativeStore.recordRecentWaChat(applicationContext, title)
                val cleanChat = MongezNativeStore.cleanWaChatTitle(title)
                val senderName = if (title.contains(':')) {
                    title.substringAfter(':').trim().ifEmpty { cleanChat }
                } else {
                    cleanChat
                }

                val watchedChats = MongezNativeStore.getWaVipChats(applicationContext)
                val matchedChat = watchedChats.firstOrNull { w ->
                    val clean = w.trim().lowercase()
                    clean.isNotEmpty() && (title.lowercase().contains(clean) || cleanChat.lowercase().contains(clean))
                }
                if (matchedChat != null) {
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
                    // If WhatsApp itself is muted during focus, cancel the noisy banner
                    // while still displaying the message calmly inside Mongez!
                    if (MongezNativeStore.getMutedPackages(applicationContext).contains(pkg)) {
                        try {
                            cancelNotification(sbn.key)
                        } catch (_: Exception) {
                        }
                    }
                    return
                }
            }
        }

        // 2. Standard Per-App Mute & Quarantine Engine
        val muted = MongezNativeStore.getMutedPackages(applicationContext)
        if (!muted.contains(pkg)) return

        // Check VIP keyword/contact bypass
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
        } catch (_: Exception) {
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
