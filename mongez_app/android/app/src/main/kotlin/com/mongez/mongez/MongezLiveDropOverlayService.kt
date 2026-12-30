package com.mongez.mongez

import android.app.Service
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.Settings
import android.util.TypedValue
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.view.animation.OvershootInterpolator
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import kotlin.math.abs

/**
 * Samsung Screen "Liquid Live Drop" Floating Timer Capsule (AirDrop / Dynamic Island style).
 * Appears automatically over ANY app when Pomodoro is running, supports 3 user-selectable shapes:
 * - "liquidDroplet" (Pin 2 refractive translucent glass with iridescent cyan/violet rim)
 * - "auraPill" (Pin 1 deep obsidian violet dynamic pill around the camera cutout)
 * - "bottomDome" (Pin 2 rising iridescent convex dome at bottom center)
 * Tap to morph-expand into Pause / +5m / Vault / Hide controls, or drag anywhere on screen!
 */
class MongezLiveDropOverlayService : Service() {

    companion object {
        const val EXTRA_ACTIVE = "active"
        const val EXTRA_STYLE = "style"
        const val EXTRA_TITLE = "title"
        const val EXTRA_TASK = "task"
        const val EXTRA_END_EPOCH_MS = "end_epoch_ms"
        const val EXTRA_SECONDS_LEFT = "seconds_left"
        const val EXTRA_TOTAL_SECONDS = "total_seconds"
        const val EXTRA_IS_RUNNING = "is_running"
    }

    private var windowManager: WindowManager? = null
    private var rootView: LinearLayout? = null
    private var layoutParams: WindowManager.LayoutParams? = null
    private var clockView: TextView? = null
    private var progressBar: ProgressBar? = null
    private var expandedPanel: LinearLayout? = null
    private var pauseBtnView: TextView? = null

    private var styleName: String = "bottomDome"
    private var titleText: String = "Deep Focus"
    private var taskText: String = ""
    private var endEpochMs: Long = 0L
    private var secondsLeft: Int = 3000
    private var totalSeconds: Int = 3000
    private var isRunning: Boolean = true
    private var isExpanded: Boolean = false

    private val handler = Handler(Looper.getMainLooper())
    private val ticker = object : Runnable {
        override fun run() {
            if (isRunning && endEpochMs > 0L) {
                val rem = ((endEpochMs - System.currentTimeMillis()) / 1000L).toInt().coerceAtLeast(0)
                secondsLeft = rem
                refreshReadout()
            }
            handler.postDelayed(this, 1000L)
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent == null) return START_NOT_STICKY
        val active = intent.getBooleanExtra(EXTRA_ACTIVE, false)
        if (!active || !Settings.canDrawOverlays(this)) {
            removeOverlay()
            stopSelf()
            return START_NOT_STICKY
        }

        val newStyle = intent.getStringExtra(EXTRA_STYLE) ?: "bottomDome"
        val styleChanged = newStyle != styleName
        styleName = newStyle
        titleText = intent.getStringExtra(EXTRA_TITLE) ?: "مُنجِز"
        taskText = intent.getStringExtra(EXTRA_TASK) ?: ""
        endEpochMs = intent.getLongExtra(EXTRA_END_EPOCH_MS, 0L)
        secondsLeft = intent.getIntExtra(EXTRA_SECONDS_LEFT, secondsLeft)
        totalSeconds = intent.getIntExtra(EXTRA_TOTAL_SECONDS, 3000).coerceAtLeast(1)
        isRunning = intent.getBooleanExtra(EXTRA_IS_RUNNING, true)

        if (rootView == null || styleChanged) {
            removeOverlay()
            createOverlay()
        } else {
            refreshReadout()
        }

        handler.removeCallbacks(ticker)
        handler.post(ticker)
        return START_STICKY
    }

