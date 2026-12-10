package com.everettjf.scriptwidget.core.pkg

import com.everettjf.scriptwidget.core.api.StorageModule
import org.json.JSONArray
import org.json.JSONObject
import java.time.LocalDate

/**
 * Moves the configuration that the Apple app's Records & Configuration form saved under
 * `recordTemplate.config.v1` into Settings 1.0 (`settings.v1`) once, for the record kinds
 * whose templates now declare `settings`. Mirrors `ScriptWidgetSettingsMigration` in
 * Shared/ScriptWidgetRuntime/Common/ScriptWidgetRecordStore.swift; see
 * docs/settings-migration-plan.md.
 *
 * - Only packages that declare `settings` and whose `record-template.json` names a migrated
 *   kind are touched.
 * - Values are mapped, then checked against the declarations as `$settings` checks them; a
 *   value that does not fit is dropped and reads as its default.
 * - The original text is kept under [PRESERVED_KEY], so nothing is lost and Reset does not
 *   bring it back.
 * - A malformed saved configuration is left as it is and nothing is written.
 * - Saved settings always win: if `settings.v1` exists, the old value is only moved aside.
 * - None of the migrated kinds holds a credential.
 */
object LegacySettingsMigration {
    const val LEGACY_KEY = "recordTemplate.config.v1"
    const val PRESERVED_KEY = "recordTemplate.config.v1.migrated"
    const val SETTINGS_KEY = "settings.v1"
    const val MAXIMUM_SETTINGS_BYTES = 8192
    private const val MAXIMUM_LEGACY_BYTES = 4096
    val KINDS = setOf("countdown", "weather", "healthCard", "repoStats")

    sealed class Outcome {
        /** Nothing saved under the old key: never configured, or already migrated. */
        data object NothingToMigrate : Outcome()
        /** Settings were written; [dropped] lists keys whose value did not fit its declaration. */
        data class Migrated(val dropped: List<String>) : Outcome()
        /** Settings were already saved; the old value was moved aside unchanged. */
        data object Superseded : Outcome()
        /** The old value cannot be read; it was left in place and nothing was written. */
        data object Malformed : Outcome()
        /** Not a migrated kind, or the package declares no settings. */
        data object NotApplicable : Outcome()
        /** Storage refused the write. */
        data object Unavailable : Outcome()
    }

    /** The kind named by a package's `record-template.json`, or null. */
    fun kind(recordTemplate: String?): String? {
        if (recordTemplate == null || recordTemplate.toByteArray().size > 4096) return null
        val descriptor = runCatching { JSONObject(recordTemplate) }.getOrNull() ?: return null
        if (names(descriptor) != setOf("formatVersion", "kind") || descriptor.opt("formatVersion") != 1) return null
        return descriptor.opt("kind") as? String
    }

    /** Whether this package's configuration lives in Settings 1.0 instead of the Apple native form. */
    fun appliesTo(manifest: JSONObject?, recordTemplate: String?): Boolean =
        kind(recordTemplate) in KINDS && (manifest?.optJSONArray("settings")?.length() ?: 0) > 0

    /** The Settings 1.0 values for a saved configuration, or null when it is not valid for [kind]. */
    fun settingsValues(kind: String, legacy: String): JSONObject? {
        if (kind !in KINDS || legacy.toByteArray().size > MAXIMUM_LEGACY_BYTES) return null
        val state = runCatching { JSONObject(legacy) }.getOrNull() ?: return null
        if (names(state) != setOf("version", "kind", "values") || state.opt("version") != 1 || state.opt("kind") != kind) return null
        val values = state.opt("values") as? JSONObject ?: return null
        return when (kind) {
            "countdown" -> {
                if (names(values) != setOf("title", "targetDate", "repeatYearly", "accent")) return null
                val title = values.opt("title") as? String ?: return null
                val date = values.opt("targetDate") as? String ?: return null
                val repeat = values.opt("repeatYearly") as? Boolean ?: return null
                val accent = values.opt("accent") as? String ?: return null
                if (title.isBlank() || title.length > 40 || (date.isNotEmpty() && !legacyDate(date)) || accent !in setOf("blue", "rose", "green")) return null
                JSONObject().put("title", title).put("repeatYearly", repeat).put("accent", accent).apply { if (date.isNotEmpty()) put("targetDate", date) }
            }
            "weather" -> {
                if (names(values) != setOf("city", "latitude", "longitude", "useLocation", "unit")) return null
                val city = values.opt("city") as? String ?: return null
                val latitude = number(values.opt("latitude"), -90.0, 90.0) ?: return null
                val longitude = number(values.opt("longitude"), -180.0, 180.0) ?: return null
                val automatic = values.opt("useLocation") as? Boolean ?: return null
                val unit = values.opt("unit") as? String ?: return null
                if (city.length > 60 || unit !in setOf("c", "f")) return null
                JSONObject().put("useLocation", automatic).put("unit", unit).apply {
                    // The script ignores the coordinates while the city label is empty.
                    if (city.isNotBlank()) put("city", JSONObject().put("name", city).put("latitude", values.opt("latitude")).put("longitude", values.opt("longitude")))
                }.takeIf { latitude.isFinite() && longitude.isFinite() }
            }
            "healthCard" -> {
                if (names(values) != setOf("metric", "stepsGoal", "energyGoal")) return null
                val metric = values.opt("metric") as? String ?: return null
                if (metric !in setOf("steps", "energy", "heart") || !integer(values.opt("stepsGoal"), 1, 100000) || !integer(values.opt("energyGoal"), 1, 10000)) return null
                JSONObject().put("metric", metric).put("stepsGoal", values.opt("stepsGoal")).put("energyGoal", values.opt("energyGoal"))
            }
            "repoStats" -> {
                if (names(values) != setOf("repository", "accent")) return null
                val repository = values.opt("repository") as? String ?: return null
                val accent = values.opt("accent") as? String ?: return null
                if (!validRepository(repository) || accent !in setOf("blue", "green", "rose")) return null
                JSONObject().put("repository", repository).put("accent", accent)
            }
            else -> null
        }
    }

