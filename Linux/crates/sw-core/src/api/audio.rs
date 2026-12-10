//! `$system.audioOutput()` (runtime 1.10): the current audio output device
//! and its volume, read-only and without a permission.
//!
//! The device is PipeWire's default sink, asked of WirePlumber's `wpctl`
//! (Omarchy ships PipeWire with WirePlumber) through [`crate::process`]: a
//! fixed argument list, never a shell, a deadline and a bounded output.
//! `wpctl inspect @DEFAULT_AUDIO_SINK@` gives the name and what kind of
//! device it is; `wpctl get-volume @DEFAULT_AUDIO_SINK@` gives the volume
//! (on wpctl's own scale, the one volume controls show) and whether it is
//! muted.
//!
//! Only `node.description` leaves this module, as the name. The node and
//! device names, which contain the Bluetooth address or the USB serial, are
//! only looked at to tell the kind and are never part of a reply; addresses
//! and identifiers are not read into it. Nothing is changed.

use std::path::PathBuf;
use std::time::Duration;

use serde_json::{Value, json};
use sw_quickjs::HostResult;

use crate::api::support::{is_control_or_format, system_log};
use crate::executor::{ExecutionRequest, NativeModule};
use crate::json::stringify;
use crate::process::{RunError, on_path, run_bounded};

/// The rejection when PipeWire does not answer in time or answers nonsense.
pub const UNAVAILABLE: &str = "[unavailable] The audio output could not be read";
const DEFAULT_SINK: &str = "@DEFAULT_AUDIO_SINK@";
const LIMIT: Duration = Duration::from_secs(1);
/// More than `wpctl inspect` prints for one node.
const MAXIMUM_OUTPUT_BYTES: usize = 64 * 1024;

/// One output device as a script sees it.
#[derive(Debug, Clone, PartialEq)]
pub struct AudioOutput {
    pub name: String,
    pub kind: &'static str,
    /// 0…1; `None` when the device has no volume.
    pub volume: Option<f64>,
    /// `None` when unknown.
    pub muted: Option<bool>,
}

/// Pure rules of `$system.audioOutput()`.
pub mod audio_rules {
    use super::*;

    pub const KINDS: [&str; 7] = ["speaker", "headphones", "bluetooth", "usb", "hdmi", "airplay", "other"];
    pub const MAXIMUM_NAME_CHARACTERS: usize = 64;

    /// The `key = "value"` properties `wpctl inspect` prints, one per line, some marked with `*`.
    pub fn properties(text: &str) -> Vec<(String, String)> {
        text.lines()
            .filter_map(|line| {
                let line = line.trim_start();
                let line = line.strip_prefix("* ").unwrap_or(line);
                let (key, value) = line.split_once(" = ")?;
                let value = value.trim();
                let value = value.strip_prefix('"').and_then(|value| value.strip_suffix('"')).unwrap_or(value);
                Some((key.trim().to_owned(), value.to_owned()))
            })
            .take(512)
            .collect()
    }

    /// The kind from the node's properties.
    pub fn kind(properties: &[(String, String)]) -> &'static str {
        let get = |key: &str| properties.iter().find(|(name, _)| name == key).map(|(_, value)| value.to_lowercase()).unwrap_or_default();
        let (api, node, bus, profile, form) = (get("device.api"), get("node.name"), get("device.bus"), get("device.profile.name"), get("device.form-factor"));
        if api == "bluez5" || node.starts_with("bluez_") {
            "bluetooth"
        } else if node.starts_with("raop_sink") || api == "raop" {
            "airplay"
        } else if node.contains("hdmi") || profile.contains("hdmi") || node.contains("displayport") {
            "hdmi"
        } else if bus == "usb" || node.starts_with("alsa_output.usb-") {
            "usb"
        } else if form == "headphone" || form == "headset" {
            "headphones"
        } else if api == "alsa" {
            "speaker"
        } else {
            "other"
        }
    }

    pub fn fallback_name(kind: &str) -> &'static str {
        match kind {
            "speaker" => "Speaker",
            "headphones" => "Headphones",
            "bluetooth" => "Bluetooth Audio",
            "usb" => "USB Audio",
            "hdmi" => "Display Audio",
            "airplay" => "AirPlay",
            _ => "Audio Output",
        }
    }

    /// The name without control or format characters, trimmed, at most 64 characters; the kind's name when nothing is left.
    pub fn name(raw: Option<&str>, kind: &str) -> String {
        let cleaned: String = raw.unwrap_or("").chars().filter(|character| !is_control_or_format(*character)).collect();
        let value: String = cleaned.trim().chars().take(MAXIMUM_NAME_CHARACTERS).collect();
        let value = value.trim_end();
        if value.is_empty() { fallback_name(kind).to_owned() } else { value.to_owned() }
    }

    /// `Volume: 0.40` or `Volume: 0.40 [MUTED]`: the level as 0…1 rounded to hundredths, and the mute state.
    pub fn volume(text: &str) -> Option<(f64, bool)> {
        let rest = text.trim().strip_prefix("Volume:")?.trim();
        let (number, flags) = rest.split_once(char::is_whitespace).unwrap_or((rest, ""));
        let value: f64 = number.parse().ok().filter(|value: &f64| value.is_finite() && *value >= 0.0)?;
        Some(((value.min(1.0) * 100.0).round() / 100.0, flags.contains("[MUTED]")))
    }

    /// Exactly `{name, kind, volume, muted}`, or null when there is no output device.
    pub fn reply(output: Option<&AudioOutput>) -> Value {
        match output {
            None => Value::Null,
            Some(output) => json!({ "name": output.name, "kind": output.kind, "volume": output.volume, "muted": output.muted }),
        }
    }
}

