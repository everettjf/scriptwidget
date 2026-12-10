//! `$system.audioOutput()` (runtime 1.10): the default sink from a made-up
//! `wpctl`, the rules that bound it and what a script sees.

mod api_common;

use std::os::unix::fs::PermissionsExt;
use std::path::PathBuf;
use std::sync::Arc;

use api_common::*;
use serde_json::{Value, json};
use sw_core::NativeModule;
use sw_core::api::audio::{AudioOutput, AudioOutputModule, UNAVAILABLE, audio_rules};

const SPEAKERS: &str = r#"id 48, type PipeWire:Interface:Node
    alsa.card = "0"
    alsa.card_name = "HDA Intel PCH"
  * client.id = "35"
    device.api = "alsa"
    device.bus = "pci"
    device.profile.name = "analog-stereo"
  * media.class = "Audio/Sink"
  * node.description = "Built-in Audio Analog Stereo"
  * node.name = "alsa_output.pci-0000_00_1f.3.analog-stereo"
"#;

const HEADPHONES: &str = r#"id 77, type PipeWire:Interface:Node
    api.bluez5.address = "88:4D:7C:E7:0D:28"
    device.api = "bluez5"
  * node.description = "WH-1000XM4"
  * node.name = "bluez_output.88_4D_7C_E7_0D_28.1"
"#;

/// A `wpctl` that prints `inspect` for `inspect` and `volume` for `get-volume`, or fails with `status`.
fn wpctl(name: &str, inspect: &str, volume: &str, status: i32) -> PathBuf {
    let directory = temporary_directory(&format!("audio-{name}"));
    let program = directory.join("wpctl");
    std::fs::write(directory.join("inspect.txt"), inspect).unwrap();
    std::fs::write(directory.join("volume.txt"), volume).unwrap();
    let body = format!(
        "#!/bin/sh\n[ \"$2\" = \"@DEFAULT_AUDIO_SINK@\" ] || exit 9\n[ {status} -eq 0 ] || {{ echo 'Translate ID error: 0 not found' >&2; exit {status}; }}\ncase \"$1\" in\n  inspect) cat '{0}/inspect.txt' ;;\n  get-volume) cat '{0}/volume.txt' ;;\n  *) exit 8 ;;\nesac\n",
        directory.display()
    );
    std::fs::write(&program, body).unwrap();
    std::fs::set_permissions(&program, std::fs::Permissions::from_mode(0o755)).unwrap();
    program
}

#[test]
fn the_default_sink_is_read_with_a_name_kind_volume_and_mute_only() {
    let module = AudioOutputModule::with_program(wpctl("speakers", SPEAKERS, "Volume: 0.40\n", 0));
    assert_eq!(module.read().unwrap(), Some(AudioOutput { name: "Built-in Audio Analog Stereo".into(), kind: "speaker", volume: Some(0.4), muted: Some(false) }));
    let headphones = AudioOutputModule::with_program(wpctl("headphones", HEADPHONES, "Volume: 1.25 [MUTED]\n", 0)).read().unwrap();
    // Over-amplified volumes are 1; the address in the node name never leaves.
    assert_eq!(headphones, Some(AudioOutput { name: "WH-1000XM4".into(), kind: "bluetooth", volume: Some(1.0), muted: Some(true) }));
    let reply = audio_rules::reply(headphones.as_ref());
    assert_eq!(reply, json!({ "name": "WH-1000XM4", "kind": "bluetooth", "volume": 1.0, "muted": true }));
    assert!(!reply.to_string().contains("88"), "{reply}");
}

#[test]
fn no_default_sink_is_null_and_nonsense_is_unavailable() {
    assert_eq!(AudioOutputModule::with_program(wpctl("none", "", "", 1)).read().unwrap(), None);
    assert_eq!(audio_rules::reply(None), Value::Null);
    assert_eq!(AudioOutputModule::with_program(wpctl("garbage", "nothing to see\n", "", 0)).read().unwrap_err(), UNAVAILABLE);
    // A volume wpctl does not print is unknown, not zero.
    let unknown = AudioOutputModule::with_program(wpctl("novolume", SPEAKERS, "Volume: loud\n", 0)).read().unwrap().unwrap();
    assert_eq!((unknown.volume, unknown.muted), (None, None));
}

