# Sideload

Feather / AltStore source for **Lyra**, a liquid-glass music player with letter-by-letter lyrics, Music Haptics and floating music videos.

## Add to Feather

1. Open Feather → **Sources** → **+**.
2. Paste this source URL:

```
https://raw.githubusercontent.com/ElicoftZ/Sideload/main/app-repo.json
```

3. Tap **Save**. The source will show Lyra, but there is no installable version until a signed IPA is published — see below. The URL must return the raw JSON file — do not paste a `github.com/.../blob/...` page.

You can also open this link on your iPhone:

```
feather://source/https://raw.githubusercontent.com/ElicoftZ/Sideload/main/app-repo.json
```

Installable releases: <https://github.com/ElicoftZ/Sideload/releases>.

No version is listed in `app-repo.json` yet. A version entry is added only by the release script, after a real signed `Lyra.ipa` exists. Feather shows 0 KB / cannot install while the manifest has a `size: 0` placeholder — if you see that, the release is not built yet.

## Versioning and updates

Every release has a version. Feather reads the newest entry from the `versions` array in `app-repo.json`; the first entry is the one offered as the update.

When you ship an update:

1. Bump both `CFBundleShortVersionString` and `CFBundleVersion` in Lyra's `Info.plist`, commit and push that change.
2. Run `bash scripts/release.sh`. It uses those values for the version and build number, creates a GitHub Release tagged `v<version>` with the signed `Lyra.ipa`, and prepends a new entry to `versions` with the date, size and download URL. It refuses to run if that tag already exists — never reuse a version.
3. Tell users to pull to refresh in Feather → Sources. Feather compares the version in the source with the installed one and offers Update.

`versions[0]` must always be the newest release; older entries stay in the array so Feather can show the version history. The top-level `version`, `versionDate`, `size` and `downloadURL` mirror `versions[0]` for older Feather builds. Do not edit a published version's entry — add a new version instead.

## Publishing a build

Run `scripts/release.sh` on a macOS host with Xcode installed and the Lyra source checked out. By default it looks for Lyra beside this repository; set `LYRA_SOURCE_DIR` to override that.

| Variable | Meaning |
| --- | --- |
| `SIGNING_CERTIFICATE_BASE64` | Base64-encoded development certificate (`.p12`) |
| `SIGNING_CERTIFICATE_PASSWORD` | Password for the `.p12` |
| `PROVISIONING_PROFILE_BASE64` | Base64-encoded development provisioning profile (`.mobileprovision`) |
| `TEAM_ID` | Apple Developer team ID |
| `GITHUB_TOKEN` | GitHub token with repository access, used by `gh` |
| `KEYCHAIN_PASSWORD` | Optional password for the temporary signing keychain |

The profile must be a development profile for bundle ID `com.organizationName.Lyra` that includes the target device, and it must match the certificate's team.

Example:

```bash
export SIGNING_CERTIFICATE_BASE64="$(base64 < cert.p12 | tr -d '\n')"
export SIGNING_CERTIFICATE_PASSWORD='...'
export PROVISIONING_PROFILE_BASE64="$(base64 < profile.mobileprovision | tr -d '\n')"
export TEAM_ID='...'
export GITHUB_TOKEN='...'
bash scripts/release.sh
```

The script archives and signs Lyra, exports `Lyra.ipa`, publishes a GitHub Release tagged `v<version>` with that IPA attached, then updates `app-repo.json` on `main` with the new version, date, size and download URL. Version and build number come from Lyra's `Info.plist`; pass a version argument to override the marketing version.

This repository is public so Feather can fetch the manifest without signing in.

## Repository layout

- `app-repo.json` — the Feather source manifest.
- `icon.png` — the source/app icon served by the raw URL above.
- `scripts/release.sh` — build, sign and release script.
- `README.md` — this file.
