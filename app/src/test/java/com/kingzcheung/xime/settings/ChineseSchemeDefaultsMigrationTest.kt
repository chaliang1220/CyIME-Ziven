package com.kingzcheung.xime.settings

import android.app.Application
import androidx.test.core.app.ApplicationProvider
import com.kingzcheung.xime.CoroutineTestRule
import com.kingzcheung.xime.viewmodel.SchemaSettingsViewModel
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.async
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import org.junit.Assert.*
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = Application::class)
class ChineseSchemeDefaultsMigrationTest {
    @get:Rule val dispatchers = CoroutineTestRule()
    private val app get() = ApplicationProvider.getApplicationContext<Application>()
    private val rime get() = SchemaManager.getRimeDir(app)
    private val custom get() = rime.resolve("default.custom.yaml")
    private val flypy = "double_pinyin_flypy"
    private val layout = "custom_pinyin_" + "2".repeat(32)
    private val flypyOnLayout = DoublePinyinScheme.layoutVariantId(flypy, layout)

    @Before fun installSchemas() {
        rime.mkdirs()
        (listOf("rime_ice", "t9_pinyin", layout, "wubi86", "my_scheme") +
            ZimeInputDefaults.doublePinyin).distinct().forEach {
            rime.resolve("$it.schema.yaml").writeText("schema: {schema_id: $it}")
        }
        rime.resolve("$flypyOnLayout.schema.yaml").writeText(
            DoublePinyinScheme.GENERATED_MARK + flypyOnLayout +
                "\nschema:\n  schema_id: $flypyOnLayout\n  name: 小鹤双拼\n",
        )
        app.filesDir.resolve("custom-keyboard-layouts.json").writeText(
            """[{"formatVersion":3,"id":"$layout","name":"二十键",""" +
                """"rows":"qw,er,ty,ui,op/as,df,gh,j,kl/zx,cv,bn,m","redVowels":false,"redMoved":true,"widths":{}}]""",
        )
    }

    @Test fun missingListOffersFreshPinyinDefaults() {
        val ids = SchemaManager.getEnabledSchemas(app)
        assertEquals(listOf("rime_ice", flypy, "t9_pinyin"), ids)
        assertTrue(ids.none { it in ZimeInputDefaults.doublePinyin && it != flypy })
        assertFalse(flypyOnLayout in ids)
    }

    @Test fun enablingAnAlreadyDeployedSchemaNotifiesTheOpenKeyboardAndKeepsCurrentScheme() = runBlocking {
        val initial = SchemaManager.getEnabledSchemas(app) - "my_scheme"
        SchemaManager.setEnabledSchemas(app, initial)
        SettingsPreferences.setCurrentSchema(app, "rime_ice")
        SchemaManager.getBuildDir(app).apply { mkdirs() }.resolve("my_scheme.schema.yaml").writeText("schema: {}")
        val change = async(start = CoroutineStart.UNDISPATCHED) { SchemaManager.enabledSchemasChanged.first() }
        SchemaManager.setEnabledSchemas(app, initial + "my_scheme")
        withTimeout(2_000) { change.await() }
        assertTrue("my_scheme" in SchemaManager.getEnabledSchemas(app))
        assertTrue(SchemaManager.isSchemaCompiled(app, "my_scheme"))
        assertEquals("rime_ice", SettingsPreferences.getCurrentSchema(app))
    }

    @Test fun bundledTemplateOffersFreshPinyinDefaults() {
        custom.writeText(app.assets.open("default.custom.yaml").bufferedReader().use { it.readText() })
        assertEquals(listOf("rime_ice", flypy, "t9_pinyin"), SchemaManager.getEnabledSchemas(app))
    }

    @Test fun languageSettingsCanSelectACompanionWithoutGivingItAnIndependentSwitch() = runBlocking {
        SchemaManager.setEnabledSchemas(app, listOf("rime_ice", flypy, layout))
        val model = SchemaSettingsViewModel(app)
        val loaded = withTimeout(10_000) { model.uiState.first { it.allSchemas.isNotEmpty() } }
        val installed = loaded.allSchemas.map { it.schemaId }.toSet()
        val profiles = InputModes.ordered(app, loaded.allSchemas.filter { it.schemaId in loaded.enabledSchemas }.map { it.toSchemaInfo() })
        assertTrue(flypyOnLayout in installed)
        assertFalse(ZimeInputDefaults.hasIndependentToggle(flypyOnLayout, installed))
        val result = InputProfileSelection.switchLayout(profiles, profiles.first { it.schemaId == flypy }, layout)
        assertEquals(flypyOnLayout, result?.entry?.schemaId)
        assertTrue(result?.keepsScheme == true)
    }

    @Test fun upgradeKeepsSavedOrderCurrentSchemeAndExplicitDisables() {
        val saved = listOf("my_scheme", "wubi86", flypy, layout)
        custom.writeText("patch:\n  menu/page_size: 11\n  schema_list:\n" +
            saved.joinToString("\n") { "    - schema: $it" } + "\n")
        SettingsPreferences.setCurrentSchema(app, flypy)
        val upgraded = SchemaManager.getEnabledSchemas(app)
        assertEquals(saved.take(2), upgraded.take(2))
        assertTrue(upgraded.containsAll(listOf(flypy, layout, flypyOnLayout, "rime_ice", "t9_pinyin")))
        assertEquals(flypy, SettingsPreferences.getCurrentSchema(app))
        assertEquals(upgraded, SchemaManager.getEnabledSchemas(app))
        assertTrue(custom.readText().contains("menu/page_size: 11"))

        // Switching the parent off also removes its implied variant but keeps the layout itself.
        SchemaManager.setEnabledSchemas(app, upgraded - flypy)
        val after = SchemaManager.getEnabledSchemas(app)
        assertFalse(flypy in after)
        assertFalse(flypyOnLayout in after)
        assertTrue(layout in after)
        assertEquals(after, SchemaManager.getEnabledSchemas(app))

        // Explicit disables of bundled defaults stay disabled after the first upgrade.
        SchemaManager.setEnabledSchemas(app, listOf("my_scheme", "wubi86"))
        assertEquals(listOf("my_scheme", "wubi86"), SchemaManager.getEnabledSchemas(app))
    }
}
