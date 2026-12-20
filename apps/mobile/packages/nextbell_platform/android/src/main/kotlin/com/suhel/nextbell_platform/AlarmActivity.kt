package com.suhel.nextbell_platform

import android.animation.ObjectAnimator
import android.animation.ValueAnimator
import android.app.Activity
import android.content.res.ColorStateList
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.RippleDrawable
import android.graphics.text.LineBreaker
import android.os.Build
import android.os.Bundle
import android.text.SpannableString
import android.text.format.DateFormat
import android.text.style.RelativeSizeSpan
import android.util.TypedValue
import android.view.Gravity
import android.view.HapticFeedbackConstants
import android.view.View
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.view.WindowManager
import android.widget.Button
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextClock
import android.widget.TextView
import android.widget.Toast
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.isVisible
import kotlin.math.roundToInt

/** Presentation and actions stay native, including before a Flutter engine starts. */
class AlarmActivity : Activity() {
    private val store by lazy { AlarmStore(this) }
    private var stopObserving: (() -> Unit)? = null
    private var bellMotion: ObjectAnimator? = null

    private val manrope by lazy {
        // Read the app's bundled font directly without starting Flutter.
        runCatching { Typeface.createFromAsset(assets, "flutter_assets/assets/fonts/Manrope.ttf") }
            .getOrElse { Typeface.create("sans-serif", Typeface.NORMAL) }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        if (Build.VERSION.SDK_INT >= 27) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON)
        }

        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        WindowCompat.setDecorFitsSystemWindows(window, false)
        WindowCompat.getInsetsController(window, window.decorView).apply {
            isAppearanceLightStatusBars = false
            isAppearanceLightNavigationBars = false
        }
    }

    override fun onStart() {
        super.onStart()
        stopObserving = store.observeActive { render() }
        render()
    }

    override fun onStop() {
        stopObserving?.invoke()
        stopObserving = null
        bellMotion?.cancel()
        super.onStop()
    }

    private fun dp(value: Int) = (value * resources.displayMetrics.density).roundToInt()

    private fun TextView.style(size: Float, color: Int, weight: Int) {
        textSize = size
        setTextColor(getColor(color))

        gravity = Gravity.CENTER
        includeFontPadding = false
        if (Build.VERSION.SDK_INT >= 29) breakStrategy = LineBreaker.BREAK_STRATEGY_BALANCED

        typeface = if (Build.VERSION.SDK_INT >= 28) Typeface.create(manrope, weight, false)
            else Typeface.create(manrope, if (weight >= 600) Typeface.BOLD else Typeface.NORMAL)
        fontVariationSettings = "'wght' $weight"
    }

    private fun label(value: String, size: Float, color: Int, weight: Int) = TextView(this).apply {
        text = value
        style(size, color, weight)
        setLineSpacing(dp(2).toFloat(), 1f)
    }

    private fun column() = LinearLayout(this).apply {
        orientation = LinearLayout.VERTICAL
        gravity = Gravity.CENTER
    }

    private fun LinearLayout.add(view: View, gap: Int = 0, width: Int = MATCH_PARENT) {
        addView(view, LinearLayout.LayoutParams(width, WRAP_CONTENT).apply { topMargin = dp(gap) })
    }

    private fun clock() = TextClock(this).apply {
        val locale = resources.configuration.locales[0]
        val pattern = DateFormat.getBestDateTimePattern(locale, "hm")

        format12Hour = SpannableString(pattern).apply {
            val marker = pattern.indexOf('a')
            if (marker >= 0) setSpan(RelativeSizeSpan(.42f), marker, marker + 1, 0)
        }
        format24Hour = DateFormat.getBestDateTimePattern(locale, "Hm")

        setPadding(dp(12), dp(8), dp(12), dp(4))
        style(76f, R.color.nextbell_alarm_ink, 650)
        letterSpacing = -.045f
        maxLines = 1
        setAutoSizeTextTypeUniformWithConfiguration(28, 76, 2, TypedValue.COMPLEX_UNIT_DIP)
    }

    private fun brand(): View {
        val bell = ImageView(this).apply {
            setImageResource(R.drawable.nextbell_alarm_bell)
            setColorFilter(getColor(R.color.nextbell_alarm_apricot))
            rotation = -10f
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
        }

        val brand = LinearLayout(this).apply {
            gravity = Gravity.CENTER
            setPadding(0, dp(20), 0, dp(8))
            addView(bell, LinearLayout.LayoutParams(dp(25), dp(25)).apply { marginEnd = dp(6) })
            addView(label(getString(R.string.nextbell_alarm_brand), 19f, R.color.nextbell_alarm_ink, 750))
        }

        if (ValueAnimator.areAnimatorsEnabled()) {
            bellMotion = ObjectAnimator.ofFloat(bell, View.ROTATION, -10f, 12f, -16f, -10f).apply {
                duration = 400
                start()
            }
        }

        return brand
    }

    private fun reminder(alarms: List<NativeAlarm>): View {
        val alarm = alarms.first()
        val compact = resources.configuration.screenWidthDp < 360 || resources.configuration.fontScale >= 1.5f

        return column().apply {
            setPadding(dp(20), dp(16), dp(20), dp(16))

            if (alarms.size > 1) {
                val count = getString(R.string.nextbell_alarm_count, alarms.size)
                add(label(count, 16f, R.color.nextbell_alarm_apricot, 700))
            }

            add(label(alarm.title, if (compact) 28f else 36f, R.color.nextbell_alarm_ink, 700).apply {
                letterSpacing = -.02f
                ViewCompat.setAccessibilityHeading(this, true)
            }, if (alarms.size > 1) 8 else 0)

            if (alarm.subtitle.isNotBlank()) {
                add(label(alarm.subtitle, 17f, R.color.nextbell_alarm_muted, 500), 10)
            }

            if (alarms.size > 1) {
                val others = alarms.drop(1).joinToString(" · ") { it.title }
                val summary = getString(R.string.nextbell_alarm_others, others)
                add(label(summary, 15f, R.color.nextbell_alarm_muted, 500), 16)
            }
        }
    }

    private fun details(alarms: List<NativeAlarm>): View {
        val logo = brand()
        val time = clock()
        val date = TextClock(this).apply {
            val pattern = DateFormat.getBestDateTimePattern(resources.configuration.locales[0], "EEEEMMMMd")
            format12Hour = pattern
            format24Hour = pattern

            style(17f, R.color.nextbell_alarm_date, 600)
            setPadding(dp(16), 0, dp(16), dp(12))
        }

        val colors = intArrayOf(getColor(R.color.nextbell_alarm_surface), getColor(R.color.nextbell_alarm_sky))
        val sky = GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM, colors)
        val header = column().apply {
            add(logo)
            add(time)
            add(date)
        }

        val harbour = ImageView(this).apply {
            setImageResource(R.drawable.nextbell_alarm_harbour)
            adjustViewBounds = true
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
        }

        val info = reminder(alarms)
        val content = column().apply {
            add(header)
            add(harbour)
            addView(info, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT, 1f))
        }

        val scroll = object : ScrollView(this) {
            init {
                isFillViewport = true
                addView(content)
            }

            // Let the title and any other ringing alarms take priority over the scenery.
            override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
                fun heightOf(view: View): Int {
                    view.measure(widthMeasureSpec, MeasureSpec.makeMeasureSpec(0, MeasureSpec.UNSPECIFIED))
                    return view.measuredHeight
                }

                val room = MeasureSpec.getSize(heightMeasureSpec) - heightOf(info)
                val afterClock = room - heightOf(time)
                val afterScene = afterClock - heightOf(harbour)

                time.isVisible = afterClock >= 0
                harbour.isVisible = afterScene >= 0
                header.background = if (harbour.isVisible) sky else null

                val remaining = if (harbour.isVisible) afterScene else afterClock
                logo.isVisible = remaining >= heightOf(logo) + heightOf(date)
                date.isVisible = logo.isVisible

                super.onMeasure(widthMeasureSpec, heightMeasureSpec)
            }
        }

        if (alarms.size == 1) return scroll

        // Keep the group action reachable without moving either single-alarm button.
        return column().apply {
            setPadding(0, 0, 0, dp(16))
            addView(scroll, LinearLayout.LayoutParams(MATCH_PARENT, 0, 1f))

            add(actionButton(R.string.nextbell_alarm_dismiss_all) {
                store.dismiss(alarms.map { it.id })
            }, 8, WRAP_CONTENT)
        }
    }

    private fun actionButton(label: Int, vararg args: Any, action: () -> Unit) = Button(this).apply {
        val snooze = label == R.string.nextbell_alarm_snooze
        val dismissAll = label == R.string.nextbell_alarm_dismiss_all
        val compact = resources.configuration.screenHeightDp < 480

        val ink = if (snooze) R.color.nextbell_alarm_surface else R.color.nextbell_alarm_ink
        val fill = if (snooze) R.color.nextbell_alarm_periwinkle else R.color.nextbell_alarm_card

        text = getString(label, *args)
        isAllCaps = false
        style(if (dismissAll) 16f else 20f, ink, 700)

        minHeight = dp(if (dismissAll) 56 else 80)
        minimumHeight = minHeight

        if (!dismissAll && resources.configuration.fontScale < 1.5f) {
            val icon = if (snooze) R.drawable.nextbell_alarm_snooze else R.drawable.nextbell_alarm_dismiss
            setCompoundDrawablesRelativeWithIntrinsicBounds(icon, 0, 0, 0)
            compoundDrawableTintList = ColorStateList.valueOf(getColor(ink))
            compoundDrawablePadding = dp(8)

            // Balance the start icon so the label stays centered over the entire tap target.
            val inset = dp(if (compact || resources.configuration.screenWidthDp < 360) 12 else 22)
            val iconWidth = compoundDrawablesRelative[0].intrinsicWidth + compoundDrawablePadding
            setPaddingRelative(inset, dp(12), inset + iconWidth, dp(12))
        } else {
            setPadding(dp(16), dp(10), dp(16), dp(10))
        }

        if (compact && !dismissAll) {
            maxLines = 2
            setAutoSizeTextTypeUniformWithConfiguration(14, 20, 1, TypedValue.COMPLEX_UNIT_SP)
        }

        val shape = GradientDrawable().apply {
            setColor(getColor(fill))
            cornerRadius = dp(28).toFloat()
            if (!snooze) setStroke(dp(1), getColor(R.color.nextbell_alarm_outline))
        }

        stateListAnimator = null
        elevation = 0f
        backgroundTintList = null
        background = RippleDrawable(ColorStateList.valueOf(Color.argb(45, 255, 255, 255)), shape, null)

        setOnClickListener {
            performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
            action()
        }
    }

    private fun controls(alarm: NativeAlarm, multiple: Boolean) = column().apply {
        add(actionButton(R.string.nextbell_alarm_snooze, alarm.snoozeMinutes) {
            runCatching { store.snooze(alarm.id) }.onFailure {
                Toast.makeText(this@AlarmActivity, R.string.nextbell_alarm_access_error, Toast.LENGTH_LONG).show()
            }
        })

        val dismiss = if (multiple) R.string.nextbell_alarm_dismiss_one else R.string.nextbell_alarm_dismiss
        add(actionButton(dismiss) {
            store.dismiss(listOf(alarm.id))
        }, 16)
    }

    private fun render() {
        bellMotion?.cancel()
        // A reused full-screen intent can refer to a different or future alarm.
        val alarms = store.ringing()
        if (alarms.isEmpty()) {
            finish()
            return
        }

        val config = resources.configuration
        val sideBySide = config.screenWidthDp > config.screenHeightDp && config.screenWidthDp >= 480

        // Keep both single-alarm actions outside the scrolling area, even with very long titles.
        val screen = column().apply {
            if (sideBySide) orientation = LinearLayout.HORIZONTAL
            val flexible = if (sideBySide) LinearLayout.LayoutParams(0, MATCH_PARENT, 1f)
                else LinearLayout.LayoutParams(MATCH_PARENT, 0, 1f)
            addView(details(alarms), flexible)

            val buttons = controls(alarms.first(), alarms.size > 1)
            val width = if (sideBySide) config.screenWidthDp / 2 else config.screenWidthDp
            val bottom = when {
                sideBySide -> 12
                config.screenHeightDp < 720 -> 20
                else -> 40
            }

            add(buttons, width = if (width > 520 || sideBySide) dp(width.coerceAtMost(520)) else MATCH_PARENT)
            buttons.setPadding(dp(20), dp(12), dp(20), dp(bottom))
        }

        ViewCompat.setOnApplyWindowInsetsListener(screen) { view, insets ->
            val bars = insets.getInsets(WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.displayCutout())
            view.setPadding(bars.left, bars.top, bars.right, bars.bottom)
            insets
        }

        setContentView(screen)
        ViewCompat.requestApplyInsets(screen)
    }
}
