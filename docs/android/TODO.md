# Android to-do

What remains before a public Google Play rollout. On 15 November 2026 it was uploaded to the closed testing track and sent to Google for review; the review passed and the closed test is live for testers. The version was renumbered from 1.2.0 (build 8) on 14 November 2026, because the app starts again under a new developer account and package name; the earlier build numbers in these notes are that development history. Build 7 went to Google Play internal testing on 13 November 2026; that app was then deleted, the package name changed to `com.atomsprout.scriptwidget`, and the app was created again under the new, verified developer account on 15 November 2026. Tested and untested behavior is in the [test notes](testing.md); the Play Console state is in the [listing kit](../../Android/play/listing.md).

## Not verified yet

| Item | What it needs |
| --- | --- |
| `$bluetooth` (runtime 1.9) reading a real accessory battery through `InputDevice.getBatteryState()` | A phone with a Bluetooth mouse or keyboard whose driver reports a battery; only JVM tests with a fake platform ran |
| `$system.audioOutput()` (runtime 1.10) on a device: the speaker, wired headphones and Bluetooth headphones, and the media volume and mute | A phone or emulator, with Bluetooth headphones for the last; only JVM tests with a fake platform ran |
| Install the closed test build from Google Play and place a widget | A device signed in to a tester's Google account. The Pixel 6 has no account, and its debug-signed app must be uninstalled first (this removes its widgets) |
| Push while the app is in the background or stopped, with a data-only message | A server that sends through the FCM API. That needs a service account key for the Firebase project `scriptwidget-77792`; creating one needs the owner's approval. Keep the key out of the repository |
| A real registration endpoint receiving the device token | A push server reachable over HTTPS and a test package that declares it |
| `$icloud` sync through a remote cloud provider | A cloud account on two Android devices and a shared folder picked in the app |
| Other vendors' phones (Samsung, Xiaomi and others): launcher sizes, background limits, alarms | The devices, with USB debugging on. Run `Android/scripts/device-test.sh core` and `app` |
| The AI conversation with a live model, and OpenAI-compatible or local providers | A key typed into Settings → AI by its owner. The screen passed on the Pixel 6 with a scripted model (`AiConversationUiTest`); the loop itself passed against Anthropic in `AiLiveModelTest` |
| Wallpaper colors after the wallpaper changes | Change the wallpaper or the color theme on a phone with a `material.` widget placed, and check that the widget follows. The colors themselves, in light and dark, were checked on the Pixel 6 |
| The automation entry point from Tasker or MacroDroid | One of those apps installed, with a Send Intent task. It was exercised with `adb shell am broadcast` and from a device test only |
| Scrolling lists on other launchers and on Android 13 to 16 | The emulators and other vendors' phones. Lists were checked on the Pixel 6 (Android 17, Pixel Launcher) only |

## Google Play

- The first closed testing release (1.0.0, sent 15 November 2026) passed review and is live. Recruit testers: each one joins the Google Group `atomsprout@googlegroups.com` (<https://groups.google.com/g/atomsprout>), then opts in at <https://play.google.com/apps/testing/com.atomsprout.scriptwidget>. No tester had opted in when last checked.
- Production access needs at least 12 testers opted in to the closed test for 14 days in a row. Then apply for production in Play Console.
- Install from Play on a device signed in to a tester's account and place a widget. Not done yet.
- Tablets, other launchers and other vendors' phones have not been checked with the reworked UI (see the [UI review](ui-review.md)).
- Declare trader status for the developer account if Play asks for it.
- Decide whether to keep Play's automatic protection (installer check). It is on, the default; it matters because an APK is also distributed on GitHub.

## Other channels

- GitHub Releases: `android-v1.0.0` (14 November 2026), `android-v1.1.0` (20 November 2026) `android-v1.1.1` (21 November 2026, Android 13 and later) and `android-v1.1.2` (23 November 2026, smoother swings) are published with the `foss` APK. Later versions follow [Android distribution](distribution.md).
- IzzyOnDroid: not requested. Its policy rejects apps written with generative AI and apps that integrate with LLM services; see the same page.
- Samsung Galaxy Store and other stores: put off (decided 15 November 2026) until the app is on Google Play and has users there. Until then the GitHub APK is the only channel besides Play. Read a store's policy before registering for it.
- Play signing is done: Play signs with the existing key (set on 15 November 2026 with "Export and upload a key from Java keystore"), so a Play install and a GitHub install have the same signature. Updating one from the other has not been tried on a device.
- The `foss` build has not been run on a device without Google services, and whether it builds reproducibly has not been checked.

## Housekeeping

- Back up the upload key (`~/.scriptwidget-android/scriptwidget-upload.jks`) and `Android/keystore.properties`. Every update must be signed with this key.
- `Android/firebase.properties` is git-ignored; a build without it has push turned off.
- Rotate the Anthropic API key that was used for the live-model test.

## Ideas that only Android can do (not started, new scope)

Scrolling lists, wallpaper colors and the automation entry point are done; see [Only on Android](README.md#only-on-android).


- The Studio completions know `<list>` and the `material.` colors on Android since 19 November 2026: the Android bridge hands the editor a list that the shared bundle merges in, and other platforms are unchanged. Accepting any tag completion still writes `<<tag>` with a literal `${}`, on every platform.
- The interface is English only (decided 19 November 2026 for every platform). The texts of the AI conversation screen are in string resources; the Chinese resources that were added the same day were removed again.
- Edit replies, the attribute check, the changed lines, the heavy-conversation notice and streamed replies have not been run with a live model on a device; see `docs/ai-conversation-plan.md`. The stream readers for Anthropic and OpenAI-compatible servers are tested against recorded event shapes only.
- A way for a script to hand data to an action (a row's own identifier), so a list row can do more than toggle a stored value.
- Sending broadcasts from a script to automation apps, after a separate security review.
- Faster refresh with exact alarms or a foreground service, at a battery and permission cost.
- Notification content as a data source, after a separate privacy review.
- Wear OS tiles.

## Found while testing Windows

- **Bundled templates without `widget.json` that use the network: fixed on 19 November 2026.** A copy of such a template (Daily Quote, Currency Pulse, Weather and six more) failed with "Network host is not declared in widget.json"; this was reproduced on the Pixel 6. As on Windows, the copy now gets a manifest that declares `network` and exactly the hosts named in its own script files (no wildcard, no `localhost`, no IP address; a template that names no host gets no permission). Like Windows, it also declares hosts that are only link targets, so the `link` example gets `www.baidu.com`, `www.bing.com`, `www.google.com` and `atomsprout.com`.
