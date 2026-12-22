package com.kingzcheung.xime.stats

import com.kingzcheung.xime.core.ZimeCoreNative
import com.kingzcheung.xime.rime.CorrectionMark
import com.kingzcheung.xime.rime.CorrectionMarks
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.longOrNull

/**
 * 打字统计的数据：只有计数，没有打过的任何文字。纯 Kotlin，不碰 Android，电脑上能直接测。
 *
 * 每天一组计数（[Day] 的下标），另有一份累计（不随按天明细裁剪而丢失），
 * 以及时段、输入方式、纠错类型和「想按 x 按成 y」的字母对计数。
 */
class TypingStatsData {
    /** 一组计数的下标。新增只能往后加，旧文件少的列按 0 读。 */
    object Day {
        /** 打出来的字（不含空白、不含粘贴）。 */
        const val CHARS = 0
        /** 粘贴上屏的字，另算，不进打字量。 */
        const val PASTED = 1
        /** 屏幕键盘按键次数（含删除键）。 */
        const val KEYS = 2
        /** 删除键按下次数。 */
        const val DELETES = 3
        /** 点选候选次数。 */
        const val PICKS = 4
        /** 其中选第一个候选的次数。 */
        const val FIRST_PICKS = 5
        /** 选联想词上屏的字。 */
        const val ASSOC_CHARS = 6
        /** 选了输入法纠正过拼写的候选的次数。 */
        const val CORRECTIONS = 7
        /** 旧算法（1.16 以前）的打字时间：只看两次上屏的间隔，速度偏高（11-27），不再记、不再拿来算速度，只进「输入时长」。 */
        const val ACTIVE_MS = 8
        /** 旧算法的字数，同 [ACTIVE_MS]，不再记。 */
        const val ACTIVE_CHARS = 9
        /** 用屏幕键盘打出的字（不含语音、手写、实体键盘），算码长用。 */
        const val KEY_CHARS = 10
        /** 打字时间（1.16 起，见 [TypingSpeedClock]）：按键、点候选、上屏之间不超过 5 秒的时间。 */
        const val TYPE_MS = 11
        /** 这段时间里打出来、算进速度的字（不含语音、粘贴、联想、表情、短语）。 */
        const val TYPE_CHARS = 12
        /** 整段上屏（1.16 起，见 [TypingSpeedClock.isBulk]）：按键少、一下出一大段的，不进字数，单独记。 */
        const val BULK = 13
        const val SIZE = 14
    }

    /** 输入方式，顺序就是存储顺序，只能往后加。 */
    enum class Source(val label: String) {
        T9("九键"), PINYIN("全拼"), DOUBLE_PINYIN("双拼"), ENGLISH("英文"),
        VOICE("语音"), HANDWRITING("手写"), OTHER("其他");
    }

    /**
     * 每种「语言 · 方案 · 布局」各自的累计计数下标（不分天）。新增只能往后加，旧文件少的列按 0 读。
     * 用来比较不同布局的速度和使用量，见 [ComboStats]。
     */
    object Combo {
        const val CHARS = 0
        const val ACTIVE_MS = 1
        const val ACTIVE_CHARS = 2
        /** 屏幕键盘按键（含删除键），记在这些键之后上屏的那种输入方式上。 */
        const val KEYS = 3
        const val DELETES = 4
        const val KEY_CHARS = 5
        const val PICKS = 6
        const val FIRST_PICKS = 7
        /** 用过的天数，和最后用的那天（日序号），一起算天数。 */
        const val DAYS = 8
        const val LAST_DAY = 9
        /** 同 [Day.TYPE_MS]、[Day.TYPE_CHARS]；旧的 [ACTIVE_MS]、[ACTIVE_CHARS] 不再记、不再算速度。 */
        const val TYPE_MS = 10
        const val TYPE_CHARS = 11
        const val SIZE = 12
    }

    /** 一种「语言 · 方案 · 布局」的累计；[label] 是最近一次记录时的名字，只来自内置名称，不含用户输入。 */
    class ComboStats(val id: String, var label: String, val counts: LongArray = LongArray(Combo.SIZE)) {
        val chars: Long get() = counts[Combo.CHARS]
        val days: Long get() = counts[Combo.DAYS]
        fun speed(): Long? = speedOf(counts[Combo.TYPE_CHARS], counts[Combo.TYPE_MS])
        fun keysPerChar(): Double? {
            val c = counts[Combo.KEY_CHARS]
            if (c < 50) return null
            return (counts[Combo.KEYS] - counts[Combo.DELETES]).coerceAtLeast(0) / c.toDouble()
        }
        fun firstPickRate(): Double? = ratio(counts[Combo.FIRST_PICKS], counts[Combo.PICKS], 20)
        fun deleteRate(): Double? = ratio(counts[Combo.DELETES], counts[Combo.KEYS], 100)
        fun copy() = ComboStats(id, label, counts.copyOf())
    }

