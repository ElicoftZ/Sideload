# Sideload

Feather / AltStore source for **Lyra**, a liquid-glass music player with letter-by-letter lyrics, Music Haptics and floating music videos.

## Add to Feather

1. Open Feather → **Sources** → **+**.
2. Paste this source URL:

```
https://raw.githubusercontent.com/ElicoftZ/Sideload/main/app-repo.json
```

3. Tap **Save**. Lyra appears with its current version, size and a **Get** button. The URL must return the raw JSON file — do not paste a `github.com/.../blob/...` page.

You can also open this link on your iPhone:

```
feather://source/https://raw.githubusercontent.com/ElicoftZ/Sideload/main/app-repo.json
```

Installable releases: <https://github.com/ElicoftZ/Sideload/releases>.

## If Feather shows Lyra with no version and Get does nothing

Feather draws the app page from the manifest it downloaded, and its **Get** button is a no-op when the app it parsed has no version:

```swift
Button { if let url = app.currentDownloadUrl { downloadManager.startDownload(...) } }
```

An app page with **no Version, no Size and no Updated row** is a stale copy of `app-repo.json`, not a broken build. Two causes, in order of likelihood:

1. **The source was already added.** Feather ignores a new source whose `identifier` (`dev.elicoftz.sideload`) already exists — it returns silently, so pasting the URL again does nothing at all. Long-press the Sideload source and delete it first, then add it back.
2. **A cached copy.** GitHub serves `app-repo.json` with `cache-control: max-age=300`, and Feather fetches through `URLSession.shared` with the default cache policy, so a copy fetched minutes ago can still be served from cache.

To force a completely uncached download, add the source with a cache-busting query string instead:

```
https://raw.githubusercontent.com/ElicoftZ/Sideload/main/app-repo.json?v=2
```

It returns the same file, but as a different cache key, so nothing on the device or the CDN can answer with an old copy. Bumping the number (`?v=3`, `?v=4`) forces a fresh fetch again if ever needed.

## If importing songs does nothing

In Lyra 1.0.5 and later, Library → **Add music** offers three choices. The Files and folder choices use an explicit document-picker selection callback and keep the picker open while the selected item is copied. If a folder contains no playable files, the Import alert says so instead of silently doing nothing.

- **Choose an audio file** accepts MP3 and other audio (including files whose provider labels them generic data), and copies the selected song into Lyra's own Music folder. Invalid files are reported, not added.
- **Import a folder** walks its subfolders and copies playable audio files. Other files are ignored; failures are listed in the Import alert.
- **Choose from Music library** asks for media-library permission and accepts songs by their persistent library ID. Protected or cloud tracks play through Apple's system Music player rather than opening their library URL as a file; an Apple Music subscription is still required for subscription tracks. If permission was denied, re-enable Lyra under **Settings → Privacy & Security → Media & Apple Music**.

Music-library playback belongs to the system Music player, so Lyra cannot apply its audio-level effects or sleep-timer fade to those tracks (the timer still pauses them).

Check **Settings → About → Version** in the app to confirm which build is installed; it shows the version and build number this source published.

## Signing on your phone

Your certificate does not have to go anywhere. Feather keeps a certificate store on the device: import the `.p12` and its `.mobileprovision` into Feather once (**Settings → Certificates**), pick it as the signing certificate, and Feather signs the IPA it downloads from this source during install. Nothing is uploaded, and nothing signed has to be prepared in advance — the release only has to contain an unsigned IPA.

That is what the manifest points at when a release says “Unsigned build; Feather signs it on your device”. The `.p12` is also what Feather uses to re-sign on every update, so the same certificate keeps working across versions.

A certificate on its own is not enough. Feather signs with a certificate **and** a provisioning profile, so both have to be imported under **Settings → Certificates**, and they have to agree:

- the profile must be for bundle ID `com.elicoftz.lyra`,
- it must list the UDID of the iPhone being installed to (an ad hoc profile, or a development one),
- and it must belong to the same team as the certificate.

An Apple Distribution certificate without a matching profile cannot sign anything for Feather, because a distribution profile only covers the devices registered in it. If a download finishes and signing then fails, that pairing is what to check.

Never paste a certificate, its password, or a provisioning profile into a chat, an issue, or this repository. Files here are public, and anyone holding the `.p12` can sign with your certificate.

## Versioning and updates