    /** Whether [value] fits a Settings 1.0 declaration; mirrors the shared kernel's `$settings` check. */
    fun fits(setting: JSONObject, value: Any?): Boolean = when (setting.optString("type")) {
        "toggle" -> value is Boolean
        "choice" -> value is String && (setting.optJSONArray("options") ?: JSONArray()).let { options ->
            (0 until options.length()).any { options.optJSONObject(it)?.optString("value") == value }
        }
        "text" -> value is String && value.codePointCount(0, value.length) <= setting.optInt("maxLength", 100) &&
            value.none { (it < ' ' && it != '\t' && it != '\n' && it != '\r') || it == '\u007F' }
        "number" -> number(value, setting.optDouble("min"), setting.optDouble("max")) != null
        "date" -> value is String && settingsDate(value)
        "color" -> value is String && Regex("^#[0-9A-F]{6}$").matches(value)
        "place" -> value is JSONObject && names(value).all { it in setOf("name", "latitude", "longitude") } &&
            (value.opt("name") as? String)?.let { it.isNotBlank() && it.codePointCount(0, it.length) <= 80 } == true &&
            number(value.opt("latitude"), -90.0, 90.0) != null && number(value.opt("longitude"), -180.0, 180.0) != null
        "calendar" -> value is String && value.isNotEmpty() && value.codePointCount(0, value.length) <= 256
        else -> false
    }

    /** Migrates [packageID]'s storage. Safe to call every time the settings are opened. */
    fun migrate(storage: StorageModule, packageID: String, manifest: JSONObject?, recordTemplate: String?): Outcome {
        val kind = kind(recordTemplate)
        val declarations = manifest?.optJSONArray("settings")
        if (kind !in KINDS || declarations == null || declarations.length() == 0 || packageID.isEmpty()) return Outcome.NotApplicable
        var outcome: Outcome = Outcome.NothingToMigrate
        val written = storage.mutate(packageID) { store ->
            val legacy = store.optJSONObject(LEGACY_KEY) ?: return@mutate true.also { outcome = Outcome.NothingToMigrate }
            if (store.has(SETTINGS_KEY)) {
                store.put(PRESERVED_KEY, legacy)
                store.remove(LEGACY_KEY)
                outcome = Outcome.Superseded
                return@mutate true
            }
            val values = legacy.takeIf { it.optString("t") == "s" }?.optString("v")?.let { settingsValues(kind!!, it) }
            if (values == null) {
                outcome = Outcome.Malformed
                return@mutate false
            }
            val kept = JSONObject()
            for (index in 0 until declarations.length()) {
                val setting = declarations.optJSONObject(index) ?: continue
                val key = setting.optString("key")
                if (values.has(key) && fits(setting, values.opt(key))) kept.put(key, values.opt(key))
            }
            val record = JSONObject().put("formatVersion", 1).put("values", kept).toString()
            if (record.toByteArray().size > MAXIMUM_SETTINGS_BYTES) {
                outcome = Outcome.Malformed
                return@mutate false
            }
            store.put(SETTINGS_KEY, JSONObject().put("t", "j").put("v", record))
            store.put(PRESERVED_KEY, legacy)
            store.remove(LEGACY_KEY)
            outcome = Outcome.Migrated(names(values).filter { !kept.has(it) }.sorted())
            true
        }
        return if (outcome == Outcome.Malformed || written) outcome else Outcome.Unavailable
    }

    private fun names(value: JSONObject): Set<String> = value.keys().asSequence().toSet()

    private fun number(value: Any?, minimum: Double, maximum: Double): Double? {
        if (value !is Number) return null
        val double = value.toDouble()
        return double.takeIf { it.isFinite() && !minimum.isNaN() && !maximum.isNaN() && it >= minimum && it <= maximum }
    }

    private fun integer(value: Any?, minimum: Int, maximum: Int): Boolean {
        val double = number(value, minimum.toDouble(), maximum.toDouble()) ?: return false
        return double == Math.rint(double)
    }

    private fun realDate(text: String, years: IntRange): Boolean {
        if (!Regex("^[0-9]{4}-[0-9]{2}-[0-9]{2}$").matches(text)) return false
        val (year, month, day) = text.split("-").map { it.toInt() }
        return year in years && runCatching { LocalDate.of(year, month, day) }.isSuccess
    }

    private fun legacyDate(text: String) = realDate(text, 1970..9999)
    private fun settingsDate(text: String) = realDate(text, 1900..2200)

    private fun validRepository(value: String): Boolean {
        if (value.toByteArray().size > 140) return false
        val parts = value.split("/")
        return parts.size == 2 && Regex("^[A-Za-z0-9](?:[A-Za-z0-9-]{0,37}[A-Za-z0-9])?$").matches(parts[0]) &&
            Regex("^[A-Za-z0-9_.-]{1,100}$").matches(parts[1]) && parts[1] != "." && parts[1] != ".."
    }
}
