# RoastAlarm Custom Voices (Bundled + OTA)

RoastAlarm can ring with recorded voice-overs ("Get the hell up — your mates are planning
their lives!") instead of the synthesised siren. Voices come from two places:

1. **Bundled** — shipped inside the app binary. Available **offline the instant the app is
   installed**, no network required.
2. **OTA (over-the-air)** — listed in a remote catalog on your CDN. The app fetches the
   catalog **every time it opens** and **auto-downloads** any new/changed clips in the
   background. Once downloaded they're cached on disk and work offline too.

If a selected voice isn't present for any reason, the alarm **falls back to the synth siren**,
so it can never go silent.

> **Monetization:** custom voices are gated behind the **$3.99 Lifetime Unlock**. Free users can
> browse and **preview** voices (teaser), but setting one as an alarm opens the paywall. To change
> this, edit the `store.isUnlocked` guard in `EditAlarmView.selectVoice` (and the lock badge in
> `voiceStatus` / the banner in `VoiceLibraryView`).

---

## File format for your recordings

- **In-app playback** (the full-screen alarm, Nightstand): any `AVAudioPlayer` format —
  `.m4a`, `.mp3`, `.wav`, `.caf`. Length unlimited (it loops until the mission is solved).
- **Lock-screen notification sound** (when the phone is locked/backgrounded): iOS only plays
  sounds that are **≤ 30 seconds** and in `.wav`, `.caf`, or `.aiff`, placed in the app bundle
  or `Library/Sounds`. RoastAlarm copies eligible clips into `Library/Sounds` automatically.
  → **Keep each voice ≤ 30s** so it works as the lock-screen sound as well as in-app.

Record a punchy 3–15s line. `.caf` is Apple's recommended notification format:
```bash
# convert any recording to a notification-ready CAF
afconvert input.m4a drill_sergeant.caf -d ima4 -f caff -v
```

---

## 1) Adding a BUNDLED voice (ships with the app)

1. Drop the audio file into `Resources/Voices/` (e.g. `drill_sergeant.caf`).
2. Add an entry to `Resources/Voices/bundled_catalog.json`:
   ```json
   {
     "id": "drill_sergeant",
     "title": "Drill Sergeant",
     "subtitle": "Get the hell up, soldier!",
     "fileName": "drill_sergeant.caf",
     "durationSeconds": 6,
     "version": 1,
     "bundled": true
   }
   ```
3. `xcodegen generate` (CI does this) picks the file up automatically — everything under
   `Resources/` is bundled. Done: it's offline on first launch.

> The two files currently in `Resources/Voices/` (`drill_sergeant.wav`, `motivator.wav`) are
> **placeholder beeps**. Replace them with real recordings of the same `fileName`, or add your
> own and update the catalog.

---

## 2) Adding an OTA voice (no App Store update needed)

You host two things on an **HTTPS** CDN (S3+CloudFront, R2, Bunny, etc.):

**a) The catalog** at the URL in `Info.plist → SWVoiceCatalogURL`
(default `https://cdn.roastalarm.app/voices/v1/catalog.json` — change it in `project.yml`):
```json
{
  "version": 7,
  "clips": [
    {
      "id": "roast_mode",
      "title": "Roast Mode",
      "subtitle": "Your ex is up before you. Embarrassing.",
      "fileName": "roast_mode.caf",
      "remoteURL": "https://cdn.roastalarm.app/voices/files/roast_mode.caf",
      "sha256": "9f2c…",            // optional integrity check
      "bytes": 184320,              // optional
      "durationSeconds": 7,
      "version": 1
    }
  ]
}
```

**b) The audio files** at each `remoteURL`.

That's it. On the user's next app open:
- the app GETs the catalog,
- sees `roast_mode` is new,
- downloads it to `Application Support/Voices/` (and `Library/Sounds/` if ≤30s),
- verifies the optional `sha256`,
- and it appears in **Voice Packs** and the alarm sound picker, ready offline.

### Updating an existing OTA voice
Change the file and **bump its `version`** in the catalog. The app re-downloads clips whose
`version` increased. (Changing `sha256` alone is also fine — set a new file + new checksum.)

### Catalog rules
- `id` is permanent and unique. Don't reuse an `id` for different audio.
- A bundled `id` always wins over an OTA one with the same `id`.
- Omit `remoteURL` only for bundled clips.

---

## 3) User recordings (in-app recorder)

Unlocked users can record their own voice in **Voice Packs → Record your own voice**
(`RecordVoiceView` + `VoiceRecorder`). Recordings are captured as **16-bit LPCM `.caf`**,
capped at **30s**, so they play in-app *and* work as the lock-screen notification sound. They're
stored in `Application Support/UserVoices/`, listed in `user_catalog.json`, survive OTA
refreshes, and are deletable (hold the row in Voice Packs). No network involved — fully offline.
Requires `NSMicrophoneUsageDescription` (already in `project.yml`).

## Where things live on device
| What | Path | Offline |
|---|---|---|
| Bundled clips | app bundle | ✅ always |
| Bundled OTA catalog | `bundled_catalog.json` in bundle | ✅ |
| Downloaded clips | `Application Support/Voices/<fileName>` | ✅ after first download |
| Last OTA catalog | `Application Support/Voices/catalog.json` | ✅ |
| Notification-ready copies (≤30s) | `Library/Sounds/<fileName>` | ✅ |

## Code map
- `Sources/Models/VoiceClip.swift` — `VoiceClip`, `VoiceCatalog`.
- `Sources/Managers/VoiceLibrary.swift` — bundled seeding, OTA fetch/download, offline resolve,
  notification-sound install. `VoiceConfig.catalogURL` + `VoicePaths`.
- `Sources/Views/VoiceLibraryView.swift` — browse/preview/download UI + "check for new voices".
- Alarm sound picker lives in `EditAlarmView` (`toneSection`); playback in
  `AlarmAudioEngine.playAlarm(voiceURL:tone:)`; lock-screen sound in `AlarmScheduler`.
