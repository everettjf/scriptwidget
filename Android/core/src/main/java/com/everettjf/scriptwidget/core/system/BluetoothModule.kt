package com.everettjf.scriptwidget.core.system

import android.content.Context
import android.hardware.BatteryState
import android.hardware.input.InputManager
import android.view.InputDevice
import com.everettjf.scriptwidget.core.runtime.ExecutionRequest
import com.everettjf.scriptwidget.core.runtime.NativeModule
import org.json.JSONArray
import org.json.JSONObject

/** The `$bluetooth` rejections, with the Apple runtime's codes. */
enum class BluetoothError(val message: String) {
    PERMISSION("[permission_denied] Declare bluetooth in widget.json"),
    UNSUPPORTED("[unsupported_platform] \$bluetooth.devices is not supported on Android in this release"),
    READ_ONLY("[timeline_read_only] Read Bluetooth batteries in the current entry"),
    QUERY_LIMIT("[query_limit] Too many system data queries");

    fun reject(): SystemReject = SystemReject(message)
}

/**
 * What the system reports for one external input device, before any bounding. [sources] is the
 * `InputDevice.SOURCE_*` mask, [capacity] the `BatteryState` capacity (0…1, NaN when unknown) and
 * [status] a `BatteryState.STATUS_*` value.
 */
class AccessoryReading(val name: String?, val sources: Int, val capacity: Float, val status: Int)

/** Pure rules of `$bluetooth`. */
object BluetoothRules {
    val KINDS = listOf("headphones", "mouse", "keyboard", "trackpad", "other")
    const val MAXIMUM_ITEMS = 16
    const val MAXIMUM_NAME_CHARACTERS = 64

    private fun has(sources: Int, source: Int) = sources and source == source

    /** The kind from the device's input sources; headphones are only recognized by name. */
    fun kind(sources: Int, name: String): String {
        val lower = name.lowercase()
        return when {
            listOf("airpods", "headphone", "headset", "earbud", "buds", "beats").any { it in lower } -> "headphones"
            has(sources, InputDevice.SOURCE_GAMEPAD) || has(sources, InputDevice.SOURCE_JOYSTICK) -> "other"
            has(sources, InputDevice.SOURCE_TOUCHPAD) || "trackpad" in lower || "touchpad" in lower -> "trackpad"
            has(sources, InputDevice.SOURCE_MOUSE) || "mouse" in lower -> "mouse"
            has(sources, InputDevice.SOURCE_KEYBOARD) || "keyboard" in lower -> "keyboard"
            else -> "other"
        }
    }

    /** The name without control or format characters, trimmed, at most 64 characters; null when nothing is left. */
    fun name(raw: String?): String? {
        val cleaned = raw?.filterNot { Character.isISOControl(it) || Character.getType(it) == Character.FORMAT.toInt() }?.trim() ?: return null
        val end = cleaned.offsetByCodePoints(0, minOf(MAXIMUM_NAME_CHARACTERS, cleaned.codePointCount(0, cleaned.length)))
        return cleaned.substring(0, end).trimEnd().ifEmpty { null }
    }

    /** The name used when the device gives none. */
    fun fallbackName(kind: String): String = when (kind) {
        "headphones" -> "Headphones"
        "mouse" -> "Mouse"
        "keyboard" -> "Keyboard"
        "trackpad" -> "Trackpad"
        else -> "Accessory"
    }

    /** The capacity as 0…1, rounded to hundredths; null when unknown or out of range. */
    fun level(capacity: Float): Double? =
        if (capacity.isFinite() && capacity >= 0f && capacity <= 1f) Math.round(capacity * 100.0) / 100.0 else null

    /** Charging, not charging, or unknown. */
    fun charging(status: Int): Boolean? = when (status) {
        BatteryState.STATUS_CHARGING -> true
        BatteryState.STATUS_DISCHARGING, BatteryState.STATUS_NOT_CHARGING, BatteryState.STATUS_FULL -> false
        else -> null
    }

    /** `{status, items}` with exactly the documented fields: sorted by name, at most 16, no addresses or identifiers. */
    fun reply(readings: List<AccessoryReading>): JSONObject {
        val items = readings.mapNotNull { reading ->
            val level = level(reading.capacity) ?: return@mapNotNull null
            val named = name(reading.name)
            val kind = kind(reading.sources, named.orEmpty())
            Triple(named ?: fallbackName(kind), kind, level) to charging(reading.status)
        }.sortedWith(compareBy({ it.first.first }, { it.first.second }, { it.first.third })).take(MAXIMUM_ITEMS)
        val array = JSONArray()
        for ((item, charging) in items) {
            array.put(JSONObject().put("name", item.first).put("kind", item.second)
                .put("battery", JSONObject().put("level", item.third)).put("charging", charging ?: JSONObject.NULL))
        }
        return JSONObject().put("status", "ok").put("items", array)
    }
}

