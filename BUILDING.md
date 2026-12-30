# Building Juno GPS

## Required host

A Mac with Xcode 15 or later and an installed iOS SDK 17.0 or later is required. A Linux Swift compiler cannot produce an iOS application bundle because it does not include Apple's iOS SDK, asset catalog compiler, linker, or signing tools.

## Unsigned device build and IPA

From Terminal on macOS:

```bash
cd /path/to/JunoGPS
./build-unsigned-ipa.sh
```

The script builds the `JunoGPS` Release scheme for `generic/platform=iOS` (device architecture), disables code signing explicitly, and packages the compiled `.app` under `Payload/` in `build-output/JunoGPS.ipa`. It verifies the archive structure and checks the bundle ID/version/build number in the compiled app. Full output is written to `build-output/JunoGPS-build.log`.

The unsigned IPA is a packaging artifact only; it is not directly installable on ordinary iOS devices. For installation or distribution, configure a valid Apple Developer Team, signing certificate, and matching provisioning profile in Xcode, then build/archive with signing enabled and export using an appropriate `ExportOptions.plist`.

## Required service configuration

- Set the public Discord application/client ID in `JunoGPS/Services/DiscordAuthService.swift` and register `junogps://oauth/discord` in the Discord developer portal.
- Create the StoreKit subscription product `com.juno.gps.pro.monthly` in App Store Connect before expecting live purchases to succeed.
- Configure the assistant backend endpoint separately. Do not embed provider secrets, Discord client secrets, or bot tokens in the app.

## Without a Mac: GitHub Actions

1. Create a GitHub repository and upload `JunoGPS-Fixed.zip` to its root, without unpacking it.
2. Add a file named `.github/workflows/build-ipa.yml` with the contents of the supplied `build-ipa.yml`.
3. Optional, needed to get past the login screen: under Settings > Secrets and variables > Actions > Variables, add `DISCORD_CLIENT_ID`.
4. Open Actions > Build JunoGPS IPA > Run workflow.
5. Download the `JunoGPS-ipa` artifact. It is a zip that contains `JunoGPS.ipa`.
