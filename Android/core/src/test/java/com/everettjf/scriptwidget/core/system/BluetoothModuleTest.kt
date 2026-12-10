package com.everettjf.scriptwidget.core.system

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class BluetoothModuleTest {
    private class FakePlatform(var available: Boolean = true, var readings: List<AccessoryReading> = emptyList()) : BluetoothPlatform {
        var reads = 0
        override fun isAvailable() = available
        override fun read(): List<AccessoryReading> { reads += 1; return readings }
    }

    // InputDevice.SOURCE_* and BatteryState.STATUS_* values.
    private val keyboard = 0x101; private val mouse = 0x2002; private val touchpad = 0x100008; private val gamepad = 0x401
    private val charging = 2; private val discharging = 3; private val unknown = 1

    private val platform = FakePlatform(readings = listOf(
        AccessoryReading("Magic Mouse", mouse or keyboard, 1f, charging),
        AccessoryReading("K380 Keyboard", keyboard, 0.52f, discharging),
        AccessoryReading(null, touchpad, 0.4f, unknown),
        AccessoryReading("Controller", gamepad, Float.NaN, discharging),
    ))
    private val module = BluetoothModule(platform)
    private fun widget(queries: Int = 8, projection: Boolean = false) = context(setOf("bluetooth"), runtime = "1.9", queries = queries, projection = projection)

    @Test fun devicesHaveNamesKindsAndLevelsOnly() {
        assertEquals(
            "{\"items\":[{\"battery\":{\"level\":0.52},\"charging\":false,\"kind\":\"keyboard\",\"name\":\"K380 Keyboard\"},{\"battery\":{\"level\":1},\"charging\":true,\"kind\":\"mouse\",\"name\":\"Magic Mouse\"},{\"battery\":{\"level\":0.4},\"charging\":null,\"kind\":\"trackpad\",\"name\":\"Trackpad\"}],\"status\":\"ok\"}",
            Canonical.encode(module.devices(widget())),
        )
    }

    @Test fun rulesBoundNamesAndItems() {
        assertEquals("headphones", BluetoothRules.kind(keyboard, "Galaxy Buds2 Pro"))
        assertEquals("other", BluetoothRules.kind(gamepad, "Xbox Wireless Controller"))
        assertEquals("trackpad", BluetoothRules.kind(0, "Magic Trackpad"))
        assertEquals("other", BluetoothRules.kind(0, "Pen"))
        val long = BluetoothRules.name(" ‮a\n" + "é".repeat(100))!!
        assertEquals(64, long.codePointCount(0, long.length)); assertTrue(long.startsWith("a"))
        assertNull(BluetoothRules.name("​\n "))
        assertNull(BluetoothRules.level(1.5f)); assertNull(BluetoothRules.level(-0.1f)); assertNull(BluetoothRules.level(Float.NaN))
        assertEquals(0.33, BluetoothRules.level(0.333f)!!, 0.0)
        val many = List(20) { AccessoryReading("Mouse %02d".format(it), mouse, 0.5f, unknown) }
        val items = BluetoothRules.reply(many).getJSONArray("items")
        assertEquals(BluetoothRules.MAXIMUM_ITEMS, items.length())
        assertEquals("Mouse 00", items.getJSONObject(0).getString("name"))
    }

    @Test fun checksComeInTheDocumentedOrder() {
        assertRejectsWith(BluetoothError.PERMISSION.message) { module.devices(context(emptySet(), runtime = "1.9")) }
        assertRejectsWith(BluetoothError.PERMISSION.message) { module.devices(context(setOf("bluetooth"), hasManifest = false)) }
        assertRejectsWith(BluetoothError.READ_ONLY.message) { module.devices(widget(projection = true)) }
        assertRejectsWith(BluetoothError.QUERY_LIMIT.message) { module.devices(widget(queries = 0)) }
        assertEquals(0, platform.reads)
        assertEquals("undeclared", module.authorizationStatus(context(emptySet())))
        assertFalse(module.isAvailable(context(emptySet())))
        assertEquals("authorized", module.authorizationStatus(widget()))
        assertTrue(module.isAvailable(widget()))

        val unsupported = BluetoothModule(FakePlatform(available = false))
        assertRejectsWith(BluetoothError.UNSUPPORTED.message) { unsupported.devices(widget()) }
        assertEquals("unavailable", unsupported.authorizationStatus(widget()))
        assertFalse(unsupported.isAvailable(widget()))
    }
}
