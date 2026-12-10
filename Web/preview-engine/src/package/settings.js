// Settings 1.0: settings a widget declares in widget.json. The app draws a form
// from the declarations and saves the values in the package's own storage under
// `settings.v1`; scripts read the resolved values from `$settings`.
//
// Mirrors WidgetPackageSettings.swift. The resolver is repeated inside
// kernel.js (which must stay self-contained); test/settings.test.js keeps the
// two in step.

export const settingsStorageKey = "settings.v1";
export const settingsRuntimeVersion = "1.7";
export const settingTypes = ["toggle", "choice", "text", "number", "date", "color", "place", "calendar"];
export const settingKeys = new Set(["key", "type", "title", "default", "options", "min", "max", "step", "maxLength", "placeholder"]);
export const settingOptionKeys = new Set(["value", "title"]);
export const settingsLimits = { settings: 24, options: 16, title: 40, optionValue: 64, text: 500, defaultTextLength: 100, placeholder: 80, placeName: 80, calendarID: 256, storedBytes: 8192 };

const settingIsObject = (value) => value !== null && typeof value === "object" && !Array.isArray(value);
const settingLength = (text) => Array.from(text).length;
const settingValidKey = (key) => typeof key === "string" && /^[a-z][A-Za-z0-9]{0,31}$/.test(key);
const settingValidColor = (value) => typeof value === "string" && /^#[0-9A-F]{6}$/.test(value);
const settingValidDate = (value) => {
  if (typeof value !== "string" || !/^[0-9]{4}-[0-9]{2}-[0-9]{2}$/.test(value)) return false;
  const [year, month, day] = value.split("-").map(Number);
  const date = new Date(Date.UTC(year, month - 1, day));
  return year >= 1900 && year <= 2200 && date.getUTCFullYear() === year && date.getUTCMonth() === month - 1 && date.getUTCDate() === day;
};
const settingFinite = (value) => typeof value === "number" && Number.isFinite(value);

/// Codable-level shape check used by decodeManifest: exact keys and types.
export function decodeSettings(value) {
  if (!Array.isArray(value)) return "settings must be an array.";
  for (const item of value) {
    if (!settingIsObject(item)) return "settings are malformed.";
    if (!Object.keys(item).every((key) => settingKeys.has(key))) return "settings have unknown fields.";
    if (typeof item.key !== "string" || typeof item.type !== "string" || typeof item.title !== "string") return "settings are malformed.";
    for (const field of ["min", "max", "step", "maxLength"]) if (field in item && item[field] !== null && !settingFinite(item[field])) return "settings are malformed.";
    if ("placeholder" in item && item.placeholder !== null && typeof item.placeholder !== "string") return "settings are malformed.";
    if ("options" in item && item.options !== null) {
      if (!Array.isArray(item.options) || !item.options.every((option) => settingIsObject(option) && Object.keys(option).every((key) => settingOptionKeys.has(key))
        && typeof option.value === "string" && typeof option.title === "string")) return "settings options are malformed.";
    }
  }
  return null;
}

