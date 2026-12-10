# Countdown

Install the complete template, then open **Settings** from the installed widget's menu. Choose an event name, a target date, whether it repeats every year, and a blue, rose or green accent. The form is drawn from `settings` in `widget.json` and the script reads the values from `$settings` (Settings 1.0, runtime 1.7). Copies set up before version 2.1.0 kept these choices in Records & Configuration; the app moves them into Settings the first time it opens the form, and keeps the old text under `recordTemplate.config.v1.migrated`. See [Settings migration](../../../../../../docs/settings-migration-plan.md).

An empty parameter uses the saved settings. Before choosing a date the widget shows a setup prompt. Each widget instance may override the saved settings:

- `2027-07-12 Summer trip` counts local Gregorian calendar days.
- `2027-07-12T12:30:00 Flight` keeps the earlier local-time countdown format, including counting up after the moment.
- `{"title":"Birthday","targetDate":"2024-02-29","repeatYearly":true,"accent":"rose"}` repeats February 29 only in leap years.

JSON overrides may contain `title`, `targetDate`, `repeatYearly` and `accent` only. Dates must be real calendar dates in `YYYY-MM-DD` form; the Settings date picker offers 1900 through 2200, and a parameter may use 1900 through 9999. Names accept up to 40 characters; the small widget shortens the visible title. Past dates show days since, and the target day shows Today. Parameters override rendering without modifying saved settings.

Calendar days use date ordinals rather than elapsed 24-hour periods, so daylight-saving changes do not shift the result. Date-only input is kept as a local calendar date rather than parsed as UTC. A local timestamp that falls inside a daylight-saving gap is rejected. Yearly repeats ignore the original year, but preserve the selected month and day. The next valid February 29 is chosen rather than moving the event to March 1.

All declared home-screen and accessory families render offline. The package requests storage only. Midnight timeline entries allow the date to advance; WidgetKit decides when to display updates. This is not a continuously ticking or exact-alarm timer. Settings stay on this installation/device; they are not part of a package export and are not synchronized through iCloud.
