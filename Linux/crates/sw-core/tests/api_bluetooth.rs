//! `$bluetooth` (runtime 1.9): accessory batteries from a made-up
//! `/sys/class/power_supply`, the order of the checks and what a script sees.

mod api_common;

use std::path::{Path, PathBuf};
use std::sync::Arc;

use api_common::*;
use serde_json::{Value, json};
use sw_core::api::bluetooth::{BluetoothError, BluetoothModule, bluetooth_rules};
use sw_core::api::support::CallContext;
use sw_core::NativeModule;

fn write(root: &Path, relative: &str, text: &str) {
    let path = root.join(relative);
    std::fs::create_dir_all(path.parent().unwrap()).unwrap();
    std::fs::write(path, text).unwrap();
}

fn supply(root: &Path, directory: &str, files: &[(&str, &str)]) {
    for (name, text) in files {
        write(root, &format!("sys/class/power_supply/{directory}/{name}"), &format!("{text}\n"));
    }
}

/// A laptop with its own battery, a Bluetooth mouse and keyboard, a receiver without a name and a radio that is on.
fn desk() -> PathBuf {
    let root = temporary_directory("bluetooth-root");
    supply(&root, "BAT0", &[("type", "Battery"), ("capacity", "77"), ("status", "Discharging"), ("model_name", "Laptop Battery")]);
    supply(&root, "AC", &[("type", "Mains"), ("online", "1")]);
    supply(&root, "hid-88:4d:7c:e7:0d:28-battery", &[("type", "Battery"), ("scope", "Device"), ("capacity", "52"), ("status", "Discharging"), ("model_name", "Magic Keyboard"), ("serial_number", "88:4d:7c:e7:0d:28")]);
    supply(&root, "hid-00:11:22:33:44:55-battery", &[("type", "Battery"), ("scope", "Device"), ("capacity", "100"), ("status", "Charging"), ("model_name", "Magic Mouse")]);
    supply(&root, "hidpp_battery_0", &[("type", "Battery"), ("scope", "Device"), ("capacity", "40"), ("status", "Unknown")]);
    // Not a battery level the API can report: no capacity, out of range, not present.
    supply(&root, "hid-aa-battery", &[("type", "Battery"), ("scope", "Device"), ("capacity_level", "Normal"), ("model_name", "Old Mouse")]);
    supply(&root, "hid-bb-battery", &[("type", "Battery"), ("scope", "Device"), ("capacity", "140"), ("model_name", "Broken")]);
    supply(&root, "hid-cc-battery", &[("type", "Battery"), ("scope", "Device"), ("capacity", "10"), ("present", "0"), ("model_name", "Gone")]);
    write(&root, "sys/class/rfkill/rfkill0/type", "bluetooth\n");
    write(&root, "sys/class/rfkill/rfkill0/soft", "0\n");
    write(&root, "sys/class/rfkill/rfkill0/hard", "0\n");
    root
}

fn context(permissions: &[&str]) -> CallContext {
    CallContext::new("11111111-1111-4111-8111-111111111111", true, permissions, &[], Some("1.9"))
}

#[test]
fn accessories_are_read_with_names_kinds_and_levels_only() {
    let root = desk();
    let reply = BluetoothModule::with_root(&root).devices(&context(&["bluetooth"])).unwrap();
    assert_eq!(
        Value::Object(reply),
        json!({"status": "ok", "items": [
            {"name": "Accessory", "kind": "other", "battery": {"level": 0.4}, "charging": null},
            {"name": "Magic Keyboard", "kind": "keyboard", "battery": {"level": 0.52}, "charging": false},
            {"name": "Magic Mouse", "kind": "mouse", "battery": {"level": 1.0}, "charging": true},
        ]})
    );
}

#[test]
fn the_radio_switched_off_is_reported() {
    let root = desk();
    write(&root, "sys/class/rfkill/rfkill0/soft", "1\n");
    write(&root, "sys/class/rfkill/rfkill1/type", "wlan\n");
    write(&root, "sys/class/rfkill/rfkill1/soft", "0\n");
    assert_eq!(BluetoothModule::with_root(&root).devices(&context(&["bluetooth"])).unwrap()["status"], "off");
    assert!(!bluetooth_rules::radio_off(&temporary_directory("bluetooth-no-rfkill")), "no radio is not a radio that is off");
}

