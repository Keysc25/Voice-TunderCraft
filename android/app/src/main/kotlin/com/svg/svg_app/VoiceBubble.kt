package com.svg.svg_app

import android.annotation.SuppressLint
import android.content.Context
import android.content.res.ColorStateList
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.StateListDrawable
import android.os.Build
import android.provider.Settings
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.WindowManager
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import kotlin.math.abs
import kotlin.math.roundToInt

/**
 * Ikon kecil di atas game. Dipencet: muncul sakelar mic dan speaker. Digeser: pindah dan menempel ke
 * pinggir layar. Ditarik ke tanda X di bawah: ikon ditutup sampai aplikasi dibuka lagi.
 *
 * Jendelanya tidak pernah mengambil fokus, jadi game tetap menerima sentuhan di luar ikon.
 */
class VoiceBubble(private val context: Context) {
    private val windows = context.getSystemService(Context.WINDOW_SERVICE) as WindowManager
    private val prefs = context.getSharedPreferences("voice_bubble", Context.MODE_PRIVATE)
    private val size = dp(46)

    private var bubble: ImageView? = null
    private var bubbleParams: WindowManager.LayoutParams? = null
    private var menu: LinearLayout? = null
    private var target: View? = null
    private var dismissed = false
    private var micOn = true
    private var soundOn = true
    private var labels: Map<String, String> = emptyMap()

    fun show(micOn: Boolean, soundOn: Boolean, labels: Map<String, String>) {
        this.labels = labels
        this.micOn = micOn
        this.soundOn = soundOn
        if (!allowed(context) || dismissed) {
            hide()
            return
        }
        if (bubble == null) addBubble()
        paintBubble()
        menu?.let { fillMenu(it) }
    }

    /** Aplikasi dibuka: ikon disembunyikan, dan boleh muncul lagi setelah aplikasi ditinggal. */
    fun reset() {
        dismissed = false
        hide()
    }

    fun hide() {
        closeMenu()
        hideTarget()
        bubble?.let { remove(it) }
        bubble = null
        bubbleParams = null
    }

    /** Dipanggil saat layar diputar supaya ikon tidak tertinggal di luar layar. */
    fun onScreenChanged() {
        closeMenu()
        val view = bubble ?: return
        val params = bubbleParams ?: return
        hideTarget()
        snap(params)
        update(view, params)
    }

