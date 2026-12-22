package com.kingzcheung.xime.settings

import com.kingzcheung.xime.ui.keyboard.isHandwritingSchema
import com.kingzcheung.xime.ui.keyboard.isStrokeSchema
import com.kingzcheung.xime.ui.keyboard.isT9Schema
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

/**
 * 合并键布局（17/18 键等）测试：
 * 1. xime.yaml 嵌套 rows 解析（子数组 → 拼接 ID）
 * 2. 前端键位分组与 Rime 方案 xlit 映射串的一致性
 *
 * 17/18 键示例供市场分发；一致性校验守护实际方案与前端分组。
 */
class KeyboardMergedLayoutTest {

    // ── 嵌套 rows 解析 ──

    @Test
    fun `扁平 rows 解析不受影响`() {
        val yaml = """
            keyboard:
              qwerty:
                layout:
                  rows:
                    - [q, w, e, r, t, y, u, i, o, p]
                    - [a, s, d, f, g, h, j, k, l]
                    - [z, x, c, v, b, n, m]
        """.trimIndent()
        val rows = KeysConfigHelper.parseKeyboardLayoutYamlText(yaml, "qwerty")
        assertEquals(
            listOf(
                listOf("q", "w", "e", "r", "t", "y", "u", "i", "o", "p"),
                listOf("a", "s", "d", "f", "g", "h", "j", "k", "l"),
                listOf("z", "x", "c", "v", "b", "n", "m"),
            ),
            rows,
        )
    }

    @Test
    fun `嵌套子数组解析为拼接 ID`() {
        val yaml = """
            keyboard:
              qwerty_17:
                layout:
                  rows:
                    - [[q, w], [e, r], [t, y], [u, i], [o, p]]
                    - [[a, s], [d, f], [g, h], [j, k], [l]]
                    - [[z, x], [c, v], [b, n], [m]]
        """.trimIndent()
        val rows = KeysConfigHelper.parseKeyboardLayoutYamlText(yaml, "qwerty_17")
        assertEquals(
            listOf(
                listOf("qw", "er", "ty", "ui", "op"),
                listOf("as", "df", "gh", "jk", "l"),
                listOf("zx", "cv", "bn", "m"),
            ),
            rows,
        )
    }

    @Test
    fun `单字母与子数组混排行解析`() {
        val yaml = """
            keyboard:
              qwerty_17:
                layout:
                  rows:
                    - [[q, w], [e, r], t, y, [u, i], [o, p]]
                    - z, [x, c], v, [b, n], m
        """.trimIndent()
        val rows = KeysConfigHelper.parseKeyboardLayoutYamlText(yaml, "qwerty_17")
        assertEquals(
            listOf(
                listOf("qw", "er", "t", "y", "ui", "op"),
                listOf("z", "xc", "v", "bn", "m"),
            ),
            rows,
        )
    }

    @Test
    fun `section 缺失返回 null`() {
        assertNull(KeysConfigHelper.parseKeyboardLayoutYamlText("keyboard:\n  t9:\n    side_symbols: []", "qwerty_17"))
    }

    // ── 方案 → section 映射 ──
    // 绑定仅认 schemas 声明，代码不做 id 关键字猜测；单测环境无 Context 未加载
    // xime.yaml，mergedSectionForSchema 恒为 null（全键盘），
    // 声明路径由 resolveMergedSection / parseSchemaBindingsYamlText 用例覆盖。

    @Test
    fun `已声明的方案解析到对应 section`() {
        val bindings = mapOf(
            "pinyin_17jian" to "qwerty_17",
            "pinyin_18jian" to "qwerty_18",
            "double_pinyin_lxsq17" to "qwerty_lxsq17",
        )
        assertEquals("qwerty_17", KeysConfigHelper.resolveMergedSection("pinyin_17jian", bindings))
        assertEquals("qwerty_18", KeysConfigHelper.resolveMergedSection("pinyin_18jian", bindings))
        assertEquals("qwerty_lxsq17", KeysConfigHelper.resolveMergedSection("double_pinyin_lxsq17", bindings))
    }

    @Test
    fun `未声明的方案一律全键盘`() {
        assertNull(KeysConfigHelper.mergedSectionForSchema("pinyin_simp"))
        assertNull(KeysConfigHelper.mergedSectionForSchema("t9_pinyin"))
        assertNull(KeysConfigHelper.mergedSectionForSchema("wubi86"))
        assertNull(KeysConfigHelper.mergedSectionForSchema(""))
        // id 含 17jian 关键字但未声明 → 同样全键盘（代码不做关键字猜测）
        assertNull(KeysConfigHelper.mergedSectionForSchema("wanxiang_17jian"))
    }

