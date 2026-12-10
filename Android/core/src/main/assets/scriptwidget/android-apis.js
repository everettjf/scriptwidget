// Native implementations of the runtime APIs for Android. The shared kernel
// builds preview simulations first; this file replaces the ones Android backs
// with real data. Policy is enforced again in Kotlin: package code can alter
// JavaScript built-ins, so nothing here is a security boundary.
__swRegisterAPIs(function (apis, helpers, bridge) {
  "use strict";
  const { nativePromise, nativeString, bridgeValue, bridgeDictionary, unbridge, storageJSON } = helpers;
  const JSONParse = JSON.parse;
  const JSONStringify = JSON.stringify;

  // MARK: - $storage (package-scoped, persisted by Kotlin)

  const text = (value) => nativeString(value);
  apis.$storage = {
    getString(key) {
      const entry = bridge.call("storage.get", { key: text(key) });
      return entry && entry.t === "s" ? entry.v : "";
    },
    setString(key, value) {
      return bridge.call("storage.set", { key: text(key), t: "s", v: text(value) }) === true;
    },
    getJSON(key) {
      const entry = bridge.call("storage.get", { key: text(key) });
      if (!entry || entry.t !== "j") return {};
      try { const value = JSONParse(entry.v); return value !== null && typeof value === "object" && !Array.isArray(value) ? value : {}; } catch { return {}; }
    },
    setJSON(key, value) {
      const json = storageJSON(value);
      if (json === null) return false;
      return bridge.call("storage.set", { key: text(key), t: "j", v: json.encoded }) === true;
    },
    compareAndSetString(key, expected, value) {
      return bridge.call("storage.cas", { key: text(key), t: "s", expected: text(expected), v: text(value) }) === true;
    },
    compareAndSetJSON(key, expected, value) {
      const before = storageJSON(expected), next = storageJSON(value);
      if (before === null || next === null) return false;
      return bridge.call("storage.cas", { key: text(key), t: "j", expected: before.encoded, v: next.encoded }) === true;
    },
    remove(key) { return bridge.call("storage.remove", { key: text(key) }) === true; },
    keys() { return bridge.call("storage.keys") ?? []; },
    clear() { return bridge.call("storage.clear") === true; },
  };

  // MARK: - fetch and $http

  function request(method, url, params, metadata) {
    const urlString = text(url);
    const bridged = params === undefined || params === null ? null : bridgeValue(params, 0);
    return nativePromise((resolve, reject) => {
      const job = { method, url: urlString, metadata: metadata === true };
      if (bridged && typeof bridged === "object") {
        if (bridged.headers && typeof bridged.headers === "object") {
          job.headers = {};
          for (const name of Object.keys(bridged.headers)) if (typeof bridged.headers[name] === "string") job.headers[name] = bridged.headers[name];
        }
        if (typeof bridged.body === "string") job.body = bridged.body;
        else if (bridged.body && typeof bridged.body === "object") { job.body = JSONStringify(bridged.body); job.jsonBody = true; }
        if (typeof bridged.timeoutInterval === "number") job.timeout = bridged.timeoutInterval;
        if (bridged.responseType === "base64") job.base64 = true;
      }
      bridge.callAsync("http.request", job, resolve, reject);
    });
  }
  apis.fetch = (url, params) => request("GET", url, params, false);
  apis.$http = {
    get: (url, params) => request("GET", url, params, false),
    getResponse: (url, params) => request("GET", url, params, true),
    post: (url, params) => request("POST", url, params, false),
    put: (url, params) => request("PUT", url, params, false),
    patch: (url, params) => request("PATCH", url, params, false),
    delete: (url, params) => request("DELETE", url, params, false),
  };
});

