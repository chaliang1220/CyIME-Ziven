package com.kingzcheung.xime.settings

import android.content.Context
import com.kingzcheung.xime.rime.RimeConfigHelper
import com.kingzcheung.xime.rime.RimeEngine
import com.kingzcheung.xime.rime.RimePaths
import java.io.File
import java.security.MessageDigest
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json

@Serializable
internal data class SyncPhrase(
    val Code: String,
    val Text: String,
    val Weight: Int? = null,
)

@Serializable
internal data class SyncPin(
    val code: String,
    val word: String,
    val pinned_at: Int = 0,
    val place: Int = 0,
    val schema: String = "",
)

@Serializable
internal data class SyncCellContent(
    val id: String,
    val name: String = "",
    val category: String = "",
    val content: String = "",
    val english: String = "",
    val stroke: String = "",
    val sha256: String = "",
    val count: Int = 0,
    val skipped: Int = 0,
    val source_url: String = "",
    val annotated: Int = 0,
    val known: Int = 0,
    val readings_checked: Boolean = false,
    val weights_kept: Boolean = true,
    val weight_format: Int = 3,
)

@Serializable
internal data class SyncDictionary(
    val phrases: List<SyncPhrase> = emptyList(),
    val pins: List<SyncPin> = emptyList(),
    val hidden_words: List<String> = emptyList(),
    val selected_cells: List<String> = emptyList(),
    val custom_cells: List<SyncCellContent> = emptyList(),
    val selected_english: Boolean = false,
    val auto_update: Boolean = true,
)

internal object SyncDictionaryStore {
    private const val PIN_HEADER =
        "# ZIME pinned candidates 1: code<TAB>text<TAB>pinned at (Unix seconds)[<TAB>place[<TAB>schema]]"
    private val customIdPattern = Regex("(sogou_[0-9]+|local_[a-f0-9]{24})")
    private val json = Json {
        ignoreUnknownKeys = true
        encodeDefaults = true
    }

    fun canonicalCellId(raw: String): String {
        var id = raw.trim()
        if (id.startsWith("cell_")) id = id.removePrefix("cell_")
        if (id.startsWith("custom_sogou_") || id.startsWith("custom_local_")) {
            id = id.removePrefix("custom_")
        }
        return id
    }

    private fun userDir(context: Context): File = RimePaths.user(context)

    private fun readLines(file: File): List<String> =
        runCatching { file.readLines(Charsets.UTF_8) }.getOrDefault(emptyList())

    fun capture(context: Context): SyncDictionary {
        runCatching { CellDictionaryManager.syncBuiltins(context) }
        val store = CellDictionaryManager.store(context)
        val state = store.read()
        val installedById = state.installed.associateBy { it.id }
        val customCells = mutableListOf<SyncCellContent>()
        for (entry in state.installed) {
            if (entry.id.startsWith("builtin_")) continue
            val file = store.dictionaryFile(entry.id)
            if (!file.isFile || file.length() <= 0) continue
            val content = runCatching { file.readText(Charsets.UTF_8) }.getOrDefault("")
            if (content.isEmpty()) continue
            val englishFile = File(file.parentFile, "cell_${entry.id}.en.txt")
            val strokeFile = File(file.parentFile, "cell_${entry.id}.stroke.txt")
            customCells += SyncCellContent(
                id = entry.id,
                name = entry.name,
                category = entry.category,
                content = content,
                english = if (englishFile.isFile) englishFile.readText(Charsets.UTF_8) else "",
                stroke = if (strokeFile.isFile) strokeFile.readText(Charsets.UTF_8) else "",
                sha256 = entry.sha256,
                count = entry.count,
                skipped = entry.skipped,
                source_url = entry.sourceUrl,
                annotated = entry.annotated,
                known = entry.known,
                readings_checked = entry.readingsChecked,
                weights_kept = entry.weightsKept,
                weight_format = entry.weightFormat,
            )
        }
        val customIds = customCells.mapTo(hashSetOf()) { it.id }
        val selected = state.selected.map(::canonicalCellId).filter { id ->
            id.startsWith("builtin_") || id in customIds
        }.distinct().sorted()

        val phrases = PersonalDictManager.loadCustomPhrases(context, null).map {
            SyncPhrase(Code = it.code, Text = it.word, Weight = it.weight)
        }
        val root = userDir(context)
        val pins = parsePins(File(root, "zime_pins.txt"))
        val hidden = readLines(File(root, "zime-hidden-candidates.txt"))
            .map { it.trim() }
            .filter { it.isNotEmpty() && !it.startsWith('#') }
        return SyncDictionary(
            phrases = phrases,
            pins = pins,
            hidden_words = hidden,
            selected_cells = selected,
            custom_cells = customCells,
            selected_english = state.selectedEnglish,
            auto_update = CellWordAutoUpdate.isPreferenceEnabled(context),
        )
    }

    private fun parsePins(file: File): List<SyncPin> = readLines(file).mapNotNull { raw ->
        val line = raw.trim()
        if (line.isEmpty() || line.startsWith('#')) return@mapNotNull null
        val parts = line.split('\t')
        if (parts.size < 3) return@mapNotNull null
        val code = parts[0].trim()
        val word = parts[1].trim()
        if (code.isEmpty() || word.isEmpty()) return@mapNotNull null
        SyncPin(
            code = code,
            word = word,
            pinned_at = parts[2].toIntOrNull() ?: 0,
            place = parts.getOrNull(3)?.toIntOrNull() ?: 0,
            schema = parts.getOrNull(4).orEmpty(),
        )
    }