    /** 纠错类型，和 CorrectionMark 对应。 */
    enum class Fix(val label: String) { REPLACE("错键"), MISSING("漏键"), EXTRA("多键"), SWAP("颠倒") }

    val days = HashMap<Int, LongArray>()
    /** 逐日逐键次数：日序号 -> (键标识 -> 次数)。旧版本没有这一项，读出来为空。 */
    val keyDays = HashMap<Int, HashMap<String, Long>>()
    val total = LongArray(Day.SIZE)
    val hours = LongArray(24)
    val sources = LongArray(Source.entries.size)
    val fixes = LongArray(Fix.entries.size)
    /** [typed * 26 + intended]：想按 intended，按成了 typed。 */
    val wrongPairs = LongArray(26 * 26)
    /** 最快纪录，字/分钟（1.16 起的算法，存在 best2 一行）。 */
    var bestSpeed = 0L
    /** 1.16 以前算的最快纪录（偏高），只为原样存回文件，不显示。 */
    var legacyBestSpeed = 0L
    /** 最多的一天：字数和那天的日序号。 */
    var bestDayChars = 0L
    var bestDay = 0
    /** 键是 [TypingStatsCombo.id]（和 [ComboStats.id] 相同），按第一次出现的顺序。 */
    val combos = LinkedHashMap<String, ComboStats>()

    /**
     * 这份统计的来历：第一次写盘时随机生成，之后不变；卸载重装后是新的一份。
     * 从备份恢复时用它分清「备份就是这份统计早先的样子」（取大，不重复加）和「备份是另一份」（加进来），见 [mergeBackup]。
     */
    var lineage = ""
    /** 已经加进来过的别的统计的 [lineage]：同一份备份恢复两次不会加两遍。 */
    val mergedLineages = LinkedHashSet<String>()

    fun day(index: Int): LongArray = days.getOrPut(index) { LongArray(Day.SIZE) }

    fun add(dayIndex: Int, field: Int, amount: Long) {
        if (amount == 0L) return
        val d = day(dayIndex)
        d[field] += amount
        total[field] += amount
        if (field == Day.CHARS && d[field] > bestDayChars) { bestDayChars = d[field]; bestDay = dayIndex }
    }

    /** 记一次某个键的按下（只存键标识和次数，不存任何输入内容）。 */
    fun addKey(dayIndex: Int, keyId: String, amount: Long = 1L) {
        if (amount <= 0L || keyId.isEmpty()) return
        val map = keyDays.getOrPut(dayIndex) { HashMap() }
        map[keyId] = (map[keyId] ?: 0L) + amount
    }

    /**
     * 点选了第 [index] 个候选。[correction] 是候选的纠错标记（见 CorrectionMarks，没纠错为空）：
     * 记纠错类型和「想按哪个键按成了哪个键」，不记候选本身。
     */
    fun recordPick(dayIndex: Int, index: Int, correction: String) {
        add(dayIndex, Day.PICKS, 1)
        if (index == 0) add(dayIndex, Day.FIRST_PICKS, 1)
        if (correction.isEmpty()) return
        val marks = runCatching { CorrectionMarks.parse(correction) }.getOrDefault(emptyList())
        if (marks.none { it !is CorrectionMark.Keep && it !is CorrectionMark.Gap }) return
        add(dayIndex, Day.CORRECTIONS, 1)
        for (mark in marks) when (mark) {
            is CorrectionMark.Replace -> {
                fixes[Fix.REPLACE.ordinal]++
                val typed = letter(mark.typed); val intended = letter(mark.correct)
                if (typed >= 0 && intended >= 0) wrongPairs[typed * 26 + intended]++
            }
            is CorrectionMark.Missing -> fixes[Fix.MISSING.ordinal]++
            is CorrectionMark.Extra -> {
                fixes[Fix.EXTRA.ordinal]++
                // 多打的键也算按错；没有「想按的键」，记成它自己，热力图只看按错的那个键。
                val typed = letter(mark.letter)
                if (typed >= 0) wrongPairs[typed * 26 + typed]++
            }
            is CorrectionMark.Swap -> fixes[Fix.SWAP.ordinal]++
            else -> Unit
        }
    }