#[test]
fn rules_bound_names_and_items() {
    assert_eq!(bluetooth_rules::kind("Magic Trackpad"), "trackpad");
    assert_eq!(bluetooth_rules::kind("Logitech MX Master Mouse"), "mouse");
    assert_eq!(bluetooth_rules::kind("Keychron K2 Keyboard"), "keyboard");
    assert_eq!(bluetooth_rules::kind("Galaxy Buds2"), "headphones");
    assert_eq!(bluetooth_rules::kind("Xbox Wireless Controller"), "other");
    let long = bluetooth_rules::name(&format!(" \u{202e}a\n{}", "é".repeat(100))).unwrap();
    assert_eq!(long.chars().count(), 64);
    assert!(long.starts_with('a'));
    assert_eq!(bluetooth_rules::name("\u{200b}\n "), None);
    assert_eq!(bluetooth_rules::level("0"), Some(0.0));
    assert_eq!(bluetooth_rules::level("101"), None);
    assert_eq!(bluetooth_rules::level("-1"), None);
    let root = temporary_directory("bluetooth-many");
    for index in 0..20 {
        supply(&root, &format!("hid-{index:02}-battery"), &[("type", "Battery"), ("scope", "Device"), ("capacity", "50"), ("model_name", &format!("Mouse {index:02}"))]);
    }
    let devices = bluetooth_rules::devices(&root);
    assert_eq!(devices.len(), bluetooth_rules::MAXIMUM_ITEMS);
    assert_eq!(devices[0].name, "Mouse 00");
}

#[test]
fn the_checks_come_in_the_documented_order() {
    let module = BluetoothModule::with_root(desk());
    let refused = |context: &CallContext| module.devices(context).unwrap_err().0;
    assert_eq!(refused(&context(&[])), BluetoothError::Permission.message());
    assert_eq!(refused(&CallContext::new("x", false, &["bluetooth"], &[], None)), BluetoothError::Permission.message(), "a legacy package declares nothing");
    let mut timeline = context(&["bluetooth"]);
    timeline.is_timeline_projection = true;
    assert_eq!(refused(&timeline), BluetoothError::ReadOnly.message());
    let spent = context(&["bluetooth"]).with_probes(|| false, || true, || true);
    assert_eq!(refused(&spent), BluetoothError::QueryLimit.message());
    let empty = BluetoothModule::with_root(temporary_directory("bluetooth-empty"));
    assert_eq!(empty.devices(&context(&["bluetooth"])).unwrap_err().0, BluetoothError::Unsupported.message());
    assert!(!empty.is_available(&context(&["bluetooth"])));
    assert_eq!(empty.authorization_status(&context(&["bluetooth"])), "unavailable");
    assert_eq!(module.authorization_status(&context(&[])), "undeclared");
    assert_eq!(module.authorization_status(&context(&["bluetooth"])), "authorized");
}

const SCRIPT: &str = "let text; try { const reply = await $bluetooth.devices(); text = [$bluetooth.isAvailable(), $bluetooth.authorizationStatus(), reply.status, reply.items.map((item) => `${item.name}:${item.kind}:${item.battery.level}`).join(','), Object.keys(reply.items[0]).sort().join('+')].join('|'); } catch (error) { text = [$bluetooth.isAvailable(), $bluetooth.authorizationStatus(), String(error.message ?? error)].join('|'); }\n$render(<text>{text}</text>);";

fn run_script(manifest: &str, root: &Path) -> String {
    let modules: Vec<Arc<dyn NativeModule>> = vec![Arc::new(BluetoothModule::with_root(root))];
    let result = run(SCRIPT, Some(manifest), modules, &[], |_| {});
    assert!(result.error.is_none(), "error: {:?}", result.error);
    let tree: Value = serde_json::from_str(result.tree.as_deref().expect("tree")).unwrap();
    tree["children"].as_array().unwrap().iter().map(|child| child.as_str().unwrap_or("").to_owned()).collect()
}

fn manifest(permissions: &str) -> String {
    widget_manifest(permissions, "[]").replace(r#""entry""#, r#""minimumRuntimeVersion":"1.9","entry""#)
}

#[test]
fn a_script_reads_batteries_only_with_the_permission() {
    let root = desk();
    assert_eq!(
        run_script(&manifest(r#"["bluetooth"]"#), &root),
        "true|authorized|ok|Accessory:other:0.4,Magic Keyboard:keyboard:0.52,Magic Mouse:mouse:1|battery+charging+kind+name"
    );
    assert_eq!(run_script(&manifest("[]"), &root), format!("false|undeclared|{}", BluetoothError::Permission.message()));
}

#[test]
fn without_the_module_the_platform_is_unsupported() {
    // What Windows (and any host without the module) answers, from the shared android-apis.js.
    let script = "$bluetooth.devices().then(() => $render(<text>read</text>), (error) => $render(<text>{[$bluetooth.isAvailable(), $bluetooth.authorizationStatus(), String(error)].join('|')}</text>));";
    let text = |manifest: &str| {
        let result = run(script, Some(manifest), Vec::new(), &[], |_| {});
        assert!(result.error.is_none(), "error: {:?}", result.error);
        let tree: Value = serde_json::from_str(result.tree.as_deref().unwrap()).unwrap();
        tree["children"][0].as_str().unwrap().to_owned()
    };
    assert!(text(&manifest(r#"["bluetooth"]"#)).starts_with("false|unavailable|[unsupported_platform] $bluetooth.devices is not supported on "));
    assert_eq!(text(&manifest("[]")), "false|undeclared|[permission_denied] Declare bluetooth in widget.json");
}
