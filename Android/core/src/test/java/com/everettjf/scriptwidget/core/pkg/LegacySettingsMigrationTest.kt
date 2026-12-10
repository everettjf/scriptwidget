package com.everettjf.scriptwidget.core.pkg

import com.everettjf.scriptwidget.core.api.StorageModule
import com.everettjf.scriptwidget.core.pkg.LegacySettingsMigration.Outcome
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.File

/** Ports `SettingsMigrationTests` in Tests/ScriptWidgetRuntimeTests/RuntimeUnitTests.swift. */
class LegacySettingsMigrationTest {
    @get:Rule
    val temporary = TemporaryFolder()

    private val templates: File by lazy {
        var root = File("").absoluteFile
        while (!File(root, "Shared/ScriptWidgetRuntime/Resource/Script.bundle").isDirectory) root = root.parentFile ?: error("repository root not found")
        File(root, "Shared/ScriptWidgetRuntime/Resource/Script.bundle/template")
    }

    private fun manifest(template: String) = JSONObject(File(templates, "$template/widget.json").readText())
    private fun descriptor(template: String) = File(templates, "$template/record-template.json").readText()
    private fun legacy(kind: String, values: JSONObject) = JSONObject().put("version", 1).put("kind", kind).put("values", values).toString()
    private fun settings(storage: StorageModule, id: String) = storage.getJSON(id, LegacySettingsMigration.SETTINGS_KEY)?.let { JSONObject(it).getJSONObject("values") }

    private val countdown = JSONObject().put("title", "Lisbon").put("targetDate", "2027-05-04").put("repeatYearly", true).put("accent", "rose")

    @Test
    fun migratesOnceAndResetDoesNotBringTheOldConfigurationBack() {
        val storage = StorageModule(temporary.newFolder())
        val text = legacy("countdown", countdown)
        assertTrue(storage.setString("p", LegacySettingsMigration.LEGACY_KEY, text))

        assertEquals(Outcome.Migrated(emptyList()), LegacySettingsMigration.migrate(storage, "p", manifest("Countdown"), descriptor("Countdown")))
        val values = settings(storage, "p")!!
        assertEquals("Lisbon", values.getString("title"))
        assertEquals("2027-05-04", values.getString("targetDate"))
        assertEquals(true, values.getBoolean("repeatYearly"))
        assertEquals("rose", values.getString("accent"))
        assertEquals("", storage.getString("p", LegacySettingsMigration.LEGACY_KEY))
        assertEquals(text, storage.getString("p", LegacySettingsMigration.PRESERVED_KEY))

        val record = storage.getJSON("p", LegacySettingsMigration.SETTINGS_KEY)
        assertEquals(Outcome.NothingToMigrate, LegacySettingsMigration.migrate(storage, "p", manifest("Countdown"), descriptor("Countdown")))
        assertEquals(record, storage.getJSON("p", LegacySettingsMigration.SETTINGS_KEY))

        // Reset to defaults removes settings.v1; the old configuration must not come back.
        storage.remove("p", LegacySettingsMigration.SETTINGS_KEY)
        assertEquals(Outcome.NothingToMigrate, LegacySettingsMigration.migrate(storage, "p", manifest("Countdown"), descriptor("Countdown")))
        assertNull(storage.getJSON("p", LegacySettingsMigration.SETTINGS_KEY))
    }

