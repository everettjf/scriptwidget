# Unsigned IPA

Each Apple release (`v<version>` on the [Releases page](https://github.com/everettjf/scriptwidget/releases?q=%22for+iPhone%2C+iPad+and+Mac%22&expanded=true)) carries `ScriptWidget-<version>-unsigned.ipa`, the iPhone and iPad app with its widget and share extensions, and a `.sha256` file to check it. It is the same source as the App Store version of that release, built with no certificate and no provisioning profile: the app and its extensions carry only an ad-hoc signature, which records the App Group they share. Most people should install from the [App Store](https://apps.apple.com/app/id1555600758); the IPA is for people who sign apps themselves.

The newest one is always at the same address: [ScriptWidget-unsigned.ipa](https://github.com/everettjf/scriptwidget/releases/download/ios-unsigned-ipa/ScriptWidget-unsigned.ipa) ([SHA-256](https://github.com/everettjf/scriptwidget/releases/download/ios-unsigned-ipa/ScriptWidget-unsigned.ipa.sha256)), on the prerelease `ios-unsigned-ipa`, which is replaced at each Apple release.

## Installing

An unsigned IPA cannot be installed as it is. Sign it with a tool such as AltStore, Sideloadly or your own Apple developer account and provisioning profile, then install the signed copy. Check the download first:

```sh
shasum -a 256 -c ScriptWidget-<version>-unsigned.ipa.sha256
```

What works after signing depends on the signer, because the app's capabilities belong to the signing team:

- **Widgets and the app share data through an App Group** (`group.everettjf.scriptwidget`, recorded in the IPA). Your signature must carry an App Group for the app and both extensions, the same one in all three; tools that register the group for your account do this. Without it, widgets cannot read the scripts the app saves.
- **The other capabilities are not recorded**: iCloud (`iCloud.ScriptWidget`), HealthKit, HomeKit, push notifications and the keychain group that the app shares with its widgets for service credentials. They belong to the original team. Add them in your own profile if your account allows; otherwise scripts stay on the device and the features that need them do not work. Only the App Store version has been tested with them.
- **A free Apple ID** limits how many apps can be installed and how long a signature lasts (7 days at the time of writing); the app must be signed again after that.

The IPA has no update check. Install a newer release the same way.

## Building it yourself

```sh
./Scripts/build-unsigned-ipa.sh --output <directory> [--source <checkout>]
```

The script archives the `ScriptWidget` scheme for `generic/platform=iOS` with signing switched off, checks that the app holds its extensions and no provisioning profile, gives the extensions and then the app an ad-hoc signature with the App Group as their only entitlement, and writes the IPA and its SHA-256. `--source` builds another checkout, such as an older release tag. It needs Xcode, and no Apple account.

The **iOS unsigned IPA** workflow (`.github/workflows/ios-unsigned-ipa.yml`) runs the same script on GitHub's macOS runners. A `v*` tag builds the tagged commit, checks that the IPA's version matches the tag, and attaches the files to that tag's release once the release exists. It can also be started by hand with a tag, to add the IPA to an existing release; the script then comes from the default branch and the app from the tag. When the tag is the newest `v<version>` tag, the workflow also copies the IPA to the `ios-unsigned-ipa` prerelease as `ScriptWidget-unsigned.ipa`, creating that release the first time with `--latest=false`; adding the IPA to an older release leaves it alone.
