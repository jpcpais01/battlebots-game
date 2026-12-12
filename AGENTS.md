# BattleBots Android delivery

The owner wants every finished Android update on GitHub by default. Unless the current request explicitly calls for local-only work, include publication and verification in the release task. Keep intermediate exports, development tests, signing keys and credentials private.

1. Increase the version code and name in both `export_presets.cfg` and `tools/ar/build.gradle`. Verify the final signed AR-enabled APK, package ID, certificate continuity and version against the previous release. Run the relevant tests with disposable profiles.
2. Publish the matching source to `main` and tag it `vX.Y.Z`. Fast-forward the separate `android` branch with the signed file named `BattleBots.apk`. Preserve existing history and keep binaries off `main`.
3. Publish a GitHub Release marked latest. Include a direct link using `https://raw.githubusercontent.com/jpcpais01/battlebots-game/<full-android-commit-sha>/BattleBots.apk` and the lowercase APK SHA-256 in the release body. The Attach signed Android APK workflow verifies these and adds `BattleBots.apk` to Assets. It can also run manually against the latest release.
4. Verify the GitHub download against the signed APK and confirm the release is latest. Give the owner the direct APK and release links. Report any publishing failure clearly.
