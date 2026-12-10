package com.everettjf.scriptwidget.ui

import android.app.DatePickerDialog
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Card
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Slider
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar
import kotlin.math.roundToInt

/** One Settings 1.0 declaration from widget.json; see docs/settings-api.md. */
class WidgetSettingField(val key: String, val type: String, val title: String, val default: Any?, val options: List<Pair<String, String>>,
    val min: Double?, val max: Double?, val step: Double?, val maxLength: Int, val placeholder: String?) {
    companion object {
        fun parse(manifest: JSONObject?): List<WidgetSettingField> {
            val array = manifest?.optJSONArray("settings") ?: return emptyList()
            return (0 until array.length()).mapNotNull { array.optJSONObject(it) }.map { item ->
                val options = item.optJSONArray("options") ?: JSONArray()
                WidgetSettingField(
                    key = item.optString("key"), type = item.optString("type"), title = item.optString("title"),
                    default = item.opt("default")?.takeIf { it != JSONObject.NULL },
                    options = (0 until options.length()).mapNotNull { options.optJSONObject(it) }.map { it.optString("value") to it.optString("title") },
                    min = item.optDouble("min").takeIf { !it.isNaN() }, max = item.optDouble("max").takeIf { !it.isNaN() },
                    step = item.optDouble("step").takeIf { !it.isNaN() }, maxLength = item.optInt("maxLength", 100),
                    placeholder = item.optString("placeholder").takeIf { item.has("placeholder") && it.isNotEmpty() },
                )
            }
        }
    }

    /** The value `$settings` shows when nothing valid is saved. */
    fun fallback(): Any? = default ?: when (type) {
        "toggle" -> false
        "choice" -> options.firstOrNull()?.first ?: ""
        "text" -> ""
        "number" -> min
        else -> null
    }
}

private val hexColor = Regex("^#[0-9A-F]{6}$")
private val isoDate = Regex("^[0-9]{4}-[0-9]{2}-[0-9]{2}$")

/** The saved value when it is still valid for the declaration, else the fallback; mirrors the shared kernel. */
internal fun settingValue(field: WidgetSettingField, saved: JSONObject?): Any? {
    val value = saved?.opt(field.key)
    val valid = when (field.type) {
        "toggle" -> value is Boolean
        "choice" -> value is String && field.options.any { it.first == value }
        "text" -> value is String && value.codePointCount(0, value.length) <= field.maxLength
        "number" -> value is Number && value.toDouble().let { it.isFinite() && it >= (field.min ?: it) && it <= (field.max ?: it) }
        "date" -> value is String && isoDate.matches(value)
        "color" -> value is String && hexColor.matches(value)
        "place" -> value is JSONObject && value.optString("name").isNotBlank() && value.has("latitude") && value.has("longitude")
        "calendar" -> value is String && value.isNotEmpty()
        else -> false
    }
    return if (valid) value else field.fallback()
}

/**
 * The settings form of a package that declares Settings 1.0. Values are saved
 * in the package's own storage under `settings.v1`, where `$settings` reads them.
 */
@Composable
/**
 * [onEditCode] receives the record of the values now in the form, for the copy. [files] are
 * the package's files; their `record-template.json` tells whether an older configuration
 * should be moved into the settings first (see docs/settings-migration-plan.md).
 */