/// `$system.audioOutput()` for Linux. Listed in the supported APIs only when
/// `wpctl` is installed; without it the shared android-apis.js answers
/// `[unsupported_platform]` and `$system.supports("audioOutput")` is false.
#[derive(Debug, Clone)]
pub struct AudioOutputModule {
    program: PathBuf,
    installed: bool,
}

impl Default for AudioOutputModule {
    fn default() -> Self {
        Self::new()
    }
}

impl AudioOutputModule {
    pub const OPERATION: &'static str = "system.audioOutput";

    /// `wpctl` as the `PATH` finds it.
    pub fn new() -> Self {
        Self::with_program("wpctl")
    }

    /// Another program that takes the same arguments; for tests.
    pub fn with_program(program: impl Into<PathBuf>) -> Self {
        let program = program.into();
        let installed = on_path(&program);
        Self { program, installed }
    }

    fn wpctl(&self, arguments: &[&str]) -> Result<Option<String>, &'static str> {
        match run_bounded(&self.program, arguments, None, LIMIT, MAXIMUM_OUTPUT_BYTES, &[]) {
            // wpctl fails when there is no default sink (or no PipeWire to ask): no output device.
            Ok(finished) if !finished.success => Ok(None),
            Ok(finished) => String::from_utf8(finished.stdout).map(Some).map_err(|_| UNAVAILABLE),
            Err(RunError::NotFound | RunError::Failed | RunError::TimedOut | RunError::TooMuchOutput) => Err(UNAVAILABLE),
        }
    }

    /// The default sink, `None` when there is none.
    pub fn read(&self) -> Result<Option<AudioOutput>, String> {
        let Some(inspect) = self.wpctl(&["inspect", DEFAULT_SINK])? else { return Ok(None) };
        let properties = audio_rules::properties(&inspect);
        if properties.is_empty() {
            return Err(UNAVAILABLE.to_owned());
        }
        let kind = audio_rules::kind(&properties);
        let description = properties.iter().find(|(key, _)| key == "node.description").map(|(_, value)| value.as_str());
        let level = self.wpctl(&["get-volume", DEFAULT_SINK])?.as_deref().and_then(audio_rules::volume);
        Ok(Some(AudioOutput { name: audio_rules::name(description, kind), kind, volume: level.map(|(volume, _)| volume), muted: level.map(|(_, muted)| muted) }))
    }
}

impl NativeModule for AudioOutputModule {
    fn handles(&self, operation: &str) -> bool {
        operation == Self::OPERATION
    }

    fn apis(&self) -> &[&'static str] {
        if self.installed { &["$system.audioOutput"] } else { &[] }
    }

    fn call(&self, _request: &ExecutionRequest<'_>, operation: &str, _payload: Option<&str>) -> HostResult {
        if operation != Self::OPERATION {
            return Err(format!("Unsupported operation {operation}"));
        }
        let output = self.read()?;
        system_log::call(operation, "ok");
        Ok(Some(stringify(&audio_rules::reply(output.as_ref()))))
    }
}