    /** 取（没有就建）一种输入方式的累计；种类到上限后不再新建，返回 null。 */
    fun combo(id: String, label: String): ComboStats? {
        combos[id]?.let { if (it.label != label) it.label = label; return it }
        if (combos.size >= MAX_COMBOS) return null
        return ComboStats(id, label).also { combos[id] = it }
    }

    /** 记一笔「今天用了这种输入方式」：同一天只算一次。 */
    fun markComboDay(stats: ComboStats, dayIndex: Int) {
        if (stats.counts[Combo.DAYS] > 0 && stats.counts[Combo.LAST_DAY] == dayIndex.toLong()) return
        stats.counts[Combo.DAYS]++
        stats.counts[Combo.LAST_DAY] = dayIndex.toLong()
    }

    /** 打过字的输入方式，字多的在前。 */
    fun comboList(): List<ComboStats> = combos.values.filter { it.chars > 0 }.sortedByDescending { it.chars }

    private fun letter(c: Char): Int = (c.lowercaseChar() - 'a').takeIf { it in 0..25 } ?: -1

    fun isEmpty(): Boolean = total.all { it == 0L }

    /** 把 [other] 的计数加进来（G-Counter 累加由 Rust 共享核心统一实现）。 */
    fun plus(other: TypingStatsData): TypingStatsData {
        val native = ZimeCoreNative.mergeTypingStatsRecordsJson(
            JsonArray(listOf(toJsonObject(), other.toJsonObject())).toString()
        )
        return parseRecordOrNull(native) ?: TypingStatsData()
    }

    fun copy(): TypingStatsData {
        val out = TypingStatsData()
        days.forEach { (k, v) -> out.days[k] = v.copyOf() }
        total.copyInto(out.total); hours.copyInto(out.hours); sources.copyInto(out.sources)
        fixes.copyInto(out.fixes); wrongPairs.copyInto(out.wrongPairs)
        keyDays.forEach { (k, map) -> out.keyDays[k] = HashMap(map) }
        out.bestSpeed = bestSpeed; out.legacyBestSpeed = legacyBestSpeed; out.bestDayChars = bestDayChars; out.bestDay = bestDay
        combos.forEach { (id, c) -> out.combos[id] = c.copy() }
        out.lineage = lineage
        out.mergedLineages += mergedLineages
        return out
    }

    /** 从备份恢复时怎么合的，见 [mergeBackup]。 */
    enum class BackupMerge { EMPTY, ADDED, SAME, ALREADY }

    /**
     * 把备份里的统计合进这份（规则由 Rust 共享核心统一实现）：
     * - 备份是空的：不动（[BackupMerge.EMPTY]）。
     * - 备份就是这份统计早先的样子（同一个 [lineage]），或备份里已经合过这份：每一项取大，不重复加（[BackupMerge.SAME]）。
     * - 这份已经合过那份备份（[mergedLineages] 里有它）：不动，同一份备份恢复几次都一样（[BackupMerge.ALREADY]）。
     * - 别的情况（卸载重装后新记的 + 旧备份）：两份相加，记下合过它（[BackupMerge.ADDED]）。
     * 这份还没有 [lineage] 时调用方先给一个。
     */
    fun mergeBackup(backup: TypingStatsData): Pair<TypingStatsData, BackupMerge> {
        val raw = ZimeCoreNative.mergeTypingStatsBackupJson(toJsonObject().toString(), backup.toJsonObject().toString())
        val obj = runCatching { raw?.let { Json.parseToJsonElement(it) as? JsonObject } }.getOrNull()
            ?: return copy() to BackupMerge.EMPTY
        val record = parseRecordOrNull(obj["record"]?.toString()) ?: copy()
        val how = when (obj.stringOrNull("result")) {
            "ADDED" -> BackupMerge.ADDED
            "SAME" -> BackupMerge.SAME
            "ALREADY" -> BackupMerge.ALREADY
            else -> BackupMerge.EMPTY
        }
        return record to how
    }

    /** 每一项取两份里大的那个（由 Rust 共享核心统一实现）。 */
    fun maxWith(other: TypingStatsData): TypingStatsData {
        val raw = ZimeCoreNative.maxWithTypingStatsJson(toJsonObject().toString(), other.toJsonObject().toString())
        return parseRecordOrNull(raw) ?: copy()
    }

    /** 按天明细只留最近 [KEEP_DAYS] 天；累计、纪录不受影响。 */
    fun prune(today: Int) {
        days.keys.removeAll { it <= today - KEEP_DAYS || it > today + 1 }
        keyDays.keys.removeAll { it <= today - KEEP_DAYS || it > today + 1 }
    }

