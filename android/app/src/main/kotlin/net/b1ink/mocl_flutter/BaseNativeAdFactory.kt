package net.b1ink.mocl_flutter

import android.content.Context
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.text.TextUtils
import android.util.TypedValue
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.widget.FrameLayout
import android.widget.TextView
import io.flutter.FlutterInjector
import io.flutter.embedding.android.FlutterView
import io.flutter.plugin.platform.PlatformViewWrapper
import io.flutter.plugins.googlemobileads.NativeAdFactory
import kotlin.math.roundToInt

/**
 * 앱 화면과 같은 글꼴 · 색으로 네이티브 광고를 그리는 팩토리들의 공통 도우미.
 *
 * 글자 크기 · 색 · 줄 높이는 Dart 쪽 스타일이 `customOptions` 로 넘긴다.
 * Dart 가 같은 값으로 광고 높이를 미리 계산하므로, 각 줄의 높이는 넘어온 값에 고정한다.
 */
abstract class BaseNativeAdFactory(protected val context: Context) : NativeAdFactory {
    private val typefaces = HashMap<Int, Typeface>()

    /**
     * `{prefix}Size` · `{prefix}Color` · `{prefix}Weight` 로 꾸민 텍스트. 기본은 한 줄.
     * 높이는 부르는 쪽이 `{prefix}LineHeight` × 줄 수로 고정한다.
     */
    protected fun textView(o: Map<String, Any>, prefix: String, lines: Int = 1) = TextView(context).apply {
        setTextSize(TypedValue.COMPLEX_UNIT_DIP, o.num("${prefix}Size"))
        setTextColor(o.color("${prefix}Color"))
        typeface = pretendard(o.num("${prefix}Weight").toInt())
        includeFontPadding = false
        maxLines = lines
        isSingleLine = lines == 1
        ellipsize = TextUtils.TruncateAt.END
        gravity = if (lines == 1) Gravity.CENTER_VERTICAL else Gravity.TOP
        textAlignment = View.TEXT_ALIGNMENT_VIEW_START
    }

    /** 광고임을 밝히는 "광고" 배지(Ad attribution). 목록의 답글 배지와 같은 모양. */
    protected fun adBadge(o: Map<String, Any>) = textView(o, "badge").apply {
        text = "광고"
        val padH = dp(7f)
        val padV = dp(1.5f)
        setPadding(padH, padV, padH, padV)
        background = pill(o.color("badgeBackground"))
    }

    protected fun pill(color: Int) = GradientDrawable().apply {
        cornerRadius = dp(999f).toFloat()
        setColor(color)
    }

