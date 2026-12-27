package com.kingzcheung.xime.ui

import android.view.inspector.WindowInspector
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.findViewTreeLifecycleOwner
import com.kingzcheung.xime.service.XimeInputMethodService
import android.app.ActivityManager
import android.content.ComponentName
import android.content.Context
import android.os.ParcelFileDescriptor
import android.provider.Settings
import android.text.InputType
import android.view.inputmethod.InputMethodManager
import android.widget.EditText
import androidx.activity.ComponentActivity
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.test.*
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.test.platform.app.InstrumentationRegistry
import com.kingzcheung.xime.rime.RimeConfigHelper
import com.kingzcheung.xime.rime.RimeEngine
import com.kingzcheung.xime.settings.SettingsPreferences
import com.kingzcheung.xime.settings.InputModes
import kotlinx.coroutines.runBlocking
import org.junit.Assert.*
import org.junit.After
import org.junit.Before
import org.junit.Rule
import org.junit.Test

/** Real input connection + complete gestures across the shared literal-input route. */
class LiteralInputModesImeTest {
    @get:Rule val rule = createAndroidComposeRule<ComponentActivity>()
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val context get() = instrumentation.targetContext
    private val engine = RimeEngine.getInstance()
    private lateinit var editor: EditText
    private val swipeDistance get() = 80f * context.resources.displayMetrics.density
    private val imeComponent get() = ComponentName(context, "com.kingzcheung.xime.service.XimeInputMethodService")
    private val imeId get() = imeComponent.flattenToShortString()
    private val inputMethodManager get() = context.getSystemService(InputMethodManager::class.java)
    private var previousEnabledSchemas: List<String>? = null
    private var previousEnabledLanguages: Set<String>? = null
    private var previousSlidePrefs: Map<String, String?> = emptyMap()
    private var previousPunctuationWidth: Boolean? = null
    private var previousAsciiPunct = false
    private var previousFullShape = false
    private var previousIme: String? = null
    private var previouslyEnabled = false
    private var previousSubtype = -1
    private var savedSystemImeState = false

