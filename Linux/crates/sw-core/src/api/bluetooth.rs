//! `$bluetooth` (runtime 1.9): battery levels of connected accessories,
//! read-only, from `/sys/class/power_supply`.
//!
//! The kernel publishes a battery for each accessory whose driver reports
//! one: Bluetooth mice and keyboards (`hid-…-battery`), wireless receivers
//! and game controllers. Those have `scope` `Device`; the computer's own
//! battery has none (or `System`) and is never listed. Headphones are only
//! listed when their driver publishes a battery there; BlueZ keeps the
//! battery of headphones on the system bus, which is not read.
//!
//! Only a name, a kind and the level are returned. The directory names
//! contain the device address and are never part of a reply, and
//! `serial_number` is never read.

use std::path::{Path, PathBuf};
use std::sync::Arc;

use serde_json::{Value, json};
use sw_quickjs::HostResult;

use crate::api::support::{CallContext, SystemReject, is_control_or_format, run_system, system_log};
use crate::executor::{Completion, ExecutionRequest, NativeModule};
use crate::json::{Object, quote, stringify_object};

/// The `$bluetooth` rejections, with the Apple runtime's codes.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum BluetoothError {
    Permission,
    Unsupported,
    ReadOnly,
    QueryLimit,
}

impl BluetoothError {
    pub fn message(self) -> &'static str {
        match self {
            Self::Permission => "[permission_denied] Declare bluetooth in widget.json",
            Self::Unsupported => "[unsupported_platform] $bluetooth.devices is not supported on Linux in this release",
            Self::ReadOnly => "[timeline_read_only] Read Bluetooth batteries in the current entry",
            Self::QueryLimit => "[query_limit] Too many system data queries",
        }
    }

    pub fn reject(self) -> SystemReject {
        SystemReject(self.message().to_owned())
    }
}

/// One accessory as a script sees it.
#[derive(Debug, Clone, PartialEq)]
pub struct BluetoothDevice {
    pub name: String,
    pub kind: &'static str,
    /// 0…1.
    pub level: f64,
    /// `None` when the driver does not say.
    pub charging: Option<bool>,
}

/// Pure rules of `$bluetooth`.
pub mod bluetooth_rules {
    use super::*;

    pub const KINDS: [&str; 5] = ["headphones", "mouse", "keyboard", "trackpad", "other"];
    pub const MAXIMUM_ITEMS: usize = 16;
    pub const MAXIMUM_NAME_CHARACTERS: usize = 64;

    /// The kind a name suggests; sysfs has no kind of its own.
    pub fn kind(name: &str) -> &'static str {
        let name = name.to_lowercase();
        let has = |words: &[&str]| words.iter().any(|word| name.contains(word));
        if has(&["trackpad", "touchpad"]) {
            "trackpad"
        } else if has(&["mouse"]) {
            "mouse"
        } else if has(&["keyboard"]) {
            "keyboard"
        } else if has(&["airpods", "headphone", "headset", "earbud", "buds", "beats"]) {
            "headphones"
        } else {
            "other"
        }
    }

    /// The name without control or format characters, trimmed, at most 64 characters; `None` when nothing is left.
    pub fn name(raw: &str) -> Option<String> {
        let cleaned: String = raw.chars().filter(|character| !is_control_or_format(*character)).collect();
        let value: String = cleaned.trim().chars().take(MAXIMUM_NAME_CHARACTERS).collect();
        let value = value.trim_end().to_owned();
        (!value.is_empty()).then_some(value)
    }

    /// The name used when the driver gives none.
    pub fn fallback_name(kind: &str) -> &'static str {
        match kind {
            "headphones" => "Headphones",
            "mouse" => "Mouse",
            "keyboard" => "Keyboard",
            "trackpad" => "Trackpad",
            _ => "Accessory",
        }
    }

    /// `capacity` (a whole percentage) as 0…1.
    pub fn level(capacity: &str) -> Option<f64> {
        let value: u32 = capacity.trim().parse().ok()?;
        (value <= 100).then(|| f64::from(value) / 100.0)
    }

    /// `status`: charging, not charging, or unknown.
    pub fn charging(status: &str) -> Option<bool> {
        match status.trim() {
            "Charging" => Some(true),
            "Discharging" | "Not charging" | "Full" => Some(false),
            _ => None,
        }
    }

    /// The accessories below `root` (normally `/`), sorted by name, at most 16.
    pub fn devices(root: &Path) -> Vec<BluetoothDevice> {
        let class = root.join("sys/class/power_supply");
        let Ok(entries) = std::fs::read_dir(&class) else { return Vec::new() };
        let mut found = Vec::new();
        // A machine has a handful of power supplies; never walk an unbounded list.
        for entry in entries.flatten().take(256) {
            let directory = entry.path();
            let read = |name: &str| std::fs::read_to_string(directory.join(name)).ok().map(|text| text.trim().to_owned());
            if read("scope").as_deref() != Some("Device") || read("type").as_deref() != Some("Battery") || read("present").as_deref() == Some("0") {
                continue;
            }
            let Some(level) = read("capacity").as_deref().and_then(level) else { continue };
            let model = read("model_name").as_deref().and_then(name);
            let kind = kind(model.as_deref().unwrap_or(""));
            found.push(BluetoothDevice { name: model.unwrap_or_else(|| fallback_name(kind).to_owned()), kind, level, charging: read("status").as_deref().and_then(charging) });
        }
        found.sort_by(|a, b| a.name.cmp(&b.name).then(a.kind.cmp(b.kind)).then(a.level.total_cmp(&b.level)));
        found.truncate(MAXIMUM_ITEMS);
        found
    }

    /// True when every Bluetooth radio below `root` is switched off (rfkill), false when one is on or there is none.
    pub fn radio_off(root: &Path) -> bool {
        let Ok(entries) = std::fs::read_dir(root.join("sys/class/rfkill")) else { return false };
        let mut radios = 0;
        for entry in entries.flatten().take(64) {
            let directory = entry.path();
            let read = |name: &str| std::fs::read_to_string(directory.join(name)).ok().map(|text| text.trim().to_owned());
            if read("type").as_deref() != Some("bluetooth") {
                continue;
            }
            radios += 1;
            if read("soft").as_deref() != Some("1") && read("hard").as_deref() != Some("1") {
                return false;
            }
        }
        radios > 0
    }

    /// `{status, items}` with exactly the documented fields.
    pub fn reply(devices: &[BluetoothDevice], radio_off: bool) -> Object {
        let items: Vec<Value> = devices
            .iter()
            .map(|device| json!({ "name": device.name, "kind": device.kind, "battery": { "level": device.level }, "charging": device.charging }))
            .collect();
        match json!({ "status": if radio_off { "off" } else { "ok" }, "items": items }) {
            Value::Object(object) => object,
            _ => Object::new(),
        }
    }
}