    @SuppressLint("ClickableViewAccessibility")
    private fun addBubble() {
        val view = ImageView(context).apply {
            setPadding(dp(11), dp(11), dp(11), dp(11))
            setOnClickListener { if (menu == null) openMenu() else closeMenu() }
        }
        val params = params(size, size, 0).apply {
            x = prefs.getInt("x", dp(8))
            y = prefs.getInt("y", dp(90))
        }
        snap(params)

        val slop = ViewConfiguration.get(context).scaledTouchSlop
        var startX = 0
        var startY = 0
        var downX = 0f
        var downY = 0f
        var dragging = false
        view.setOnTouchListener { _, event ->
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    startX = params.x
                    startY = params.y
                    downX = event.rawX
                    downY = event.rawY
                    dragging = false
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = event.rawX - downX
                    val dy = event.rawY - downY
                    if (!dragging && (abs(dx) > slop || abs(dy) > slop)) {
                        dragging = true
                        closeMenu()
                        showTarget()
                    }
                    if (dragging) {
                        params.x = startX + dx.roundToInt()
                        params.y = startY + dy.roundToInt()
                        clamp(params)
                        update(view, params)
                        target?.isActivated = overTarget(params)
                    }
                }
                MotionEvent.ACTION_UP -> {
                    if (!dragging) {
                        view.performClick()
                    } else if (overTarget(params)) {
                        dismissed = true
                        // Jendela tidak boleh dicopot selagi sentuhannya masih diproses.
                        view.post { if (dismissed) hide() }
                    } else {
                        hideTarget()
                        snap(params)
                        update(view, params)
                        prefs.edit().putInt("x", params.x).putInt("y", params.y).apply()
                    }
                }
                MotionEvent.ACTION_CANCEL -> {
                    hideTarget()
                    snap(params)
                    update(view, params)
                }
            }
            true
        }
        if (add(view, params)) {
            bubble = view
            bubbleParams = params
        }
    }

    private fun paintBubble() {
        val view = bubble ?: return
        view.setImageResource(
            when {
                micOn -> R.drawable.ic_bubble_mic
                soundOn -> R.drawable.ic_bubble_mic_off
                else -> R.drawable.ic_bubble_speaker_off
            }
        )
        view.imageTintList = ColorStateList.valueOf(if (micOn) NIGHT else Color.WHITE)
        view.background = GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(if (micOn) GOLD else PANEL)
            setStroke(dp(2), if (micOn) GOLD_SOFT else if (soundOn) VOLT else RED)
        }
        view.alpha = 0.9f
        view.contentDescription =
            "TunderCraft Voice. Mic ${onOff(micOn)}, Speaker ${onOff(soundOn)}"
    }

    private fun showTarget() {
        if (target != null) return
        val width = dp(TARGET_WIDTH)
        val height = width / 2
        val view = ImageView(context).apply {
            setImageResource(R.drawable.ic_bubble_close)
            scaleType = ImageView.ScaleType.CENTER
            background = StateListDrawable().apply {
                addState(intArrayOf(android.R.attr.state_activated), halfCircle(RED))
                addState(intArrayOf(), halfCircle(GREY))
            }
        }
        val (screenWidth, screenHeight) = screen()
        val params = params(
            width,
            height,
            WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE,
        ).apply {
            x = (screenWidth - width) / 2
            y = screenHeight - height
        }
        if (add(view, params)) target = view
    }

    private fun halfCircle(color: Int) = GradientDrawable().apply {
        val radius = dp(TARGET_WIDTH) / 2f
        cornerRadii = floatArrayOf(radius, radius, radius, radius, 0f, 0f, 0f, 0f)
        setColor(color)
    }

    private fun hideTarget() {
        target?.let { remove(it) }
        target = null
    }

    private fun overTarget(params: WindowManager.LayoutParams): Boolean {
        if (target == null) return false
        val (width, height) = screen()
        val dx = (params.x + size / 2 - width / 2).toFloat()
        val dy = (params.y + size / 2 - height).toFloat()
        val reach = dp(TARGET_WIDTH) / 2f + size / 4f
        return dx * dx + dy * dy <= reach * reach
    }

    private fun snap(params: WindowManager.LayoutParams) {
        val (width, _) = screen()
        params.x = if (params.x + size / 2 < width / 2) 0 else width - size
        clamp(params)
    }

    @SuppressLint("ClickableViewAccessibility")
    private fun openMenu() {
        val anchor = bubbleParams ?: return
        val list = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(6), dp(6), dp(6), dp(6))
            background = GradientDrawable().apply {
                cornerRadius = dp(14).toFloat()
                setColor(PANEL)
                setStroke(dp(1), VOLT)
            }
            setOnTouchListener { _, event ->
                if (event.actionMasked == MotionEvent.ACTION_OUTSIDE) closeMenu()
                false
            }
        }
        fillMenu(list)

        list.measure(View.MeasureSpec.UNSPECIFIED, View.MeasureSpec.UNSPECIFIED)
        val (screenWidth, screenHeight) = screen()
        val params = params(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.FLAG_WATCH_OUTSIDE_TOUCH,
        ).apply {
            val right = anchor.x + size + dp(8)
            val fitsRight = right + list.measuredWidth <= screenWidth
            x = (if (fitsRight) right else anchor.x - dp(8) - list.measuredWidth)
                .coerceIn(0, maxOf(0, screenWidth - list.measuredWidth))
            y = anchor.y.coerceIn(0, maxOf(0, screenHeight - list.measuredHeight))
        }
        if (add(list, params)) menu = list
    }

    private fun fillMenu(list: LinearLayout) {
        list.removeAllViews()
        list.addView(
            row(
                "Mic",
                micOn,
                if (micOn) R.drawable.ic_bubble_mic else R.drawable.ic_bubble_mic_off,
                if (micOn) "mute" else "unmute",
            )
        )
        list.addView(
            row(
                "Speaker",
                soundOn,
                if (soundOn) R.drawable.ic_bubble_speaker else R.drawable.ic_bubble_speaker_off,
                if (soundOn) "soundOff" else "soundOn",
            ),
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(6) },
        )
    }

    private fun row(name: String, on: Boolean, icon: Int, action: String): View {
        val color = if (on) NIGHT else Color.WHITE
        return LinearLayout(context).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            minimumHeight = dp(48)
            setPadding(dp(12), 0, dp(14), 0)
            contentDescription = "$name ${onOff(on)}"
            background = GradientDrawable().apply {
                cornerRadius = dp(10).toFloat()
                setColor(if (on) GOLD else OFF)
            }
            addView(
                ImageView(context).apply {
                    setImageResource(icon)
                    imageTintList = ColorStateList.valueOf(color)
                },
                LinearLayout.LayoutParams(dp(22), dp(22)),
            )
            addView(
                text(name, color).apply { setPadding(dp(12), 0, dp(18), 0) },
                LinearLayout.LayoutParams(dp(96), LinearLayout.LayoutParams.WRAP_CONTENT),
            )
            addView(
                text(onOff(on), color).apply { gravity = Gravity.END },
                LinearLayout.LayoutParams(dp(34), LinearLayout.LayoutParams.WRAP_CONTENT),
            )
            setOnClickListener { NotificationActionBus.send(action) }
        }
    }

    private fun text(value: String, color: Int) = TextView(context).apply {
        text = value
        setTextColor(color)
        textSize = 15f
        maxLines = 1
        typeface = Typeface.DEFAULT_BOLD
    }

    private fun onOff(on: Boolean) =
        if (on) labels["on"] ?: "ON" else labels["off"] ?: "OFF"

    private fun closeMenu() {
        menu?.let { remove(it) }
        menu = null
    }

    private fun params(width: Int, height: Int, extraFlags: Int): WindowManager.LayoutParams {
        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }
        return WindowManager.LayoutParams(
            width,
            height,
            type,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or extraFlags,
            PixelFormat.TRANSLUCENT,
        ).apply { gravity = Gravity.TOP or Gravity.LEFT }
    }

    private fun screen(): Pair<Int, Int> {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val bounds = windows.maximumWindowMetrics.bounds
            return bounds.width() to bounds.height()
        }
        val metrics = android.util.DisplayMetrics()
        @Suppress("DEPRECATION")
        windows.defaultDisplay.getRealMetrics(metrics)
        return metrics.widthPixels to metrics.heightPixels
    }

    private fun clamp(params: WindowManager.LayoutParams) {
        val (width, height) = screen()
        params.x = params.x.coerceIn(0, maxOf(0, width - size))
        params.y = params.y.coerceIn(0, maxOf(0, height - size))
    }

    // Izin bisa dicabut kapan saja, jadi kegagalan jendela tidak boleh mematikan voice chat.
    private fun add(view: View, params: WindowManager.LayoutParams) =
        runCatching { windows.addView(view, params) }.isSuccess

    private fun update(view: View, params: WindowManager.LayoutParams) {
        runCatching { windows.updateViewLayout(view, params) }
    }

    private fun remove(view: View) {
        runCatching { windows.removeView(view) }
    }

    private fun dp(value: Int) = (value * context.resources.displayMetrics.density).roundToInt()

    companion object {
        private const val TARGET_WIDTH = 170
        private const val GREY = 0xCC4A4A4F.toInt()
        private const val OFF = 0xFF1C2A55.toInt()
        private const val RED = 0xE6C23A3A.toInt()
        private const val NIGHT = 0xFF060B1C.toInt()
        private const val PANEL = 0xF2111A36.toInt()
        private const val VOLT = 0xFF3D9BFF.toInt()
        private const val GOLD = 0xFFFFD93B.toInt()
        private const val GOLD_SOFT = 0xFFFFF0A8.toInt()

        fun allowed(context: Context) =
            Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.canDrawOverlays(context)
    }
}
