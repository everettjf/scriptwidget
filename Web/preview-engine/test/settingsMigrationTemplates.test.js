// Templates moved from Records & Configuration to Settings 1.0 (docs/settings-migration-plan.md):
// they read $settings, fall back to an older "recordTemplate.config.v1" until "settings.v1" is
// saved, and never let the old value override saved settings.
import assert from "node:assert/strict";
import test from "node:test";
import fs from "node:fs";
import { executePackageInNode } from "../src/node.js";

const templates = new URL("../../../Shared/ScriptWidgetRuntime/Resource/Script.bundle/template/", import.meta.url);
function filesFor(name, library) {
  const root = new URL(encodeURIComponent(name) + "/", templates);
  return Object.fromEntries(["main.jsx", "widget.json", library].map((path) => [path, fs.readFileSync(new URL(path, root), "utf8")]));
}
// Runs main.jsx with $render replaced, then renders JSON.stringify(expression).
async function inspect(name, library, expression, { storage = {}, parameter = "", now = "2026-03-08T12:00:00-08:00" } = {}) {
  const files = filesFor(name, library);
  files["main.jsx"] = "const $testRender=$render; $render=()=>{};\n" + files["main.jsx"] + `\n$testRender(<text>{JSON.stringify(${expression})}</text>);`;
  const result = await executePackageInNode({
    files, environments: { "widget-size": "medium", "widget-param": parameter, "timeline-date": now, "timeline-is-projection": "true" },
    fixtures: { storage }, timeZone: "America/Los_Angeles",
  });
  return result;
}
const read = (result) => { assert.equal(result.error, null, result.error?.message); return JSON.parse(JSON.parse(result.tree).children.join("")); };
const settings = (values) => ({ "settings.v1": { formatVersion: 1, values } });
const legacy = (kind, values) => ({ "recordTemplate.config.v1": JSON.stringify({ version: 1, kind, values }) });

test("migrated templates declare settings and require runtime 1.7", () => {
  for (const name of ["Countdown", "Local Weather (Location)", "Weather Now (MET Norway)", "Health Steps Ring", "GitHub Repo Stats"]) {
    const manifest = JSON.parse(fs.readFileSync(new URL(encodeURIComponent(name) + "/widget.json", templates), "utf8"));
    assert.equal(manifest.minimumRuntimeVersion, "1.7", name);
    assert.equal(manifest.version, "2.1.0", name);
    assert.ok(manifest.settings.length > 0, name);
    assert.ok(!manifest.settings.some((setting) => /token|secret|password|key$/i.test(setting.key)), `${name}: no credential in settings`);
  }
});

test("countdown reads $settings, falls back to the old configuration, and saved settings win", async () => {
  const chosen = { title: "Lisbon", targetDate: "2026-03-10", repeatYearly: false, accent: "green" };
  const fromSettings = read(await inspect("Countdown", "lib/countdown.js", "moment", { storage: settings(chosen) }));
  assert.equal(fromSettings.title, "Lisbon"); assert.equal(fromSettings.number, "2"); assert.equal(fromSettings.accent, "green");
  const old = legacy("countdown", { title: "Old trip", targetDate: "2026-03-09", repeatYearly: false, accent: "rose" });
  const fromOld = read(await inspect("Countdown", "lib/countdown.js", "moment", { storage: old }));
  assert.equal(fromOld.title, "Old trip"); assert.equal(fromOld.accent, "rose");
  const both = read(await inspect("Countdown", "lib/countdown.js", "moment", { storage: { ...old, ...settings(chosen) } }));
  assert.equal(both.title, "Lisbon");
  // Saved settings win even over a damaged old value.
  assert.equal(read(await inspect("Countdown", "lib/countdown.js", "moment", { storage: { "recordTemplate.config.v1": "broken", ...settings(chosen) } })).title, "Lisbon");
  // Defaults: an empty title or no date shows the setup prompt.
  const empty = read(await inspect("Countdown", "lib/countdown.js", "moment", { storage: settings({ title: " " }) }));
  assert.equal(empty.title, "Your next moment"); assert.equal(empty.configured, false); assert.equal(empty.date, "Open Settings");
  // The widget parameter still overrides settings.
  assert.equal(read(await inspect("Countdown", "lib/countdown.js", "moment", { storage: settings(chosen), parameter: '{"accent":"rose"}' })).accent, "rose");
});

test("weather maps the place setting and keeps the old city until settings are saved", async () => {
  const place = { name: "Oslo", latitude: 59.91, longitude: 10.75 };
  const config = read(await inspect("Local Weather (Location)", "lib/weather.js", "config", { storage: settings({ city: place, useLocation: false, unit: "f" }) }));
  assert.deepEqual(config, { city: "Oslo", latitude: 59.91, longitude: 10.75, useLocation: false, unit: "f" });
  const defaults = read(await inspect("Weather Now (MET Norway)", "lib/weather.js", "config"));
  assert.deepEqual(defaults, { city: "", latitude: 0, longitude: 0, useLocation: true, unit: "c" });
  const old = legacy("weather", { city: "Bergen", latitude: 60.39, longitude: 5.32, useLocation: false, unit: "c" });
  assert.equal(read(await inspect("Weather Now (MET Norway)", "lib/weather.js", "config", { storage: old })).city, "Bergen");
  assert.equal(read(await inspect("Weather Now (MET Norway)", "lib/weather.js", "config", { storage: { ...old, ...settings({ city: place }) } })).city, "Oslo");
  assert.ok((await inspect("Weather Now (MET Norway)", "lib/weather.js", "config", { storage: { "recordTemplate.config.v1": "broken" } })).error, "a damaged old value without settings fails visibly");
});

test("health goals from the slider are whole numbers of at least one", async () => {
  const config = read(await inspect("Health Steps Ring", "lib/health.js", "config", { storage: settings({ metric: "energy", stepsGoal: 0, energyGoal: 649.6 }) }));
  assert.deepEqual(config, { metric: "energy", stepsGoal: 1, energyGoal: 650 });
  assert.deepEqual(read(await inspect("Health Steps Ring", "lib/health.js", "config")), { metric: "steps", stepsGoal: 8000, energyGoal: 500 });
  const old = legacy("healthCard", { metric: "heart", stepsGoal: 9000, energyGoal: 400 });
  assert.equal(read(await inspect("Health Steps Ring", "lib/health.js", "config", { storage: old })).metric, "heart");
});

test("repository text from settings is trimmed and still validated", async () => {
  assert.deepEqual(read(await inspect("GitHub Repo Stats", "lib/repository.js", "config", { storage: settings({ repository: " apple/swift ", accent: "rose" }) })),
    { repository: "apple/swift", accent: "rose" });
  for (const repository of ["", "https://github.com/a/b", "user:token/repo", "owner/.."]) {
    assert.ok((await inspect("GitHub Repo Stats", "lib/repository.js", "config", { storage: settings({ repository }) })).error, repository);
  }
  const old = legacy("repoStats", { repository: "everettjf/scriptwidget", accent: "green" });
  assert.equal(read(await inspect("GitHub Repo Stats", "lib/repository.js", "config", { storage: old })).accent, "green");
});