    // ---------- 给页面用的结果 ----------

    fun chars(dayIndex: Int): Long = days[dayIndex]?.get(Day.CHARS) ?: 0L

    /** 连续打字天数：今天或昨天还在打才算连着；今天还没打不算断。 */
    fun streak(today: Int): Int {
        var d = if (chars(today) > 0) today else today - 1
        var n = 0
        while (chars(d) > 0) { n++; d-- }
        return n
    }

    /** 某天的平均速度（字/分钟）；连续打字不到半分钟时没有意义，返回 null。 */
    fun speed(dayIndex: Int): Long? {
        val d = days[dayIndex] ?: return null
        return speedOf(d[Day.TYPE_CHARS], d[Day.TYPE_MS])
    }

    fun overallSpeed(): Long? = speedOf(total[Day.TYPE_CHARS], total[Day.TYPE_MS])

    /** 累计输入时长：旧算法记下的加上新算法记下的。 */
    fun typingMs(): Long = total[Day.ACTIVE_MS] + total[Day.TYPE_MS]

    /** 平均码长：一个字按几下键（不算删除键）。字太少时返回 null。 */
    fun keysPerChar(): Double? {
        val chars = total[Day.KEY_CHARS]
        if (chars < 50) return null
        return (total[Day.KEYS] - total[Day.DELETES]).coerceAtLeast(0) / chars.toDouble()
    }

    fun firstPickRate(): Double? = ratio(total[Day.FIRST_PICKS], total[Day.PICKS], 20)

    fun deleteRate(): Double? = ratio(total[Day.DELETES], total[Day.KEYS], 100)

    /** 每个字母被按错（打错或多打）的次数。 */
    fun wrongKeyCounts(): LongArray {
        val out = LongArray(26)
        for (typed in 0 until 26) for (intended in 0 until 26) out[typed] += wrongPairs[typed * 26 + intended]
        return out
    }

    /** 最常见的「想按 intended 按成 typed」：(typed, intended, 次数)，按次数从多到少。 */
    fun topWrongPairs(limit: Int): List<Triple<Char, Char, Long>> = wrongPairs.indices
        .filter { wrongPairs[it] > 0 }
        .sortedByDescending { wrongPairs[it] }
        .take(limit)
        .map { Triple('a' + it / 26, 'a' + it % 26, wrongPairs[it]) }

    // ---------- 存取（v=1 文本编解码与 JSON 映射由 Rust 共享核心负责） ----------

    /** 薄 JSON 映射：字段名与 Rust `typing_stats` 的 camelCase JSON 一致。 */
    fun toJsonObject(): JsonObject = buildJsonObject {
        put("total", JsonArray(total.map { JsonPrimitive(it) }))
        put("hours", JsonArray(hours.map { JsonPrimitive(it) }))
        put("sources", JsonArray(sources.map { JsonPrimitive(it) }))
        put("fixes", JsonArray(fixes.map { JsonPrimitive(it) }))
        put("wrongPairs", JsonObject(wrongPairs.withIndex()
            .filter { it.value > 0L }
            .associate { it.index.toString() to JsonPrimitive(it.value) }))
        put("combos", JsonObject(combos.mapValues { (_, c) ->
            JsonObject(mapOf(
                "label" to JsonPrimitive(c.label),
                "counts" to JsonArray(c.counts.map { JsonPrimitive(it) }),
            ))
        }))
        put("bestSpeed", JsonPrimitive(bestSpeed))
        put("bestDayChars", JsonPrimitive(bestDayChars))
        put("bestDay", JsonPrimitive(bestDay))
        put("legacyBestSpeed", JsonPrimitive(legacyBestSpeed))
        put("days", JsonObject(days.map { (k, v) -> k.toString() to JsonArray(v.map { JsonPrimitive(it) }) }.toMap()))
        put("keyDays", JsonObject(keyDays.entries.associate { (day, m) ->
            day.toString() to JsonObject(m.map { (id, n) -> id to JsonPrimitive(n) }.toMap())
        }))
        put("lineage", JsonPrimitive(lineage))
        put("mergedLineages", JsonArray(mergedLineages.map { JsonPrimitive(it) }))
    }

    /** 一行一项的纯文本：`键=数,数,…`。没有文字内容，只有数字。 */
    fun encode(): String =
        ZimeCoreNative.encodeTypingStatsText(toJsonObject().toString()).orEmpty()

