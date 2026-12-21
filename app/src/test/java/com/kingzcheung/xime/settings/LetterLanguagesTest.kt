package com.kingzcheung.xime.settings

import java.io.File
import java.security.MessageDigest
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import org.mockito.kotlin.mock
import org.mockito.kotlin.whenever

/**
 * 韩语：一种独立语言，字母逐字上屏（韩语拼音节），默认不启用，有语音识别；
 * 补全词表在商店里下载，不进安装包。
 */
class LetterLanguagesTest {
    @get:Rule val temp = TemporaryFolder()

    private fun repoFile(rel: String) = listOf(File(rel), File("app/$rel"), File("../$rel")).first { it.isFile }
    private val yaml by lazy { repoFile("src/main/assets/xime.yaml").readText() }

    @After fun reset() {
        LetterLayouts.setForTest(InputLanguage.KOREAN, null)
        KeysConfigHelper.setActiveKeyboardSchema("")
        KeysConfigHelper.clearSchemaBindingsForTest()
    }

    @Test fun `each is its own language typed directly`() {
        for (letters in LetterLanguage.entries) {
            val profile = InputProfiles.describe(letters.schemaId)
            assertEquals(letters.schemaId, letters.language, profile.language)
            assertEquals(letters.schemaId, InputScheme.DIRECT, profile.scheme)
            assertEquals(EngineProfile.Rime(letters.schemaId), profile.engineProfile)
            assertTrue(letters.language.typesLettersDirectly)
            assertEquals(LayoutKind.ALPHABETIC, InputProfiles.resolveLayout(letters.keyboard).kind)
        }
        assertTrue(InputLanguage.ENGLISH.typesLettersDirectly)
        assertFalse(InputLanguage.CHINESE.typesLettersDirectly)
        assertFalse(InputLanguage.JAPANESE.typesLettersDirectly)
        assertEquals("두벌식", InputProfiles.resolveLayout("dubeolsik_korean").displayName)
    }

    @Test fun `offered off by default with no speech recognizer`() {
        val fresh = setOf(InputLanguage.CHINESE, InputLanguage.ENGLISH)
        for (letters in LetterLanguage.entries) {
            assertTrue(letters.language in InputLanguage.supported)
            assertTrue(letters.language in InputLanguage.speech)
            assertEquals(fresh + letters.language, LanguagePreferences.withSchemaLanguage(fresh, letters.schemaId))
            assertFalse(letters.schemaId in CyimeInputDefaults.recommended)
        }
        assertEquals(listOf(InputLanguage.CHINESE, InputLanguage.ENGLISH, InputLanguage.JAPANESE, InputLanguage.KOREAN), InputLanguage.speech)
    }

    @Test fun `schemas are bundled and only mark the language`() {
        for (letters in LetterLanguage.entries) {
            val schema = repoFile("src/main/assets/rime_letters/${letters.schemaId}.schema.yaml").readText()
            assertTrue(schema.contains("schema_id: ${letters.schemaId}"))
            // 没有词典就不需要编译产物；字母不进 Rime。
            assertFalse(schema.contains("translator:"))
            assertFalse(schema.contains("speller"))
        }
        assertTrue(repoFile("build-logic/tasks-rime-manifest.gradle.kts").readText()
            .contains("\"rime_letters\" to file(\"src/main/assets/rime_letters\")"))
        assertTrue("rime_letters" in SchemaManifestManager.bundledAssetRoots)
        // 词表不进安装包：assets 里没有，商店目录里有。
        assertFalse(File(repoFile("src/main/assets/xime.yaml").parentFile, "korean").exists())
    }

    @Test fun `word lists are market downloads matching the files in tools`() {
        for (letters in LetterLanguage.entries) {
            val id = letters.wordsModel ?: continue
            val model = assertNotNullAndGet(com.kingzcheung.xime.model.BuiltinModelCatalog.models.firstOrNull { it.id == id }, id)
            val file = model.versions.first().files.single()
            assertEquals(letters.wordsFile, file.name)
            val source = repoFile("../tools/wordlists/${file.name}")
            assertEquals(file.name, source.length(), file.sizeBytes)
            val hash = MessageDigest.getInstance("SHA-256").digest(source.readBytes()).joinToString("") { "%02x".format(it) }
            assertEquals(file.name, hash, file.sha256)
            assertTrue(file.name, file.downloadUrl.startsWith("https://github.com/Cyletix/CyIME/releases/download/models/"))
            assertTrue(file.name, file.mirrors.any { it.startsWith(com.kingzcheung.xime.model.DownloadMirrors.CYIME_MODELSCOPE) })
        }
        assertEquals("words-ko", LetterLanguage.KOREAN.wordsModel)
    }