/** The system side of `$bluetooth`. */
interface BluetoothPlatform {
    /** The device can report accessory batteries at all. */
    fun isAvailable(): Boolean
    /** The external input devices that report a battery. */
    fun read(): List<AccessoryReading>
}

/**
 * Accessory batteries through the public `InputDevice.getBatteryState()` (API 31): Bluetooth and
 * USB mice, keyboards, trackpads and game controllers whose driver reports a battery. It needs no
 * permission. Headphones are not input devices and Android has no public API for their battery, so
 * they are not listed. Only the name, the input sources and the battery are read; descriptors,
 * vendor and product numbers and addresses are not.
 */
class InputDeviceBatteryPlatform(context: Context) : BluetoothPlatform {
    private val appContext = context.applicationContext

    override fun isAvailable(): Boolean = appContext.getSystemService(InputManager::class.java) != null

    override fun read(): List<AccessoryReading> {
        val manager = appContext.getSystemService(InputManager::class.java) ?: return emptyList()
        // A device has a handful of input devices; never walk an unbounded list.
        return manager.inputDeviceIds.take(64).mapNotNull { id ->
            val device = manager.getInputDevice(id) ?: return@mapNotNull null
            if (device.isVirtual || !device.isExternal) return@mapNotNull null
            val battery = device.batteryState
            if (!battery.isPresent) return@mapNotNull null
            AccessoryReading(device.name, device.sources, battery.capacity, battery.status)
        }
    }
}

/**
 * `$bluetooth`: `isAvailable()`, `authorizationStatus()` and `devices()`, read-only.
 *
 * `devices()` checks, in the Apple runtime's order: a package that declares `bluetooth`
 * (`permission_denied`); not a future timeline entry or Live Activity (`timeline_read_only`); the
 * eight-query budget (`query_limit`); platform availability (`unsupported_platform`). Reading input
 * devices needs no Android permission, so there is nothing for the user to allow beyond the
 * package's permission. Nothing is persisted or logged.
 */
class BluetoothModule(private val platform: BluetoothPlatform) : NativeModule {
    override val apis: Set<String> = setOf("\$bluetooth")

    override fun handles(operation: String): Boolean = operation.startsWith("bluetooth.")

    override fun call(request: ExecutionRequest, operation: String, payload: String?): String? {
        val context = CallContext.from(request)
        val value = when (operation) {
            "bluetooth.isAvailable" -> isAvailable(context).toString()
            "bluetooth.authorizationStatus" -> JSONObject.quote(authorizationStatus(context))
            else -> throw IllegalArgumentException("Unsupported operation $operation")
        }
        SystemLog.call(operation, "ok")
        return value
    }

    override fun start(request: ExecutionRequest, operation: String, payload: JSONObject?, done: (ok: Boolean, json: String?) -> Unit) {
        val context = CallContext.from(request)
        when (operation) {
            "bluetooth.devices" -> runSystemCall(operation, done) { devices(context).toString() }
            else -> done(false, JSONObject.quote("Unsupported operation $operation"))
        }
    }

    fun isAvailable(context: CallContext): Boolean = context.declares(PERMISSION) && platform.isAvailable()

    /** `undeclared` without the permission; `unavailable` without a platform; otherwise `authorized`. */
    fun authorizationStatus(context: CallContext): String = when {
        !context.declares(PERMISSION) -> "undeclared"
        platform.isAvailable() -> "authorized"
        else -> "unavailable"
    }

    fun devices(context: CallContext): JSONObject {
        if (!context.declares(PERMISSION)) throw BluetoothError.PERMISSION.reject()
        if (context.isTimelineProjection || context.isLiveActivity) throw BluetoothError.READ_ONLY.reject()
        if (!context.consumeDataQuery()) throw BluetoothError.QUERY_LIMIT.reject()
        if (!platform.isAvailable()) throw BluetoothError.UNSUPPORTED.reject()
        return BluetoothRules.reply(platform.read())
    }

    companion object {
        const val PERMISSION = "bluetooth"
    }
}
