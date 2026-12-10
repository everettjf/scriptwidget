package com.everettjf.scriptwidget.core.system

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class AudioOutputModuleTest {
    // AudioDeviceInfo.TYPE_* values.
    private val builtinSpeaker = 2; private val wiredHeadphones = 4; private val bluetoothA2dp = 8; private val hdmi = 9
    private val usbHeadset = 22; private val bleHeadset = 26; private val telephony = 18

    @Test fun replyHasExactlyNameKindVolumeAndMuted() {
        val module = AudioOutputModule { AudioOutputReading(bluetoothA2dp, "Pixel Buds Pro", volume = 7, minimum = 0, maximum = 15, muted = false) }
        assertEquals("{\"kind\":\"bluetooth\",\"muted\":false,\"name\":\"Pixel Buds Pro\",\"volume\":0.47}", module.read())
        assertEquals(setOf("\$system.audioOutput"), module.apis)
        assertTrue(module.handles("system.audioOutput"))
    }

    @Test fun noOutputDeviceIsNull() {
        assertEquals("null", AudioOutputModule { null }.read())
    }

    @Test fun builtInDevicesAreNamedByKindNotByPhoneModel() {
        assertEquals("{\"kind\":\"speaker\",\"muted\":true,\"name\":\"Speaker\",\"volume\":0}",
            AudioOutputModule { AudioOutputReading(builtinSpeaker, "Pixel 8", volume = 0, minimum = 0, maximum = 25, muted = true) }.read())
        assertEquals("Headphones", AudioOutputRules.reply(AudioOutputReading(wiredHeadphones, "Pixel 8", 3, 0, 15, false))!!.getString("name"))
    }

    @Test fun aSystemFailureIsUnavailable() {
        try {
            AudioOutputModule { throw IllegalStateException("audio server died") }.read()
            throw AssertionError("expected a rejection")
        } catch (error: SystemReject) {
            assertEquals(AudioOutputModule.UNAVAILABLE, error.message)
        }
    }

    @Test fun rulesBoundKindsNamesAndVolumes() {
        assertEquals("speaker", AudioOutputRules.kind(builtinSpeaker))
        assertEquals("headphones", AudioOutputRules.kind(wiredHeadphones))
        assertEquals("bluetooth", AudioOutputRules.kind(bluetoothA2dp))
        assertEquals("bluetooth", AudioOutputRules.kind(bleHeadset))
        assertEquals("usb", AudioOutputRules.kind(usbHeadset))
        assertEquals("hdmi", AudioOutputRules.kind(hdmi))
        assertEquals("other", AudioOutputRules.kind(telephony))
        assertTrue(AudioOutputRules.KINDS.containsAll(listOf("speaker", "headphones", "bluetooth", "usb", "hdmi", "other")))
        val long = AudioOutputRules.name(" ‮a\n" + "é".repeat(100), "bluetooth")
        assertEquals(64, long.codePointCount(0, long.length)); assertTrue(long.startsWith("a"))
        assertEquals("Bluetooth Audio", AudioOutputRules.name("​\n ", "bluetooth"))
        assertEquals("USB Audio", AudioOutputRules.name(null, "usb"))
        assertEquals(0.5, AudioOutputRules.volume(5, 0, 10)!!, 0.0)
        assertEquals(1.0, AudioOutputRules.volume(12, 0, 10)!!, 0.0)
        assertEquals(0.0, AudioOutputRules.volume(-1, 0, 10)!!, 0.0)
        assertEquals(0.33, AudioOutputRules.volume(2, 1, 4)!!, 0.0)
        assertNull(AudioOutputRules.volume(3, 5, 5))
        val unknown = AudioOutputRules.reply(AudioOutputReading(hdmi, "TV", 0, 0, 0, null))!!
        assertTrue(unknown.isNull("volume") && unknown.isNull("muted"))
    }
}