fun SettingsSection(installation: String, manifest: JSONObject?, onSaved: () -> Unit, onEditCode: (JSONObject) -> Unit,
    files: com.everettjf.scriptwidget.core.runtime.PackageFiles? = null) {
    val fields = remember(manifest) { WidgetSettingField.parse(manifest) }
    if (fields.isEmpty()) return
    val storage = com.everettjf.scriptwidget.AppServices.runtime.storage
    val values = remember(installation, manifest) {
        migrateLegacySettings(installation, manifest, files)
        val saved = storage.getJSON(installation, SETTINGS_KEY)?.let { runCatching { JSONObject(it) }.getOrNull() }
            ?.takeIf { it.optInt("formatVersion") == 1 }?.optJSONObject("values")
        mutableStateMapOf<String, Any?>().apply { fields.forEach { put(it.key, settingValue(it, saved)) } }
    }
    var message by remember { mutableStateOf<String?>(null) }
    val record = {
        val saved = JSONObject()
        for (field in fields) saved.put(field.key, values[field.key] ?: JSONObject.NULL)
        JSONObject().put("formatVersion", 1).put("values", saved)
    }
    val save = {
        val text = record()
        message = if (text.toString().toByteArray().size > MAXIMUM_BYTES) "These settings are too large to save."
        else if (!storage.setJSON(installation, SETTINGS_KEY, text)) "Settings could not be saved."
        else { onSaved(); null }
    }

    Card(Modifier.fillMaxWidth()) {
        Column(Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("Settings", style = MaterialTheme.typography.titleSmall, modifier = Modifier.weight(1f))
                TextButton(onClick = {
                    storage.remove(installation, SETTINGS_KEY)
                    fields.forEach { values[it.key] = it.fallback() }
                    onSaved()
                }) { Text("Reset") }
            }
            for (field in fields) SettingRow(field, values[field.key]) { values[field.key] = it; save() }
            message?.let { Text(it, color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.bodySmall) }
            OutlinedButton(onClick = { onEditCode(record()) }, modifier = Modifier.fillMaxWidth()) { Text("Edit code") }
            Text("Settings change only this widget. Edit code makes a copy with these settings whose code you can change freely.",
                style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}

@Composable
private fun SettingRow(field: WidgetSettingField, value: Any?, onChange: (Any?) -> Unit) {
    val context = LocalContext.current
    when (field.type) {
        "toggle" -> Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            Text(field.title, Modifier.weight(1f))
            Switch(checked = value == true, onCheckedChange = { onChange(it) })
        }
        "choice" -> {
            var open by remember { mutableStateOf(false) }
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Text(field.title, Modifier.weight(1f))
                Box {
                    OutlinedButton(onClick = { open = true }) { Text(field.options.firstOrNull { it.first == value }?.second ?: "Choose") }
                    DropdownMenu(open, onDismissRequest = { open = false }) {
                        for ((option, title) in field.options) DropdownMenuItem(text = { Text(title) }, onClick = { open = false; onChange(option) })
                    }
                }
            }
        }
        "text" -> {
            // Saved when the text changes; the length limit is applied while typing.
            OutlinedTextField(value as? String ?: "", { text ->
                val limited = if (text.codePointCount(0, text.length) > field.maxLength) text.substring(0, text.offsetByCodePoints(0, field.maxLength)) else text
                onChange(limited.filter { it == '\t' || it == '\n' || it == '\r' || it.code >= 0x20 && it.code != 0x7F })
            }, label = { Text(field.title) }, placeholder = field.placeholder?.let { { Text(it) } }, singleLine = true, modifier = Modifier.fillMaxWidth())
        }
        "number" -> {
            val minimum = field.min ?: 0.0
            val maximum = field.max ?: 1.0
            val step = field.step ?: if (maximum - minimum <= 100 && minimum == minimum.roundToInt().toDouble()) 1.0 else (maximum - minimum) / 100
            val current = (value as? Number)?.toDouble() ?: minimum
            Column {
                Row { Text(field.title, Modifier.weight(1f)); Text(format(current), color = MaterialTheme.colorScheme.onSurfaceVariant) }
                val steps = ((maximum - minimum) / step).roundToInt() - 1
                var draft by remember(current) { mutableStateOf(current.toFloat()) }
                Slider(value = draft, onValueChange = { draft = it }, valueRange = minimum.toFloat()..maximum.toFloat(), steps = steps.coerceIn(0, 200),
                    onValueChangeFinished = {
                        val snapped = (minimum + ((draft - minimum) / step).roundToInt() * step).coerceIn(minimum, maximum)
                        val rounded = (snapped * 1_000_000).roundToInt() / 1_000_000.0
                        onChange(if (rounded == rounded.roundToInt().toDouble()) rounded.roundToInt() else rounded)
                    })
            }
        }
        "date" -> Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            Text(field.title, Modifier.weight(1f))
            OutlinedButton(onClick = {
                val calendar = Calendar.getInstance()
                (value as? String)?.split("-")?.mapNotNull { it.toIntOrNull() }?.takeIf { it.size == 3 }?.let { calendar.set(it[0], it[1] - 1, it[2]) }
                DatePickerDialog(context, { _, year, month, day -> onChange("%04d-%02d-%02d".format(year, month + 1, day)) },
                    calendar.get(Calendar.YEAR), calendar.get(Calendar.MONTH), calendar.get(Calendar.DAY_OF_MONTH)).show()
            }) { Text(value as? String ?: "Choose") }
        }
        "color" -> Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Text(field.title)
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                for (hex in SWATCHES) {
                    val selected = value == hex
                    Box(Modifier.size(28.dp).background(Color(android.graphics.Color.parseColor(hex)), CircleShape)
                        .border(if (selected) 3.dp else 1.dp, if (selected) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.outline, CircleShape)
                        .clickable { onChange(hex) })
                }
            }
        }
        "place" -> PlaceRow(field, value as? JSONObject, onChange)
        "calendar" -> OutlinedTextField(value as? String ?: "", { onChange(it.take(256).ifEmpty { null }) }, label = { Text(field.title) },
            placeholder = { Text("Calendar ID") }, singleLine = true, modifier = Modifier.fillMaxWidth())
    }
}