    private fun writePinFile(file: File, pins: List<SyncPin>) {
        val text = buildString {
            append(PIN_HEADER).append('\n')
            for (pin in pins) {
                append(pin.code).append('\t')
                append(pin.word).append('\t')
                append(pin.pinned_at).append('\t')
                append(pin.place).append('\t')
                append(pin.schema).append('\n')
            }
        }
        file.parentFile?.mkdirs()
        CellDictionaryStore.writeAtomic(file, text)
    }

    private suspend fun applyDictionary(context: Context, dict: SyncDictionary): Set<String> {
        val root = userDir(context)

        // 1. 短语：以根节点为准整表覆盖。
        val phrases = dict.phrases.mapNotNull { phrase ->
            val code = phrase.Code.trim()
            val text = phrase.Text
            if (code.isEmpty() || text.isEmpty()) null else DictEntry(text, code, phrase.Weight)
        }
        PersonalDictManager.saveCustomPhrases(context, null, phrases)

        // 2. 固定与屏蔽名单。
        val desiredPins = dict.pins.mapNotNull { pin ->
            val code = pin.code.trim()
            val word = pin.word.trim()
            if (code.isEmpty() || word.isEmpty() || code.contains('\t') || word.contains('\t')) null
            else pin.copy(place = pin.place.coerceIn(0, 27))
        }
        val hiddenWords = dict.hidden_words.map { it.trim() }
            .filter { it.isNotEmpty() && !it.startsWith('#') }.distinct()
        val engine = if (RimeEngine.isInitialized()) RimeEngine.getInstance() else null
        if (engine != null) {
            val wantedPinKeys = desiredPins.mapTo(hashSetOf()) { it.code to it.word }
            for (current in engine.listPins()) {
                if ((current.code to current.text) !in wantedPinKeys) {
                    engine.unpinCode(current.code, current.text)
                }
            }
            val existingPins = engine.listPins().associateBy { it.code to it.text }
            for (pin in desiredPins) {
                val current = existingPins[pin.code to pin.word]
                if (current == null || current.place != pin.place) {
                    engine.pinCode(pin.code, pin.word, pin.place)
                }
            }
            val wantedHidden = hiddenWords.toHashSet()
            val currentHidden = engine.getHiddenCandidates().toHashSet()
            for (word in currentHidden) {
                if (word !in wantedHidden) engine.restoreHiddenCandidate(word)
            }
            for (word in hiddenWords) {
                if (word !in currentHidden) engine.hideCandidateText(word)
            }
        } else {
            writePinFile(File(root, "zime_pins.txt"), desiredPins)
            val hiddenText = if (hiddenWords.isEmpty()) "" else hiddenWords.joinToString("\n", postfix = "\n")
            CellDictionaryStore.writeAtomic(File(root, "zime-hidden-candidates.txt"), hiddenText)
        }

        // 3. 词库：内置词库按安装包刷新，自定义词库与选择状态整表替换。
        CellDictionaryManager.syncBuiltins(context)
        val store = CellDictionaryManager.store(context)
        val idMap = HashMap<String, String>()
        val normalizedByTarget = LinkedHashMap<String, SyncCellContent>()
        for (cell in dict.custom_cells) {
            val canonical = canonicalCellId(cell.id)
            if (canonical.isEmpty() || canonical.startsWith("builtin_")) continue
            if (cell.content.isEmpty()) continue
            val target = if (customIdPattern.matches(canonical)) canonical
                else "local_" + sha256(cell.content).take(24)
            idMap[canonical] = target
            val candidate = cell.copy(id = target, weight_format = if (cell.weight_format > 0) cell.weight_format else 3)
            val existing = normalizedByTarget[target]
            // 若旧端同时发来了 legacy custom_sogou_xxx 和正式 sogou_xxx，优先保留带真实中文名的那条。
            val existingHasRealName = existing != null && existing.name.isNotBlank() && existing.name != target
            val candidateHasRealName = candidate.name.isNotBlank() && candidate.name != target
            if (existing == null || (!existingHasRealName && candidateHasRealName)) {
                normalizedByTarget[target] = candidate
            }
        }
        val normalized = normalizedByTarget.values.toList()
        val builtinIds = store.read().installed.mapTo(hashSetOf()) { it.id }
        val customIds = normalized.mapTo(hashSetOf()) { it.id }
        val selected = dict.selected_cells.mapNotNull { raw ->
            val canonical = canonicalCellId(raw)
            when {
                canonical.startsWith("builtin_") -> canonical.takeIf { it in builtinIds }
                else -> idMap[canonical] ?: canonical.takeIf { it in customIds }
            }
        }.toSet()

        val applied = store.replaceFromSync(normalized, selected, dict.selected_english)
        CellWordAutoUpdate.setEnabled(context, dict.auto_update)

        // 4. 应用补丁并（若引擎已启动）重新部署。
        PersonalDictManager.applyCustomPhrases(context, null, deploy = {})
        if (RimeEngine.isInitialized()) {
            RimeConfigHelper.applyCellDictionaries(context)
        }
        return applied
    }

    suspend fun apply(context: Context, dict: SyncDictionary): Boolean {
        return runCatching { applyDictionary(context, dict) }.isSuccess
    }

    private fun sha256(text: String): String =
        MessageDigest.getInstance("SHA-256").digest(text.toByteArray(Charsets.UTF_8))
            .joinToString("") { "%02x".format(it) }

    fun encode(dict: SyncDictionary): String = json.encodeToString(dict)
}
