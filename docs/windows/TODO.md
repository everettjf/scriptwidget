# ScriptWidget for Windows: to do

What is left before and after the first Store release. The plan is in [plan.md](plan.md); what has been tested is in [testing.md](testing.md).

## Store preview follow-up

Checks that need a person at an unlocked Windows desktop. The first night of development ran while the development PC was locked; the next morning the desktop was unlocked and the first four rows were run with real input and screen pictures (they found three bugs, now fixed; see the test notes). What is left of those rows is a person's own look. `Windows/scripts/desktop-check.ps1` covers what can be checked without looking (window content, window order, drag, clicks, system events) and passes; these are the ones it cannot do.

| Check | How |
| --- | --- |
| Widgets look right against the wallpaper and icons | Start `ScriptWidget.exe` and look. Screen pictures were taken and look right |
| Widgets stay visible when the desktop is shown | Press Win+D twice. Done with the real key on Windows 11 build 26200 after two fixes; other Windows builds are untried |
| A template with a link opens the browser | Click the link. Dragging, a button click and the hand pointer were done with real mouse input |
| The tray menu appears where expected | Left and right click the tray icon. The right-click menu of a widget was opened with the real mouse and appeared at the pointer |
| The widgets come back after signing out and in | Turn on "Start when I sign in", sign out, sign in |
| Explorer restart, seen on screen | Restart Explorer in Task Manager and look: the tray icon and the widgets must come back. A real restart was run with the screen locked; the host re-added its icon and kept the widget above the new desktop window |
| Sleep and resume, seen on screen | Sleep the PC for a minute; the clock must be right afterwards. A real 107-second sleep was run with the screen locked; the host redrew on resume |
| Two displays with different scales | Drag a widget across; unplug and replug the second display |
| Typing in the code editor, import and export through the file pickers | Edit the text of a widget and watch the preview and the desktop widget follow |
| ARM64 on a PC | Install and run on an ARM64 PC. The tests and the desktop check pass on the CI ARM64 machine |

`ScriptWidget.exe --selftest-window 30 <log file>` shows one test card for 30 seconds and writes the window order once a second; use it while trying Win+D.

The installer on GitHub Releases:

- **It is not signed.** SmartScreen warns on every download. A code-signing certificate (or Azure Trusted Signing) would remove the warning.
- **No automatic update.** A newer version has to be downloaded and run by hand. A check for a newer release, or a winget manifest, would help.
- **The installer and the Store version do not know of each other.** Both can be installed; there is one host per user and each keeps its widgets in its own folder. Neither warns about the other.
- **Seen by a person:** the installer's pages, the question about deleting the widgets when uninstalling, a double-click on a `.swt` file, and an installation on a PC without the development tools.

Decisions and accounts:

- **Partner Center.** On 20 November 2026 the live dashboard confirmed submission 1 is in Microsoft Store. Version 0.1.1.0, submission 2 (`1152921505702462477`), was uploaded, validated and submitted; the dashboard showed **Update in certification**. On 21 November 2026 the public Store listing showed the 0.1.1 description (AI, local model servers, Gallery, Skills), so the update passed certification and is live. Verify the Store-signed install/update. Build Store packages with the identity recorded in [testing.md](testing.md); the script's defaults remain for local testing only.
- **Store policy 10.2.2.** The submitted descriptions explicitly disclose user-written/imported JavaScript and JSX widgets; certification notes explain the interpreter, permissions and limitations. Microsoft's policy assessment is pending.
- **Store listing.** The 0.1.1 English listing, six screenshots, generative-AI declaration and certification notes were updated. Windows privacy disclosures are live on the Company website. The owner confirmed on 20 November 2026 that the Simplified Chinese listing should remain. Its outdated language/feature claims still need correction; retaining a Chinese Store description does not mean the app has a Chinese interface. Verify the live listing after approval.

Known gaps in the code:

- **The reference has no entry for `console`, `$getenv`, `$render`, `$import` and the animation attributes**; those are listed with their example only.

- **Daily Quote's intermittent slow preview.** Execution deadline errors now identify pending network operations and the configured duration without disclosing URLs or credentials. The original intermittent service delay was not reproduced; the diagnostic change does not claim to fix that remote delay.
- **The code editor's own toolbar (Layout, Theme, Assets) shows on a template's read-only code**, where it does nothing useful. It belongs to the shared editor bundle.
- **Animation Clock at the small size** wraps its text one letter per line.

- **Proxies.** Requests do not go through the system proxy, because the address behind a proxy cannot be checked against the private-address rule. A PC that reaches the Internet only through a proxy cannot fetch. Decide between keeping this and trusting a configured proxy.
- **Memory with a clock on the desktop.** The layout engine stays loaded while a widget redraws every minute or second: about 85 MB private memory against about 22 MB with only static widgets. Releasing it between redraws would cost a few hundred milliseconds of processor time each minute.
- **A timer redraws every second by laying the whole widget out again.** Fine for one or two timers; a host-drawn text layer over the bitmap would be cheaper.
- **`.zip` archives with a wrong declared size** are reported as `archive_corrupt` rather than `archive_size_mismatch`; nothing is installed either way.
- **Deleting a single file of a package** is not offered in the editor; the package folder can be opened instead.
- **Tile images** are not scale-specific: the 200% images are used at every scale.

## Aligning with the other platforms

Started on the Windows 11 x64 Dev PC on 19 November 2026. The plan for all platforms is in [the alignment plan](../platform-parity-plan.md). Work below remains in progress until its implementation and relevant tests are recorded in [testing.md](testing.md).

| Step | Current evidence / remaining work |
| --- | --- |
| Current Windows baseline | Shared assets and native engine rebuilt; 239 baseline Core tests passed; current Debug and Release solution builds pass with 0 warnings/errors. Studio library and templates inspected through Computer Use in English. |
| Template filtering and network diagnostics | Nested `.js`, `.jsx` and `.mjs` files checked; pending network calls identified in execution deadline errors without URLs or credentials. Nine new regression cases passed. |
| Desktop animation | Native painting of the saved layout, including GIF frames, clock hands, swings, clipping, stacking and moving hit regions. Twelve renderer/pose tests pass. Debug and final AOT desktop checks pass, including GIF-only changed pixels, no package reruns, posted lock/unlock and removal. The AOT 30-second resource sample passes; measurements are in testing.md. |
| Skills | Store, strict validator, transactional archive import/export, CLI, Studio page and AI prompt integration implemented. 25 tests passed. Real CLI round trip and built-in instructions inspected in Studio. |
| Gallery | Strict trusted-root catalog, bounded verified downloads, offline cache, transactional widget/Skill installs, explicit updates, CLI and Studio page implemented. 27 tests passed. Live 25-item catalog, verified widget and Skill installation, and Studio catalog/details checked. |
| AI | Core, CLI, streaming providers, bounded repair loop, generated C# JSX surface, saved conversations/versions, diffs, editor panel and settings implemented. Real DeepSeek generation, continuation, broken-code repair, apply/fork and three-size rendering pass. Unlocked UI acceptance covers send/cancel/retry, conversation Skills, version selection, fork, diffs, three preview sizes, manual editor changes and explicit Apply. A reproduced WinUI version-selection crash and preview/accessibility issues were fixed and retested. See testing.md. |
| Release checks | All 416 Release Core tests pass, none skipped. Repeatable CLI acceptance passes 41 offline checks and 60 with real Gallery/DeepSeek. The non-Xcode release gate and remote Windows x64/native ARM64 workflow pass. The x64 Store 0.1.1.0 update is live; MSIX/NSIS artifact details are in testing.md. No new GitHub Release was published. |

