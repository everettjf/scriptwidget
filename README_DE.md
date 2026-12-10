# ScriptWidget 🎨

<div align="center">

[![GitHub Stars](https://img.shields.io/github/stars/everettjf/scriptwidget?style=flat-square&color=4ECDC4)](https://github.com/everettjf/scriptwidget/stargazers)
[![License](https://img.shields.io/badge/License-Apache%202.0-blue?style=flat-square)](LICENSE)
[![Release Readiness](https://github.com/everettjf/scriptwidget/actions/workflows/release-readiness.yml/badge.svg)](https://github.com/everettjf/scriptwidget/actions/workflows/release-readiness.yml)

**Erstelle Widgets für iPhone, iPad, Mac, Android, Windows und Linux mit JavaScript, JSX und KI**

[English](README.md) | [简体中文](README_CN.md) | [Español](README_ES.md) | [日本語](README_JA.md) | [한국어](README_KO.md) | [Français](README_FR.md) | [Deutsch](README_DE.md) | [Português](README_PT_BR.md) | [Русский](README_RU.md) | [العربية](README_AR.md)

</div>

![ScriptWidget-Vorlagengalerie](Resource/WidgetDemoScreenshots/_contact-sheet-1.jpg)

ScriptWidget ist eine Open-Source-Plattform unter der Apache 2.0-Lizenz zum Erstellen von Widgets. Du musst kein Swift lernen: Bearbeite `main.jsx` in ScriptWidget Studio auf Mac, iPhone oder iPad, und die Laufzeit bildet deklaratives JSX auf native SwiftUI- und WidgetKit-Oberflächen ab.

Die Android-App (ab Android 13) gibt es als [APK in den GitHub Releases](https://github.com/everettjf/scriptwidget/releases?q=%22ScriptWidget+for+Android%22&expanded=true). Bei Google Play läuft ein geschlossener Test: Wer teilnehmen möchte, tritt der [Gruppe Atomsprout Testers](https://groups.google.com/g/atomsprout) bei. Siehe [ScriptWidget für Android](docs/android/README.md).

Für iPhone und iPad gibt es außerdem eine [unsignierte IPA](https://github.com/everettjf/scriptwidget/releases/download/ios-unsigned-ipa/ScriptWidget-unsigned.ipa) der neuesten Version zum Selbstsignieren, siehe [Anleitung](docs/unsigned-ipa.md).

Die Versionen für Windows und Linux sind Vorschauversionen: [Windows](https://apps.microsoft.com/detail/9MVR97B9C938) benötigt Windows 11 (21H2, Build 22000) oder neuer, siehe [ScriptWidget für Windows](docs/windows/README.md); die Linux-Version läuft derzeit unter [Omarchy](https://omarchy.org) 4.5, die Archive liegen in den [GitHub Releases](https://github.com/everettjf/scriptwidget/releases?q=%22ScriptWidget+for+Linux%22&expanded=true), siehe [ScriptWidget für Linux](docs/linux/README.md). Beide führen dieselben Widget-Pakete aus, haben aber keine APIs für Gerätedaten wie Gesundheit, Kalender, Standort und Musik.

### Screenshots aller Plattformen

Alles echte Screenshots. Windows und Linux sind Vorschauversionen.

| iPhone | iPad | Mac |
| --- | --- | --- |
| ![Vorlagengalerie auf dem iPhone](docs/images/platforms/iphone-templates.webp) | ![Editor auf dem iPad](docs/images/platforms/ipad-editor.webp) | ![ScriptWidget Studio auf dem Mac](docs/images/platforms/mac-studio.webp) |

| Android | Windows | Linux (Omarchy) |
| --- | --- | --- |
| ![Widgets auf dem Android-Startbildschirm](docs/images/platforms/android-widgets.webp) | ![Widgets auf dem Windows-Desktop](docs/images/platforms/windows-desktop.webp) | ![Widgets auf dem Omarchy-Desktop](docs/images/platforms/linux-desktop.webp) |
| ![Editor unter Android](docs/images/platforms/android-editor.webp) | ![Editor unter Windows](docs/images/platforms/windows-editor.webp) | ![Editor unter Linux](docs/images/platforms/linux-editor.webp) |

| Web Studio |
| --- |
| ![Web Studio im Browser](docs/images/platforms/web-studio.webp) |

## Warum ScriptWidget?

- Ein Widget-Paket läuft auf iPhone, iPad, Mac und Android sowie als Vorschau unter Windows 11 und Linux (Omarchy); Layouts lassen sich mit `$getenv("widget-size")` anpassen.
- Unterstützt interaktive Widgets, App Intents, Live Activities, Dynamic Island und Control Widgets.
- Studio für Mac bietet CodeMirror, Autovervollständigung, Diagnosen, Konsole und Vorschauen in mehreren Größen.
- Widgets lassen sich mit OpenAI-kompatiblen Modellen erzeugen, ausführen, diagnostizieren und verbessern; API-Schlüssel bleiben im Schlüsselbund.
- Die Widget & Skills Gallery prüft Index, Größe, Pfade und SHA-256 vor der Installation.
- Enthält Vorlagen, eine versionierte Runtime API, Package 2.0 und Skills 1.0 mit automatisierten Tests.

## In fünf Minuten starten

```bash
git clone https://github.com/everettjf/scriptwidget.git
cd ScriptWidget
open macOS/ScriptWidgetMac.xcodeproj
# Oder: open iOS/ScriptWidget.xcodeproj
```

Wähle in Xcode das Schema `ScriptWidgetMac` oder `ScriptWidget`, konfiguriere den Container `iCloud.ScriptWidget` und die App Group `group.everettjf.scriptwidget`, und starte das Projekt. Alternativ hilft das [Fünf-Minuten-Tutorial](docs/five-minute-tutorial.md).

Die Android-App wird stattdessen mit Gradle gebaut (JDK 17 oder neuer und das Android SDK; die App benötigt Android 13 oder neuer):

```bash
cd Android && ./gradlew :app:assembleDebug
```

```jsx
$render(
  <vstack frame="max" background="#0f172a">
    <text font="title3" color="#f8fafc">Hello, ScriptWidget!</text>
  </vstack>
);
```

## Dokumentation

- [Dokumentationsübersicht](docs/README.md)
- [Das erste Widget erstellen](docs/getting-started.md)
- [ScriptWidget Studio](docs/studio.md)
- [Runtime API](docs/runtime-api.md)
- [KI-Generierung](docs/ai-generate.md)
- [Widget & Skills Gallery](docs/gallery.md)
- [Package 2.0](docs/package-format.md), [Skills 1.0](docs/skills.md) und [Roadmap](ROADMAP.md)

## Mitwirken und Lizenz

Beiträge sind willkommen. Lies den [Leitfaden für Beiträge](CONTRIBUTING.md), die [Governance](GOVERNANCE.md) und den [Verhaltenskodex](CODE_OF_CONDUCT.md). Melde Sicherheitsprobleme gemäß der [Sicherheitsrichtlinie](SECURITY.md) vertraulich.

Der Quellcode dieses Repositorys wird unter der [Apache 2.0-Lizenz](LICENSE) veröffentlicht. Der Name ScriptWidget, Logos, Screenshots und Werbematerialien für den App Store sind nicht von der Apache 2.0-Lizenz erfasst; die Rechte daran verbleiben bei den jeweiligen Rechteinhabern.

[Discord](https://discord.gg/eGzEaP6TzR)