    @Before fun startKeyboard(): Unit = runBlocking {
        val prefs = SettingsPreferences.getPrefsPublic(context)
        previousPunctuationWidth = if (prefs.contains(SettingsPreferences.KEY_PUNCTUATION_FULL_WIDTH))
            prefs.getBoolean(SettingsPreferences.KEY_PUNCTUATION_FULL_WIDTH, false) else null
        previousIme = Settings.Secure.getString(context.contentResolver, Settings.Secure.DEFAULT_INPUT_METHOD)
        previousSubtype = Settings.Secure.getInt(context.contentResolver, Settings.Secure.SELECTED_INPUT_METHOD_SUBTYPE, -1)
        previouslyEnabled = inputMethodManager.enabledInputMethodList.any { it.id == imeId }
        savedSystemImeState = true
        // A service-owned ComposeView outlives a test's ComposeTestRule. Reusing it in the
        // next test would keep the previous rule's disposed recomposer and invisible test root.
        stopKeyboardService()
        val (user, shared) = RimeConfigHelper.initializeRimeDataAsync(context)
        engine.initialize(user, shared)
        // Ensure corner swipes own vertical drags (earlier tests may have left glide/flick enabled).
        val slideKeys = listOf("key_slide_chinese_letters", "key_slide_other_letters", "key_slide_t9")
        previousSlidePrefs = slideKeys.associateWith { prefs.getString(it, null) }
        prefs.edit().apply {
            slideKeys.forEach { putString(it, "CORNER") }
            putBoolean("key_slide_sets", true)
        }.commit()
        // This isolated IME test exercises optional Japanese schemes as well as the defaults.
        previousEnabledLanguages = prefs.getStringSet(com.kingzcheung.xime.settings.LanguagePreferences.KEY, null)?.toSet()
        prefs.edit().putStringSet(com.kingzcheung.xime.settings.LanguagePreferences.KEY,
            setOf(com.kingzcheung.xime.settings.InputLanguage.CHINESE.id,
                com.kingzcheung.xime.settings.InputLanguage.ENGLISH.id,
                com.kingzcheung.xime.settings.InputLanguage.JAPANESE.id)).commit()
        previousEnabledSchemas = com.kingzcheung.xime.settings.SchemaManager.getEnabledSchemas(context)
        com.kingzcheung.xime.settings.SchemaManager.setEnabledSchemas(context,
            previousEnabledSchemas.orEmpty() + listOf("rime_ice", "t9_pinyin", "japanese", "japanese_kana"))
        assertTrue(RimeConfigHelper.ensureDeployment(context))
        assertTrue(engine.ensureSession())
        previousAsciiPunct = engine.getUserConfigBool("var/option/ascii_punct")
        previousFullShape = engine.getUserConfigBool("var/option/full_shape")
        engine.clearQueuedComposition()
        shell("ime enable $imeId")
        shell("ime set $imeId")
        rule.setContent {
            AndroidView(factory = { EditText(it).also { field ->
                editor = field
                field.hint = "字面输入回归"
                field.inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_MULTI_LINE
            } },
                modifier = Modifier.fillMaxWidth().height(120.dp))
        }
        rule.waitUntil(10_000) {
            var ready = false
            rule.runOnUiThread { ready = editor.isAttachedToWindow && editor.hasWindowFocus() }
            ready
        }
        rule.runOnUiThread {
            assertTrue("测试输入框必须取得焦点", editor.requestFocus())
            inputMethodManager.showSoftInput(editor, InputMethodManager.SHOW_IMPLICIT)
        }
        rule.waitUntil(30_000) {
            rule.onAllNodesWithTag("language-key-control", useUnmergedTree = true).fetchSemanticsNodes().isNotEmpty()
        }
    }

    @After fun stopKeyboardAndRestoreSystemIme() {
        if (!savedSystemImeState) return
        try {
            previousEnabledSchemas?.let { com.kingzcheung.xime.settings.SchemaManager.setEnabledSchemas(context, it) }
            SettingsPreferences.getPrefsPublic(context).edit().apply {
                previousSlidePrefs.forEach { (k, v) -> if (v == null) remove(k) else putString(k, v) }
                val prevLangs = previousEnabledLanguages
                if (prevLangs == null) remove(com.kingzcheung.xime.settings.LanguagePreferences.KEY)
                else putStringSet(com.kingzcheung.xime.settings.LanguagePreferences.KEY, prevLangs)
                val previous = previousPunctuationWidth
                if (previous == null) remove(SettingsPreferences.KEY_PUNCTUATION_FULL_WIDTH)
                else putBoolean(SettingsPreferences.KEY_PUNCTUATION_FULL_WIDTH, previous)
            }.commit()
            engine.setUserConfigBool("var/option/ascii_punct", previousAsciiPunct)
            engine.setUserConfigBool("var/option/full_shape", previousFullShape)
            if (::editor.isInitialized) {
                rule.runOnUiThread {
                    inputMethodManager.hideSoftInputFromWindow(editor.windowToken, 0)
                    editor.clearFocus()
                }
            }
            stopKeyboardService()
        } finally {
            if (previouslyEnabled) shell("ime enable $imeId")
            previousIme?.takeIf { it.isNotBlank() }?.let { shell("ime set $it") }
            shell("settings put secure selected_input_method_subtype $previousSubtype")
        }
    }

