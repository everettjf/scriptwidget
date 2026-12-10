package com.everettjf.scriptwidget.core.system

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioDeviceInfo
import android.media.AudioManager
import com.everettjf.scriptwidget.core.runtime.ExecutionRequest
import com.everettjf.scriptwidget.core.runtime.NativeModule
import org.json.JSONObject

/**
 * What the system reports for the device media plays on, before any bounding. [type] is an
 * `AudioDeviceInfo.TYPE_*` value, [volume] the media stream's index and [minimum]/[maximum] its
 * range, [muted] whether the media stream is muted.
 */
class AudioOutputReading(val type: Int, val productName: String?, val volume: Int, val minimum: Int, val maximum: Int, val muted: Boolean?)

/** Pure rules of `$system.audioOutput()`. */
object AudioOutputRules {
    val KINDS = listOf("speaker", "headphones", "bluetooth", "usb", "hdmi", "airplay", "other")
    const val MAXIMUM_NAME_CHARACTERS = 64

    fun kind(type: Int): String = when (type) {
        AudioDeviceInfo.TYPE_BUILTIN_SPEAKER, AudioDeviceInfo.TYPE_BUILTIN_SPEAKER_SAFE, AudioDeviceInfo.TYPE_BUILTIN_EARPIECE -> "speaker"
        AudioDeviceInfo.TYPE_WIRED_HEADSET, AudioDeviceInfo.TYPE_WIRED_HEADPHONES -> "headphones"
        AudioDeviceInfo.TYPE_BLUETOOTH_A2DP, AudioDeviceInfo.TYPE_BLUETOOTH_SCO, AudioDeviceInfo.TYPE_BLE_HEADSET,
        AudioDeviceInfo.TYPE_BLE_SPEAKER, AudioDeviceInfo.TYPE_BLE_BROADCAST, AudioDeviceInfo.TYPE_HEARING_AID -> "bluetooth"
        AudioDeviceInfo.TYPE_USB_DEVICE, AudioDeviceInfo.TYPE_USB_ACCESSORY, AudioDeviceInfo.TYPE_USB_HEADSET -> "usb"
        AudioDeviceInfo.TYPE_HDMI, AudioDeviceInfo.TYPE_HDMI_ARC, AudioDeviceInfo.TYPE_HDMI_EARC -> "hdmi"
        else -> "other"
    }

    /** The name used when the device gives none, and always for the built-in speaker and wired headphones. */
    fun fallbackName(kind: String): String = when (kind) {
        "speaker" -> "Speaker"
        "headphones" -> "Headphones"
        "bluetooth" -> "Bluetooth Audio"
        "usb" -> "USB Audio"
        "hdmi" -> "Display Audio"
        "airplay" -> "AirPlay"
        else -> "Audio Output"
    }

    /**
     * The name a script sees. Android names the built-in speaker and the headphone jack after the
     * phone model, so those take their kind's name; other devices keep theirs, without control or
     * format characters, trimmed, at most 64 characters.
     */
    fun name(raw: String?, kind: String): String {
        if (kind == "speaker" || kind == "headphones") return fallbackName(kind)
        val cleaned = raw?.filterNot { Character.isISOControl(it) || Character.getType(it) == Character.FORMAT.toInt() }?.trim().orEmpty()
        val end = cleaned.offsetByCodePoints(0, minOf(MAXIMUM_NAME_CHARACTERS, cleaned.codePointCount(0, cleaned.length)))
        return cleaned.substring(0, end).trimEnd().ifEmpty { fallbackName(kind) }
    }

    /** The stream index as 0…1, rounded to hundredths; null when the range is empty. */
    fun volume(index: Int, minimum: Int, maximum: Int): Double? {
        if (maximum <= minimum) return null
        val share = ((index - minimum).toDouble() / (maximum - minimum)).coerceIn(0.0, 1.0)
        return Math.round(share * 100.0) / 100.0
    }

    /** Exactly `{name, kind, volume, muted}`, or null when nothing plays anywhere. */
    fun reply(reading: AudioOutputReading?): JSONObject? {
        reading ?: return null
        val kind = kind(reading.type)
        return JSONObject().put("name", name(reading.productName, kind)).put("kind", kind)
            .put("volume", volume(reading.volume, reading.minimum, reading.maximum) ?: JSONObject.NULL)
            .put("muted", reading.muted ?: JSONObject.NULL)
    }
}

/** The system side of `$system.audioOutput()`. */
fun interface AudioOutputPlatform {
    /** The device media would play on now, or null when there is none. */
    fun read(): AudioOutputReading?
}

/**
 * The output media plays on, through public `AudioManager` calls that need no permission:
 * `getAudioDevicesForAttributes` (API 33) for a media `AudioAttributes` gives the device the audio
 * policy routes music to now, which is what a person means by "the current output"; the media
 * stream's volume and mute state go with it. Only the type, the product name and the stream
 * volume are read; addresses and device identifiers are not.
 */
class AndroidAudioOutputPlatform(context: Context) : AudioOutputPlatform {
    private val appContext = context.applicationContext

    override fun read(): AudioOutputReading? {
        val manager = appContext.getSystemService(AudioManager::class.java) ?: throw SystemReject(AudioOutputModule.UNAVAILABLE)
        val media = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build()
        val device = manager.getAudioDevicesForAttributes(media).firstOrNull() ?: return null
        val stream = AudioManager.STREAM_MUSIC
        return AudioOutputReading(
            type = device.type,
            productName = device.productName?.toString(),
            volume = manager.getStreamVolume(stream),
            minimum = manager.getStreamMinVolume(stream),
            maximum = manager.getStreamMaxVolume(stream),
            muted = manager.isStreamMute(stream),
        )
    }
}

/**
 * `$system.audioOutput()` (runtime 1.10): the current output device and its volume, read-only
 * and without a permission. Listing `$system.audioOutput` in the supported APIs is what turns the
 * shared android-apis.js on. Nothing is changed, persisted or logged beyond the operation name.
 */
class AudioOutputModule(private val platform: AudioOutputPlatform) : NativeModule {
    override val apis: Set<String> = setOf("\$system.audioOutput")

    override fun handles(operation: String): Boolean = operation == OPERATION

    override fun call(request: ExecutionRequest, operation: String, payload: String?): String? {
        if (operation != OPERATION) throw IllegalArgumentException("Unsupported operation $operation")
        val reply = read()
        SystemLog.call(operation, "ok")
        return reply
    }

    /** The reply as JSON text: the object, or `null` when there is no output device. */
    fun read(): String {
        val reply = try {
            AudioOutputRules.reply(platform.read())
        } catch (error: SystemReject) {
            throw error
        } catch (error: RuntimeException) {
            throw SystemReject(UNAVAILABLE)
        }
        return reply?.let { Canonical.encode(it) } ?: "null"
    }

    companion object {
        const val OPERATION = "system.audioOutput"
        const val UNAVAILABLE = "[unavailable] The audio output could not be read"
    }
}