    companion object {
        const val KEEP_DAYS = 400
        /** 输入方式种类的上限，防止异常情况下文件无限变大。 */
        const val MAX_COMBOS = 64

        fun speedOf(chars: Long, ms: Long): Long? = if (ms < 30_000 || chars <= 0) null else chars * 60_000 / ms

        internal fun ratio(part: Long, whole: Long, minWhole: Long): Double? =
            if (whole < minWhole) null else part.toDouble() / whole

        /** 读不懂的行跳过；整份坏了就当没有统计，不影响打字。解析由 Rust 共享核心完成。 */
        fun decode(text: String): TypingStatsData =
            parseRecordOrNull(ZimeCoreNative.decodeTypingStatsJson(text)) ?: TypingStatsData()

        /** 合过的统计最多记这么多份（防止文件异常变大）。 */
        const val MAX_MERGED = 256

        /** [lineage] 只用字母数字和 -，长度有限。 */
        fun isLineage(s: String): Boolean = s.length in 1..64 && s.all { it.isLetterOrDigit() && it.code < 128 || it == '-' }

        internal fun parseRecordOrNull(raw: String?): TypingStatsData? {
            if (raw.isNullOrBlank()) return null
            return runCatching {
                val obj = Json.parseToJsonElement(raw) as JsonObject
                fromJsonObject(obj)
            }.getOrNull()
        }

        internal fun fromJsonObject(obj: JsonObject): TypingStatsData {
            val out = TypingStatsData()
            readLongArray(obj, "total", Day.SIZE).copyInto(out.total)
            readLongArray(obj, "hours", 24).copyInto(out.hours)
            readLongArray(obj, "sources", Source.entries.size).copyInto(out.sources)
            readLongArray(obj, "fixes", Fix.entries.size).copyInto(out.fixes)
            (obj["wrongPairs"] as? JsonObject)?.forEach { (k, v) ->
                val idx = k.toIntOrNull()
                val cnt = (v as? JsonPrimitive)?.longOrNull ?: 0L
                if (idx != null && idx in out.wrongPairs.indices && cnt > 0) out.wrongPairs[idx] = cnt
            }
            (obj["combos"] as? JsonObject)?.forEach { (id, v) ->
                if (id.isEmpty() || out.combos.size >= MAX_COMBOS) return@forEach
                val cObj = v as? JsonObject ?: return@forEach
                val label = cObj.stringOrNull("label") ?: ""
                val counts = readLongArray(cObj, "counts", Combo.SIZE)
                out.combos[id] = ComboStats(id, label, counts)
            }
            out.bestSpeed = obj.longOr("bestSpeed")
            out.bestDayChars = obj.longOr("bestDayChars")
            out.bestDay = obj.longOr("bestDay").toInt()
            out.legacyBestSpeed = obj.longOr("legacyBestSpeed")
            (obj["days"] as? JsonObject)?.forEach { (k, v) ->
                val day = k.toIntOrNull() ?: return@forEach
                val arr = LongArray(Day.SIZE)
                (v as? JsonArray)?.forEachIndexed { i, e ->
                    if (i < arr.size) arr[i] = (e as? JsonPrimitive)?.longOrNull ?: 0L
                }
                out.days[day] = arr
            }
            (obj["keyDays"] as? JsonObject)?.forEach { (k, v) ->
                val day = k.toIntOrNull() ?: return@forEach
                (v as? JsonObject)?.forEach { (id, n) ->
                    val cnt = (n as? JsonPrimitive)?.longOrNull ?: 0L
                    if (cnt > 0) out.addKey(day, id, cnt)
                }
            }
            out.lineage = obj.stringOrNull("lineage") ?: ""
            (obj["mergedLineages"] as? JsonArray)?.forEach { e ->
                val s = (e as? JsonPrimitive)?.contentOrNull
                if (s != null && isLineage(s) && out.mergedLineages.size < MAX_MERGED) out.mergedLineages += s
            }
            return out
        }

        private fun readLongArray(obj: JsonObject, key: String, size: Int): LongArray {
            val out = LongArray(size)
            (obj[key] as? JsonArray)?.forEachIndexed { i, e ->
                if (i < size) out[i] = (e as? JsonPrimitive)?.longOrNull ?: 0L
            }
            return out
        }
    }
}

private fun JsonObject.stringOrNull(key: String): String? =
    runCatching { (this[key] as? JsonPrimitive)?.contentOrNull }.getOrNull()

private fun JsonObject.longOr(key: String): Long =
    runCatching { (this[key] as? JsonPrimitive)?.longOrNull }.getOrNull() ?: 0L