    @Suppress("DEPRECATION") // Android still exposes this application's own running services.
    private fun stopKeyboardService() {
        val activityManager = context.getSystemService(ActivityManager::class.java)
        // The engine stays resident when Android destroys the IME. Wait for the service that
        // owns the Compose window to finish, so a test cannot reuse the old recomposer.
        val oldService = if (android.os.Build.VERSION.SDK_INT >= 29) rule.runOnUiThread {
            WindowInspector.getGlobalWindowViews().firstNotNullOfOrNull { it.findViewTreeLifecycleOwner() as? XimeInputMethodService }
        } else null
        shell("ime disable $imeId")
        rule.waitUntil(10_000) {
            activityManager.getRunningServices(Int.MAX_VALUE).none { it.service == imeComponent } &&
                (oldService == null || oldService.lifecycle.currentState == Lifecycle.State.DESTROYED)
        }
        // Service removal and delivery of onDestroy happen on different threads. Drain Main
        // before initializing Rime again or allowing this test's recomposer to be disposed.
        instrumentation.waitForIdleSync()
    }

    private fun chooseMode(id: String) {
        rule.chooseModeThroughLanguageAndPanel(id)
    }

    private fun tap(label: String) {
        rule.onNodeWithText(label, ignoreCase = true).performTouchInput { down(center); up() }
    }

    private fun swipeUp(label: String) {
        val distance = swipeDistance
        val up = com.kingzcheung.xime.ui.keyboard.KeyboardInputPreferences.read(context).reverseSymbolSwipe
        rule.onNodeWithText(label, ignoreCase = true).performTouchInput {
            down(center)
            moveTo(center + Offset(0f, if (up) -distance else distance), delayMillis = 120)
            up()
        }
    }

    private fun text(): String {
        var value = ""
        rule.runOnUiThread { value = editor.text.toString() }
        return value
    }

    private fun assertSettled(expected: String) {
        try {
            rule.waitUntil(5000) { text() == expected && engine.getInput().isEmpty() }
        } catch (e: Throwable) {
            throw AssertionError("assertSettled expected='$expected' actualText='${text()}' actualInput='${engine.getInput()}'", e)
        }
        android.os.SystemClock.sleep(350)
        rule.waitForIdle()
        assertEquals(expected, text())
        assertEquals("字面上屏后不能留旧编码", "", engine.getInput())
    }

    @Test fun retiredEditingShortcutDoesNotReappearInTheKeyboard() {
        rule.onNodeWithContentDescription("编辑").assertDoesNotExist()
        rule.onNodeWithTag("menu-item:edit").assertDoesNotExist()
        rule.onNodeWithTag("language-key-control", useUnmergedTree = true).assertIsDisplayed()
    }

    @Test fun punctuationWidthWorksFromMenuIn26Keys() = verifyPunctuationWidth("rime_ice", "，")
    @Test fun punctuationWidthWorksFromMenuInNineKeys() = verifyPunctuationWidth("t9_pinyin", "，")
    @Test fun englishSymbolCategoryKeepsLiteralGlyphsInFullWidthChineseT9() {
        chooseMode("t9_pinyin")
        setWidthFromMenu(true)
        rule.onNodeWithTag("mode-slot-1", false).performTouchInput { click() }
        rule.onNodeWithTag("symbol-category:englishSymbols", true).performScrollTo().performTouchInput { click() }
        rule.waitForIdle()
        tap(".")
        tap(",")
        tap("?")
        assertSettled(".,?")
        // Selecting English symbols must not change the Chinese punctuation preference.
        rule.onNodeWithTag("symbol-category:common", true).performScrollTo().performTouchInput { click() }
        rule.waitForIdle()
        tap("，")
        assertSettled(".,?，")
        rule.onNodeWithTag("mode-slot-1", false).performTouchInput { click() }
        rule.onAllNodesWithText("，").onLast().performTouchInput { click() }
        assertSettled(".,?，，")
    }