// MARK: - Capabilities Android does not have in this release
//
// The kernel's defaults are preview simulations that mention fixtures and
// the web preview. On a device they must say plainly that the capability is
// not supported, so a script can branch on isAvailable() and an unhandled
// call produces a clear message instead of a blank widget.
__swRegisterAPIs(function (apis, helpers, bridge) {
  "use strict";
  const { nativePromise } = helpers;
  const supported = new Set(bridge.job.supportedAPIs ?? []);
  // The host names itself; the Android host does not pass a name.
  const platform = typeof bridge.job.platformName === "string" ? bridge.job.platformName : "Android";
  const message = (name) => `[unsupported_platform] ${name} is not supported on ${platform} in this release`;
  const rejecting = (name) => () => nativePromise((resolve, reject) => reject(message(name)));

  const groups = {
    $health: { sync: { isAvailable: false, authorizationStatus: "unavailable" }, async: ["requestAuthorization", "stepCountToday", "activeEnergyToday", "heartRateLatest", "sleepSummary", "activitySummary", "workouts", "dailyStatistics"] },
    $reminders: { sync: { isAvailable: false, authorizationStatus: "unavailable" }, async: ["requestAuthorization", "lists", "items", "create", "update", "setCompleted"] },
    $music: { sync: { isAvailable: false, authorizationStatus: "unavailable" }, async: ["current"] },
    $photos: { sync: { isAvailable: false, authorizationStatus: "unavailable" }, async: ["requestAuthorization", "items"] },
    $calendar: { sync: { isAvailable: false, authorizationStatus: "unavailable" }, async: ["requestAuthorization", "calendars", "events", "create", "update"] },
    $location: { sync: { isAvailable: false, authorizationStatus: "unavailable", isAuthorizedForWidgetUpdates: false }, async: ["requestAuthorization", "current"] },
    $services: { sync: {}, async: ["status", "profile"] },
    $icloud: { sync: {}, async: ["readJSON", "writeJSON", "resolveJSON", "sync", "status"] },
    $notifications: { sync: {}, async: ["status", "pending", "schedule", "cancel"] },
    $alarms: { sync: {}, async: ["status", "pending", "schedule", "cancel", "stop", "pause", "resume"] },
    $documents: { sync: {}, async: ["list", "readJSON", "readCSV"] },
    $contacts: { sync: {}, async: ["selected"] },
    $maps: { sync: {}, async: ["search", "geocode", "reverseGeocode", "snapshot"] },
    $weather: { sync: {}, async: ["forecast"] },
    $home: { sync: {}, async: ["items", "setPower", "runScene"] },
    $dataSource: { sync: {}, async: ["request"] },
  };
  for (const name of Object.keys(groups)) {
    if (supported.has(name)) continue;
    const group = groups[name];
    const api = {};
    for (const method of Object.keys(group.sync)) { const value = group.sync[method]; api[method] = () => value; }
    for (const method of group.async) api[method] = rejecting(`${name}.${method}`);
    apis[name] = api;
  }
});