@Composable
private fun PlaceRow(field: WidgetSettingField, place: JSONObject?, onChange: (Any?) -> Unit) {
    var name by remember(place) { mutableStateOf(place?.optString("name").orEmpty()) }
    var latitude by remember(place) { mutableStateOf(place?.opt("latitude")?.toString().orEmpty()) }
    var longitude by remember(place) { mutableStateOf(place?.opt("longitude")?.toString().orEmpty()) }
    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Text(field.title)
        OutlinedTextField(name, { name = it.take(80) }, label = { Text("City") }, singleLine = true, modifier = Modifier.fillMaxWidth())
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            OutlinedTextField(latitude, { latitude = it }, label = { Text("Latitude") }, singleLine = true, modifier = Modifier.weight(1f),
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal))
            OutlinedTextField(longitude, { longitude = it }, label = { Text("Longitude") }, singleLine = true, modifier = Modifier.weight(1f),
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal))
        }
        val lat = latitude.toDoubleOrNull()
        val lon = longitude.toDoubleOrNull()
        val valid = name.isNotBlank() && lat != null && lat in -90.0..90.0 && lon != null && lon in -180.0..180.0
        OutlinedButton(onClick = { onChange(JSONObject().put("name", name.trim()).put("latitude", lat).put("longitude", lon)) }, enabled = valid) { Text("Use this place") }
    }
}

private fun format(value: Double): String = if (value == value.roundToInt().toDouble()) value.roundToInt().toString() else "%.2f".format(value)

internal const val SETTINGS_KEY = "settings.v1"

/**
 * Moves a configuration saved by the Apple app's Records & Configuration into `settings.v1`
 * once, for the record kinds whose templates now declare settings. Safe to call every time;
 * a malformed old configuration is left as it is.
 */
internal fun migrateLegacySettings(installation: String, manifest: JSONObject?, files: com.everettjf.scriptwidget.core.runtime.PackageFiles?) {
    val descriptor = files?.let { runCatching { it.readText("record-template.json") }.getOrNull() } ?: return
    com.everettjf.scriptwidget.core.pkg.LegacySettingsMigration.migrate(
        com.everettjf.scriptwidget.AppServices.runtime.storage, installation, manifest, descriptor)
}
private const val MAXIMUM_BYTES = 8192
private val SWATCHES = listOf("#F5B92E", "#FF6B5A", "#34C759", "#0A84FF", "#AF52DE", "#8E8E93", "#1D4450")

/**
 * Duplicate: a new package named "<name> Copy" with a fresh identity and empty
 * storage of its own, the same as on iPhone, iPad and Mac. Only the Settings 1.0
 * values are carried over: [record] when given, else what the original saved.
 */
fun forkPackage(item: com.everettjf.scriptwidget.InstalledPackage, record: JSONObject? = null): com.everettjf.scriptwidget.InstalledPackage {
    val storage = com.everettjf.scriptwidget.AppServices.runtime.storage
    val copy = com.everettjf.scriptwidget.AppServices.library.duplicate(item.name)
    if (WidgetSettingField.parse(item.manifest).isNotEmpty()) {
        if (record == null) migrateLegacySettings(item.installation, item.manifest, item.files)
        val carried = record ?: storage.getJSON(item.installation, SETTINGS_KEY)?.let { runCatching { JSONObject(it) }.getOrNull() }
        if (carried != null) storage.setJSON(copy.installation, SETTINGS_KEY, carried)
    }
    return copy
}