/// `$bluetooth`: `isAvailable()`, `authorizationStatus()` and `devices()`, read-only.
///
/// `devices()` checks, in the Apple runtime's order: a package that declares
/// `bluetooth` (`permission_denied`); not a future timeline entry or Live
/// Activity (`timeline_read_only`); the eight-query budget (`query_limit`);
/// a system that publishes power supplies (`unsupported_platform`). Any
/// program of the user can read sysfs, so there is nothing for the user to
/// allow beyond the package's permission. Nothing is persisted or logged.
#[derive(Clone)]
pub struct BluetoothModule {
    root: Arc<PathBuf>,
}

impl Default for BluetoothModule {
    fn default() -> Self {
        Self::new()
    }
}

impl BluetoothModule {
    pub const PERMISSION: &'static str = "bluetooth";

    pub fn new() -> Self {
        Self::with_root("/")
    }

    /// Reads `sys/class/…` below `root` instead of `/`, for tests.
    pub fn with_root(root: impl Into<PathBuf>) -> Self {
        Self { root: Arc::new(root.into()) }
    }

    fn supported(&self) -> bool {
        self.root.join("sys/class/power_supply").is_dir()
    }

    pub fn is_available(&self, context: &CallContext) -> bool {
        context.declares(Self::PERMISSION) && self.supported()
    }

    /// `undeclared` without the permission; `unavailable` without sysfs power supplies; otherwise `authorized`.
    pub fn authorization_status(&self, context: &CallContext) -> &'static str {
        if !context.declares(Self::PERMISSION) {
            "undeclared"
        } else if self.supported() {
            "authorized"
        } else {
            "unavailable"
        }
    }

    pub fn devices(&self, context: &CallContext) -> Result<Object, SystemReject> {
        if !context.declares(Self::PERMISSION) {
            return Err(BluetoothError::Permission.reject());
        }
        if context.is_timeline_projection || context.is_live_activity {
            return Err(BluetoothError::ReadOnly.reject());
        }
        if !context.consume_data_query() {
            return Err(BluetoothError::QueryLimit.reject());
        }
        if !self.supported() {
            return Err(BluetoothError::Unsupported.reject());
        }
        Ok(bluetooth_rules::reply(&bluetooth_rules::devices(&self.root), bluetooth_rules::radio_off(&self.root)))
    }
}

impl NativeModule for BluetoothModule {
    fn handles(&self, operation: &str) -> bool {
        operation.starts_with("bluetooth.")
    }

    fn apis(&self) -> &[&'static str] {
        &["$bluetooth"]
    }

    fn call(&self, request: &ExecutionRequest<'_>, operation: &str, _payload: Option<&str>) -> HostResult {
        let context = CallContext::from_request(request);
        let value = match operation {
            "bluetooth.isAvailable" => if self.is_available(&context) { "true" } else { "false" }.to_owned(),
            "bluetooth.authorizationStatus" => quote(self.authorization_status(&context)),
            _ => return Err(format!("Unsupported operation {operation}")),
        };
        system_log::call(operation, "ok");
        Ok(Some(value))
    }

    fn start(&self, request: &ExecutionRequest<'_>, operation: &str, _payload: Option<&Object>, done: Completion) {
        if operation != "bluetooth.devices" {
            return done.complete(false, Some(quote(&format!("Unsupported operation {operation}"))));
        }
        let context = CallContext::from_request(request);
        let module = self.clone();
        run_system(operation, done, move || module.devices(&context).map(|result| stringify_object(&result)));
    }
}
