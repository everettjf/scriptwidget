# Widget settings (Settings 1.0)

A widget can declare settings in `widget.json`. The app draws a form from them, so a person changes a widget by picking options instead of editing code, and the script reads the chosen values from `$settings`. Settings need runtime 1.7: a package that declares them sets `"minimumRuntimeVersion": "1.7"` or later, and an older app refuses it instead of ignoring the field.

```json
"minimumRuntimeVersion": "1.7",
"settings": [
  { "key": "city", "type": "place", "title": "City" },
  { "key": "unit", "type": "choice", "title": "Unit",
    "options": [{ "value": "c", "title": "°C" }, { "value": "f", "title": "°F" }], "default": "c" },
  { "key": "showSky", "type": "toggle", "title": "Animated sky", "default": true },
  { "key": "accent", "type": "color", "title": "Accent", "default": "#4FA3FF" }
]
```

```jsx
const unit = $settings.unit; // "c" until the person picks °F
const city = $settings.city; // null until a city is picked, then { name, latitude, longitude }
```

## Types

| `type` | Form control | Value in `$settings` | Optional fields | Default without `default` |
| --- | --- | --- | --- | --- |
| `toggle` | Switch | `true` or `false` | `default` | `false` |
| `choice` | Picker | the `value` of one option | `options` (required, 1–16), `default` | the first option |
| `text` | Text field | text without control characters other than tab and line breaks | `maxLength` (1–500, default 100), `placeholder` (up to 80), `default` | `""` |
| `number` | Stepper or slider | a number from `min` to `max` | `min` and `max` (required, `min` below `max`), `step`, `default` | `min` |
| `date` | Date picker | `"YYYY-MM-DD"`, 1900 to 2200 | `default` | `null` |
| `color` | Color picker | `"#RRGGBB"` in capitals | `default` | `null` |
| `place` | City search | `{ name, latitude, longitude }` | none | `null` |
| `calendar` | Calendar picker | a calendar identifier | none; the package must declare the `calendar` permission | `null` |

Every setting has a `key` (a lowercase letter, then letters or digits, at most 32, unique regardless of case) and a `title` of 1–40 characters. A package declares 1–24 settings. A field a type does not list, an unknown type, a default that does not fit, or an unknown key in a setting or option makes the manifest invalid; nothing is reinterpreted.

To offer looks or presets, use a `choice`: for example `"theme"` with the options `dark`, `light` and `ocean`, and pick colors in the script.

## Where the values live

The app saves the values in the widget's own storage under the key `settings.v1`, as `{ "formatVersion": 1, "values": { … } }`, at most 8 KiB. `$settings` checks every saved value against its declaration each time the script runs: a value that is missing, of the wrong kind, out of range, or for a key that is no longer declared reads as the default. Changing the declarations in a new version therefore never breaks the widget.

`$settings` is read-only (`Object.isFrozen($settings)` is true). Scripts can read `settings.v1` through `$storage` like any other key, but should use `$settings`; the form is the only writer the app supports.

## Where the form is

- **iPhone and iPad**: touch and hold the widget in the list, or swipe it to the right, and choose **Settings**.
- **Mac**: right-click the widget in the sidebar and choose **Settings**.
- **Android**: open the widget; the **Settings** card is under the buttons. A change is saved at once.
- **Web Studio**: the **Mock Data** tab shows the same form. It saves into the preview's mock storage, so `$settings` in the preview follows it; the values are not exported with the package.
- **Windows and Linux**: no form yet. Widgets show their declared defaults.

A `place` is chosen by city search on iPhone, iPad and Mac, and by name and coordinates on Android and in Web Studio. A `calendar` is chosen from the device's calendars once Calendar access is allowed on iPhone, iPad and Mac, and entered as a calendar ID elsewhere.

## Edit Code and Duplicate

At the bottom of the form, **Edit Code** makes a copy of the widget with the values now in the form and opens the copy in the editor. The original is not changed, so a widget from the Gallery keeps its updates while the copy is yours to change.

**Duplicate** in the widget's menu (touch and hold on iPhone and iPad, right-click on Mac, the ⋮ menu on Android) does the same without opening the editor, carrying the saved values. Every platform makes the copy the same way:

- It is named "<name> Copy", with a number added when that name is taken.
- It gets a new package ID, so it no longer follows Gallery updates of the original.
- Its storage starts empty apart from `settings.v1`; records, toggle states and other `$storage` keys of the original are not copied.
- Changing either one later does not change the other.

## Templates that used Records & Configuration

Countdown, Local Weather (Location), Weather Now (MET Norway), Health Steps Ring and GitHub Repo Stats declare settings from version 2.1.0. On iPhone, iPad, Mac and Android, opening **Settings** for such a widget moves what Records & Configuration saved under `recordTemplate.config.v1` into `settings.v1` once; the original text is kept under `recordTemplate.config.v1.migrated`. A value the settings do not accept reads as its default, and a saved configuration that cannot be read is left as it is. Until settings are saved, these scripts still read the old configuration. Older copies without `settings` keep Records & Configuration. Details: [Settings migration](settings-migration-plan.md).

## What settings do not do

Settings are data. They do not grant permissions or network hosts: a `place` is the city the person picked, not location access, and a `calendar` setting needs the package's own `calendar` permission. Saved values are not sent anywhere and are not part of a package export.

## Where it runs

<!-- platforms:start -->
> **Runs on:** iPhone and iPad, Mac, Android, Windows (The declared defaults; the management window has no settings form yet), Linux (The declared defaults; the management window has no settings form yet). Details and limits: [Platform support](platform-support.md).
<!-- platforms:end -->

The browser preview reads `settings.v1` from the mock storage in Web Studio.