    // ── schemas 绑定声明 ──

    @Test
    fun `schemas 声明解析为绑定表`() {
        val yaml = """
            keyboard:
              qwerty_17:
                schemas: [pinyin_17jian, my_17jian]
                layout:
                  rows:
                    - [[q, w]]
              qwerty_20:
                schemas:
                  - pinyin_20jian
              t9:
                side_symbols: ["，"]
        """.trimIndent()
        val bindings = KeysConfigHelper.parseSchemaBindingsYamlText(yaml)
        assertEquals("qwerty_17", bindings["pinyin_17jian"])
        assertEquals("qwerty_17", bindings["my_17jian"])
        assertEquals("qwerty_20", bindings["pinyin_20jian"])
        assertEquals(3, bindings.size)
    }

    @Test
    fun `无 schemas 声明的 section 不产生绑定`() {
        val yaml = """
            keyboard:
              qwerty:
                layout:
                  rows:
                    - [q, w]
              t9:
                side_symbols: ["，"]
        """.trimIndent()
        assertTrue(KeysConfigHelper.parseSchemaBindingsYamlText(yaml).isEmpty())
    }

    @Test
    fun `绑定声明是唯一来源不做关键字猜测`() {
        val bindings = mapOf("my_layout" to "qwerty_20")
        // 已声明的方案按绑定走，即使 id 不含任何关键字
        assertEquals("qwerty_20", KeysConfigHelper.resolveMergedSection("my_layout", bindings))
        // 未声明 → null（全键盘），即使 id 含 17jian/t9 关键字
        assertNull(KeysConfigHelper.resolveMergedSection("wanxiang_17jian", bindings))
        assertNull(KeysConfigHelper.resolveMergedSection("t9_pinyin", bindings))
    }

    @Test
    fun `九键笔画手写判断无代码硬编码`() {
        // 绑定缓存是进程级状态，同 JVM 的其他用例（ZimeResearchPresetTest /
        // KeysConfigLayoutReloadTest）会通过 loadConfig 写入它；这里显式清空，
        // 断言的才是"识别只能来自 schemas 声明"，而不是用例执行顺序。
        KeysConfigHelper.clearSchemaBindingsForTest()
        // 单测环境未加载绑定（无 Context），任何 id（含内置 t9_pinyin/stroke/handwriting）
        // 都不应被识别为九键/笔画/手写——识别只能来自 schemas 声明
        assertFalse(isT9Schema("t9_pinyin"))
        assertFalse(isT9Schema("wanxiang_t9"))
        assertFalse(isStrokeSchema("stroke"))
        assertFalse(isHandwritingSchema("handwriting"))
        assertFalse(isT9Schema(""))
    }

    @Test
    fun `内置 xime yaml 三个布局均声明 schemas 绑定`() {
        val bindings = KeysConfigHelper.parseSchemaBindingsYamlText(ximeYamlText())
        assertEquals("qwerty_17", bindings["pinyin_17jian"])
        assertEquals("qwerty_18", bindings["pinyin_18jian"])
        assertEquals("qwerty_lxsq17", bindings["double_pinyin_lxsq17"])
    }

    @Test
    fun `t9 stroke handwriting 的绑定不进入合并键行布局`() {
        val bindings = mapOf(
            "t9_pinyin" to "t9",
            "stroke" to "stroke",
            "handwriting" to "handwriting",
            "pinyin_17jian" to "qwerty_17",
        )
        assertNull(KeysConfigHelper.resolveMergedSection("t9_pinyin", bindings))
        assertNull(KeysConfigHelper.resolveMergedSection("stroke", bindings))
        assertNull(KeysConfigHelper.resolveMergedSection("handwriting", bindings))
        assertEquals("qwerty_17", KeysConfigHelper.resolveMergedSection("pinyin_17jian", bindings))
    }

    @Test
    fun `内置 xime yaml 声明 t9 stroke handwriting 绑定`() {
        val bindings = KeysConfigHelper.parseSchemaBindingsYamlText(ximeYamlText())
        assertEquals("t9", bindings["t9_pinyin"])
        assertEquals("t9", bindings["t9"])
        assertEquals("t9", bindings["wanxiang_t9"])
        assertEquals("t9", bindings["t9_flypy"])
        assertEquals("stroke", bindings["stroke"])
        assertEquals("handwriting", bindings["handwriting"])
    }

    // ── 前端分组 ↔ Rime xlit 映射一致性 ──