#[test]
fn without_wpctl_the_api_is_not_listed() {
    let missing = AudioOutputModule::with_program("/nonexistent/scriptwidget-no-wpctl");
    assert!(missing.apis().is_empty());
    assert_eq!(missing.read().unwrap_err(), UNAVAILABLE);
    assert_eq!(AudioOutputModule::with_program(wpctl("listed", SPEAKERS, "Volume: 0.5\n", 0)).apis(), ["$system.audioOutput"]);
}

#[test]
fn rules_bound_kinds_names_and_volumes() {
    let props = |pairs: &[(&str, &str)]| pairs.iter().map(|(key, value)| (key.to_string(), value.to_string())).collect::<Vec<_>>();
    assert_eq!(audio_rules::kind(&audio_rules::properties(SPEAKERS)), "speaker");
    assert_eq!(audio_rules::kind(&audio_rules::properties(HEADPHONES)), "bluetooth");
    assert_eq!(audio_rules::kind(&props(&[("device.api", "alsa"), ("node.name", "alsa_output.pci-0000_01_00.1.hdmi-stereo")])), "hdmi");
    assert_eq!(audio_rules::kind(&props(&[("device.api", "alsa"), ("device.bus", "usb"), ("node.name", "alsa_output.usb-Focusrite_Scarlett_Solo-00.analog-stereo")])), "usb");
    assert_eq!(audio_rules::kind(&props(&[("device.api", "alsa"), ("device.form-factor", "headset")])), "headphones");
    assert_eq!(audio_rules::kind(&props(&[("node.name", "raop_sink.living-room.local")])), "airplay");
    assert_eq!(audio_rules::kind(&props(&[("node.name", "easyeffects_sink")])), "other");
    for kind in ["speaker", "headphones", "bluetooth", "usb", "hdmi", "airplay", "other"] {
        assert!(audio_rules::KINDS.contains(&kind));
    }
    let long = audio_rules::name(Some(&format!(" \u{202e}a\n{}", "é".repeat(100))), "usb");
    assert_eq!(long.chars().count(), 64);
    assert!(long.starts_with('a'));
    assert_eq!(audio_rules::name(Some("\u{200b}\n "), "bluetooth"), "Bluetooth Audio");
    assert_eq!(audio_rules::name(None, "hdmi"), "Display Audio");
    assert_eq!(audio_rules::volume("Volume: 0.404"), Some((0.4, false)));
    assert_eq!(audio_rules::volume("Volume: 0.00 [MUTED]"), Some((0.0, true)));
    assert_eq!(audio_rules::volume("Volume: -1"), None);
    assert_eq!(audio_rules::volume("Volume: NaN"), None);
    assert_eq!(audio_rules::volume("Level: 0.5"), None);
}

const SCRIPT: &str = "const read = (call) => { try { return call(); } catch (error) { return String(error.message ?? error); } };\n$render(<text>{JSON.stringify({ output: read(() => $system.audioOutput()), supports: $system.supports(\"audioOutput\") })}</text>);";

fn run_script(modules: Vec<Arc<dyn NativeModule>>) -> Value {
    // No permission is declared: the audio output needs none.
    let result = run(SCRIPT, Some(&widget_manifest("[]", "[]")), modules, &[], |_| {});
    assert!(result.error.is_none(), "error: {:?}", result.error);
    let tree: Value = serde_json::from_str(result.tree.as_deref().expect("tree")).unwrap();
    serde_json::from_str(tree["children"][0].as_str().unwrap()).unwrap()
}

#[test]
fn a_script_reads_the_output_without_a_permission() {
    let module = AudioOutputModule::with_program(wpctl("script", SPEAKERS, "Volume: 0.40 [MUTED]\n", 0));
    assert_eq!(
        run_script(vec![Arc::new(module)]),
        json!({ "output": { "name": "Built-in Audio Analog Stereo", "kind": "speaker", "volume": 0.4, "muted": true }, "supports": true })
    );
    let empty = AudioOutputModule::with_program(wpctl("script-none", "", "", 1));
    assert_eq!(run_script(vec![Arc::new(empty)]), json!({ "output": null, "supports": true }));
}

#[test]
fn without_the_module_the_platform_is_unsupported() {
    // What Windows (and any host without the module) answers, from the shared android-apis.js.
    let values = run_script(Vec::new());
    assert_eq!(values["supports"], false);
    assert!(values["output"].as_str().unwrap().starts_with("[unsupported_platform] $system.audioOutput is not supported on "), "{values}");
}
