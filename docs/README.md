# ScriptWidget Documentation

Build widgets for iPhone, iPad, Mac, Android, Windows and Linux with JavaScript and JSX. The quickest path is [Your first widget](getting-started.md).

## Start here

- [Your first widget](getting-started.md) — create, preview, debug, and install a widget.
- [Five-minute tutorial](five-minute-tutorial.md) — the built-in first-launch walkthrough and its complete workflow.
- [ScriptWidget Studio](studio.md) — Mac editor, multi-size preview, Copilot, and Skills.
- [Web Studio in the browser](web-studio-browser.md) — design and preview in any desktop browser, then export a `.swt` for any ScriptWidget app.
- [Platform support](platform-support.md) — which features and APIs work on iPhone and iPad, Mac, Android, Windows and Linux.
- [Runtime API](runtime-api.md) — supported components, properties, globals, and limits.
- [Build an interactive to-do widget](../Shared/ScriptWidgetRuntime/Resource/Script.bundle/template/To-do%20List%20iCloud/README.md) — local saves, iCloud sync, and declared button actions.
- [Package storage](storage-api.md) — saved records, bounded compare-and-set updates, and contention handling.
- [Reminders API](reminders-api.md) — selected-list reads, bounded windows and explicit user actions with write receipts.
- [Calendar API](calendar-api.md) — real read-only events, package permission, bounded queries, and cache behavior.
- [Location API](location-api.md) — app/widget authorization, precision-aware snapshots, and revocation.
- [Scheduled widget states](timeline-api.md) — daily transitions, planned dates, read-only future entries and preview.
- [Data API capability catalog](data-api-catalog.md) — which systems each API runs on, authorization, sync/async behavior, and editable preview samples.
- [AI generation](ai-generate.md) — provider setup, prompting, iteration, privacy, and troubleshooting.
- [AI conversation](ai-conversation.md) — the multi-turn AI window of the Mac app: versions, drafts, what is sent and what is kept.
- [AI conversation plan](ai-conversation-plan.md) — what is done, what real use turned up, and the next two phases (Chinese).
- [AI quality testing](ai-quality-testing.md) — bounded live generation, native snapshots, offline replay, and visual review.
- [Apple PCC AI plan](apple-pcc-ai-plan.md) — feasibility, constraints, architecture, and zero-key rollout.
- [Skills 1.0](skills.md) — reusable AI guidance, authoring, safe sharing, and package format.
- [Widget & Skills Gallery](gallery.md) — discover, verify, install, update, and submit community packages.
- [Data Source Plugins](data-source-plugins.md) — safe third-party API connectors and the Mac Data Source Lab.
- [Package 2.0](package-format.md) — `widget.json`, compatibility, and secure imports.
- [Widget settings](settings-api.md) — Settings 1.0: declared settings, the generated form and `$settings`.
- [Modern WidgetKit features](widgetkit-modern-features.md) — rendering modes, Live Activities, controls, intents, and push updates.
- [Local Live Activities](live-activities.md) — start, update, restore and finish installation-bound activities; local demo and platform limits.
- [Local plants and pets](local-companions.md) — explicit care, saved history, personal schedules and original JSX companions.
- [Public animation scheduling](public-animations.md) — clock/swing/GIF timing, static fallbacks and system scheduling limits.
- [Wallpaper Match](wallpaper-match.md) — crop calibration, size/appearance backgrounds and PNG export.
- [Package files](file-api.md) — text reads and bounded local binary-resource presence.

## Build and ship