    @Test fun englishPunctuationStaysHalfWidthAndOffersNoWidthEntry() {
        chooseMode(InputModes.ENGLISH)
        // 英文（ASCII）模式标点固定半角：菜单里不出现全角／半角入口，
        // 因此也不会出现"点了看不到状态变化、实际却已经改了状态"的情况。
        awaitToolbar()
        rule.onNodeWithTag("toolbar-leading").performClick()
        rule.waitUntil(5000) { rule.onAllNodesWithTag("menu-item:${com.kingzcheung.xime.keyboard.ToolbarButton.SETTINGS.id}").fetchSemanticsNodes().isNotEmpty() }
        // 菜单格子按入口 id 标记（MenuBar `menu-item:${item.id}`）；按显示的字找，「不存在」永远成立，等于没测。
        rule.onNodeWithTag("menu-item:${com.kingzcheung.xime.keyboard.ToolbarButton.FULL_SHAPE.id}").assertDoesNotExist()
        rule.onNodeWithTag("toolbar-button:${com.kingzcheung.xime.keyboard.ToolbarButton.FULL_SHAPE.id}").assertDoesNotExist()
        rule.onNodeWithTag("toolbar-leading").performClick()
        rule.waitForIdle()
        rule.onAllNodesWithText(",").onLast().performTouchInput { click() }
        assertSettled(",")
        tap("a")
        rule.waitUntil(5000) { text().endsWith("a", ignoreCase = true) }
        assertFalse(text().contains('ａ'))
    }
    @Test fun punctuationWidthWorksInJapaneseFlick() = verifyPunctuationWidth("japanese_kana", "、")
    @Test fun punctuationWidthWorksInJapanese26() = verifyPunctuationWidth("japanese", "、")

    @Test fun japaneseSpaceAndDigitsFollowFullWidthIn26Keys() = verifyJapaneseSpaceAndDigits("japanese")
    @Test fun japaneseSpaceAndDigitsFollowFullWidthInKanaKeys() = verifyJapaneseSpaceAndDigits("japanese_kana")

    private fun verifyJapaneseSpaceAndDigits(schema: String) {
        chooseMode(schema)
        setWidthFromMenu(true)
        rule.onNodeWithTag(if (schema == "japanese_kana") "kana-space" else "space-key").performTouchInput { click() }
        assertSettled("　")
        rule.onNodeWithTag(if (schema == "japanese_kana") "kana-number" else "mode-slot-2").performTouchInput { click() }
        tap("１")
        tap("．")
        tap("２")
        assertSettled("　１．２")
        setWidthFromMenu(false)
        tap("3")
        rule.onNodeWithTag(if (schema == "japanese_kana") "kana-space" else "space-key").performTouchInput { click() }
        assertSettled("　１．２3 ")
    }

    /** 轻量包缺整句模型时，顶部提示条会盖住工具栏约 5 秒，等它收起再点。 */
    private fun awaitToolbar() {
        rule.waitUntil(7000) { rule.onAllNodesWithTag("sentence-model-notice").fetchSemanticsNodes().isEmpty() }
        rule.waitForIdle()
    }

    private fun setWidthFromMenu(full: Boolean) {
        awaitToolbar()
        if (rule.onAllNodesWithContentDescription("取消输入").fetchSemanticsNodes().isNotEmpty()) {
            rule.onNodeWithContentDescription("取消输入").performClick()
            rule.waitForIdle()
        }
        val id = com.kingzcheung.xime.keyboard.ToolbarButton.FULL_SHAPE.id
        val toolbarTag = "toolbar-visual:$id"
        val desired = if (full) "全角" else "半角"
        if (rule.onAllNodesWithTag(toolbarTag, useUnmergedTree = true).fetchSemanticsNodes().isNotEmpty()) {
            val isFull = { SettingsPreferences.punctuationFullWidth(context, !engine.getOption("ascii_punct")) }
            if (isFull() != full) rule.onNodeWithTag(toolbarTag, useUnmergedTree = true).performClick()
            rule.waitUntil(5000) { isFull() == full }
            rule.waitForIdle()
            return
        }
        rule.onNodeWithTag("toolbar-leading").performClick()
        val tag = "menu-item:$id"
        rule.waitUntil(5000) { rule.onAllNodesWithTag(tag).fetchSemanticsNodes().isNotEmpty() }
        fun shown() = rule.onNodeWithTag(tag).fetchSemanticsNode().config[androidx.compose.ui.semantics.SemanticsProperties.StateDescription]
        if (shown() != desired) rule.onNodeWithTag(tag).performClick()
        rule.waitUntil(5000) { shown() == desired }
        rule.onNodeWithTag("toolbar-leading").performClick()
        rule.waitForIdle()
    }