    private fun dp(v: Int): Int =
        TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, v.toFloat(), resources.displayMetrics).toInt()

    private fun formatTime(secs: Int): String {
        val m = (secs / 60).toString().padStart(2, '0')
        val s = (secs % 60).toString().padStart(2, '0')
        return "$m:$s"
    }

    private fun buildContainerDrawable(expanded: Boolean): GradientDrawable {
        return GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            orientation = GradientDrawable.Orientation.TL_BR
            when (styleName) {
                "auraPill" -> {
                    colors = intArrayOf(Color.parseColor("#F00C0B14"), Color.parseColor("#F0191430"))
                    setStroke(dp(2), Color.parseColor("#B37C5CFF"))
                    cornerRadius = if (expanded) dp(26).toFloat() else dp(999).toFloat()
                }
                "bottomDome" -> {
                    colors = intArrayOf(
                        Color.parseColor("#EB173B66"),
                        Color.parseColor("#EB2A2469"),
                        Color.parseColor("#F0121024")
                    )
                    setStroke(dp(2), Color.parseColor("#E667E8F9"))
                    cornerRadii = if (expanded) {
                        floatArrayOf(dp(34).toFloat(), dp(34).toFloat(), dp(34).toFloat(), dp(34).toFloat(), dp(24).toFloat(), dp(24).toFloat(), dp(24).toFloat(), dp(24).toFloat())
                    } else {
                        floatArrayOf(dp(56).toFloat(), dp(56).toFloat(), dp(56).toFloat(), dp(56).toFloat(), dp(20).toFloat(), dp(20).toFloat(), dp(20).toFloat(), dp(20).toFloat())
                    }
                }
                else -> { // liquidDroplet (Pin 2 refractive translucent glass!)
                    colors = intArrayOf(Color.parseColor("#D9162038"), Color.parseColor("#D925193D"), Color.parseColor("#D9121322"))
                    setStroke(dp(2), Color.parseColor("#CC67E8F9"))
                    cornerRadius = if (expanded) dp(28).toFloat() else dp(999).toFloat()
                }
            }
        }
    }

    private fun createOverlay() {
        val wm = getSystemService(WINDOW_SERVICE) as WindowManager
        windowManager = wm

        val overlayType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }

        val isBottom = styleName == "bottomDome"
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            overlayType,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = (if (isBottom) Gravity.BOTTOM else Gravity.TOP) or Gravity.CENTER_HORIZONTAL
            x = 0
            y = if (isBottom) dp(34) else dp(38)
        }
        layoutParams = params

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = buildContainerDrawable(isExpanded)
            setPadding(dp(16), dp(9), dp(16), dp(9))
            elevation = dp(12).toFloat()
        }

        // Compact Top Row (Always visible!)
        val compactRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }

        val pulseDot = TextView(this).apply {
            text = when (styleName) {
                "bottomDome" -> "✦"
                "liquidDroplet" -> "💧"
                else -> "⚡"
            }
            setTextColor(Color.parseColor("#67E8F9"))
            textSize = 13.5f
            setPadding(0, 0, dp(7), 0)
        }

        val clock = TextView(this).apply {
            text = formatTime(secondsLeft)
            setTextColor(Color.WHITE)
            textSize = 15f
            typeface = Typeface.MONOSPACE
            setTypeface(typeface, Typeface.BOLD)
        }
        clockView = clock

        val statusHint = TextView(this).apply {
            text = if (isRunning) "  ·  $titleText" else "  ·  Paused"
            setTextColor(Color.parseColor("#C4B5FD"))
            textSize = 11.5f
            maxLines = 1
        }

        compactRow.addView(pulseDot)
        compactRow.addView(clock)
        compactRow.addView(statusHint)
        root.addView(compactRow)

        // Expanded Interactive Controls Panel (Revealed smoothly on Tap!)
        val panel = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            visibility = if (isExpanded) View.VISIBLE else View.GONE
            setPadding(0, dp(8), 0, dp(2))
        }

        if (taskText.isNotEmpty()) {
            panel.addView(TextView(this).apply {
                text = taskText
                setTextColor(Color.parseColor("#E2E8F0"))
                textSize = 12f
                maxLines = 1
                setPadding(0, 0, 0, dp(6))
            })
        }

        val pb = ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal).apply {
            max = 100
            progress = computeProgressPct()
            layoutParams = LinearLayout.LayoutParams(dp(230), dp(6)).apply {
                bottomMargin = dp(10)
            }
        }
        progressBar = pb
        panel.addView(pb)

        val btnRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
        }

        val pauseBtn = makePillButton(if (isRunning) "⏸ Pause" else "▶ Resume", "#7C5CFF", "#FFFFFF") {
            val nextAction = if (isRunning) "pause" else "resume"
            isRunning = !isRunning
            MongezNativeStore.emitEventNow(mapOf("type" to "notif_timer_action", "action" to nextAction))
            refreshReadout()
        }
        pauseBtnView = pauseBtn

        val plus5Btn = makePillButton("+5m", "#26FFFFFF", "#FFFFFF") {
            secondsLeft += 300
            if (endEpochMs > 0L) endEpochMs += 300_000L
            MongezNativeStore.emitEventNow(mapOf("type" to "notif_timer_action", "action" to "extend_5"))
            refreshReadout()
        }

        val openBtn = makePillButton("🔒 Open", "#264FC3F7", "#4FC3F7") {
            val launch = Intent(this, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            }
            startActivity(launch)
        }

        val hideBtn = makePillButton("✕", "#26FF5C7A", "#FF8FA3") {
            removeOverlay()
            stopSelf()
        }

        btnRow.addView(pauseBtn)
        btnRow.addView(plus5Btn)
        btnRow.addView(openBtn)
        btnRow.addView(hideBtn)
        panel.addView(btnRow)
        root.addView(panel)
        expandedPanel = panel

        // Touch listener: Drag smoothly OR Tap to morph-expand!
        var downX = 0f
        var downY = 0f
        var startX = 0
        var startY = 0
        var dragged = false

        root.setOnTouchListener { _, ev ->
            when (ev.action) {
                MotionEvent.ACTION_DOWN -> {
                    downX = ev.rawX
                    downY = ev.rawY
                    startX = params.x
                    startY = params.y
                    dragged = false
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = (ev.rawX - downX).toInt()
                    val dy = (ev.rawY - downY).toInt()
                    if (abs(dx) > 14 || abs(dy) > 14) {
                        dragged = true
                        params.x = startX + dx
                        params.y = if (isBottom) (startY - dy).coerceAtLeast(dp(12)) else (startY + dy).coerceAtLeast(dp(12))
                        try {
                            wm.updateViewLayout(root, params)
                        } catch (_: Exception) {
                        }
                    }
                    true
                }
                MotionEvent.ACTION_UP -> {
                    if (!dragged) {
                        toggleExpand()
                    }
                    true
                }
                else -> false
            }
        }

        try {
            wm.addView(root, params)
            rootView = root
            // Pin 2 Liquid Spring Drop-In Animation!
            root.translationY = if (isBottom) dp(70).toFloat() else -dp(70).toFloat()
            root.scaleX = 0.72f
            root.scaleY = 1.18f
            root.alpha = 0f
            root.animate()
                .translationY(0f)
                .scaleX(1f)
                .scaleY(1f)
                .alpha(1f)
                .setDuration(480L)
                .setInterpolator(OvershootInterpolator(1.25f))
                .start()
        } catch (_: Exception) {
        }
    }

    private fun makePillButton(label: String, bgHex: String, fgHex: String, onClick: () -> Unit): TextView {
        return TextView(this).apply {
            text = label
            setTextColor(Color.parseColor(fgHex))
            textSize = 11.5f
            setTypeface(null, Typeface.BOLD)
            setPadding(dp(11), dp(6), dp(11), dp(6))
            background = GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadius = dp(999).toFloat()
                setColor(Color.parseColor(bgHex))
            }
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                marginEnd = dp(6)
            }
            setOnClickListener { onClick() }
        }
    }

    private fun toggleExpand() {
        isExpanded = !isExpanded
        expandedPanel?.visibility = if (isExpanded) View.VISIBLE else View.GONE
        rootView?.let { r ->
            r.background = buildContainerDrawable(isExpanded)
            r.scaleX = 0.92f
            r.scaleY = 0.92f
            r.animate()
                .scaleX(1f)
                .scaleY(1f)
                .setDuration(240L)
                .setInterpolator(OvershootInterpolator(1.1f))
                .start()
        }
    }

    private fun computeProgressPct(): Int {
        val elapsed = (totalSeconds - secondsLeft).coerceIn(0, totalSeconds)
        return ((elapsed * 100) / totalSeconds).coerceIn(0, 100)
    }

    private fun refreshReadout() {
        clockView?.text = formatTime(secondsLeft)
        progressBar?.progress = computeProgressPct()
        pauseBtnView?.text = if (isRunning) "⏸ Pause" else "▶ Resume"
    }

    private fun removeOverlay() {
        handler.removeCallbacks(ticker)
        try {
            rootView?.let { windowManager?.removeView(it) }
        } catch (_: Exception) {
        }
        rootView = null
        clockView = null
        progressBar = null
        expandedPanel = null
        pauseBtnView = null
    }

    override fun onDestroy() {
        removeOverlay()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
