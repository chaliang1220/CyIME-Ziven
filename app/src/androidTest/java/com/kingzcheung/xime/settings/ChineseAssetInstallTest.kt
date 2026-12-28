package com.kingzcheung.xime.settings

import android.content.ContextWrapper
import androidx.test.platform.app.InstrumentationRegistry
import java.io.File
import org.junit.Assert.*
import org.junit.Before
import org.junit.After
import org.junit.Test

class ChineseAssetInstallTest {
    private val base = InstrumentationRegistry.getInstrumentation().targetContext
    private val directory = File(base.cacheDir, "chinese-asset-install-tests")
    private val context = object : ContextWrapper(base) {
        override fun getFilesDir() = directory
    }
    private val target get() = File(directory, "rime")
    @Before fun before() { target.mkdirs() }
    @After fun after() { directory.deleteRecursively() }
    private fun oldNineKey() = context.assets.open("rime/t9_pinyin.schema.yaml").bufferedReader().use { it.readText() }


    @Test fun unmodifiedLegacyNineKeyMovesToSharedDictionaryWhileMissingResourcesInstall() {
        val schema = File(target, "t9_pinyin.schema.yaml")
        schema.writeText(oldNineKey())
        ChineseSchemas.installAssets(context, target)
        assertEquals(context.assets.open("rime_chinese/t9_pinyin.schema.yaml").bufferedReader().use { it.readText() }, schema.readText())
        assertTrue(File(target, "cn_dicts/tencent.dict.yaml").length() > 10_000_000)
    }

    @Test fun marketOwnershipProtectsEvenAnExactCopyOfTheOldBuiltinSchema() {
        val schema = File(target, "t9_pinyin.schema.yaml")
        val content = oldNineKey()
        schema.writeText(content)
        SchemaManifestManager.getRegistryFile(context).writeText(
            """{"version":1,"files":{"t9_pinyin.schema.yaml":{"claimedBy":["market-nine"]}}}"""
        )
        ChineseSchemas.installAssets(context, target)
        assertEquals(content, schema.readText())
    }

    @Test fun repeatedInstallRetainsMarketDictionaryAndRepairsOnlyMissingResources() {
        ChineseSchemas.installAssets(context, target)
        val dictionary = File(target, "cn_dicts/tencent.dict.yaml")
        val market = "# personal dictionary replacement\n"
        dictionary.writeText(market)
        val schema = File(target, "t9_pinyin.schema.yaml")
        assertTrue(schema.delete())
        ChineseSchemas.installAssets(context, target)
        assertEquals(market, dictionary.readText())
        assertEquals(context.assets.open("rime_chinese/t9_pinyin.schema.yaml").bufferedReader().use { it.readText() }, schema.readText())
    }
}