Every release has a version. Feather reads the newest entry from the `versions` array in `app-repo.json`; the first entry is the one offered as the update.

**Rule: every change bumps the patch version by 0.0.1.** A change never ships under a version Feather has already seen — 1.0.0 → 1.0.1 → 1.0.2, and so on, with the build number going up by one each time. `scripts/bump-version.sh` does both in a single step:

```bash
bash scripts/bump-version.sh
# Lyra 1.0.1 (build 2) -> 1.0.2 (build 3)
```

The release prepared by this change is **1.0.5 (build 6)**.

When you ship an update:

1. Run `bash scripts/bump-version.sh`, then commit and push that change so `CFBundleShortVersionString` and `CFBundleVersion` in Lyra's `Info.plist` both move forward.
2. Run `bash scripts/release.sh` (signed) or `bash scripts/release.sh --unsigned` (signed later by Feather). It uses those values for the version and build number, creates a GitHub Release tagged `v<version>` with `Lyra.ipa`, and prepends a new entry to `versions` with the date, size and download URL. It refuses to run if that tag already exists — never reuse a version.
3. Pull to refresh in Feather → **Sources**. Feather compares the version in the source with the installed one and offers Update.

`versions[0]` must always be the newest release; older entries stay in the array so Feather can show the version history. The top-level `version`, `versionDate`, `size` and `downloadURL` mirror `versions[0]` for older Feather builds. Do not edit a published version's entry — add a new version instead.

## Publishing a build

Run `scripts/release.sh` on a macOS host with Xcode installed and the Lyra source checked out. By default it looks for Lyra beside this repository (the FreeMilk project folder); set `LYRA_SOURCE_DIR` to override that.

### Unsigned (recommended when signing on the phone)

```bash
bash scripts/release.sh --unsigned
```

This archives Lyra with code signing disabled, packs `Payload/Lyra.app` into `Lyra.ipa`, publishes the GitHub Release and writes the real size and URL into `app-repo.json`. No certificate or profile is needed. Feather signs the download with the certificate stored in the app.

### Signed on the Mac

| Variable | Meaning |
| --- | --- |
| `SIGNING_CERTIFICATE_BASE64` | Base64-encoded certificate (`.p12`) |
| `SIGNING_CERTIFICATE_PASSWORD` | Password for the `.p12` |
| `PROVISIONING_PROFILE_BASE64` | Base64-encoded provisioning profile (`.mobileprovision`) |
| `TEAM_ID` | Apple Developer team ID |
| `GITHUB_TOKEN` | GitHub token with repository access, used by `gh` |
| `KEYCHAIN_PASSWORD` | Optional password for the temporary signing keychain |

The profile must be for bundle ID `com.elicoftz.lyra`, include the target device, and match the certificate's team.

```bash
export SIGNING_CERTIFICATE_BASE64="$(base64 < cert.p12 | tr -d '\n')"
export SIGNING_CERTIFICATE_PASSWORD='...'
export PROVISIONING_PROFILE_BASE64="$(base64 < profile.mobileprovision | tr -d '\n')"
export TEAM_ID='...'
export GITHUB_TOKEN='...'
bash scripts/release.sh
```

Both modes read the version and build number from Lyra's `Info.plist`; pass a version argument to override the marketing version.

### Without a Mac

The build itself needs Xcode, which only runs on a Mac. This repository builds it for you: [`.github/workflows/build-ipa.yml`](.github/workflows/build-ipa.yml) runs on a macOS runner, clones the public Lyra source, runs `scripts/release.sh --unsigned`, publishes `Lyra.ipa` as a release here, and writes the version, size and URL into `app-repo.json`.

Start a build by editing [`build-trigger.json`](build-trigger.json) (any change, then commit and push), or from the **Actions** tab with **Run workflow**. Each run uses whatever is on `main` in the Lyra repository, so bump the version there first when you want Feather to show a new one.

This repository is public so Feather can fetch the manifest and the IPA without signing in.

## Repository layout

- `app-repo.json` — the Feather source manifest.
- `icon.png` — the source/app icon served by the raw URL above.
- `scripts/release.sh` — build, sign (or leave unsigned) and release script.
- `scripts/bump-version.sh` — moves the version forward by 0.0.1 before a release.
- `.github/workflows/build-ipa.yml` — the macOS build that publishes the IPA.
- `build-trigger.json` — edit it to start a build.
- `README.md` — this file.