    /**
     * Flutter 에셋으로 번들된 Pretendard 가변 폰트를 그대로 쓴다. 굵기마다 한 번만 만든다.
     * 가변 축 지정(`wght`)은 API 26 부터라, 그 아래는 기본 굵기(400)에 굵은 글꼴만 흉내 낸다.
     */
    protected fun pretendard(weight: Int): Typeface = typefaces.getOrPut(weight) {
        runCatching {
            val key = FlutterInjector.instance().flutterLoader()
                .getLookupKeyForAsset("fonts/pretendard/PretendardVariable.ttf")
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Typeface.Builder(context.assets, key)
                    .setFontVariationSettings("'wght' $weight")
                    .setWeight(weight)
                    .build()
            } else {
                val base = Typeface.createFromAsset(context.assets, key)
                if (weight >= 600) Typeface.create(base, Typeface.BOLD) else base
            }
        }.getOrDefault(Typeface.DEFAULT)
    }

    /**
     * 광고 위에서 시작한 터치가 화면 좌표 그대로 Flutter 에 가게 한다.
     *
     * 광고 뷰는 엔진의 [PlatformViewWrapper] 안에 들어가고, 래퍼가 터치를 가로채 "뷰 기준 좌표 + 래퍼 위치"
     * 로 화면 좌표를 되살려 Flutter 에 보낸다. 그런데 목록이 스크롤되면 래퍼가 움직이고, 엔진이 더하는 위치
     * (`left` · `top`, MOVE 는 직전 이벤트 때의 값)와 실제 배치가 어긋나서 좌표가 튄다 — 광고 행을 잡고
     * 넘기면 목록이 위아래로 떨린다(Flutter 3.50 실측: 한 방향 스와이프에 +60dp 되돌아감 · -200dp 건너뜀).
     *
     * 화면 기준 좌표(raw)는 뷰가 움직여도 맞다. 래퍼가 처리하기 직전에(터치 리스너) 이벤트 좌표를
     * "raw − 래퍼가 더할 값" 으로 바꿔 두면 래퍼의 계산 결과가 raw 와 같아진다.
     * 래퍼가 더할 값은 엔진과 같은 규칙으로 따라간다(`PlatformViewWrapper.onTouchEvent`).
     * 엔진 코드가 바뀌어 규칙이 달라지면 이 보정도 같이 봐야 한다.
     *
     * 이벤트를 따로 만들어 `FlutterView` 에 보내지 말 것 — 래퍼의 터치 처리만 원본 이벤트를 추적하고
     * (`trackMotionEvents`), 추적이 없으면 엔진이 광고 뷰에 합성 이벤트를 보내 광고 SDK 가
     * "Invalid click coordinates" 로 본다(클릭 좌표가 광고 밖으로 계산된다).
     * 래퍼를 쓰지 않는 방식(Hybrid Composition 폴백)이면 아무것도 하지 않는다.
     */
    protected fun <T : View> T.keepTouchPositionWhileScrolling(): T = apply {
        addOnAttachStateChangeListener(object : View.OnAttachStateChangeListener {
            override fun onViewAttachedToWindow(view: View) {
                var parent = view.parent
                while (parent != null && parent !is PlatformViewWrapper) parent = parent.parent
                val wrapper = parent as? PlatformViewWrapper ?: return
                val flutterView = wrapper.parent as? FlutterView ?: return
                val origin = IntArray(2)
                var prevLeft = 0
                var prevTop = 0
                wrapper.setOnTouchListener { _, event ->
                    val params = wrapper.layoutParams as? FrameLayout.LayoutParams
                    if (params != null) {
                        val left = params.leftMargin
                        val top = params.topMargin
                        // 엔진이 이 이벤트에 더할 위치.
                        val addLeft: Int
                        val addTop: Int
                        when (event.action) {
                            MotionEvent.ACTION_MOVE -> {
                                addLeft = prevLeft
                                addTop = prevTop
                                prevLeft = left
                                prevTop = top
                            }
                            MotionEvent.ACTION_DOWN -> {
                                prevLeft = left
                                prevTop = top
                                addLeft = left
                                addTop = top
                            }
                            else -> {
                                addLeft = left
                                addTop = top
                            }
                        }
                        flutterView.getLocationOnScreen(origin)
                        event.offsetLocation(
                            event.rawX - origin[0] - addLeft - event.x,
                            event.rawY - origin[1] - addTop - event.y,
                        )
                    }
                    false // 래퍼가 이어서 처리한다(원본 이벤트 추적 포함).
                }
            }

            override fun onViewDetachedFromWindow(view: View) = Unit
        })
    }

    protected fun dp(value: Float): Int =
        TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, value, context.resources.displayMetrics).roundToInt()

    protected fun Map<String, Any>.num(key: String): Float = (this[key] as? Number)?.toFloat() ?: 0f

    protected fun Map<String, Any>.numOr(key: String, fallback: Float): Float =
        (this[key] as? Number)?.toFloat() ?: fallback

    // Dart 의 ARGB 는 32비트 부호 없는 값이라 Long 으로 넘어온다.
    protected fun Map<String, Any>.color(key: String): Int = (this[key] as? Number)?.toInt() ?: 0
}
