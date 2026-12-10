import test from "node:test";
import assert from "node:assert/strict";
import { decodeManifest, validateManifest } from "../src/package/manifest.js";
import { resolveSettings, settingsRecord, validSettingValue } from "../src/package/settings.js";
import { executePackageInNode } from "../src/node.js";

const base = {
  formatVersion: 2, id: "example.settings", name: "Settings", version: "1.0.0", runtimeVersion: "1.0", minimumRuntimeVersion: "1.7",
  entry: "main.jsx", supportedFamilies: ["systemSmall"], permissions: [], networkDomains: [],
};
const declarations = [
  { key: "unit", type: "choice", title: "Unit", options: [{ value: "c", title: "°C" }, { value: "f", title: "°F" }], default: "c" },
  { key: "showSky", type: "toggle", title: "Animated sky", default: true },
  { key: "label", type: "text", title: "Label", maxLength: 12, placeholder: "Home" },
  { key: "goal", type: "number", title: "Goal", min: 1, max: 20, step: 1, default: 8 },
  { key: "day", type: "date", title: "Day", default: "2027-01-01" },
  { key: "accent", type: "color", title: "Accent", default: "#4FA3FF" },
  { key: "city", type: "place", title: "City" },
];
const manifest = (extra = {}) => ({ ...base, settings: declarations, ...extra });
const codes = (value) => validateManifest(value, ["main.jsx"]).issues.map((issue) => issue.code);

test("a valid settings declaration passes", () => {
  const decoded = decodeManifest(JSON.stringify(manifest()));
  assert.ok(decoded.manifest, decoded.error);
  assert.deepEqual(codes(decoded.manifest), []);
});

test("settings fail closed on unknown fields and wrong types", () => {
  assert.match(decodeManifest(JSON.stringify(manifest({ settings: [{ key: "a", type: "toggle", title: "A", secret: true }] }))).error, /unknown fields/);
  assert.match(decodeManifest(JSON.stringify(manifest({ settings: {} }))).error, /must be an array/);
  assert.match(decodeManifest(JSON.stringify(manifest({ settings: [{ key: "a", type: "choice", title: "A", options: ["x"] }] }))).error, /options are malformed/);
  assert.match(decodeManifest(JSON.stringify(manifest({ settings: [{ key: "a", type: "number", title: "A", min: "1", max: 2 }] }))).error, /malformed/);
});

test("settings require runtime 1.7", () => {
  assert.ok(codes(manifest({ minimumRuntimeVersion: "1.6" })).includes("settings_runtime"));
  assert.ok(codes({ ...manifest(), minimumRuntimeVersion: undefined }).includes("settings_runtime"));
});

test("declaration semantics are checked", () => {
  const one = (setting) => codes(manifest({ settings: [setting] }));
  assert.ok(one({ key: "Bad", type: "toggle", title: "A" }).includes("invalid_setting_key"));
  assert.ok(one({ key: "a", type: "slider", title: "A" }).includes("invalid_setting_type"));
  assert.ok(one({ key: "a", type: "toggle", title: "" }).includes("invalid_setting_title"));
  assert.ok(one({ key: "a", type: "toggle", title: "A", default: "yes" }).includes("invalid_setting_default"));
  assert.ok(one({ key: "a", type: "toggle", title: "A", options: [] }).includes("invalid_setting_field"));
  assert.ok(one({ key: "a", type: "choice", title: "A", options: [] }).includes("invalid_setting_options"));
  assert.ok(one({ key: "a", type: "choice", title: "A", options: [{ value: "x", title: "X" }, { value: "x", title: "Y" }] }).includes("invalid_setting_options"));
  assert.ok(one({ key: "a", type: "choice", title: "A", options: [{ value: "x", title: "X" }], default: "y" }).includes("invalid_setting_default"));
  assert.ok(one({ key: "a", type: "text", title: "A", maxLength: 501 }).includes("invalid_setting_length"));
  assert.ok(one({ key: "a", type: "text", title: "A", maxLength: 3, default: "abcd" }).includes("invalid_setting_default"));
  assert.ok(one({ key: "a", type: "number", title: "A", min: 5, max: 5 }).includes("invalid_setting_range"));
  assert.ok(one({ key: "a", type: "number", title: "A", min: 0, max: 5, default: 6 }).includes("invalid_setting_default"));
  assert.ok(one({ key: "a", type: "date", title: "A", default: "2027-02-30" }).includes("invalid_setting_default"));
  assert.ok(one({ key: "a", type: "color", title: "A", default: "#abcdef" }).includes("invalid_setting_default"));
  assert.ok(one({ key: "a", type: "calendar", title: "A" }).includes("setting_calendar_permission"));
  assert.deepEqual(codes(manifest({ permissions: ["calendar"], settings: [{ key: "a", type: "calendar", title: "A" }] })), []);
  assert.ok(codes(manifest({ settings: [] })).includes("empty_settings"));
  assert.ok(codes(manifest({ settings: [{ key: "a", type: "toggle", title: "A" }, { key: "A", type: "toggle", title: "B" }] })).some((code) => code === "duplicate_settings" || code === "invalid_setting_key"));
  assert.ok(codes(manifest({ settings: Array.from({ length: 25 }, (_, index) => ({ key: `k${index}`, type: "toggle", title: "T" })) })).includes("too_many_settings"));
});