    private fun verifyPunctuationWidth(schema: String, commaLabel: String) {
        chooseMode(schema)
        setWidthFromMenu(false)
        rule.onAllNodesWithText(",").onLast().performTouchInput { click() }
        assertSettled(",")
        setWidthFromMenu(true)
        val fullComma = if (schema.startsWith("japanese")) "、" else "，"
        rule.onAllNodesWithText(fullComma).onLast().performTouchInput { click() }
        assertSettled("," + fullComma)
        setWidthFromMenu(false)
        rule.onAllNodesWithText(",").onLast().performTouchInput { click() }
        assertSettled("," + fullComma + ",")
        rule.onNodeWithTag("candidate-expansion").assertDoesNotExist()
        // A separate symbol-page path uses onCommitText; Chinese on-screen symbols commit as-is (ImeTextCommit.keyboardLiteral).
        if (schema != "japanese_kana") {
            rule.onNodeWithTag("mode-slot-1", false).performTouchInput { click() }
            val qm = rule.onAllNodesWithText("?", useUnmergedTree = false)
            val expectedQ = if (qm.fetchSemanticsNodes().isNotEmpty()) {
                qm.onFirst().performTouchInput { click() }
                "?"
            } else {
                rule.onNodeWithText("？", useUnmergedTree = false).performTouchInput { click() }
                "？"
            }
            assertSettled("," + fullComma + "," + expectedQ)
            rule.onNodeWithTag("mode-slot-1", false).performTouchInput { click() }
        }
    }

    @Test fun shiftHoldAndSlideCommitUppercaseThenRestoreLowercaseInEnglish() {
        chooseMode(InputModes.ENGLISH)
        holdShiftAndType("a", "a", "b")
        assertSettled("AAB")
        tap("c")
        rule.waitUntil(5000) { text() == "AABc" }
        slideShiftTo("p")
        rule.waitUntil(5000) { text() == "AABcP" }
        tap("q")
        assertSettled("AABcPq")
    }

    @Test fun shiftHoldAndSlideInChineseReturnToPinyinAfterRelease() {
        chooseMode("rime_ice")
        holdShiftAndType("a", "b")
        rule.waitUntil(5000) { engine.getInput() == "AB" || text() == "AB" }
        slideShiftTo("p")
        rule.waitUntil(5000) { engine.getInput() == "ABP" || text() == "ABP" }
        if (engine.getInput().isNotEmpty()) {
            rule.onNodeWithTag("qwerty-enter-key").performTouchInput { click() }
        }
        assertSettled("ABP")
        tap("n"); tap("i")
        rule.waitUntil(5000) { engine.readPinyinEditSnapshot().firstOrNull() == "ni" }
        assertEquals("松开 Shift 后小写必须继续中文组词", "ABP", text())
        assertTrue(engine.getCandidates().contains("你"))
        engine.clearQueuedComposition()
    }

    private fun holdShiftAndType(vararg letters: String) {
        val shift = rule.onNodeWithTag("shift-key")
        val origin = shift.fetchSemanticsNode().positionOnScreen
        val positions = letters.map { letter ->
            val key = rule.onNodeWithText(letter, ignoreCase = true).fetchSemanticsNode()
            key.positionOnScreen + Offset(key.size.width / 2f, key.size.height / 2f) - origin
        }
        shift.performTouchInput {
            down(0, center)
            positions.forEach { position -> down(1, position); up(1); advanceEventTime(50) }
            up(0)
        }
    }

