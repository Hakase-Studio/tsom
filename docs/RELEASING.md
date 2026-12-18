# Releasing

## The signing key

GitHub, IzzyOnDroid and Obtainium installs are signed with one key. Every update must use it: lose it and people have to uninstall Tsom, and lose their log, to update.

- `tsom-release.jks`, kept outside the repo. Its password is in `android/key.properties`, which git ignores. Back both up in the password manager, and copy them to any computer that builds releases.
- Certificate SHA-256: `3C:EE:74:7C:96:B4:56:06:9F:B5:AC:55:F6:6B:89:21:58:A4:1E:F1:C8:48:D1:0F:2D:18:F5:5E:97:83:7D:73`

F-Droid builds from source and signs with its own key, so an F-Droid install and a GitHub install can't update each other.

## A new version

1. Raise `version` in `pubspec.yaml`, both parts: `1.0.1+2`.
2. Write `fastlane/metadata/android/en-US/changelogs/<versionCode>.txt` (`2.txt`): a few plain lines.
3. Build. The flag gives the split APKs the same version code as the universal one, so stores and GitHub installs update each other:

   ```bash
   flutter build apk --release
   flutter build apk --release --split-per-abi --android-project-arg=force-version-code-ignoring-abi=true
   ```

4. Install the release APK on a phone or emulator, start a fast and check a notification arrives. Release builds shrink code and resources, which debug builds don't.
5. Tag and publish. Name the APKs `tsom-<version>.apk` and `tsom-<version>-<abi>.apk`:

   ```bash
   git tag -s v1.0.1 -m "Tsom 1.0.1"
   git push origin v1.0.1
   gh release create v1.0.1 tsom-1.0.1*.apk --title "Tsom 1.0.1" --notes-file fastlane/metadata/android/en-US/changelogs/2.txt
   ```

IzzyOnDroid and Obtainium pick up the GitHub release by themselves. F-Droid sees the new tag, rebuilds and publishes it, usually within a few days.

## Stores

### IzzyOnDroid

Open an issue at https://gitlab.com/IzzyOnDroid/repo/-/issues with the "App inclusion request" template:

> **Tsom**, a fasting timer for Android with biblical fast goals, a log and body estimates.
> Source: https://github.com/Hakase-Studio/tsom (GPL-3.0-only)
> APK: GitHub releases, `tsom-<version>.apk` (universal, signed). Fastlane metadata is in the repo.
> No internet permission, no trackers, no proprietary libraries.

### F-Droid

Fork https://gitlab.com/fdroid/fdroiddata, add `metadata/hakase.studio.tsom.yml` with the recipe below, and open a merge request. Their CI builds it; reviewers may ask for changes.

```yaml
Categories:
  - Diet
  - Health Manager
  - Timer
License: GPL-3.0-only
AuthorName: Hakase Studio
WebSite: https://hakase.studio
SourceCode: https://github.com/Hakase-Studio/tsom
IssueTracker: https://github.com/Hakase-Studio/tsom/issues
Changelog: https://github.com/Hakase-Studio/tsom/releases

AutoName: Tsom

RepoType: git
Repo: https://github.com/Hakase-Studio/tsom.git

Builds:
  - versionName: 1.0.1
    versionCode: 2
    commit: 9759b85b878206e35f15fb777d5b7a54c248c65c
    output: build/app/outputs/flutter-apk/app-release.apk
    srclibs:
      - flutter@3.50.3
    prebuild:
      - export PUB_CACHE=$(pwd)/.pub-cache
      - $$flutter$$/bin/flutter config --no-analytics
      - $$flutter$$/bin/flutter pub get --enforce-lockfile
    scandelete:
      - .pub-cache
    build:
      - export PUB_CACHE=$(pwd)/.pub-cache
      - $$flutter$$/bin/flutter build apk --release

AutoUpdateMode: Version
UpdateCheckMode: Tags ^v[0-9.]+$
UpdateCheckData: pubspec.yaml|version:\s.+\+(\d+)|.|version:\s(.+)\+
CurrentVersion: 1.0.1
CurrentVersionCode: 2
```

The recipe starts at the newest release; after that F-Droid adds each new tag to `Builds` by itself. `srclibs` names the Flutter version the tag builds with. Raise it there when the app moves to a newer Flutter.

### Obtainium

Nothing to submit: people add `https://github.com/Hakase-Studio/tsom` and it follows the releases.
