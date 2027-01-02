package com.mongez.mongez

import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PixelFormat
import android.graphics.Shader
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.util.Log
import android.util.TypedValue
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.view.animation.OvershootInterpolator
import android.widget.LinearLayout
import android.widget.TextView
import kotlin.math.abs
import kotlin.math.sin

/**
 * Samsung One UI "Wavy Media Card" Floating Live Drop Overlay (v6.0).
 * - Default style "mediaCard": frosted charcoal glass card inspired by One UI media player,
 *   featuring a battery-safe (~24fps, auto-paused on screen-off/Battery Saver/paused) glowing
 *   wavy progress bar (WavyProgressView), elapsed/remaining timestamps, and tactile transport
 *   buttons (Reset, -5m, Play/Pause, +5m, Hide) routed through MongezTimerActionReceiver (zero split-brain!).
 * - Also supports "auraPill" and "bottomDome" styles.
 */
class MongezLiveDropOverlayService : Service() {

    companion object {
        private const val TAG = "MongezLiveDrop"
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
    private var elapsedView: TextView? = null
    private var totalView: TextView? = null
    private var wavyView: WavyProgressView? = null
    private var expandedPanel: LinearLayout? = null
    private var pauseBtnView: TextView? = null

    private var styleName: String = "mediaCard"
    private var titleText: String = "Deep Focus"
    private var taskText: String = ""
    private var endEpochMs: Long = 0L
    private var secondsLeft: Int = 3000
    private var totalSeconds: Int = 3000
    private var isRunning: Boolean = true
    private var isExpanded: Boolean = true
    private var screenOn: Boolean = true

    private val screenReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            when (intent?.action) {
                Intent.ACTION_SCREEN_OFF -> {
                    screenOn = false
                    wavyView?.setAnimating(false)
                }
                Intent.ACTION_SCREEN_ON -> {
                    screenOn = true
                    updateWaveAnimState()
                }
            }
        }
    }
    private var screenReceiverRegistered = false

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

    override fun onCreate() {
        super.onCreate()
        try {
            val filter = IntentFilter().apply {
                addAction(Intent.ACTION_SCREEN_OFF)
                addAction(Intent.ACTION_SCREEN_ON)
            }
            registerReceiver(screenReceiver, filter)
            screenReceiverRegistered = true
        } catch (e: Exception) {
            Log.w(TAG, "Screen receiver registration failed: ${e.message}")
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

        val newStyle = intent.getStringExtra(EXTRA_STYLE) ?: "mediaCard"
        val styleChanged = newStyle != styleName
        styleName = newStyle
        titleText = intent.getStringExtra(EXTRA_TITLE) ?: "Mongez"
        taskText = intent.getStringExtra(EXTRA_TASK) ?: ""
        endEpochMs = intent.getLongExtra(EXTRA_END_EPOCH_MS, 0L)
        secondsLeft = intent.getIntExtra(EXTRA_SECONDS_LEFT, secondsLeft)
        totalSeconds = intent.getIntExtra(EXTRA_TOTAL_SECONDS, 3000).coerceAtLeast(1)
        isRunning = intent.getBooleanExtra(EXTRA_IS_RUNNING, true)
        if (styleChanged) {
            isExpanded = styleName == "mediaCard"
        }

        if (rootView == null || styleChanged) {
            removeOverlay()
            createOverlay()
        } else {
            refreshReadout()
        }

        updateWaveAnimState()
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

    private fun dispatchReceiverAction(actionName: String) {
        try {
            sendBroadcast(Intent(this, MongezTimerActionReceiver::class.java).apply {
                action = actionName
            })
        } catch (e: Exception) {
            Log.w(TAG, "Failed broadcasting $actionName: ${e.message}")
        }
    }

    private fun shouldAnimateWave(): Boolean {
        if (!screenOn || !isRunning || !isExpanded) return false
        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
        if (pm?.isPowerSaveMode == true) return false
        val scale = try {
            Settings.Global.getFloat(contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f)
        } catch (_: Exception) {
            1f
        }
        return scale > 0f
    }

    private fun updateWaveAnimState() {
        wavyView?.setAnimating(shouldAnimateWave())
    }

    private fun buildContainerDrawable(expanded: Boolean): GradientDrawable {
        return GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            orientation = GradientDrawable.Orientation.TL_BR
            when (styleName) {
                "mediaCard" -> {
                    colors = intArrayOf(
                        Color.parseColor("#F21E1816"),
                        Color.parseColor("#F214131A"),
                        Color.parseColor("#F50E0E14")
                    )
                    setStroke(dp(1), Color.parseColor("#47FFFFFF"))
                    cornerRadius = if (expanded) dp(24).toFloat() else dp(999).toFloat()
                }
                "auraPill" -> {
                    colors = intArrayOf(Color.parseColor("#F00C0B14"), Color.parseColor("#F0191430"))
                    setStroke(dp(2), Color.parseColor("#B37C5CFF"))
                    cornerRadius = if (expanded) dp(24).toFloat() else dp(999).toFloat()
                }
                else -> { // bottomDome
                    colors = intArrayOf(
                        Color.parseColor("#EB173B66"),
                        Color.parseColor("#EB2A2469"),
                        Color.parseColor("#F0121024")
                    )
                    setStroke(dp(2), Color.parseColor("#E667E8F9"))
                    cornerRadii = floatArrayOf(
                        dp(42).toFloat(), dp(42).toFloat(),
                        dp(42).toFloat(), dp(42).toFloat(),
                        dp(22).toFloat(), dp(22).toFloat(),
                        dp(22).toFloat(), dp(22).toFloat()
                    )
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
            setPadding(dp(16), dp(11), dp(16), dp(11))
            elevation = dp(14).toFloat()
        }

        // Top Header Row
        val headerRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }

        val dot = TextView(this).apply {
            text = if (styleName == "mediaCard") "●" else "⚡"
            setTextColor(Color.parseColor(if (styleName == "mediaCard") "#F97316" else "#67E8F9"))
            textSize = 11f
            setPadding(0, 0, dp(7), 0)
        }

        val titleLabel = TextView(this).apply {
            text = "Mongez · $titleText"
            setTextColor(Color.parseColor("#B8FFFFFF"))
            textSize = 11.5f
            maxLines = 1
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        }

        val clock = TextView(this).apply {
            text = formatTime(secondsLeft)
            setTextColor(Color.parseColor(if (styleName == "mediaCard") "#FB923C" else "#FFFFFF"))
            textSize = 16f
            typeface = Typeface.MONOSPACE
            setTypeface(typeface, Typeface.BOLD)
            setPadding(dp(10), 0, 0, 0)
        }
        clockView = clock

        headerRow.addView(dot)
        headerRow.addView(titleLabel)
        headerRow.addView(clock)
        root.addView(headerRow)

        // Expanded One UI Media Card Body
        val panel = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            visibility = if (isExpanded) View.VISIBLE else View.GONE
            setPadding(0, dp(6), 0, dp(2))
        }

        if (taskText.isNotEmpty()) {
            panel.addView(TextView(this).apply {
                text = taskText
                setTextColor(Color.WHITE)
                textSize = 13.5f
                setTypeface(null, Typeface.BOLD)
                maxLines = 1
                setPadding(0, 0, 0, dp(6))
            })
        }

        val wave = WavyProgressView(this).apply {
            layoutParams = LinearLayout.LayoutParams(dp(258), dp(26))
            setProgress(computeProgressFraction())
        }
        wavyView = wave
        panel.addView(wave)

        // Elapsed & Total timestamps row
        val timeRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, dp(2), 0, dp(8))
        }
        val elapsedTv = TextView(this).apply {
            text = formatTime((totalSeconds - secondsLeft).coerceAtLeast(0))
            setTextColor(Color.parseColor("#99FFFFFF"))
            textSize = 10.5f
            typeface = Typeface.MONOSPACE
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        }
        elapsedView = elapsedTv
        val totalTv = TextView(this).apply {
            text = formatTime(totalSeconds)
            setTextColor(Color.parseColor("#99FFFFFF"))
            textSize = 10.5f
            typeface = Typeface.MONOSPACE
        }
        totalView = totalTv
        timeRow.addView(elapsedTv)
        timeRow.addView(totalTv)
        panel.addView(timeRow)

        // Tactile Samsung Media Transport Row (All routed cleanly via BroadcastReceiver!)
        val btnRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
        }

        val resetBtn = makePillButton("↺", "#1FFFFFFF", "#FFFFFF") {
            dispatchReceiverAction(MongezTimerActionReceiver.ACTION_RESET_TIMER)
        }
        val minus5Btn = makePillButton("-5m", "#1FFFFFFF", "#FFFFFF") {
            dispatchReceiverAction(MongezTimerActionReceiver.ACTION_REDUCE_5)
        }
        val pauseBtn = makePillButton(if (isRunning) "⏸" else "▶", "#FFFFFF", "#111114", large = true) {
            dispatchReceiverAction(MongezTimerActionReceiver.ACTION_WIDGET_TOGGLE_TIMER)
        }
        pauseBtnView = pauseBtn
        val plus5Btn = makePillButton("+5m", "#1FFFFFFF", "#FFFFFF") {
            dispatchReceiverAction(MongezTimerActionReceiver.ACTION_EXTEND_5)
        }
        val hideBtn = makePillButton("✕", "#2EFF5C7A", "#FF8FA3") {
            removeOverlay()
            stopSelf()
        }

        btnRow.addView(resetBtn)
        btnRow.addView(minus5Btn)
        btnRow.addView(pauseBtn)
        btnRow.addView(plus5Btn)
        btnRow.addView(hideBtn)
        panel.addView(btnRow)

        root.addView(panel)
        expandedPanel = panel

        // Drag anywhere OR tap header to collapse/expand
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
                        } catch (e: Exception) {
                            Log.w(TAG, "updateViewLayout failed: ${e.message}")
                        }
                    }
                    true
                }
                MotionEvent.ACTION_UP -> {
                    if (!dragged) toggleExpand()
                    true
                }
                else -> false
            }
        }

        try {
            wm.addView(root, params)
            rootView = root
            root.translationY = if (isBottom) dp(64).toFloat() else -dp(64).toFloat()
            root.alpha = 0f
            root.animate()
                .translationY(0f)
                .alpha(1f)
                .setDuration(420L)
                .setInterpolator(OvershootInterpolator(1.15f))
                .start()
        } catch (e: Exception) {
            Log.w(TAG, "Overlay addView failed: ${e.message}")
        }
    }

    private fun makePillButton(
        label: String,
        bgHex: String,
        fgHex: String,
        large: Boolean = false,
        onClick: () -> Unit
    ): TextView {
        return TextView(this).apply {
            text = label
            setTextColor(Color.parseColor(fgHex))
            textSize = if (large) 16f else 11.5f
            gravity = Gravity.CENTER
            setTypeface(null, Typeface.BOLD)
            val padH = if (large) dp(16) else dp(11)
            val padV = if (large) dp(8) else dp(7)
            setPadding(padH, padV, padH, padV)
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
        rootView?.background = buildContainerDrawable(isExpanded)
        updateWaveAnimState()
    }

    private fun computeProgressFraction(): Float {
        val elapsed = (totalSeconds - secondsLeft).coerceIn(0, totalSeconds)
        return (elapsed.toFloat() / totalSeconds.toFloat()).coerceIn(0.03f, 1.0f)
    }

    private fun refreshReadout() {
        clockView?.text = formatTime(secondsLeft)
        elapsedView?.text = formatTime((totalSeconds - secondsLeft).coerceAtLeast(0))
        totalView?.text = formatTime(totalSeconds)
        wavyView?.setProgress(computeProgressFraction())
        pauseBtnView?.text = if (isRunning) "⏸" else "▶"
        updateWaveAnimState()
    }

    private fun removeOverlay() {
        handler.removeCallbacks(ticker)
        wavyView?.setAnimating(false)
        try {
            rootView?.let { windowManager?.removeView(it) }
        } catch (e: Exception) {
            Log.w(TAG, "removeView failed: ${e.message}")
        }
        rootView = null
        clockView = null
        elapsedView = null
        totalView = null
        wavyView = null
        expandedPanel = null
        pauseBtnView = null
    }

    override fun onDestroy() {
        removeOverlay()
        if (screenReceiverRegistered) {
            try {
                unregisterReceiver(screenReceiver)
            } catch (_: Exception) {
            }
            screenReceiverRegistered = false
        }
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}

/**
 * Battery-safe (~24fps) Samsung One UI Wavy Media Progress Bar View (zero per-frame allocations).
 */
class WavyProgressView(context: Context) : View(context) {
    private var progress: Float = 0.25f
    private var phase: Float = 0f
    private var animating: Boolean = false
    private val path = Path()

    private val trackPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.parseColor("#38FFFFFF")
        strokeWidth = 8f
        strokeCap = Paint.Cap.ROUND
        style = Paint.Style.STROKE
    }

    private val wavePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.parseColor("#F97316")
        strokeWidth = 9f
        strokeCap = Paint.Cap.ROUND
        style = Paint.Style.STROKE
    }

    private val thumbFillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.WHITE
        style = Paint.Style.FILL
    }

    private val thumbStrokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.parseColor("#F97316")
        strokeWidth = 5f
        style = Paint.Style.STROKE
    }

    private val frameTick = object : Runnable {
        override fun run() {
            if (!animating) return
            phase += 0.22f
            invalidate()
            postDelayed(this, 42L) // ~24fps battery-friendly cadence (Mitigation D12)
        }
    }

    fun setProgress(p: Float) {
        progress = p.coerceIn(0.03f, 0.98f)
        invalidate()
    }

    fun setAnimating(active: Boolean) {
        if (animating == active) return
        animating = active
        removeCallbacks(frameTick)
        if (active) {
            post(frameTick)
        } else {
            invalidate()
        }
    }

    override fun onSizeChanged(w: Int, h: Int, oldw: Int, oldh: Int) {
        super.onSizeChanged(w, h, oldw, oldh)
        wavePaint.shader = LinearGradient(
            0f, 0f, w.toFloat(), 0f,
            intArrayOf(Color.parseColor("#F59E0B"), Color.parseColor("#F97316"), Color.parseColor("#FB923C")),
            null,
            Shader.TileMode.CLAMP
        )
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        val w = width.toFloat()
        val midY = height / 2f
        val pad = 16f
        val usableW = (w - pad * 2).coerceAtLeast(10f)
        val splitX = pad + usableW * progress

        // Flat inactive track
        canvas.drawLine(splitX, midY, w - pad, midY, trackPaint)

        // Sinusoidal glowing wave on active portion
        path.reset()
        val amp = if (animating) 7.5f else 1.5f
        var x = pad
        var first = true
        while (x <= splitX) {
            val y = midY + sin((x * 0.09f) - phase) * amp
            if (first) {
                path.moveTo(x, y)
                first = false
            } else {
                path.lineTo(x, y)
            }
            x += 5f
        }
        canvas.drawPath(path, wavePaint)

        // Luminous circular thumb
        canvas.drawCircle(splitX, midY, 13f, thumbFillPaint)
        canvas.drawCircle(splitX, midY, 13f, thumbStrokePaint)
    }
}