- **Check `$system.audioOutput()` on the Dev PC** (runtime 1.10): implemented in `Api/AudioOutput.cs` (Core Audio through raw COM vtable calls, AOT-safe) but only compiled on a Mac. Run `AudioOutputTests` and `AudioOutputRulesTests`, then read the output from a widget, in the debug build and the AOT build, with the built-in speakers, wired headphones, a Bluetooth headset, a USB headset and an HDMI display, muted and unmuted, and with every output disabled (expect `null`). Check that a Bluetooth headset reports `bluetooth` (the enumerator name `PKEY_Device_EnumeratorName` is read from the endpoint's property store; if Windows does not report it there, the kind falls back to the form factor) and that the volume matches the system volume slider.
- **Run `BluetoothTests` on the Dev PC** (runtime 1.9): `$bluetooth` is unsupported on Windows; only compiled on a Mac so far.
- **Check `$system.cpuUsage()` and `$system.networkThroughput()` on the Dev PC** (runtime 1.8): run `SystemMetricsTests` and compare the values with Task Manager. Only compiled on a Mac so far.
- **Keep the Simplified Chinese Store listing.** The owner's 20 November 2026 decision supersedes the earlier removal plan. The app and package remain English only. Correct the old Chinese listing's interface-language and feature claims in a later listing update. The English 0.1.1 update is live.
- **AI UI acceptance on the Dev PC is recorded in testing.md.** Real requests and model loading use the existing Credential Locker key; it was not displayed or changed. The earlier lock-screen captures remain excluded. Continue hardware/display acceptance separately.
- **Local AI connections are implemented.** Ollama and LM Studio presets support loopback HTTP, optional tokens, model discovery before selection, streaming and cancellation. Actual LM Studio model listing passed in the CLI and Studio; only an embedding model was installed, so real local chat inference remains unverified. Ollama was not installed. Deterministic socket/runner tests cover local generation and native validation. See testing.md.
- **Finish distribution visual/hardware acceptance.** Current AOT host and installer automation pass. Inspect English installer pages while unlocked, and keep the owner-only Store certification/listing follow-up separate. Real ARM64, mixed-DPI and login/logout need suitable hardware/session access.
- **Store disclosures are updated.** Submission 2 includes AI/provider/interpreter/capability descriptions and the generative-AI declaration; Windows privacy disclosures are published. It passed certification (live listing seen on 21 November 2026).
- **Publication copy and receipt** are in [release-draft.md](release-draft.md) and [testing.md](testing.md). Source changes and the Company privacy update are committed, pushed and merged to their respective `main` branches. GitHub Release publication was not requested.
- **Failure recovery and extended stress coverage are implemented.** Provider/key metadata failures have compensation tests and applied widgets stay visible after conversation-file failures. Four GIF/swing widgets passed a 30-minute resource phase; a subsequent capture-readiness race in the test harness was fixed and the complete short rerun passes. See testing.md for exact measurements and the distinction between these results.
- **Copies of bundled templates** already declare their hosts (`Library.BundledManifest`); Android now does the same.
- **Template filtering:** fixed on Windows: the filter checks nested source files as well as `main.jsx`. The actual list is covered by a temporary-library regression test.
- **`frame` values the runtime ignores** are now reported by the C# AI check as on Apple/Android, with regression cases for `frame="max,auto"` and spaces after commas.

## After the preview

- **Send to phone.** A QR code or reverse pairing so a widget moves to the phone without a file; needs an `import` handler in the iPhone and Android apps with its own security review. Until then, export a `.swt` file.
- **A restricted engine process.** Run package code in a separate process inside an AppContainer with a job object for memory and processor limits.
- **`$music`, `$notifications`, `$location`.** Windows has system interfaces for all three; each needs the package identity and the user's consent.
- **The Windows Widgets board** as an extra surface: one generic provider that shows a rendered image with a row of buttons.
- **A smaller package.** The management window carries the .NET runtime (about 70 MB of the package). Compiling it ahead of time, as the host is, would remove most of that.
