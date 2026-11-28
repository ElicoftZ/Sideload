# Sideload

Feather / AltStore source for **Lyra**, a liquid-glass music player for iOS 18+.

## Add to Feather

1. Open Feather → **Sources** → **+**.
2. Paste this source URL:

```
https://raw.githubusercontent.com/ElicoftZ/Sideload/main/app-repo.json
```

3. Tap **Save**. Lyra then appears in Sources and can be installed without visiting GitHub. The URL must return the raw JSON file — do not paste the `github.com/.../blob/...` page.

## Publishing an IPA

`app-repo.json` is a Feather-compatible (AltStore Classic) repository manifest. To publish a build:

1. In the Lyra project, use **Run → Share → Build for Device** (or tap the project's install-link action) to produce a signed `.ipa`.
2. Upload the `.ipa` as an asset on a GitHub Release in this repository (for example tag `v1.0.0`).
3. Add the app entry to `apps` in `app-repo.json`, pointing `downloadURL` at that asset:

```json
{
  "name": "Lyra",
  "bundleIdentifier": "com.organizationName.Lyra",
  "developerName": "Sideload",
  "iconURL": "https://raw.githubusercontent.com/ElicoftZ/Sideload/main/icon.png",
  "subtitle": "Music player with letter-by-letter lyrics",
  "versions": [
    {
      "version": "1.0",
      "buildVersion": "1",
      "date": "2026-07-05T02:11:53Z",
      "size": 12345678,
      "downloadURL": "https://github.com/ElicoftZ/Sideload/releases/download/v1.0.0/Lyra.ipa"
    }
  ],
  "appPermissions": {}
}
```

`versions[0]` is treated as the latest release. `iconURL` is required, so add an `icon.png` to the repository before adding the app entry. The `bundleIdentifier` must match the IPA exactly. Commit and push the updated JSON — Feather picks up the change the next time sources refresh.

## Repository layout

- `app-repo.json` — the Feather source manifest.
- `README.md` — this file.