    @Test
    fun malformedConfigurationIsLeftUntouched() {
        val storage = StorageModule(temporary.newFolder())
        val malformed = listOf(
            "not json",
            legacy("countdown", JSONObject(countdown.toString()).put("targetDate", "2027-02-30")),
            legacy("countdown", JSONObject(countdown.toString()).put("accent", "red")),
            legacy("countdown", JSONObject(countdown.toString()).put("extra", 1)),
            legacy("countdown", JSONObject(countdown.toString()).put("title", "x".repeat(41))),
            legacy("weather", JSONObject().put("city", "").put("latitude", 0).put("longitude", 0).put("useLocation", true).put("unit", "c")),
            JSONObject().put("version", 2).put("kind", "countdown").put("values", countdown).toString(),
            "x".repeat(5000),
        )
        for (text in malformed) {
            assertTrue(storage.setString("p", LegacySettingsMigration.LEGACY_KEY, text))
            assertEquals(text, Outcome.Malformed, LegacySettingsMigration.migrate(storage, "p", manifest("Countdown"), descriptor("Countdown")))
            assertNull(text, storage.getJSON("p", LegacySettingsMigration.SETTINGS_KEY))
            assertEquals(text, text, storage.getString("p", LegacySettingsMigration.LEGACY_KEY))
            assertEquals("", storage.getString("p", LegacySettingsMigration.PRESERVED_KEY))
        }
        // A JSON value under the old key is not a configuration either.
        storage.remove("p", LegacySettingsMigration.LEGACY_KEY)
        assertTrue(storage.setJSON("p", LegacySettingsMigration.LEGACY_KEY, JSONObject().put("version", 1)))
        assertEquals(Outcome.Malformed, LegacySettingsMigration.migrate(storage, "p", manifest("Countdown"), descriptor("Countdown")))
    }

    @Test
    fun valuesOutsideTheDeclarationAreDroppedNotGuessed() {
        val storage = StorageModule(temporary.newFolder())
        // Valid for the old form (1970–9999), outside the Settings date range (1900–2200).
        val text = legacy("countdown", JSONObject(countdown.toString()).put("targetDate", "2300-01-01"))
        storage.setString("p", LegacySettingsMigration.LEGACY_KEY, text)
        assertEquals(Outcome.Migrated(listOf("targetDate")), LegacySettingsMigration.migrate(storage, "p", manifest("Countdown"), descriptor("Countdown")))
        val values = settings(storage, "p")!!
        assertFalse(values.has("targetDate"))
        assertEquals("Lisbon", values.getString("title"))
        assertEquals(text, storage.getString("p", LegacySettingsMigration.PRESERVED_KEY))
    }

    @Test
    fun mapsWeatherHealthAndRepositoryConfigurations() {
        val storage = StorageModule(temporary.newFolder())
        storage.setString("w", LegacySettingsMigration.LEGACY_KEY, legacy("weather",
            JSONObject().put("city", "Oslo").put("latitude", 59.91).put("longitude", 10.75).put("useLocation", false).put("unit", "f")))
        assertEquals(Outcome.Migrated(emptyList()), LegacySettingsMigration.migrate(storage, "w", manifest("Local Weather (Location)"), descriptor("Local Weather (Location)")))
        val weather = settings(storage, "w")!!
        assertEquals("Oslo", weather.getJSONObject("city").getString("name"))
        assertEquals(59.91, weather.getJSONObject("city").getDouble("latitude"), 0.0)
        assertEquals(false, weather.getBoolean("useLocation"))
        assertEquals("f", weather.getString("unit"))

        storage.setString("n", LegacySettingsMigration.LEGACY_KEY, legacy("weather",
            JSONObject().put("city", " ").put("latitude", 12.5).put("longitude", 3.25).put("useLocation", true).put("unit", "c")))
        assertEquals(Outcome.Migrated(emptyList()), LegacySettingsMigration.migrate(storage, "n", manifest("Weather Now (MET Norway)"), descriptor("Weather Now (MET Norway)")))
        assertFalse("an empty city label means no saved city", settings(storage, "n")!!.has("city"))

        storage.setString("h", LegacySettingsMigration.LEGACY_KEY, legacy("healthCard", JSONObject().put("metric", "energy").put("stepsGoal", 12000).put("energyGoal", 650)))
        assertEquals(Outcome.Migrated(emptyList()), LegacySettingsMigration.migrate(storage, "h", manifest("Health Steps Ring"), descriptor("Health Steps Ring")))
        assertEquals(12000, settings(storage, "h")!!.getInt("stepsGoal"))

        storage.setString("r", LegacySettingsMigration.LEGACY_KEY, legacy("repoStats", JSONObject().put("repository", "apple/swift").put("accent", "green")))
        assertEquals(Outcome.Migrated(emptyList()), LegacySettingsMigration.migrate(storage, "r", manifest("GitHub Repo Stats"), descriptor("GitHub Repo Stats")))
        assertEquals("apple/swift", settings(storage, "r")!!.getString("repository"))
    }

