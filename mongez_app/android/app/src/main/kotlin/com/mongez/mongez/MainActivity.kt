package com.mongez.mongez

import android.app.Activity
import android.app.AlarmManager
import android.app.AppOpsManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.RemoteInput
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.Ringtone
import android.media.RingtoneManager
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.Process
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.ContactsContract
import android.provider.OpenableColumns
import android.provider.Settings
import android.view.KeyEvent
import androidx.core.app.NotificationCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    companion object {
        private const val METHOD_CHANNEL = "com.mongez.app/native"
        private const val EVENT_CHANNEL = "com.mongez.app/events"
        private const val ALARM_CHANNEL_ID = "mongez_alarm_channel"
        private const val ALARM_NOTIF_ID = 4099
        private const val REQUEST_PICK_CONTACT = 9041
    }

    private val bgExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private var activeRingtone: Ringtone? = null
    private var pendingContactResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createAlarmChannel()
        handleIncomingIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIncomingIntent(intent)
    }

    override fun onDestroy() {
        stopNativeAlarm()
        bgExecutor.shutdownNow()
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    MongezNativeStore.eventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    MongezNativeStore.eventSink = null
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getDeviceStatus" -> result.success(getDeviceStatus())
                    "getInstalledApps" -> {
                        bgExecutor.execute {
                            val apps = getInstalledLaunchableApps()
                            mainHandler.post { result.success(apps) }
                        }
                    }
                    "getOrCreateMasterKey" -> {
                        result.success(getOrCreateKeystoreMasterKey())
                    }
                    "setShieldRules" -> {
                        val muted = (call.argument<List<String>>("mutedPackages") ?: emptyList()).toSet()
                        val vips = (call.argument<List<String>>("vipKeywords") ?: emptyList()).toSet()
                        val waVips = (call.argument<List<String>>("waVipChats") ?: emptyList()).toSet()
                        val waUpper = (call.argument<List<String>>("waUpperPassThroughChats") ?: emptyList()).toSet()
                        val focusActive = call.argument<Boolean>("focusActive") ?: false
                        val antiPickup = call.argument<Boolean>("antiPickupEnabled") ?: true
                        MongezNativeStore.saveRules(this, muted, vips, waVips, focusActive, antiPickup, waUpper)
                        result.success(true)
                    }
                    "setDndEnabled" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        result.success(setDndMode(enabled))
                    }
                    "updateForegroundService" -> {
                        val active = call.argument<Boolean>("active") ?: false
                        val title = call.argument<String>("title") ?: "مُنجِز"
                        val subtitle = call.argument<String>("subtitle") ?: ""
                        val endEpochMs = (call.argument<Number>("endEpochMs") ?: 0L).toLong()
                        val totalSeconds = call.argument<Int>("totalSeconds") ?: 3000
                        val elapsedSeconds = call.argument<Int>("elapsedSeconds") ?: 0
                        val isRunning = call.argument<Boolean>("isRunning") ?: true
                        updateFocusService(active, title, subtitle, endEpochMs, totalSeconds, elapsedSeconds, isRunning)
                        result.success(true)
                    }
                    "updateHomeWidgets" -> {
                        val timerText = call.argument<String>("timerText") ?: "50:00"
                        val phaseLabel = call.argument<String>("phaseLabel") ?: "READY"
                        val activeTask = call.argument<String>("activeTask") ?: ""
                        val tasks = call.argument<List<String>>("tasks") ?: emptyList()
                        val doneCount = call.argument<Int>("doneCount") ?: 0
                        val totalCount = call.argument<Int>("totalCount") ?: 0
                        val isRunning = call.argument<Boolean>("isRunning") ?: false
                        val progressPct = call.argument<Int>("progressPct") ?: 0
                        val streakDays = call.argument<Int>("streakDays") ?: 0
                        val deepMinutes = call.argument<Int>("deepMinutes") ?: 0
                        val mutedCount = call.argument<Int>("mutedCount") ?: 0
                        val latestVip = call.argument<String>("latestVip") ?: "💬 واتساب VIP · جاهز لرسائلك المهمة"
                        val weekMask = call.argument<Int>("weekMask") ?: 0
                        val nextExamTitle = call.argument<String>("nextExamTitle") ?: ""
                        val nextExamDays = call.argument<Int>("nextExamDays") ?: -1
                        val nextExamDone = call.argument<Int>("nextExamDone") ?: 0
                        val nextExamTotal = call.argument<Int>("nextExamTotal") ?: 0
                        val rainActive = call.argument<Boolean>("rainActive") ?: false
                        val dndActive = call.argument<Boolean>("dndActive") ?: false
                        val langCode = call.argument<String>("langCode") ?: "ar"
                        val endEpochMs = (call.argument<Number>("endEpochMs") ?: 0L).toLong()
                        val overtimeSeconds = call.argument<Int>("overtimeSeconds") ?: 0
                        MongezNativeStore.saveWidgetSnapshot(
                            this, timerText, phaseLabel, activeTask, tasks, doneCount, totalCount,
                            isRunning, progressPct, streakDays, deepMinutes, mutedCount, latestVip, weekMask,
                            nextExamTitle, nextExamDays, nextExamDone, nextExamTotal, rainActive, dndActive,
                            langCode, endEpochMs, overtimeSeconds
                        )
                        result.success(true)
                    }
                    "updateLiveDrop" -> {
                        val active = call.argument<Boolean>("active") ?: false
                        val style = call.argument<String>("style") ?: "bottomDome"
                        val title = call.argument<String>("title") ?: "Deep Focus"
                        val task = call.argument<String>("task") ?: ""
                        val endEpochMs = (call.argument<Number>("endEpochMs") ?: 0L).toLong()
                        val secondsLeft = call.argument<Int>("secondsLeft") ?: 3000
                        val totalSeconds = call.argument<Int>("totalSeconds") ?: 3000
                        val isRunning = call.argument<Boolean>("isRunning") ?: true
                        updateLiveDropOverlay(active, style, title, task, endEpochMs, secondsLeft, totalSeconds, isRunning)
                        result.success(true)
                    }
                    "drainPendingQuarantined" -> result.success(MongezNativeStore.drainPendingQuarantined(this))
                    "drainPendingSharedNotes" -> result.success(MongezNativeStore.drainPendingSharedNotes(this))
                    "drainPendingWaMessages" -> result.success(MongezNativeStore.drainPendingWaMessages(this))
                    "replyWhatsAppChat" -> {
                        val chatName = call.argument<String>("chatName") ?: ""
                        val message = call.argument<String>("message") ?: ""
                        result.success(sendDirectWhatsAppReply(chatName, message))
                    }
                    "pickContact" -> {
                        launchContactPicker(result)
                    }
                    "getRecentWaChats" -> {
                        result.success(MongezNativeStore.getRecentWaChats(this))
                    }
                    "openWhatsApp" -> {
                        val launch = packageManager.getLaunchIntentForPackage("com.whatsapp")
                            ?: packageManager.getLaunchIntentForPackage("com.whatsapp.w4b")
                        if (launch != null) {
                            launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            try {
                                startActivity(launch)
                                result.success(true)
                            } catch (_: Exception) {
                                result.success(false)
                            }
                        } else {
                            result.success(false)
                        }
                    }
                    "scheduleDailyAlarm" -> {
                        val id = call.argument<Int>("id") ?: 5100
                        val hour = call.argument<Int>("hour") ?: 9
                        val minute = call.argument<Int>("minute") ?: 0
                        val label = call.argument<String>("label") ?: "مُنجِز"
                        scheduleNativeDailyAlarm(id, hour, minute, label)
                        result.success(true)
                    }
                    "cancelDailyAlarm" -> {
                        val id = call.argument<Int>("id") ?: 5100
                        cancelNativeDailyAlarm(id)
                        result.success(true)
                    }
                    "dispatchMediaControl" -> {
                        val action = call.argument<String>("action") ?: "play_pause"
                        dispatchMediaKey(action)
                        result.success(true)
                    }
                    "triggerNativeAlarm" -> {
                        val useSys = call.argument<Boolean>("useSystemRingtone") ?: false
                        val vibrate = call.argument<Boolean>("vibrate") ?: true
                        val title = call.argument<String>("title") ?: "مُنجِز · انتهى الوقت!"
                        val body = call.argument<String>("body") ?: "وقت البريك أو الجلسة الجديدة!"
                        startNativeAlarm(useSys, vibrate, title, body)
                        result.success(true)
                    }
                    "stopNativeAlarm" -> {
                        stopNativeAlarm()
                        result.success(true)
                    }
                    "openPermissionSettings" -> {
                        val type = call.argument<String>("type") ?: "notification_listener"
                        openPermissionScreen(type)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Suppress("DEPRECATION")
    private fun launchContactPicker(result: MethodChannel.Result) {
        pendingContactResult?.success(null)
        pendingContactResult = result
        try {
            val intent = Intent(Intent.ACTION_PICK, ContactsContract.Contacts.CONTENT_URI)
            startActivityForResult(intent, REQUEST_PICK_CONTACT)
        } catch (_: Exception) {
            pendingContactResult?.success(null)
            pendingContactResult = null
        }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == REQUEST_PICK_CONTACT) {
            val res = pendingContactResult
            pendingContactResult = null
            if (resultCode == Activity.RESULT_OK && data?.data != null) {
                var pickedName: String? = null
                try {
                    contentResolver.query(
                        data.data!!,
                        arrayOf(ContactsContract.Contacts.DISPLAY_NAME),
                        null,
                        null,
                        null
                    )?.use { cursor ->
                        if (cursor.moveToFirst()) {
                            pickedName = cursor.getString(0)?.trim()
                        }
                    }
                } catch (_: Exception) {
                }
                res?.success(pickedName)
            } else {
                res?.success(null)
            }
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    private fun handleIncomingIntent(intent: Intent?) {
        if (intent == null) return
        if (intent.getBooleanExtra("open_vault", false)) {
            val blockedApp = intent.getStringExtra("blocked_app") ?: ""
            MongezNativeStore.emitEventNow(
                mapOf(
                    "type" to "open_deep_focus_vault",
                    "appLabel" to blockedApp
                )
            )
            intent.removeExtra("open_vault")
        }
        val widgetAction = intent.getStringExtra("widget_action")
        if (!widgetAction.isNullOrEmpty()) {
            MongezNativeStore.emitEventNow(
                mapOf(
                    "type" to "notif_timer_action",
                    "action" to widgetAction
                )
            )
            intent.removeExtra("widget_action")
        }
        handleIncomingShareIntent(intent)
    }

    private fun sendDirectWhatsAppReply(chatName: String, message: String): Boolean {
        val pair = MongezNativeStore.waReplyActions[chatName.lowercase()] ?: return false
        val (action, remoteInput) = pair
        return try {
            val fillIntent = Intent()
            val bundle = Bundle().apply {
                putCharSequence(remoteInput.resultKey, message)
            }
            RemoteInput.addResultsToIntent(arrayOf(remoteInput), fillIntent, bundle)
            action.actionIntent.send(this, 0, fillIntent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun scheduleNativeDailyAlarm(id: Int, hour: Int, minute: Int, label: String) {
        MongezAlarmScheduler.scheduleNext(this, id, hour, minute, label, persist = true)
    }

    private fun cancelNativeDailyAlarm(id: Int) {
        MongezAlarmScheduler.cancel(this, id)
    }

    private fun createAlarmChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val ch = NotificationChannel(
                ALARM_CHANNEL_ID,
                "Mongez Pomodoro Alarm",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Alarms when Pomodoro focus or break finishes"
                enableVibration(true)
            }
            nm.createNotificationChannel(ch)
        }
    }

    private fun getOrCreateKeystoreMasterKey(): String? {
        return try {
            val prefs = applicationContext.getSharedPreferences("mongez_keystore_dek", Context.MODE_PRIVATE)
            val alias = "mongez_sql_dek_wrap_v1"
            val ks = java.security.KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
            if (!ks.containsAlias(alias)) {
                val gen = javax.crypto.KeyGenerator.getInstance(
                    android.security.keystore.KeyProperties.KEY_ALGORITHM_AES,
                    "AndroidKeyStore"
                )
                gen.init(
                    android.security.keystore.KeyGenParameterSpec.Builder(
                        alias,
                        android.security.keystore.KeyProperties.PURPOSE_ENCRYPT or
                            android.security.keystore.KeyProperties.PURPOSE_DECRYPT
                    )
                        .setBlockModes(android.security.keystore.KeyProperties.BLOCK_MODE_GCM)
                        .setEncryptionPaddings(android.security.keystore.KeyProperties.ENCRYPTION_PADDING_NONE)
                        .setKeySize(256)
                        .build()
                )
                gen.generateKey()
            }
            val wrapKey = ks.getKey(alias, null) as javax.crypto.SecretKey
            val existingIv = prefs.getString("dek_iv", null)
            val existingCt = prefs.getString("dek_ct", null)
            if (existingIv != null && existingCt != null) {
                val iv = android.util.Base64.decode(existingIv, android.util.Base64.URL_SAFE or android.util.Base64.NO_WRAP)
                val ct = android.util.Base64.decode(existingCt, android.util.Base64.URL_SAFE or android.util.Base64.NO_WRAP)
                val cipher = javax.crypto.Cipher.getInstance("AES/GCM/NoPadding")
                cipher.init(javax.crypto.Cipher.DECRYPT_MODE, wrapKey, javax.crypto.spec.GCMParameterSpec(128, iv))
                val dek = cipher.doFinal(ct)
                android.util.Base64.encodeToString(dek, android.util.Base64.URL_SAFE or android.util.Base64.NO_WRAP)
            } else {
                val dek = ByteArray(32).also { java.security.SecureRandom().nextBytes(it) }
                val cipher = javax.crypto.Cipher.getInstance("AES/GCM/NoPadding")
                cipher.init(javax.crypto.Cipher.ENCRYPT_MODE, wrapKey)
                val ct = cipher.doFinal(dek)
                val iv = cipher.iv
                prefs.edit()
                    .putString("dek_iv", android.util.Base64.encodeToString(iv, android.util.Base64.URL_SAFE or android.util.Base64.NO_WRAP))
                    .putString("dek_ct", android.util.Base64.encodeToString(ct, android.util.Base64.URL_SAFE or android.util.Base64.NO_WRAP))
                    .apply()
                android.util.Base64.encodeToString(dek, android.util.Base64.URL_SAFE or android.util.Base64.NO_WRAP)
            }
        } catch (e: Exception) {
            android.util.Log.w("MongezKeystore", "Master key error: ${e.message}")
            null
        }
    }

    private fun startNativeAlarm(useSystemRingtone: Boolean, vibrate: Boolean, title: String, body: String) {
        MongezAlarmPlayer.start(
            context = applicationContext,
            useSystemRingtone = useSystemRingtone,
            vibrate = vibrate,
            title = title,
            body = body,
            autoStopMs = 20_000L
        )
    }

    private fun stopNativeAlarm() {
        MongezAlarmPlayer.stop(applicationContext)
    }

    private fun getDeviceStatus(): Map<String, Any> {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val dndAccess = nm.isNotificationPolicyAccessGranted
        val isDndActive = dndAccess &&
            nm.currentInterruptionFilter != NotificationManager.INTERRUPTION_FILTER_ALL

        val batteryIntent = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        val level = batteryIntent?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
        val scale = batteryIntent?.getIntExtra(BatteryManager.EXTRA_SCALE, 100) ?: 100
        val pct = if (level >= 0 && scale > 0) (level * 100) / scale else -1
        val status = batteryIntent?.getIntExtra(BatteryManager.EXTRA_STATUS, -1) ?: -1
        val charging = status == BatteryManager.BATTERY_STATUS_CHARGING ||
            status == BatteryManager.BATTERY_STATUS_FULL

        val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val exactAlarm = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            am.canScheduleExactAlarms()
        } else {
            true
        }
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        val batteryUnrestricted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            pm.isIgnoringBatteryOptimizations(packageName)
        } else {
            true
        }

        return mapOf(
            "notificationListener" to isNotificationListenerEnabled(),
            "dndAccess" to dndAccess,
            "usageStats" to isUsageStatsGranted(),
            "overlay" to Settings.canDrawOverlays(this),
            "exactAlarm" to exactAlarm,
            "batteryUnrestricted" to batteryUnrestricted,
            "batteryLevel" to pct,
            "isCharging" to charging,
            "isDndActive" to isDndActive
        )
    }

    private fun isNotificationListenerEnabled(): Boolean {
        val enabled = Settings.Secure.getString(contentResolver, "enabled_notification_listeners")
            ?: return false
        val expected = ComponentName(this, MongezNotificationListenerService::class.java).flattenToString()
        return enabled.contains(expected) || enabled.contains(packageName)
    }

    private fun isUsageStatsGranted(): Boolean {
        val appOps = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            appOps.unsafeCheckOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), packageName)
        } else {
            @Suppress("DEPRECATION")
            appOps.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), packageName)
        }
        return mode == AppOpsManager.MODE_ALLOWED
    }

    private fun getInstalledLaunchableApps(): List<Map<String, String>> {
        val pm = packageManager
        val intent = Intent(Intent.ACTION_MAIN, null).apply {
            addCategory(Intent.CATEGORY_LAUNCHER)
        }
        val resolved = pm.queryIntentActivities(intent, 0)
        val seen = HashSet<String>()
        val list = mutableListOf<Map<String, String>>()

        for (ri in resolved) {
            val pkg = ri.activityInfo?.packageName ?: continue
            if (pkg == packageName || !seen.add(pkg)) continue
            val label = ri.loadLabel(pm)?.toString()?.trim().takeIf { !it.isNullOrEmpty() } ?: pkg
            list.add(
                mapOf(
                    "packageName" to pkg,
                    "appLabel" to label,
                    "category" to classifyPackage(pkg)
                )
            )
        }
        return list.sortedBy { it["appLabel"]?.lowercase() }
    }

    private fun classifyPackage(pkg: String): String {
        val low = pkg.lowercase()
        return when {
            listOf("whatsapp", "telegram", "messenger", "orca", "discord", "viber").any { low.contains(it) } -> "Chat"
            listOf("instagram", "facebook", "tiktok", "musically", "snapchat", "twitter", "reddit", "youtube").any { low.contains(it) } -> "Social"
            listOf("gmail", "outlook", "calendar", "notes", "office", "notion", "github").any { low.contains(it) } -> "Work"
            else -> "App"
        }
    }

    private fun setDndMode(enabled: Boolean): Boolean {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (!nm.isNotificationPolicyAccessGranted) return false
        return try {
            nm.setInterruptionFilter(
                if (enabled) NotificationManager.INTERRUPTION_FILTER_PRIORITY
                else NotificationManager.INTERRUPTION_FILTER_ALL
            )
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun updateFocusService(
        active: Boolean,
        title: String,
        subtitle: String,
        endEpochMs: Long,
        totalSeconds: Int,
        elapsedSeconds: Int,
        isRunning: Boolean
    ) {
        val svcIntent = Intent(this, MongezFocusForegroundService::class.java).apply {
            putExtra(MongezFocusForegroundService.EXTRA_TITLE, title)
            putExtra(MongezFocusForegroundService.EXTRA_SUBTITLE, subtitle)
            putExtra(MongezFocusForegroundService.EXTRA_END_EPOCH_MS, endEpochMs)
            putExtra(MongezFocusForegroundService.EXTRA_TOTAL_SECONDS, totalSeconds)
            putExtra(MongezFocusForegroundService.EXTRA_ELAPSED_SECONDS, elapsedSeconds)
            putExtra(MongezFocusForegroundService.EXTRA_IS_RUNNING, isRunning)
        }
        try {
            if (active) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    startForegroundService(svcIntent)
                } else {
                    startService(svcIntent)
                }
            } else {
                stopService(svcIntent)
            }
        } catch (_: Exception) {
        }
    }

    private fun updateLiveDropOverlay(
        active: Boolean,
        style: String,
        title: String,
        task: String,
        endEpochMs: Long,
        secondsLeft: Int,
        totalSeconds: Int,
        isRunning: Boolean
    ) {
        val intent = Intent(this, MongezLiveDropOverlayService::class.java).apply {
            putExtra(MongezLiveDropOverlayService.EXTRA_ACTIVE, active)
            putExtra(MongezLiveDropOverlayService.EXTRA_STYLE, style)
            putExtra(MongezLiveDropOverlayService.EXTRA_TITLE, title)
            putExtra(MongezLiveDropOverlayService.EXTRA_TASK, task)
            putExtra(MongezLiveDropOverlayService.EXTRA_END_EPOCH_MS, endEpochMs)
            putExtra(MongezLiveDropOverlayService.EXTRA_SECONDS_LEFT, secondsLeft)
            putExtra(MongezLiveDropOverlayService.EXTRA_TOTAL_SECONDS, totalSeconds)
            putExtra(MongezLiveDropOverlayService.EXTRA_IS_RUNNING, isRunning)
        }
        try {
            if (active && Settings.canDrawOverlays(this)) {
                startService(intent)
            } else {
                stopService(intent)
            }
        } catch (_: Exception) {
        }
    }

    private fun dispatchMediaKey(action: String) {
        val audio = getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return
        val keyCode = when (action) {
            "play" -> KeyEvent.KEYCODE_MEDIA_PLAY
            "pause" -> KeyEvent.KEYCODE_MEDIA_PAUSE
            else -> KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE
        }
        audio.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_DOWN, keyCode))
        audio.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_UP, keyCode))
    }

    private fun openPermissionScreen(type: String) {
        val intent = when (type) {
            "notification_listener" -> Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
            "dnd" -> Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
            "usage_stats" -> Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)
            "overlay" -> Intent(
                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                Uri.parse("package:$packageName")
            )
            "exact_alarm" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:$packageName"))
            } else {
                Intent(Settings.ACTION_SETTINGS)
            }
            "battery" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:$packageName"))
            } else {
                Intent(Settings.ACTION_SETTINGS)
            }
            else -> Intent(Settings.ACTION_SETTINGS)
        }
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        try {
            startActivity(intent)
        } catch (_: Exception) {
            if (type == "battery" && Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                try {
                    startActivity(
                        Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    )
                } catch (_: Exception) {
                }
            }
        }
    }

    private fun handleIncomingShareIntent(intent: Intent?) {
        if (intent == null || intent.action != Intent.ACTION_SEND) return
        val type = intent.type ?: return

        if (type == "text/plain") {
            val sharedText = intent.getStringExtra(Intent.EXTRA_TEXT) ?: return
            val subject = intent.getStringExtra(Intent.EXTRA_SUBJECT) ?: "Samsung Note"
            MongezNativeStore.emitOrQueueSharedNote(
                this,
                mapOf(
                    "type" to "shared_note",
                    "title" to subject,
                    "text" to sharedText,
                    "filePath" to ""
                )
            )
            return
        }

        val streamUri: Uri? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(Intent.EXTRA_STREAM)
        }
        if (streamUri == null) return

        bgExecutor.execute {
            try {
                val fileName = resolveFileName(streamUri)
                    ?: if (type.contains("pdf")) "samsung_note_${System.currentTimeMillis()}.pdf"
                    else "samsung_note_${System.currentTimeMillis()}.png"
                val outDir = File(filesDir, "incoming_samsung_notes").apply { mkdirs() }
                val outFile = File(outDir, "${System.currentTimeMillis()}_$fileName")
                contentResolver.openInputStream(streamUri)?.use { input ->
                    FileOutputStream(outFile).use { output ->
                        input.copyTo(output)
                    }
                }
                MongezNativeStore.emitOrQueueSharedNote(
                    this,
                    mapOf(
                        "type" to "shared_note",
                        "title" to fileName,
                        "text" to "",
                        "filePath" to outFile.absolutePath
                    )
                )
            } catch (_: Exception) {
            }
        }
    }

    private fun resolveFileName(uri: Uri): String? {
        return try {
            contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (idx >= 0 && cursor.moveToFirst()) cursor.getString(idx) else null
            }
        } catch (_: Exception) {
            null
        }
    }
}