    private fun slideShiftTo(letter: String) {
        val shift = rule.onNodeWithTag("shift-key")
        val origin = shift.fetchSemanticsNode().positionOnScreen
        val key = rule.onNodeWithText(letter, ignoreCase = true).fetchSemanticsNode()
        val target = key.positionOnScreen + Offset(key.size.width / 2f, key.size.height / 2f) - origin
        shift.performTouchInput { down(center); moveTo(target, delayMillis = 150); up() }
    }

    @Test fun englishTypedWordThenSwipeDigitDoesNotRepeatTheWord() {
        chooseMode(InputModes.ENGLISH)
        listOf("h", "i").forEach(::tap)
        rule.waitUntil(5000) { text().equals("hi", ignoreCase = true) }
        val word = text()
        swipeUp("q")
        assertSettled(word + "1")
        tap("w")
        rule.waitUntil(5000) { text().equals(word + "1w", ignoreCase = true) }
        assertEquals("", engine.getInput())
    }

    @Test fun japaneseUppercaseKatakanaSurvivesFollowingSwipeDigit() {
        chooseMode("japanese")
        setWidthFromMenu(false)
        rule.onNodeWithText("q", ignoreCase = false).assertExists()
        rule.onNodeWithTag("shift-key").performTouchInput { down(center); up() }
        "KATA".forEach { tap(it.toString()) }
        rule.waitUntil(10_000) { engine.getComposition().preedit.replace(" ", "") == "カタ" }
        swipeUp("Q")
        // Uppercase input + digit keeps capitals per screenDigitKeepsCapitals (#528) and clears composition.
        rule.waitUntil(5000) { (text() == "KATA1" || text() == "カタ1") && engine.getInput().isEmpty() }
        tap("K"); tap("A")
        rule.waitUntil(5000) { engine.getComposition().preedit.replace(" ", "") == "カ" }
        assertFalse("上滑不能混入 q 编码", engine.getInput().contains("q", ignoreCase = true))
        engine.clearQueuedComposition()
    }

    @Test fun t9CandidateThenDigitThenImmediateNextKeyKeepsOnlyNewCode() {
        chooseMode("t9_pinyin")
        tap("ABC")
        rule.waitUntil(5000) { engine.getInput().isNotEmpty() && engine.getCandidates().isNotEmpty() }
        val previousCandidate = engine.getCandidates().first()
        swipeUp("DEF")
        assertSettled(previousCandidate + "3")
        tap("GHI")
        rule.waitUntil(5000) { engine.getInput() == "4" }
        val secondCandidate = engine.getCandidates().first()
        // Send the next touch immediately, before waiting for Compose/service work to settle.
        val digitNode = rule.onNodeWithText("ABC", ignoreCase = true)
        val digitBounds = digitNode.fetchSemanticsNode().boundsInRoot
        val digit = digitBounds.center - digitBounds.topLeft
        val next = rule.onNodeWithText("JKL", ignoreCase = true).fetchSemanticsNode().boundsInRoot.center - digitBounds.topLeft
        val distance = swipeDistance
        val up = com.kingzcheung.xime.ui.keyboard.KeyboardInputPreferences.read(context).reverseSymbolSwipe
        digitNode.performTouchInput {
            down(digit)
            moveTo(digit + Offset(0f, if (up) -distance else distance), delayMillis = 120)
            up()
            advanceEventTime(1)
            down(next)
            up()
        }
        rule.waitUntil(5000) { engine.getInput() == "5" }
        android.os.SystemClock.sleep(350)
        rule.waitForIdle()
        assertEquals("延迟的清空不能删除新九键输入", "5", engine.getInput())
        assertEquals(previousCandidate + "3" + secondCandidate + "2", text())
        engine.clearQueuedComposition()
    }

    private fun shell(command: String) = ParcelFileDescriptor.AutoCloseInputStream(
        instrumentation.uiAutomation.executeShellCommand(command)
    ).bufferedReader().use { it.readText() }
}