- [Widget delivery plan](widget-capabilities-plan.md) — complete authoring quality and release acceptance (A+B); service expansion and long-term tracks are canceled.
- [Ready-made widgets plan](ready-made-widgets-plan.md) — Gallery widgets that work after a few checkboxes, declarative Settings 1.0, Fork, and new read-only host APIs (Chinese).
- [Widget delivery status](widget-capabilities-status.md) and [TODO](widget-capabilities-todo.md) — implemented scope, authoring work and release acceptance; [original capability plan](widget-capabilities-plan-history.md) is historical reference.
- [Runtime API contract](scriptwidget-runtime-api.md) — versioning and compatibility policy.
- [Connected Services API](services-api.md) — authenticated GitHub profiles, per-widget access and editable Web mocks.
- [Music playback API](music-api.md) — read-only playback snapshots (iPhone, iPad and Android) and editable Web samples.
- [Bluetooth battery levels](bluetooth-api.md) — runtime 1.9 `$bluetooth`: read-only accessory batteries (Mac, Android and Linux), with the `bluetooth` permission.
- [Audio output](audio-api.md) — runtime 1.10 `$system.audioOutput()`: the current output device and its volume, read-only, no permission (all systems but Windows).
- [Visual Layout editing](visual-layout.md) — shared native/Web layer editing, properties, dragging and source preservation.
- [Widget themes](widget-themes.md) — reusable color, font and spacing tokens saved in ordinary source.
- [Studio assets](studio-assets.md) — package images and original JSX with retained provenance and licenses.
- [Visual effects](visual-effects.md) — public material, static depth, accessibility fallbacks and system/legacy limits.
- [Service account foundation](service-accounts-foundation.md) — native GitHub credentials, per-widget grants, disconnect and secure-store boundaries.
- [Studio architecture](scriptwidget-studio-plan.md) — editor and bridge design.
- [Browser widget preview research](browser-widget-preview-research.md) — browser-first fast preview proposal, fidelity model, and staged validation plan.
- [Browser preview engine](browser-preview-engine.md) — engine, renderer, measured JavaScriptCore and SwiftUI parity (iOS and macOS), sandbox isolation, and known differences. The macOS comparison app lives in `Tools/ScriptWidgetPreview`.
- [Browser preview coverage](browser-preview-coverage.md) — generated per-tag and per-property support matrix.
- [Mac Desktop Tools](five-minute-tutorial.md#mac-desktop-tools) — the launcher, system monitor, local music, audio output, translation and desktop appearance tools in the current source.
- [ScriptWidget for Android](android/README.md) — architecture, build and test commands, and differences from iOS.
- [Android distribution](android/distribution.md) — the Play and GitHub build flavors, signing, the release steps, and why IzzyOnDroid was not requested.
- [Android test notes](android/testing.md) and [Android to-do](android/TODO.md) — what was tested on which devices, and what is left.
- [Android UI review](android/ui-review.md) — the screen-by-screen review behind build 8 and what it changed.
- [Android port research and plan](android/android-port-research-and-plan.md) — research and planning draft (Chinese) for an Android version: engine and rendering choices, feature mapping, phases, and rollout.
- [ScriptWidget for Windows](windows/README.md) — the preview of the Windows desktop app: what it does, how it runs a widget, differences from the other platforms, security notes and build commands.
- [Windows test notes](windows/testing.md) and [Windows to-do](windows/TODO.md) — what was tested on which machine, and what is left.
- [Windows plan](windows/plan.md) and [Windows feasibility research](windows/feasibility.md) — the plan the Windows app follows and the research behind it (Chinese).
- [ScriptWidget for Linux](linux/README.md) — the preview for Omarchy 4.5: installing, the command line, differences from the other platforms, security notes and build commands.
- [Linux test notes](linux/testing.md) and [Linux to-do](linux/TODO.md) — what was tested on which machine, and what is left.
- [Linux plan](linux/plan.md) (Chinese) and the [display protocol](linux/protocol.md) — the plan the Linux app follows, and the messages between the service and the display.
- [Release readiness](release-readiness.md) — platform and quality checklist.
- [Contributing](../CONTRIBUTING.md) — repository workflow and contribution guide.
- [Roadmap](../ROADMAP.md), [governance](../GOVERNANCE.md), and [changelog](../CHANGELOG.md) — direction, decisions, and shipped work.

## Supported platforms

ScriptWidget runs on iOS, iPadOS, macOS and Android, and as a preview on Windows 11 and Linux (Omarchy). [Platform support](platform-support.md) lists every feature and API by platform, and each API's page says at the top which systems it runs on. A single `main.jsx` can adapt its layout with `$getenv("widget-size")` and branch on `$system.platform()`. Native watchOS is unsupported and outside the current [A/B scope](widget-capabilities-plan.md). visionOS is outside this plan.

- [Opt-in iCloud JSON API](icloud-json-api.md) — native grants, immutable revisions, conflicts and Web mocks.

- [System services API (Runtime 1.6)](system-services-api.md): notifications, health history, calendar writes, weather, alarms, imported data, contacts, maps and HomeKit.
