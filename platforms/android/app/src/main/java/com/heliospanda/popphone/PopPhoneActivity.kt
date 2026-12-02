package com.heliospanda.popphone

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.media.AudioManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.KeyEvent
import android.widget.*

/**
 * PopPhone for Android (Experimental Preview) — Zune-styled button remapper
 * for Native Union POP Phone (USB-C).
 *
 * PRIVACY: Zero RECORD_AUDIO or INTERNET permissions. Pure button-to-app/media mapper.
 */
class PopPhoneActivity : Activity() {

    private val prefsName = "pop_phone_android_prefs"
    private val actions = listOf(
        "media_play_pause" to "播放 / 暂停 (Play/Pause)",
        "chatgpt_app" to "唤起 ChatGPT App",
        "custom_package" to "唤起指定包名应用",
        "disabled" to "不执行操作"
    )

    private var isDark = true
    private var clickCount = 0
    private val handler = Handler(Looper.getMainLooper())
    private var singleRunnable: Runnable? = null

    private lateinit var spSingle: Spinner
    private lateinit var spDouble: Spinner
    private lateinit var spLong: Spinner
    private lateinit var txtStatus: TextView

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val prefs = getSharedPreferences(prefsName, Context.MODE_PRIVATE)
        isDark = prefs.getBoolean("dark_theme", true)
        buildZuneUi()
        loadSavedToUi()
    }

    private fun buildZuneUi() {
        val bg = if (isDark) Color.parseColor("#111113") else Color.parseColor("#F4F3F6")
        val fg = if (isDark) Color.WHITE else Color.parseColor("#141418")
        val magenta = Color.parseColor("#EC008C")

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(bg)
            setPadding(48, 64, 48, 48)
        }

        val title = TextView(this).apply {
            text = "pop phone"
            textSize = 34f
            setTextColor(fg)
            typeface = Typeface.create("sans-serif-thin", Typeface.NORMAL)
        }
        val sub = TextView(this).apply {
            text = "ANDROID EXPERIMENTAL PREVIEW // USB-C HID"
            textSize = 11f
            setTextColor(magenta)
        }
        val themeBtn = Button(this).apply {
            text = if (isDark) "☀ 切换浅色主题" else "☾ 切换深色主题"
            setOnClickListener {
                isDark = !isDark
                getSharedPreferences(prefsName, Context.MODE_PRIVATE).edit().putBoolean("dark_theme", isDark).apply()
                recreate()
            }
        }

        val labels = actions.map { it.second }
        fun makeSpinner(): Spinner = Spinner(this).apply {
            adapter = ArrayAdapter(this@PopPhoneActivity, android.R.layout.simple_spinner_dropdown_item, labels)
        }

        spSingle = makeSpinner()
        spDouble = makeSpinner()
        spLong = makeSpinner()

        txtStatus = TextView(this).apply {
            text = "⚠ 试用版：仅在 macOS 实测。🔒 纯按键映射，无麦克风权限，不存储语音内容。"
            textSize = 12f
            setTextColor(Color.GRAY)
        }

        val btnSave = Button(this).apply {
            text = "保存设置 (SAVE)"
            setBackgroundColor(magenta)
            setTextColor(Color.WHITE)
            setOnClickListener {
                saveDraft()
                txtStatus.text = "✓ 设置已保存生效"
            }
        }

        root.addView(title)
        root.addView(sub)
        root.addView(themeBtn)
        root.addView(TextView(this).apply { text = "\n01 // SINGLE PRESS 单击按键"; setTextColor(fg) })
        root.addView(spSingle)
        root.addView(TextView(this).apply { text = "\n02 // DOUBLE PRESS 双击按键"; setTextColor(fg) })
        root.addView(spDouble)
        root.addView(TextView(this).apply { text = "\n03 // LONG PRESS 长按按键"; setTextColor(fg) })
        root.addView(spLong)
        root.addView(TextView(this).apply { text = "" })
        root.addView(btnSave)
        root.addView(txtStatus)

        setContentView(root)
    }

    private fun loadSavedToUi() {
        val p = getSharedPreferences(prefsName, Context.MODE_PRIVATE)
        spSingle.setSelection(indexForKey(p.getString("single", "media_play_pause")!!))
        spDouble.setSelection(indexForKey(p.getString("double", "chatgpt_app")!!))
        spLong.setSelection(indexForKey(p.getString("long", "chatgpt_app")!!))
    }

    private fun saveDraft() {
        getSharedPreferences(prefsName, Context.MODE_PRIVATE).edit()
            .putString("single", actions[spSingle.selectedItemPosition].first)
            .putString("double", actions[spDouble.selectedItemPosition].first)
            .putString("long", actions[spLong.selectedItemPosition].first)
            .apply()
    }

    private fun indexForKey(key: String): Int =
        actions.indexOfFirst { it.first == key }.coerceAtLeast(0)

    override fun onKeyDown(keyCode: Int, event: KeyEvent?): Boolean {
        if (keyCode == KeyEvent.KEYCODE_HEADSETHOOK || keyCode == KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE) {
            if (event?.isLongPress == true) {
                executeAction(getSaved("long"), "LONG PRESS")
                return true
            }
            clickCount++
            singleRunnable?.let { handler.removeCallbacks(it) }
            if (clickCount >= 2) {
                clickCount = 0
                executeAction(getSaved("double"), "DOUBLE PRESS")
            } else {
                singleRunnable = Runnable {
                    clickCount = 0
                    executeAction(getSaved("single"), "SINGLE PRESS")
                }
                handler.postDelayed(singleRunnable!!, 300)
            }
            return true
        }
        return super.onKeyDown(keyCode, event)
    }

    private fun getSaved(slot: String): String =
        getSharedPreferences(prefsName, Context.MODE_PRIVATE).getString(slot, "media_play_pause") ?: "media_play_pause"

    private fun executeAction(action: String, label: String) {
        txtStatus.text = "⚡ $label → $action"
        when (action) {
            "media_play_pause" -> {
                val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                am.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_DOWN, KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE))
                am.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_UP, KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE))
            }
            "chatgpt_app" -> {
                val intent = packageManager.getLaunchIntentForPackage("com.openai.chatgpt")
                if (intent != null) startActivity(intent)
            }
        }
    }
}