    private fun <T> assertNotNullAndGet(value: T?, message: String): T { assertNotNull(message, value); return value!! }

    @Test fun `keyboards carry their letters and long presses`() {
        val bindings = KeysConfigHelper.parseSchemaBindingsYamlText(yaml)
        for (letters in LetterLanguage.entries) assertEquals(letters.keyboard, bindings[letters.schemaId])
        val korean = requireNotNull(KeysConfigHelper.parseKeyboardLayoutYamlText(yaml, "dubeolsik_korean"))
        assertEquals(listOf("ㅂㅈㄷㄱㅅㅛㅕㅑㅐㅔ", "ㅁㄴㅇㄹㅎㅗㅓㅏㅣ", "ㅋㅌㅊㅍㅠㅜㅡ"), korean.map { it.joinToString("") })
        val expected = mapOf("dubeolsik_korean" to mapOf("ㄱ" to "ㄲ", "ㅂ" to "ㅃ", "ㅔ" to "ㅖ"))
        for ((section, accents) in expected) {
            val keys = requireNotNull(KeysConfigHelper.parseKeyboardYamlSection(yaml, section))
            val letters = LetterLanguage.entries.single { it.keyboard == section }
            accents.forEach { (key, accent) ->
                assertEquals("$section $key", accent, keys[key]?.longPress?.values?.firstOrNull()?.label)
                // 长按出的字母都是这个语言的字母：选中后当作字母打进词里。
                assertTrue("$section $accent", accent in letters.extraLetters)
            }
            // 字母键的角标不在 yaml 里配：和英文键盘同一规则。
            val rows = requireNotNull(KeysConfigHelper.parseKeyboardLayoutYamlText(yaml, section))
            for (key in rows.flatten()) assertNull("$section $key", keys[key]?.swipeUp)
        }
    }

    private fun loadKeyboards() {
        val assets = mock<android.content.res.AssetManager>()
        whenever(assets.open("xime.yaml")).thenAnswer { yaml.byteInputStream() }
        whenever(assets.open("xime.custom.yaml")).thenThrow(java.io.IOException("No custom override"))
        val context = mock<android.content.Context>()
        whenever(context.assets).thenReturn(assets)
        whenever(context.filesDir).thenReturn(temp.root)
        whenever(context.getSharedPreferences("kime_settings", android.content.Context.MODE_PRIVATE))
            .thenReturn(mock<android.content.SharedPreferences>())
        KeysConfigHelper.loadConfig(context)
    }

    @Test fun `korean corners follow the position on the 26 keys`() {
        loadKeyboards()
        for (letters in LetterLanguage.entries) {
            KeysConfigHelper.setActiveKeyboardSchema(letters.schemaId)
            val rows = KeysConfigHelper.getKeyRows(false)
            rows.forEachIndexed { row, keys ->
                keys.forEachIndexed { column, key ->
                    val owner = QwertySwipeSymbols.rows.getOrNull(row)?.getOrNull(column)?.toString()
                    val gesture = KeysConfigHelper.getKeyGesture(key, false)
                    assertEquals("$key", owner?.let { QwertySwipeSymbols.up(true).getValue(it) }, gesture?.swipeUp?.value)
                    assertEquals("$key", owner?.let { QwertySwipeSymbols.down(true).getValue(it) }, gesture?.swipeDown?.value)
                }
            }
        }
        KeysConfigHelper.setActiveKeyboardSchema(LetterLanguage.KOREAN.schemaId)
        assertEquals("1", KeysConfigHelper.getKeyGesture("ㅂ", false)?.swipeUp?.value)
        KeysConfigHelper.setActiveKeyboardSchema("rime_ice")
        assertEquals("", KeysConfigHelper.longPressLetters(isAsciiMode = false))
    }
}