    @Test
    fun savedSettingsWinAndTheOldValueIsOnlyMovedAside() {
        val storage = StorageModule(temporary.newFolder())
        val saved = JSONObject().put("formatVersion", 1).put("values", JSONObject().put("metric", "heart"))
        storage.setJSON("p", LegacySettingsMigration.SETTINGS_KEY, saved)
        val text = legacy("healthCard", JSONObject().put("metric", "steps").put("stepsGoal", 9000).put("energyGoal", 400))
        storage.setString("p", LegacySettingsMigration.LEGACY_KEY, text)
        assertEquals(Outcome.Superseded, LegacySettingsMigration.migrate(storage, "p", manifest("Health Steps Ring"), descriptor("Health Steps Ring")))
        assertEquals("heart", settings(storage, "p")!!.getString("metric"))
        assertEquals(text, storage.getString("p", LegacySettingsMigration.PRESERVED_KEY))
        assertEquals("", storage.getString("p", LegacySettingsMigration.LEGACY_KEY))
    }

    @Test
    fun onlyMigratedKindsThatDeclareSettingsAreTouched() {
        val storage = StorageModule(temporary.newFolder())
        val text = legacy("countdown", countdown)
        storage.setString("p", LegacySettingsMigration.LEGACY_KEY, text)
        val old = manifest("Countdown").apply { remove("settings") }
        assertEquals(Outcome.NotApplicable, LegacySettingsMigration.migrate(storage, "p", old, descriptor("Countdown")))
        assertEquals(Outcome.NotApplicable, LegacySettingsMigration.migrate(storage, "p", manifest("Countdown"), null))
        assertEquals(text, storage.getString("p", LegacySettingsMigration.LEGACY_KEY))
        for (template in listOf("Countdown", "Local Weather (Location)", "Weather Now (MET Norway)", "Health Steps Ring", "GitHub Repo Stats")) {
            assertTrue(template, LegacySettingsMigration.appliesTo(manifest(template), descriptor(template)))
        }
        for (template in listOf("Hydration Goal", "Mood Check-in", "Packing Checklist", "Habit Streak Tracker", "Habit Heatmap",
            "Plant Care", "Pocket Pet", "Photo Card", "Quick Launcher", "Wallpaper Match")) {
            assertFalse(template, LegacySettingsMigration.appliesTo(manifest(template), descriptor(template)))
        }
        assertNull(LegacySettingsMigration.settingsValues("hydration", legacy("hydration", JSONObject().put("goal", 8).put("glassML", 250))))
    }

    @Test
    fun settingsCheckMatchesTheKernel() {
        val number = JSONObject().put("type", "number").put("min", 0).put("max", 10)
        assertTrue(LegacySettingsMigration.fits(number, 10))
        assertFalse(LegacySettingsMigration.fits(number, 11))
        assertFalse(LegacySettingsMigration.fits(number, true))
        val text = JSONObject().put("type", "text").put("maxLength", 3)
        assertTrue(LegacySettingsMigration.fits(text, "a😀b"))
        assertFalse(LegacySettingsMigration.fits(text, "abcd"))
        assertFalse(LegacySettingsMigration.fits(text, "a\u0000"))
        val date = JSONObject().put("type", "date")
        assertTrue(LegacySettingsMigration.fits(date, "2200-12-31"))
        assertFalse(LegacySettingsMigration.fits(date, "2201-01-01"))
        assertFalse(LegacySettingsMigration.fits(date, "2027-02-29"))
        val place = JSONObject().put("type", "place")
        assertTrue(LegacySettingsMigration.fits(place, JSONObject().put("name", "Oslo").put("latitude", 59.9).put("longitude", 10.7)))
        assertFalse(LegacySettingsMigration.fits(place, JSONObject().put("name", "Oslo").put("latitude", 91).put("longitude", 10.7)))
        assertFalse(LegacySettingsMigration.fits(place, JSONObject().put("name", " ").put("latitude", 1).put("longitude", 1)))
    }
}
