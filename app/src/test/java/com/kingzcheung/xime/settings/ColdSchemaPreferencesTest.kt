package com.kingzcheung.xime.settings

import android.app.Application
import android.content.Context
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

/** A real IME process preloads Rime and would read user.yaml instead of legacy preferences. */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = Application::class)
class ColdSchemaPreferencesTest {
    private val context: Context get() = RuntimeEnvironment.getApplication()

    @Test
    fun currentSchemaUsesDefaultThenMigratesLegacy() {
        // 引擎未初始化（测试环境）且无历史数据时使用默认方案
        assertEquals("rime_ice", SettingsPreferences.getCurrentSchema(context))
        // 模拟旧版本 SharedPreferences 数据：一次性迁移读取
        context.getSharedPreferences("kime_settings", Context.MODE_PRIVATE)
            .edit()
            .putString("current_schema", "wubi98")
            .commit()
        assertEquals("wubi98", SettingsPreferences.getCurrentSchema(context))
    }

    @Test
    fun schemaLegacyMigration() {
        val schemas = listOf("wubi86", "wubi98", "wubi_pinyin")

        // 方案状态以 librime user.yaml 为准；引擎未初始化时回退读取旧 SharedPreferences 数据
        for (schema in schemas) {
            context.getSharedPreferences("kime_settings", Context.MODE_PRIVATE)
                .edit()
                .putString("current_schema", schema)
                .commit()
            assertEquals("Current schema should be $schema",
                schema, SettingsPreferences.getCurrentSchema(context))
        }
    }
}