// MARK: - $system.cpuUsage and $system.networkThroughput (runtime 1.8), $system.audioOutput (runtime 1.10)
//
// A host that can measure them lists "$system.cpuUsage" and
// "$system.networkThroughput" in supportedAPIs and answers the synchronous
// operations of the same name (Windows and Linux). Elsewhere, Android
// included, the calls throw [unsupported_platform] and supports() is false.
__swRegisterAPIs(function (apis, helpers, bridge) {
  "use strict";
  const { nativeString } = helpers;
  const supported = new Set(bridge.job.supportedAPIs ?? []);
  const platform = typeof bridge.job.platformName === "string" ? bridge.job.platformName : "Android";
  const measured = (name) => supported.has(`$system.${name}`);
  const finite = (value) => typeof value === "number" && Number.isFinite(value) && value >= 0;
  apis.$system.cpuUsage = function () {
    if (!measured("cpuUsage")) throw new Error(`[unsupported_platform] $system.cpuUsage is not supported on ${platform} in this release`);
    const value = bridge.call("system.cpuUsage");
    if (!finite(value)) throw new Error("[unavailable] CPU usage could not be measured");
    return Math.min(1, value);
  };
  apis.$system.networkThroughput = function () {
    if (!measured("networkThroughput")) throw new Error(`[unsupported_platform] $system.networkThroughput is not supported on ${platform} in this release`);
    const value = bridge.call("system.networkThroughput");
    if (!value || !finite(value.receivedBytesPerSecond) || !finite(value.sentBytesPerSecond)) throw new Error("[unavailable] Network throughput could not be measured");
    return { receivedBytesPerSecond: value.receivedBytesPerSecond, sentBytesPerSecond: value.sentBytesPerSecond };
  };
  // Runtime 1.10. A host that reads the current output device lists
  // "$system.audioOutput" (Android and Linux). Its reply is checked again
  // here and only the four documented fields are passed on.
  const kinds = ["speaker", "headphones", "bluetooth", "usb", "hdmi", "airplay", "other"];
  apis.$system.audioOutput = function () {
    if (!measured("audioOutput")) throw new Error(`[unsupported_platform] $system.audioOutput is not supported on ${platform} in this release`);
    const value = bridge.call("system.audioOutput");
    if (value === null) return null;
    const level = (input) => input === null || (typeof input === "number" && Number.isFinite(input) && input >= 0 && input <= 1);
    if (!value || typeof value !== "object" || typeof value.name !== "string" || value.name.length === 0 || [...value.name].length > 64 ||
        !kinds.includes(value.kind) || !level(value.volume) || !(value.muted === null || typeof value.muted === "boolean")) {
      throw new Error("[unavailable] The audio output could not be read");
    }
    return { name: value.name, kind: value.kind, volume: value.volume, muted: value.muted };
  };
  apis.$system.supports = function (name) {
    const key = nativeString(name);
    return (key === "cpuUsage" || key === "networkThroughput" || key === "audioOutput") && measured(key);
  };
});

// MARK: - $bluetooth (runtime 1.9)
//
// A host that reads accessory batteries lists "$bluetooth" in supportedAPIs
// and enforces the bluetooth permission itself (Android and Linux). Elsewhere
// (Windows) nothing is read: a package that declares bluetooth is told the
// platform is unsupported, one that does not is told to declare it.
__swRegisterAPIs(function (apis, helpers, bridge) {
  "use strict";
  const { nativePromise, config } = helpers;
  if ((bridge.job.supportedAPIs ?? []).includes("$bluetooth")) {
    apis.$bluetooth = {
      isAvailable() { return bridge.call("bluetooth.isAvailable") === true; },
      authorizationStatus() { return String(bridge.call("bluetooth.authorizationStatus") ?? "undeclared"); },
      devices: () => nativePromise((resolve, reject) => bridge.callAsync("bluetooth.devices", {}, resolve, reject)),
    };
    return;
  }
  const platform = typeof bridge.job.platformName === "string" ? bridge.job.platformName : "Android";
  const permissions = config.hasManifest === true && Array.isArray(config.manifest?.permissions) ? config.manifest.permissions : [];
  const declared = permissions.includes("bluetooth");
  apis.$bluetooth = {
    isAvailable: () => false,
    authorizationStatus: () => (declared ? "unavailable" : "undeclared"),
    devices: () => nativePromise((resolve, reject) => reject(declared
      ? `[unsupported_platform] $bluetooth.devices is not supported on ${platform} in this release`
      : "[permission_denied] Declare bluetooth in widget.json")),
  };
});

// MARK: - Appearance
//
// A widget bitmap cannot follow the system theme by itself, so the host
// draws a light and a dark version. It only runs the script twice when the
// script actually asks which theme is active.
__swRegisterAPIs(function (apis, helpers, bridge) {
  "use strict";
  const isDarkMode = apis.$device.isdarkmode;
  apis.$device.isdarkmode = function () {
    bridge.callText("session.appearance");
    return isDarkMode();
  };
});