test("saved values are checked and fall back to defaults", () => {
  assert.deepEqual(resolveSettings(declarations, null), {
    unit: "c", showSky: true, label: "", goal: 8, day: "2027-01-01", accent: "#4FA3FF", city: null,
  });
  const saved = { formatVersion: 1, values: { unit: "f", showSky: false, label: "Office", goal: 21, accent: "red", city: { name: "Madrid", latitude: 40.4, longitude: -3.7 }, extra: 1 } };
  assert.deepEqual(resolveSettings(declarations, saved), {
    unit: "f", showSky: false, label: "Office", goal: 8, day: "2027-01-01", accent: "#4FA3FF", city: { name: "Madrid", latitude: 40.4, longitude: -3.7 },
  });
  assert.deepEqual(resolveSettings(declarations, { formatVersion: 2, values: { unit: "f" } }).unit, "c");
  assert.equal(validSettingValue(declarations[6], { name: "X", latitude: 91, longitude: 0 }), false);
  assert.equal(validSettingValue(declarations[6], { name: "X", latitude: 1, longitude: 0, secret: "y" }), false);
  assert.equal(validSettingValue(declarations[2], "a\u0000b"), false);
});

test("the saved record keeps only valid values and stays bounded", () => {
  assert.deepEqual(settingsRecord(declarations, { unit: "f", goal: 100, other: 1 }), { formatVersion: 1, values: { unit: "f" } });
  const long = [{ key: "a", type: "text", title: "A", maxLength: 500 }];
  assert.doesNotThrow(() => settingsRecord(long, { a: "x".repeat(500) }));
});

test("$settings reaches the script and stays read-only", async () => {
  const source = `
    try { $settings.unit = "x"; } catch (error) {}
    const changed = Object.isFrozen($settings);
    $render(<text>{[$settings.unit, $settings.showSky, $settings.goal, $settings.city ? $settings.city.name : "none", changed, $settings.unit].join(",")}</text>);
  `;
  const run = (storage) => executePackageInNode({ files: { "main.jsx": source, "widget.json": JSON.stringify(manifest()) }, manifest: manifest(), storage });
  const defaults = await run({});
  assert.equal(defaults.error, null);
  assert.match(defaults.tree, /c,true,8,none,true,c/);
  const saved = await run({ "settings.v1": { formatVersion: 1, values: { unit: "f", showSky: false, goal: 3, city: { name: "Madrid", latitude: 40.4, longitude: -3.7 } } } });
  assert.match(saved.tree, /f,false,3,Madrid,true,f/);
  const text = await run({ "settings.v1": JSON.stringify({ formatVersion: 1, values: { unit: "f" } }) });
  assert.match(text.tree, /f,true,8/);
});

test("$settings is empty without declarations", async () => {
  const result = await executePackageInNode({ files: { "main.jsx": "$render(<text>{String(Object.keys($settings).length)}</text>);" } });
  assert.equal(result.error, null);
  assert.match(result.tree, /"0"|>0<|:"0"/);
});