    /** 定位仓库内文件（单测 workingDir 可能是模块目录或仓库根目录，逐级向上查找）。 */
    private fun repoFile(rel: String): File {
        var dir: File? = File(System.getProperty("user.dir")).absoluteFile
        while (dir != null) {
            File(dir, rel).takeIf { it.exists() }?.let { return it }
            File(dir, "app/$rel").takeIf { it.exists() }?.let { return it }
            dir = dir.parentFile
        }
        error("file not found: $rel")
    }

    private fun ximeYamlText(): String =
        repoFile("src/main/assets/xime.yaml").readText()

    private fun schemaExampleText(schemaId: String): String =
        repoFile("docs/schemas_examples/$schemaId.schema.yaml").readText()

    /** 从合并键方案 schema 提取 xlit 映射：字母 → 代表字母。 */
    private fun xlitMap(schemaText: String): Map<Char, Char> {
        val xlit = Regex("""xlit/([A-Z]{26})/([a-z]{26})/""").find(schemaText)
            ?: error("xlit missing in schema")
        val (source, target) = xlit.destructured
        assertEquals("xlit 源串应为 26 个大写字母", "QWERTYUIOPASDFGHJKLZXCVBNM", source)
        assertEquals("xlit 目标串长度应为 26", 26, target.length)
        return source.zip(target).toMap().mapKeys { it.key.lowercaseChar() }
    }

    private fun ambiguousTapMap(schemaText: String): Map<Char, Char> {
        val mapping = ('a'..'z').associateWith { it }.toMutableMap()
        schemaText.lineSequence().filter { it.contains("derive/^(.{0})[") }.forEach { rule ->
            val group = rule.substringAfter("})[").substringBefore("]")
            val token = rule.substringAfter("/\$1").first()
            assertTrue("Ambiguous tokens must not collide with exact lowercase letters", token.isUpperCase())
            group.forEach { mapping[it] = token.lowercaseChar() }
        }
        return mapping
    }

    /** 从行布局推导合并分组：每个字母 → 所在组 ID 的首字母（代表字母）。 */
    private fun representativeMap(rows: List<List<String>>): Map<Char, Char> =
        rows.flatten().flatMap { id -> id.map { it to id.first() } }.toMap()

    @Test
    fun `17键前端分组与 Rime xlit 映射一致`() {
        val rows = KeysConfigHelper.parseKeyboardLayoutYamlText(ximeYamlText(), "qwerty_17")
            ?: error("xime.yaml 缺少 qwerty_17 rows")
        assertEquals(17, rows.flatten().size)
        assertEquals(representativeMap(rows), xlitMap(schemaExampleText("pinyin_17jian")))
    }

    @Test
    fun `18键前端分组与 Rime xlit 映射一致`() {
        val rows = KeysConfigHelper.parseKeyboardLayoutYamlText(ximeYamlText(), "qwerty_18")
            ?: error("xime.yaml 缺少 qwerty_18 rows")
        assertEquals(18, rows.flatten().size)
        assertEquals(representativeMap(rows), xlitMap(schemaExampleText("pinyin_18jian")))
    }

    @Test
    fun `17和18键参考映射保留合并键代表字母`() {
        assertTrue(
            schemaExampleText("pinyin_17jian")
                .contains("xlit/QWERTYUIOPASDFGHJKLZXCVBNM/qwwrryyiooassffhjjlzxxvbbm"),
        )
        assertTrue(
            schemaExampleText("pinyin_18jian")
                .contains("xlit/QWERTYUIOPASDFGHJKLZXCVBNM/qwwrryuiipassffhjjlzxxvbbm"),
        )
    }

    // ── 手势配置完整性 ──

    @Test
    fun `合并键布局不在 yaml 里配角标，统一按 MergedKeySymbols 的读顺序排`() {
        // 角标由 MergedKeySymbols 统一给出（CornerHintConsistencyTest 逐个布局核对），yaml 里写了就会顶替预设。
        for (section in listOf("qwerty_17", "qwerty_18")) {
            val yaml = ximeYamlText()
            val rows = KeysConfigHelper.parseKeyboardLayoutYamlText(yaml, section)
                ?: error("xime.yaml 缺少 $section rows")
            val gestures = KeysConfigHelper.parseKeyboardYamlSection(yaml, section)
                ?: error("xime.yaml 缺少 $section keys")
            for (key in rows.flatten()) {
                assertTrue("$section 的按键 $key 不该在 yaml 里配 swipe_up",
                    gestures[key.lowercase()]?.swipeUp == null && gestures[key.lowercase()]?.swipeDown == null)
            }
            val keys = rows.flatten().map { it.lowercase() }
            val up = MergedKeySymbols.up(keys)
            assertEquals("$section 前 10 个键是 1-0", "1234567890", keys.take(10).joinToString("") { up.getValue(it) })
        }
    }
}
