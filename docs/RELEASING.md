# Releasing a new version

1. **Bump the version** in two files:
   - `project.godot`: `config/version` (iOS uses this one)
   - `export_presets.cfg`: Windows `file_version` and `product_version`; both Android presets' `version/name`, and `version/code` **+1**
2. **Test:** `--physics-test`, `--autoshot` and `--scores-test` (see *Testing* in the README), and `npm test` in `server/`.
3. **Build** Windows, Android (APK) and Android Play Store (AAB). See *Building* in the README.
4. **Commit and push** to `main`.
5. **Create a draft release** `vX.Y.Z` with notes and checksums, attach `DandyDrift.exe` and `DandyDrift.apk`, then **publish** it.
6. Publishing starts two GitHub Actions by itself:
   - **Email testers about a new release**: sends testers the APK link.
   - **iOS build**: builds and tests the iPhone version, then adds `DandyDrift-iOS.ipa` to the release (about 10-15 minutes later). If the simulator test fails, nothing is added; look at the run's screenshots, fix the problem and run it again with the release's tag.
7. **Upload the AAB** to Play Console.
