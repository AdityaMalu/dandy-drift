# Releasing a new version

1. **Bump the version** in two files:
   - `project.godot`: `config/version` (iOS uses this one)
   - `export_presets.cfg`: Windows `file_version` and `product_version`; both Android presets' `version/name`, and `version/code` **+1**
2. **Test:** `--physics-test`, `--autoshot`, `--features-test` and `--scores-test` (see *Testing* in the README), and `npm test` in `server/`.
   - If `server/` changed, deploy it **before** publishing the release (see `server/README.md`), then run `node server/dev/live-check.mjs <address>`. Version 1.7 needs this: an older server ignores the difficulty and gives every run normal points.
3. **Build** Windows, Android (APK) and Android Play Store (AAB). See *Building* in the README.
   - Android uses the slim engine. Only after a Godot update, or if the game starts using something listed in `SCONS_FLAGS` in `.github/workflows/android-engine.yml`: push the change to the `engine` branch, wait for its emulator tests to pass, then download `android-templates` again, for both the APK template and `android/build` (from `android_source.zip`).
4. **Commit and push** to `main`.
5. **Create a draft release** `vX.Y.Z` with notes and checksums, attach `DandyDrift.exe` and `DandyDrift.apk`, then **publish** it.
6. Publishing starts these GitHub Actions. The web version runs on its own; the other two run one after the other:
   - **Web version**: builds the browser version, tests it in Chrome and puts it online. If a test fails, the old version stays online.
   - **iOS build**: builds and tests the iPhone version, then adds `DandyDrift-iOS.ipa` to the release (about 20-25 minutes later). If the simulator test fails, nothing is added; look at the run's screenshots, fix the problem and run it again with the release's tag.
   - **Email testers about a new release**: once the iOS build has finished, sends testers the Android and iPhone links. If the iOS build failed, the email has only the Android link.
7. **Upload the AAB** to Play Console.