/// Semantic checks for WidgetPackageManifestValidator. `error(code, message)` reports a problem.
export function validateSettings(manifest, error, supportsRuntime) {
  const settings = manifest.settings;
  if (settings == null) return;
  if (!supportsRuntime(settingsRuntimeVersion, manifest.minimumRuntimeVersion ?? "0.0")) error("settings_runtime", "settings require minimumRuntimeVersion 1.7 or later.");
  if (settings.length === 0) error("empty_settings", "settings must declare at least one setting, or be left out.");
  if (settings.length > settingsLimits.settings) error("too_many_settings", `A package may declare at most ${settingsLimits.settings} settings.`);
  const seen = new Set();
  for (const setting of settings) {
    const name = setting.key;
    if (!settingValidKey(name)) { error("invalid_setting_key", `Setting key ${name} must start with a lowercase letter and contain 1–32 letters or digits.`); continue; }
    if (seen.has(name.toLowerCase())) error("duplicate_settings", `Setting key ${name} is declared twice.`);
    seen.add(name.toLowerCase());
    if (!settingTypes.includes(setting.type)) { error("invalid_setting_type", `Setting ${name} has an unknown type ${setting.type}.`); continue; }
    if (setting.title.trim() === "" || settingLength(setting.title) > settingsLimits.title) error("invalid_setting_title", `Setting ${name} needs a title of 1–${settingsLimits.title} characters.`);
    const has = (field) => setting[field] !== undefined && setting[field] !== null;
    const allowed = {
      toggle: ["default"], choice: ["default", "options"], text: ["default", "maxLength", "placeholder"], number: ["default", "min", "max", "step"],
      date: ["default"], color: ["default"], place: [], calendar: [],
    }[setting.type];
    for (const field of ["default", "options", "min", "max", "step", "maxLength", "placeholder"]) {
      if (has(field) && !allowed.includes(field)) error("invalid_setting_field", `Setting ${name} of type ${setting.type} cannot declare ${field}.`);
    }
    if (setting.type === "toggle" && has("default") && typeof setting.default !== "boolean") error("invalid_setting_default", `Setting ${name} needs a true or false default.`);
    if (setting.type === "choice") {
      const options = setting.options ?? [];
      if (options.length === 0 || options.length > settingsLimits.options) error("invalid_setting_options", `Setting ${name} needs 1–${settingsLimits.options} options.`);
      const values = new Set();
      for (const option of options) {
        if (option.value === "" || settingLength(option.value) > settingsLimits.optionValue || /[\u0000-\u001F\u007F]/.test(option.value)) error("invalid_setting_options", `Setting ${name} has an option value that is empty, too long or contains control characters.`);
        if (option.title.trim() === "" || settingLength(option.title) > settingsLimits.title) error("invalid_setting_options", `Setting ${name} has an option without a 1–${settingsLimits.title} character title.`);
        if (values.has(option.value)) error("invalid_setting_options", `Setting ${name} has the option ${option.value} twice.`);
        values.add(option.value);
      }
      if (has("default") && !(typeof setting.default === "string" && values.has(setting.default))) error("invalid_setting_default", `Setting ${name} needs a default that is one of its options.`);
    }
    if (setting.type === "text") {
      const maximum = has("maxLength") ? setting.maxLength : settingsLimits.defaultTextLength;
      if (!Number.isInteger(maximum) || maximum < 1 || maximum > settingsLimits.text) error("invalid_setting_length", `Setting ${name} needs a maxLength from 1 to ${settingsLimits.text}.`);
      if (has("default") && !(typeof setting.default === "string" && settingLength(setting.default) <= maximum)) error("invalid_setting_default", `Setting ${name} needs a text default of at most ${maximum} characters.`);
      if (has("placeholder") && settingLength(setting.placeholder) > settingsLimits.placeholder) error("invalid_setting_placeholder", `Setting ${name} has a placeholder longer than ${settingsLimits.placeholder} characters.`);
    }
    if (setting.type === "number") {
      if (!has("min") || !has("max") || !(setting.min < setting.max)) error("invalid_setting_range", `Setting ${name} needs min and max, with min below max.`);
      if (has("step") && !(setting.step > 0)) error("invalid_setting_range", `Setting ${name} needs a step above zero.`);
      if (has("default") && !(settingFinite(setting.default) && setting.default >= setting.min && setting.default <= setting.max)) error("invalid_setting_default", `Setting ${name} needs a number default between min and max.`);
    }
    if (setting.type === "date" && has("default") && !settingValidDate(setting.default)) error("invalid_setting_default", `Setting ${name} needs a date default written as YYYY-MM-DD.`);
    if (setting.type === "color" && has("default") && !settingValidColor(setting.default)) error("invalid_setting_default", `Setting ${name} needs a color default written as #RRGGBB in capitals.`);
    if (setting.type === "calendar" && !manifest.permissions.includes("calendar")) error("setting_calendar_permission", `Setting ${name} picks a calendar, which requires the calendar permission.`);
  }
}

/// The value a setting has when nothing valid is saved.
export function settingDefault(setting) {
  if (setting.default !== undefined && setting.default !== null) return setting.default;
  switch (setting.type) {
    case "toggle": return false;
    case "choice": return setting.options?.[0]?.value ?? "";
    case "text": return "";
    case "number": return setting.min;
    default: return null;
  }
}

/// Whether a saved value fits its declaration.
export function validSettingValue(setting, value) {
  switch (setting.type) {
    case "toggle": return typeof value === "boolean";
    case "choice": return typeof value === "string" && (setting.options ?? []).some((option) => option.value === value);
    case "text": return typeof value === "string" && settingLength(value) <= (setting.maxLength ?? settingsLimits.defaultTextLength) && !/[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/.test(value);
    case "number": return settingFinite(value) && value >= setting.min && value <= setting.max;
    case "date": return settingValidDate(value);
    case "color": return settingValidColor(value);
    case "place": return settingIsObject(value) && Object.keys(value).every((key) => ["name", "latitude", "longitude"].includes(key))
      && typeof value.name === "string" && value.name.trim() !== "" && settingLength(value.name) <= settingsLimits.placeName
      && settingFinite(value.latitude) && value.latitude >= -90 && value.latitude <= 90 && settingFinite(value.longitude) && value.longitude >= -180 && value.longitude <= 180;
    case "calendar": return typeof value === "string" && value !== "" && settingLength(value) <= settingsLimits.calendarID;
    default: return false;
  }
}

/// Merges saved values over the defaults. `saved` is the stored `settings.v1`
/// record, `{ formatVersion: 1, values: {...} }`; anything else counts as empty.
export function resolveSettings(declarations, saved) {
  const values = settingIsObject(saved) && saved.formatVersion === 1 && settingIsObject(saved.values) ? saved.values : {};
  const result = {};
  for (const setting of declarations ?? []) {
    const value = Object.prototype.hasOwnProperty.call(values, setting.key) ? values[setting.key] : undefined;
    result[setting.key] = value !== undefined && validSettingValue(setting, value) ? value : settingDefault(setting);
  }
  return result;
}

/// The record the app saves. Values that do not fit are dropped.
export function settingsRecord(declarations, values) {
  const kept = {};
  for (const setting of declarations ?? []) {
    if (values && Object.prototype.hasOwnProperty.call(values, setting.key) && validSettingValue(setting, values[setting.key])) kept[setting.key] = values[setting.key];
  }
  const record = { formatVersion: 1, values: kept };
  if (new TextEncoder().encode(JSON.stringify(record)).length > settingsLimits.storedBytes) throw new Error(`Saved settings are limited to ${settingsLimits.storedBytes} bytes.`);
  return record;
}
