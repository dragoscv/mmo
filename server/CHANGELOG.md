# Changelog — MixAI Server

All notable changes to MixAI Server (Electron desktop app + local Express server; technical name `mmo-server`, called "MixAI Companion" up to 3.15) are recorded here. The web app (`/app`), the browser extension (`/apps/extension`) and the native shells (`/apps/native`) each have their own changelogs / release notes.

## 3.17.2 — dependency advisories (2026-12-31 sweep)

- Cleared this round of advisories with manifest-only changes: the dev **vite** pin moves above the 8.3.6 dev-server RCE (critical), and the **ws** 7/8, **js-yaml** 4, **fast-uri** 3 and **http-cache-semantics** floors move above their 2026-12 fixes (HIGH); the **tar** floor rises to 8.2.1.
- Second pass (same sweep): `semver`, `qs`, `axios`, `music-metadata` and `vitest` floors also raised above their 2026-12 moderate advisories; `minimatch` 9/10 advisories only have an 11.x fix and are left for a deliberate major bump (both lockfiles); `basic-toml` in `crates/` is an informational "unmaintained" advisory with no fixed version.
- Both install paths are covered: the pnpm overrides in `pnpm-workspace.yaml` and the npm overrides in `package.json` (the release job reinstalls with npm for the flat electron-builder tree), with the lockfiles regenerated for each.
- No source changes.

## 3.17.1 — Docker image context and Pi deploy

- `server/.dockerignore` keeps node_modules, build output, native targets, Python venvs, logs and `.env*` out of the image build context.
- Raspberry Pi deployment: `infra/pi/compose.mmo.yaml` and `scripts/deploy-mmo-server-pi.ps1` (image built locally, shipped as a tar).

## 3.17.0 — the server as the hub for Decks crates and cue points (WP19-28, phase 1)

First half of the crate / cue sync (`docs/decks/crate-sync-design.md`): the MMO Server can now hold DJ cue
points and hand-published beat grids, identify a track by content, and serve a change feed a Decks app can
follow. No app reads it yet — the Decks desktop (phase 2) and the Compose / Swift apps (phase 4) come next.

- **Quick content hash.** Every track gets a `quick_hash` — the first 16 bytes of a SHA-256 over the file size
	plus the first 256 KiB and, when the file is larger than 512 KiB, the last 256 KiB. It is the same value the
	Decks apps store as `file_hash`, so the same file on a phone and on the server match. Computed at scan and at
	ingest (two short reads, no decode), and `POST /library/quick-hash/backfill` fills the tracks that were
	already in the library. Measured on this machine over 17 214 tracks (318 GB, all files present on an external
	volume): 450 s, 26 ms per track, no failures; a second pass scans nothing.
- **Cue points and beat grids on the server.** New tables `track_cues` (one row per cue; a loop is ONE row with
	start and end, in whole milliseconds) and `track_grids` (one hand-edited grid per track). Both carry a
	revision, the device clock of the last change and the device that made it.
- **Favourites can be set, not only toggled.** `PUT /library/tracks/{id}/favorite` takes the wanted value, so a
	retried request cannot flip the flag back. A call that changes nothing bumps no revision.
- **A change feed** (`GET /library/changes?since=<rev>`, `POST /library/changes`). Per user, one revision grows
	with every synced write; a deleted row leaves a tombstone, kept 180 days — a cursor older than the kept
	tombstones answers `reset: true` with the full state. Conflicts resolve per row by last-write-wins on the
	device clock, with the device id as the tie-break; two cues claiming one hot slot keep both (the loser becomes
	a memory cue labelled with its slot), a deleted crate goes to a 30-day trash, and crate entries carry their own
	id and order key so an add on one device and a reorder on another both survive.
- **Crate entries are reported.** Adding, removing or reordering tracks in a crate now writes a per-entry change
	with a revision instead of "the whole list wins". Playlists keep their old behaviour.
- **The hub tells open clients to pull at once** (`{"type":"library:changed","rev":…}` over the existing `/ws`).
	Without the socket a client polls.
- **The cue relay to the cloud is wired**, and the cloud `cuepoints` table gained an end column so a loop is one
	row there too. The production migration (`apps/web/drizzle/0032_cuepoints_end_ms.sql`) was run on 2026-11-15
	with the owner's go-ahead: backed up first (schema, indexes, constraints and the data — the table was empty),
	then the column added and the migration recorded in `_manual_migrations`, all in one transaction. Nothing was
	pending afterwards.
- **Fixed on the way:** the quick-hash backfill's SQL used a numbered parameter twice, which better-sqlite3
	refuses; the backfill now binds named parameters. Found by running it against a real 17 000-track library.
- New routes are in `openapi.yaml` (`openapi:check` and `openapi:lint` clean) with the Kotlin / Swift models and
	the TypeScript SDK types regenerated.

## 3.16.0 — MixAI Server name, new brand icons and tray icon (WP22-10)

- **Name:** the app is called **MixAI Server** everywhere you see it: window and macOS title bar, tray tooltip, tray
	menu ("Open MixAI in Browser"), error dialogs, the sign-in screen (RO + EN), the debug snapshot header, installer,
	Start menu / desktop shortcut, Add or Remove Programs, the Linux desktop entry and `MixAI Server.app` on macOS.
	On the network the server announces itself as "MixAI Server (<host name>)"; the service type
	`_mmo-companion._tcp` is unchanged, so every app finds it as before.
- **Icons:** new MixAI Server app icon. The tray now has its own drawings instead of a shrunk app icon: a 16 / 32 px
	tile on Windows and Linux, and a template image on macOS that follows the light or dark menu bar.
- **Splash and header:** the window opens with the MixAI Server mark in its loading motion; the header and the sign-in
	card use the same mark (`BrandLockup` / `BrandMark` from `@mmo/ui`) in place of hand-typed text and a stock glyph.
	With reduced motion (system setting or the app's own switch) the start screen now fades out in 200 ms without
	the zoom; before, it cut to the first screen with no transition. The status line ("Se pornește…") is 14 px.
- **Download files** carry the new name: `MixAI-Server-Setup-<version>.exe` and `MixAI-Server-<version>-<arch>.*`
	(were `MixAI-Companion-…`). The download page and the winget script find installers by type, not by name.
- **Unchanged on purpose:** data folder (`mixai-companion`), app id (`ro.mixai.companion`), port, API and the Windows
	program file (`MixAI Companion.exe`), so an update keeps your library, pairing, firewall permission and pinned
	shortcuts.
- **Windows, start at login:** the start-up entry of earlier versions (`electron.app.MixAI Companion`) is removed at
	the first start and replaced by the entry of this version, so the "Start at login" switch keeps working in both
	directions.
- A scan interrupted by a restart now reads "server restarted before scan finished".
- Removed `scripts/generate-icons.mjs`, `generate-icon.js`, `generate-icon.ps1`: every icon under `assets/` is
	generated by `node brand/scripts/build.mjs` (old files archived under `brand/archive/2026-11-12/`).
- No API change; `openapi.yaml` `info.version` follows the package version.
- **Release process:** a push to `main` no longer publishes a release. Releases start from a `companion-v<version>`
	tag or a manual workflow run, so nothing reaches auto-update without a deliberate step.

## 3.15.0 — Age limits hold in search and in the library (WP17-102)

- **Fix:** a profile with an age limit could get titles above it in `GET /media/search`, in Home rows and in a title's
	recommendations. TMDB list results carry no certification, so the age of a title was unknown until someone opened
	it, and an unknown age passed for anything tagged Animation. The server now looks up the age of unseen results
	before answering a restricted profile (`media/age-lookup.ts`: 8 lookups at a time, a request waits at most 6 s,
	details cached 30 days); a title whose age is still unknown is left out. TMDB calls now time out after 15 s.
- **Changed:** an unrated title (no certification in any country) reaches a restricted profile only when it has the
	Family or Kids genre. Animation alone no longer qualifies.
- `GET /media/library?profile=`: a profile with an age limit gets only the files of titles it may watch (no unmatched
	files) and always the full filtered index. Without `profile` the profile of a valid `x-profile-token` is used;
	without either the whole index is returned, as before, for clients older than this release.
- `GET /media/title/tv/{id}/season/{n}` answers 403 `age_restricted` for a restricted profile when the show's rating
	cannot be checked.
- `profile` is now documented on `/media/search` and `/media/library` in `openapi.yaml`; Kotlin/Swift models and SDK
	types regenerated (SDK 0.12.0).

## 3.14.4 — pnpm 12 (WP20-01)

- pnpm 12.18.0: settings moved from `.npmrc` / `package.json#pnpm` (no longer read by pnpm 11+) to `server/pnpm-workspace.yaml` — `nodeLinker: hoisted` (electron-builder), `overrides`, `allowBuilds` (audify, better-sqlite3, electron, electron-winstaller, ffmpeg-static; register-scheme denied), `minimumReleaseAge: 1440`.
- Dockerfile corepack pin `PNPM_VERSION=12.18.0`, copies `pnpm-workspace.yaml` instead of `.npmrc`; CI/companion-release install without `--ignore-workspace` (it would skip that file).

## 3.14.3 — Linux CI fix

- `showHintFor` resolves Windows library paths (`D:\TV\…`) with `path.win32` on every OS; server-ci on Linux used posix `path.relative` and returned `null` (pre-existing failure since 3.9.0).

## 3.14.2 — TypeScript 7 (WP20-02)

- `tsc` is TypeScript 7.0.2 (`@typescript/native: npm:typescript@^7`); `typescript` stays the 6.0 API package (`npm:@typescript/typescript6`) for openapi-typescript.
- `tsconfig.json` `moduleResolution: bundler` (TS 7 removed `node10`), still `module: commonjs` so `dist/` is unchanged; renderer tsconfig drops `baseUrl`.
- Verified: tsc + ui typecheck 0 errors, vitest 319/319, openapi check + regen (only the version header moves).

## 3.14.1 — Node 24 (WP20-01)

- Runtime moves to Node 24: Docker `NODE_IMAGE=node:24-bookworm-slim`, server-ci on 24. better-sqlite3 13 is N-API, no rebuild; vitest 319/319 and the headless `/health` smoke pass on Node 24.21.0.
- `metrics.test.ts` timeout 20 s: the Windows drive probe (`Get-Volume`, ~5 s) raced vitest's 5 s default.
- server-ci installs `packages/ui` before the renderer typecheck (red since 2026-11-05: `Cannot find module '@base-ui/react/...'`).

## 3.14.0 — Compatible tracks for MixAI Key & BPM (WP18-24)

- `GET /media/music/compatible?key=&bpm=&limit=`: library tracks that mix from a detected key and/or tempo, best
	first, with a 0..1 `score` — the same Camelot + BPM scorer as automix (`harmonic.ts`, key 70 % + BPM 30 %, ±6 %
	with half/double tempo). `key` accepts Camelot (`8A`), Open Key (`1m`) or musical names (`A minor`); 400 when
	neither key nor bpm is usable. OpenAPI, Kotlin/Swift models and SDK types regenerated (SDK 0.11.0).

## 3.13.2 — Pinned analyzer dependencies (WP20-07)

- `python/requirements-analyzer.txt` pins exact versions (librosa 1.0.0, numpy 2.5.4, beat-this 1.1.0, audio-separator
	0.48.0, …) and `requirements-analyzer.lock.txt` (uv, Python 3.12, 89 packages incl. torch 2.15.0) makes installs
	reproducible. `native/rbexport` moves to Rust edition 2024 (rust-version 1.90). No runtime behaviour change.

## 3.13.1 — Folder cover art

- `getCoverArt` falls back to folder art beside the track (`cover`, `folder`, `front`, `album` × `.jpg/.jpeg/.png/.webp`,
  capitalised names too, max 15 MB) when no track carries an embedded picture. Albums ripped with a `cover.jpg`
  (the demo server's Elephants Dream, most CD rips) had no cover on any client.

## 3.13.0 — Automix data: BPM, key, beat grid, harmonic order (WP17-44)

- `TrackCard` carries `bpm` (tag, Deezer or analyzer), `bpmConfidence`, `keyCamelot` and `firstBeatSec` (first
	downbeat; present only when a beat grid was measured). Playlist track cards now also carry loudness (the
	playlist query had its own column list).
- `GET /media/music/beatgrid/{trackId}` → beats, downbeats and structure segments (404 until analysed).
- `POST /media/music/reorder {trackIds, start}` and `GET /media/music/radio?order=harmonic` order tracks by Camelot
	key + BPM (port of the DJ app's scorer, `media/harmonic.ts`).
- Scans read the file's key tag ("Am", "8A", Open Key "1m") into `key_camelot` / `key_musical`.
- New setting `autoAnalyzeOnScan` (default on; off on ARM Linux / Raspberry Pi): newly ingested tracks get DSP analysis
	in the background. Analyzer workers run at below-normal OS priority.
- Downbeats come from Beat This! (CPJKU, MIT code and weights) when installed — the analyzer setup installs it after
	the stems engine — else every 4th beat as before.

## 3.12.0 — Music output switching: Cast / DLNA / MixAI TVs (WP17-41h)

- Subsonic `stream` honours `format`: `mp3` (256k), `opus` (160k Ogg), `aac` (256k ADTS) and `flac` transcode
	through ffmpeg (from `timeOffset`, default 0), so Cast/DLNA renderers that cannot decode the file get a codec
	they can. `raw`, absent or the file's own suffix still sends the file with ranges; without ffmpeg the file is
	sent as is. Both paths send `X-Content-Duration` when the duration is known (DLNA renderers show a seek bar).
- `GET /media/music/tracks?ids=tr_1,tr_2,…` (max 500) returns those tracks in the requested order, unknown ids
	skipped — clients hydrate a queue handed over from another device in one call.
- Hub `HubMedia` gains optional `trackId`, `artist`, `album`, `coverUrlPath` so a TV playing music reports it in
	`state`; `/hub/command` documents `play {trackIds[], index, positionSec, shuffle, repeat}` for TVs with the
	`music` cap. OpenAPI, Kotlin `Models.kt`, Swift `Models.swift` and the TS SDK (0.9.0) regenerated.

## 3.11.0 — Track loudness on music cards (WP17-41e)

- `TrackCard` gains optional `loudnessLufs` (EBU R128 integrated) and `truePeakDbfs` from the analyzer, so players
        can normalise volume without reading tags. Absent until a track is analysed. OpenAPI, Kotlin `Models.kt`, Swift
        `Models.swift` and the TS SDK types regenerated.

## 3.10.1 — Desktop installers build again

- Release packaging pins `node-abi` ≥ 4.40 through npm `overrides` (the packaging step reinstalls with npm, whose lock
	still resolved node-abi 4.29, which does not know Electron 44.10 → "Could not detect abi"). `package-lock.json`
	regenerated (it was also stale on Electron 34).

## 3.10.0 — Music radio, songs list, playlists list, lyrics on demand (WP17-40)

- `GET /media/music/radio?seed=tr_|al_|ar_&size=`: the seed track first, then the seed artist and up to 12
	genre-similar artists interleaved (most played first per artist), no duplicates, hidden tracks excluded.
- `GET /media/music/tracks` (songs A–Z, paged) and `GET /media/music/playlists` (all playlists) for the Library tabs.
- `GET /media/music/lyrics/:trackId` asks LRCLIB once when a track has no stored or sidecar lyrics; hits are saved to
	the track (later calls answer `embedded`), misses are remembered for 24 h. Before, lyrics existed only after the
	analyzer had reached the track.
- SDK 0.8.0, Models.kt and Models.swift regenerated.

## 3.9.6 — Trailers for non-English UI languages

- TMDB title details now ask for `include_video_language=<ui>,en,null`. Without it TMDB returns only videos in
	the UI language, so with `ro-RO` almost every title had `videos: []` and no client could show a trailer
	(checked against TMDB: Gumball tv/37606 0 → 2 videos, 1 trailer). Cached titles pick it up at their next refresh.

## 3.9.5 — Audio-only files play instead of HTTP 500

- `/video/stream/:fileId` on an audio-only container (e.g. an mkv with only FLAC/AAC) answered 500: the HLS
  session hard-mapped `0:v:0` and ffmpeg exited "Stream map '' matches no streams". With no probed video the map
  is optional (`streamMapArgs`) and the mode is never `full-transcode` → audio-only HLS (verified with real ffmpeg:
  old args rc=-22 / 0 segments, new args rc=0 / 3 segments).

## 3.9.4 — Headless core really runs without Electron

- Commit the ADR-0002 platform swap that stayed uncommitted since 2026-09: 14 modules (library db, analyzer,
  python-env, tmdb-cache, debug-log, cloudflared, command-worker, plugins/render/voice hosts, projects router,
  virtual devices) import `platform` instead of `electron`, so `node dist/headless.js` (Docker) no longer dies
  with "Cannot find module 'electron'". `ffmpeg-paths` honours `FFMPEG_PATH`/`FFPROBE_PATH` then PATH (the
  image ships BtbN ffmpeg). LAN announce picks the default-route NIC, pins mDNS to it, advertises
  `mmo-<host>.local` + TXT `pair=1,name`. Leftover MuzicAI strings → MixAI.

## 3.9.3 — Docker image builds again

- `Dockerfile` runs `pnpm build:headless` (tsc) instead of `pnpm build`, which since the Vite renderer
	(`ui/`) also runs `vite build` and failed in the image context ("Cannot resolve entry module
	ui/vite.config.ts"). The headless image never shipped the renderer.

## 3.9.2 — Public demo mode (WP16-53)

- `MMO_DEMO=1` (store-review server demo.mixai.ro, `infra/demo/`): Quick Connect requests are approved at once
	(the first `/pair/poll` hands over the token), and every client behind the reverse proxy is a viewer —
	browse/play/progress/watchlist/Watch Together pass, library/folder/Live TV source/profile administration,
	`/fs`, `/logs`, `/folders` and Subsonic `create*/update*/delete*` answer 403 `demo_read_only`. Admin =
	direct loopback without `x-forwarded-for` (commands on the VM itself). Off by default; no route changes.

## 3.9.1 — Own library first, commit missing modules

- Home: "New in your library" comes right after Continue watching / My list, before recommendations (D25,
  design-critic P1); home cache key bumped so old orders are not served.
- Commit `src/pair`, `src/cast`, `src/subsonic` (imported by `server.ts` since 3.0 but never tracked) and the
  `nativeAudioAvailability` export, so a clean checkout builds again (tsc 0, 159 tests in media/pair/cast/subsonic).

## 3.9.0 — Server features for the phone apps (WP16-50)

- Client platforms `android-phone` and `ios` (aliases folded, e.g. `iphone` → `ios`) on pairing and hub `hello`.
  `/hub/devices` adds `formFactor` + `playbackTarget`; phones are "Play on" targets only with the `playback`
  cap (`?targets=1` filters).
- Watch Together moderation (App Store 1.2 / Play UGC): stable chat message ids, RO+EN word filter masking
  with `***` (owner switch `GET|PUT /hub/settings`), WS `report {messageId, reason}` → `chat_reports`
  (`GET /hub/reports`, `POST /hub/reports/{id}/resolve`), `block`/`unblock {memberId}` hides a member's chat
  and reactions for the blocker (room lifetime, persisted per profile in `hub_blocks`, `GET/DELETE /hub/blocks`),
  host-only `kick` (kicked devices cannot rejoin the room).
- Subtitle text search: `GET /media/subtitles/search?q=&fileId=` (≤ 50 hits, SQLite FTS5 `subtitle_fts`,
  ș/ț/ă/â/î folded in JS) over `.srt`/`.vtt` sidecars and already-extracted text tracks;
  `POST /media/subtitles/index {fileId}` extracts embedded tracks through the ffmpeg analysis slot only.
- Offline downloads: `GET /video/file/{fileId}` (original, Range, attachment — Android) and
  `GET /video/download/{fileId}?container=mp4&audio=<n>` (iOS): MP4 remux `-c copy` (video never re-encoded,
  HEVC `hvc1`, AAC/AC-3/E-AC-3 copied else E-AC-3, text subs → `mov_text`) through the ffmpeg queue into
  `<userData>/downloads-cache` (LRU, `downloadsCacheCapGb` default 20 in `/video/flags`), `202` while
  preparing + `/status`; `GET /video/downloads/cache`.
- Scene bookmarks: `GET|POST /media/bookmarks`, `DELETE /media/bookmarks/{id}` (private or shared with the
  household; kids see shared ones within their max age).
- Family stats + kids screen-time caps: daily minutes recorded from live progress writes (seeks don't count) and
  music plays (`usage_daily`); `/media/stats` gains `weekly`; `GET /media/profiles/{id}/usage`,
  `GET /media/stats/family`; kid profiles with `prefs.dailyCapMin` get `403 {"error":"daily_cap"}` on
  `/video/stream`, `/video/direct`, `/video/file`, `/video/download` (viewer via `?profile=`/`x-profile-id`/profile token).
- Push relay hook: `recording.done`, `recording.failed`, `download.ready`, `episode.new` (new episode of a
  watchlisted show) → `POST {webAppUrl}/api/push/relay` (device token Bearer, debounce, 3 tries). Contract in
  README § Push relay.
- Plex importer: `POST /media/import/plex {serverUrl, token, profileId}` imports watched movies/episodes
  (completed progress), ratings (`user_ratings`) and the Discover watchlist, matched by `tmdb://` / `imdb://`
  guid; the Plex token is never stored.
- media.sqlite schema v4 (`chat_reports`, `hub_blocks`, `subtitle_fts`, `subtitle_sources`, `bookmarks`,
  `usage_daily`, `user_ratings`).

## 3.8.1 — openapi:swift generator

- `pnpm openapi:swift` (`scripts/openapi-swift.mjs`, also run by `openapi:gen`) emits Swift 6 Codable
  models from `openapi.yaml` into `apps/ios/MixaiCore/Sources/MixaiCore/Generated/Models.swift` for the
  iOS/macOS apps: same schema subset and type names as the Kotlin `Models.kt`, string enums with an
  `unknown` catch-all, `JSONValue` for free-form objects, `Error` emitted as `APIError`.
- New SwiftPM package `apps/ios/MixaiCore` (iOS 26 / macOS 15) with decode tests on server-shaped fixtures.
- No API change.

## 3.8.0 — Play finished Live TV recordings from any client

- `GET /livetv/recordings/{id}/file` streams a finished recording exactly as recorded (`-c copy`
	MKV/TS, never re-encoded) with Range support (206/416) and `?t=` auth, so the web player can seek
	and the PWA can download it for offline viewing. Only `done` recordings whose path resolves inside
	the recordings directory are served (the stored path is never trusted blindly).

## 3.7.0 — Audio track switching on HLS, Live TV HLS through the proxy, more music endpoints

- `GET /video/stream/{fileId}?audio=<n>` picks the audio track (`0:a:<n>`, same ordinal as
	`audioTracks[n]`); the mode is chosen from THAT track's codec (e.g. a TrueHD main track converts,
	an AAC commentary copies) and a non-default track bypasses the single-track pre-remux sidecar.
	Session keys gain `:a<n>`. Video still never re-encoded.
- Live TV `?proxy=1` now understands HLS: playlists are rewritten so every variant, segment, init map
	and key goes through `GET /livetv/proxy/{channelId}?u=&s=` (HMAC-signed per process, so it is not an
	open proxy). `/livetv` accepts `?t=` for players that cannot send headers (hls.js, `<video>`).
- `/media/music/albums` (A–Z paged), `/media/music/playlists/{id}` (tracks in order),
	`/media/music/random` (shuffle-all). OpenAPI 245 routes; Models.kt + SDK regenerated.

## 3.6.0 — Live TV / IPTV / DVR, music browse, year in review (WP16-09/10/12–16)

- Live TV (`server/src/livetv/`, `livetv.sqlite`): user-added M3U(+XMLTV), Xtream Codes and HDHomeRun
	sources (we ship no channel lists). Streaming M3U parser (5k entries < 200 ms), chunked XMLTV parser
	(gzip, timezones), Xtream client (base64 EPG, timeshift), HDHomeRun discover/lineup (DRM skipped),
	EPG matching by tvg-id then normalised name, refresh loop. `/livetv/*`: sources CRUD + test/refresh
	(passwords never returned), channels (groups, hide, sort, number, per-profile favourites), guide
	window (≤ 48 h), now/next, `stream/{id}` (302, or `?proxy=1` byte pipe), `catchup/{id}` (Xtream
	timeshift, M3U catchup-source / shift / flussonic), DVR recordings + series rules with tuner-limit
	conflict flags, restart recovery. Recording is `ffmpeg -c copy` to TS, remux to MKV `-c copy` in the
	idle analysis queue — never re-encoded. Recordings go to the first "recordings" folder/Live TV.
- `/media/music/*`: home rows (recent albums from plays, newest, most played, playlists, genres,
	random), artists A–Z, artist (albums, top tracks, similar), album, genres, diacritic-insensitive
	search, per-profile play queue, synced/plain lyrics (tags or sidecar `.lrc`). Ids = Subsonic ids;
	`coverUrlPath` / `streamUrlPath` ready for TV clients.
- `GET /media/stats?profile=&year=`: year in review (watch hours, titles, genres, streak, months, top
	titles; listen hours, plays, top tracks).
- Music + stats honour the profile PIN token. OpenAPI 241 routes; Models.kt (72 classes) + SDK.

## 3.5.0 — Hub: remote control + Watch Together (WP16-07/08)

- Hub (`server/src/hub/`): authenticated `WS /hub` + `GET /hub/devices`, `POST /hub/command` (remote
	control / play on TV with ack), `POST /hub/rooms`, `GET /hub/rooms/{id}`, public `GET
	/hub/invite/{invite}`. Watch Together rooms: SyncPlay-style clock sync (`time` ping, lowest-RTT
	sample + EMA), server state machine idle → waiting → playing ⇄ paused, play scheduled at
	`now + max RTT + 150 ms`, drift correction rules shared with clients (rate ±5 % above 120 ms,
	stop under 40 ms, seek above 1.5 s), chat + reactions with media time. Signed 24 h invites let
	guests join one room and stream only its current file (`/video/*?inv=`); guest HLS playlists
	carry the invite, never the device token. OpenAPI 209 routes.
- `/ws` status socket switched to `noServer` + path dispatch: the old `{server, path}` form answered
	400 to every other WebSocket path on the same port.

## 3.4.0 — Profiles, age ratings, seasons, watchlist (WP16-A)

- Viewer profiles owned by the server (`media.sqlite` v3): `GET/POST /media/profiles`, `PATCH/DELETE
	/media/profiles/{id}`, `POST /media/profiles/{id}/unlock`. Optional 4-digit PIN stored as a scrypt
	hash; 5 wrong PINs lock the profile for 5 min (429 + Retry-After); unlock returns a 12 h HMAC token
	sent as `x-profile-token`. A `default` adult profile always exists, so older clients keep working.
- Kids profiles: `maxAge` (default 12). Certifications per country are cached on titles (`ratings`) and
	mapped to one age scale (RO CNC AG/AP-12/I.C.-14/N-15/IM-18, US, GB, DE, FR); home rows, search,
	title recommendations and the watchlist are filtered, and a restricted title answers 403.
- `GET /media/title/tv/{id}/season/{n}`: episodes (TMDB, cached 7 d) with local files and progress per
	episode; `nextUp` on the title, and "up next" episodes join the Continue row.
- Per-profile watchlist (`GET /media/watchlist`, `PUT/DELETE /media/watchlist/{kind}/{id}`) plus a "My
	list" row; a franchise row from the latest watched movie's TMDB collection.
- Title `files[]` carry a parsed `version` (4K/1080p, DV/HDR, edition, remux) for the versions picker.
- OpenAPI 204 routes; Models.kt (+ Profile, MediaSeasonResponse, NextEpisode, VersionedFile…) and SDK
	types regenerated.

## 3.3.1 — Deleted files no longer break the TV

- `GET /video/stream/{fileId}` answers 404 `{"code":"file_missing"}` instead of a 500 from ffmpeg when the
	file was deleted or moved. `POST /video/scan` drops registry entries whose file is gone (only when
	the library root itself is reachable — an unplugged drive keeps its entries) and removes the same
	paths from the `/media` library index, so TV "Continue watching" never offers a 404. Verified live:
	404 `file_missing`; scan 75 files / 0 missing; media library 74 items / 0 missing.

## 3.3.0 — Video playback without eating the PC

Measured on a 4K Dolby Vision HDR HEVC MKV with E-AC3 5.1 (ffmpeg 7.1.1, Windows 11).

- **The video stream is never re-encoded by default.** New setting `allowVideoTranscode`
	(`GET/POST /video/flags`, default **off**): playback always copies the original video,
	`q` now defaults to `original`, and `q=720p` or `?mode=full-transcode` fall back to a copy
	while the setting is off. Audio a client cannot decode is converted to E-AC3 5.1 640k
	(then AC3 5.1, then AAC stereo, picked from `caps`). With no `caps`, the video is still
	copied and non-AAC audio becomes AAC stereo.
- **Resume works.** Segment requests used to re-enter session setup with `start=0`, which killed
	every session started at a resume point and ran 2 ffprobes (~1.2 s) per segment. Segments
	now hit the live session (same ffmpeg pid across playlist + segments); an idle-killed
	session restarts at its own offset and caps.
- **Copy sessions read at 2x realtime** after a 60 s burst (`-readrate 2
	-readrate_initial_burst 60`) at BelowNormal priority: 0.02 cores and ~6 MB/s steady
	(was ~100 MB/s, 3 GB of temp files per 30 s, 1.25 cores). One cached ffprobe per file.
- **fMP4 `init.mp4` lands in the session dir** (ffmpeg runs with `cwd` = session dir). It used to
	be written to the server working directory, shared by all sessions, and the init route 404'd.
- **Full transcode (opt-in) works on 10-bit sources**: `format=yuv420p` before the h264 encoder
	(NVENC rejected p010, so every 4K HDR transcode died in under 1 s).
- **Subtitles: all text tracks in one pass, cached on disk** (`<userData>/subs-cache/<fileId>`).
	A TV that registers every track used to start one full-file read per track; now cold
	5.4 s for all tracks, warm 26 ms. Bitmap tracks (PGS/VobSub/DVB) answer 404.
- **New `GET /video/thumbs/{fileId}/still.jpg`**: one keyframe ~10 % into the film, 640 px,
	cached (cold 273 ms, warm 3 ms, ~0 CPU). TV cards used the sprite, which decoded the
	whole 4K film per card (11.6 cores).
- **Sprite** = 144 keyframe seeks instead of a full decode. **Intro / credits / loudness /
	crop** run audio-only or on keyframes with `-threads 1`, through one global FIFO queue
	(concurrency 1, `MMO_ANALYSIS_CONCURRENCY`) at IDLE priority. Loudness samples 12 x 20 s
	windows (8 s, ~0 CPU; was 6.9 cores for the full file). Queue state in `/video/flags`.
- Pre-remux jobs run at IDLE priority.

## 3.2.0 — ffmpeg/ffprobe only ever run inside explicit jobs

- **`POST /video/scan` no longer runs ffprobe inline.** It answers from the persisted
	video registry (`video-registry.json`, now `library/video-registry.ts`) in ~25 ms; roots
	with nothing registered yet get a background video `ScanJob` (same pipeline as `POST /scan`)
	and are returned in `pendingRoots` + `jobIds` for polling. Measured on boot + scan with
	4 roots / 88 files: 0 ffmpeg/ffprobe processes.
- **The scan job owns the registry and the optional pre-remux.** `runVideoScanJob` registers
	every probed file and, only when `preRemuxAutoOnScan` is on (default OFF), enqueues the
	single-flight pre-remux queue. Nothing at server start spawns ffmpeg: watchers are pure
	chokidar, `hydrateScanJobsOnBoot` only marks stale jobs failed.
- Remaining inline ffprobe calls are on-demand and single-file: `/video/lookup` (registering a
	path the web already knows), `recoverFileId` (one probe for the file about to stream) and
	`POST /video/audio-tracks/:id/extract` (an explicit user action).

## 3.1.0 — Media module: MMO Server is the Media Home brain (WP10, ADR-0010) · remove third-party embed sources (WP10-08, ADR-0009)

- **Media module (WP10-01..04, ADR-0010).** New `server/src/media/`: `media.sqlite` (titles,
	providers, recs cache, progress, plays, library index; `PRAGMA user_version` migrations), `TmdbClient`
	(v3 `api_key` / v4 Bearer, 30 req/s token bucket, `append_to_response`, trending/popular/discover with
	`watch_region`), `ProviderRegistry` (Netflix, Disney+, HBO Max, Prime, Apple TV+, SkyShowtime, Voyo,
	AntenaPlay, YouTube, Google TV — web URL, Android package, Tizen app id, search URL),
	`AvailabilityResolver` (Movie of the Night v4 `country=ro` 7 d → TMDB `watch/providers` 24 h →
	registry search URL, with attribution), recommendation rows (Continue, Top picks, Because you
	watched ×3, Trending RO on your providers, Upcoming RO, New in library; 24 h cache) and
	`ProgressStore`. Env: `TMDB_API_KEY`, `MOTN_API_KEY`, `MEDIA_REGION` (default `RO`) — every
	integration is a no-op without its key.
- **`/media/*` is live** (`server/src/media/`, behind `x-device-token`, including `/media/status`):
	`status`, `etag`, `home`, `title/{kind}/{tmdbId}`, `search`, `library`, `providers`, `progress`
	(GET/PUT), `plays` (GET/POST). No-op (200 with empty rows) without `TMDB_API_KEY`. `/video/probe`
	now advertises `media.home`, `media.library`, `media.progress`, `media.plays`.
- **Library index with etag (WP10-05).** `library_index` is populated from `POST /video/scan`, from
	video scan jobs (`POST /scan` kind movies/tv-shows) and incrementally from the chokidar watcher
	(`media/library-hooks.ts`); rows use the same `fileId` as `/video/direct/{fileId}`; TMDB ids are
	matched best-effort through a cached `search/multi` (`matchTitle`, 30 d hit / 24 h miss). Removed
	files leave tombstones so `GET /media/library?since=<libraryEtag>` returns exact deltas
	(`items[]` + `removed[]`). `home`, `title`, `library` and `status` carry `serverId` (device id)
	and `serverName` for multi-server attribution.
- **Progress sync (WP10-06).** Every progress/play write stamps the row with the global `revision`;
	`GET /media/progress?since=<revision>` returns only newer rows (web → TV direction) and
	`PUT /media/progress` accepts a batch (1..500). A debounced (10 s) push client sends
	`{deviceId, revision, since, full, progress[], plays[]}` to `POST {webAppUrl}/api/media/sync`
	with `Authorization: Bearer <deviceToken>`, plus an hourly full push; watermark
	`meta.last_pushed_revision` advances only on 2xx, 404/offline retry, 401/403 pause until the
	token changes. State is exposed in `/media/status.sync`. `media.sqlite` schema v2 (`rev`
	columns, `library_tombstones`) migrates in place.
- **Contract (WP10-07).** 11 `/media` routes + 24 `Media*`/`Title*`/`Progress*`/`Library*`
	schemas in `openapi.yaml` (194 routes, `openapi:check` OK); `media/routes.ts` in the drift
	guard `MOUNTS`; `Models.kt` (+20 classes) and `packages/sdk` `mmo-server.d.ts` regenerated.
- **Tests (WP10-09).** `src/media` = 7 files / 51 tests (library upsert/prune/delta, TMDB match
	cache, sync client 200/404/offline/401/debounce, batch progress, `/library?since`, `/status`
	shape, v1→v2 migration); whole server suite 146/146 on Node 22.

- **Removed: third-party embed sources (vidsrc & co.)** — see
	[ADR-0009](../docs/adr/0009-remove-third-party-embed-sources.md). Deleted
	`library/streaming-scrapers.ts` and `library/vidsrc-flag.ts`; dropped `GET /video/streams/:kind/:tmdbId`;
	`vidsrcEnabled` no longer appears in `/video/probe` or `/video/flags` (the settings key
	`video.externalEmbed.vidsrc.enabled` is ignored). OpenAPI 3.1.0: path and `EmbedOption` schema removed,
	Kotlin/TS models regenerated.

## 3.0.0 — UI rewrite on the shared design system + runtime upgrade (WP1-13, WP5, WP9-07)

- **Renderer rewritten (WP5).** The 1400-line vanilla `ui/index.html` ("Connect to MMO",
	`#a855f7`, emoji icons, dark only, fake Windows titlebar) is gone. `server/ui/` is now a
	**Vite 8 + React 19** app built on `@mmo/ui` (Base UI) and `@mmo/design-tokens`: the same
	OKLCH palette and the same theme dimensions (mode, accent, surface, density, radius, motion,
	locale) as the web app and MixAI DJ, persisted in `mixai:prefs:v1`, applied before first
	paint by the generated `prehydrate.js`. Light mode works. The preload contract
	(`window.mmo`) is unchanged, so `src/main.ts` only swapped the loaded file
	(`../ui/dist/index.html`, `base: "./"`). See [ADR-0008](../docs/adr/0008-design-system-and-theme-prefs.md).
- **Build & packaging (WP5-04).** `pnpm build` = `pnpm ui:build && tsc`, so the renderer bundle
	exists before `electron-builder` runs (`pnpm ui:dev` for HMR, `pnpm ui:typecheck` for the
	renderer's own tsconfig; `build:headless` stays `tsc` only for Docker/Pi). `build.files` now
	packs `dist/**` + `ui/dist/**` + `assets/**` and explicitly excludes `src/`, `ui/src`,
	`ui/public`, `ui/index.html`, every `*.ts` and every `*.map`, `tsconfig.json` and
	`vitest.config.ts`. Verified on a `--dir` build: `app.asar` = 4627 entries / 17.5 MB with
	`ui/dist/{index.html,prehydrate.js,tokens.plain.css,assets/*}` present and **zero** `.ts`,
	`.map` or source files; `audify`, `better-sqlite3`, `bindings`, `ffmpeg-static`,
	`ffprobe-static`, `register-scheme` stay in `app.asar.unpacked`; `python/`, `fpcalc`,
	`virtual-audio`, `cloudflared`, `bin/rbexport` in `resources/`.
- **CI** (`.github/workflows/companion-release.yml`): Node 22 (matches the headless image and
	the better-sqlite3 N-API prebuilds) and pnpm 10 pinned, `~/.cache/electron` +
	`electron-builder` caches restored per OS, the renderer build is an explicit step with an
	assertion that `ui/dist/index.html` exists before any packaging step runs.

- **Electron 34.5 → 44.4** (Chromium 152, Node 24.21 in the main process),
	`electron-builder` 26.15, `electron-updater` 6.8, `electronmon` 2.0.4.
	Companion major bump (D14) — auto-update from 2.x works as usual; the
	appId is unchanged.
- **better-sqlite3 11 → 13.** Version 13 runs on N-API and ships its prebuilt
	binaries inside the npm tarball (`prebuilds/<platform>-<arch>.node`), so
	**one binary now serves Electron, Node 22 and the system Node** — the
	`rebuild:node` / `rebuild:electron` dance and `prebuild-install` are no
	longer needed for SQLite (`rebuild:node` now only rebuilds `audify`).
	Requires Node ≥ 22 (the headless image is already `node:22`).
- **Express 4 → 5** (`path-to-regexp` v8). Route syntax changes made:
	`/audio/*` → `/audio/*filePath`, `/download/*` → `/download/*filePath`,
	`/video/tmdb-image/:size/*` → `/video/tmdb-image/:size/*rest` (wildcards
	arrive as segment arrays and are re-joined); the 16 `/library` routes that
	used inline regex constraints (`:id(\\d+)`, `:trackId(\\d+)`) now enforce
	numeric ids through `router.param()` on `/tracks`, `/playlists`,
	`/drives/saved` and `/stems` (non-numeric → 404, as before);
	`/stems/:trackId/:stem([a-z]+\\.wav)` validates the stem name in the handler.
	Express 5 leaves `req.body` `undefined` when nothing was parsed; a tiny
	middleware after the JSON parsers restores the v4 `{}` default so existing
	handlers keep destructuring safely. Public URLs are unchanged.
- **Dependencies dropped.** `ee-first`, `encodeurl`, `escape-html`,
	`finalhandler`, `ms`, `on-finished`, `parseurl`, `statuses`, `unpipe` were
	pinned only so electron-builder could pack Express 4's transitive tree
	(commit 64b37f7); `.npmrc` `node-linker=hoisted` already solves that and
	Express 5 has a different tree. `cheerio` was declared but never imported.
- **Other bumps:** `drizzle-orm` 0.36 → 0.45 (no API change for the
	`drizzle-orm/better-sqlite3` driver), `music-metadata` 10 → 11 (ESM-only;
	loaded via dynamic `import()` from the CommonJS build), `chokidar` 4 → 5
	(ESM-only; same treatment), `bonjour-service` 1.4, `ws` 8.21, `cors` 2.8.6,
	`ffmpeg-static` 5.3, `vitest` 2 → 5 (with `pnpm.overrides.vite ^8.3`),
	`@types/express` 5, `@types/better-sqlite3` 9. `discord-rpc` 4.0.1 stays
	(unmaintained upstream, no newer release). `typescript` stays on 5.9.

## 2.0.0 — rebrand: MuzicAI Companion → MixAI Companion (MMO Server)

- **Headless core (ADR-0002).** The server now runs without Electron:
	`node dist/headless.js` (`pnpm start:headless`) and a multi-arch Docker
	image (`server/Dockerfile`, `ghcr.io/dragoscv/mmo-server`, amd64 + arm64,
	built by `.github/workflows/mmo-server-docker.yml` on `server-v*` tags).
	Electron access is confined to `src/platform/` (paths, version, folder
	picker, before-quit); `electron-store` is replaced by a JSON store with the
	identical `<userData>/config.json` format, so existing settings are read
	unchanged. `audify` is lazy-loaded and an `optionalDependency`;
	`/audio/native/probe` reports `available`/`reason`. ffmpeg resolution
	honours `FFMPEG_PATH`/`FFPROBE_PATH` before `ffmpeg-static`/PATH. Env:
	`MMO_HEADLESS`, `MMO_DATA`, `MMO_PORT`, `MMO_MEDIA`. Pi deploy: `infra/pi/`.
- **Rebrand.** The product is now **MixAI** (web app at `https://mixai.ro`,
	gateway at `https://api.mixai.ro`); the desktop app is **MixAI Companion**
	and the npm package / self-hosted core is **`mmo-server`**. See
	`docs/adr/0001-naming-mixai-and-mmo-server.md`.
- **BREAKING — appId changed** `ro.muzicai.companion` → `ro.mixai.companion`.
	The installer is a *different application* to the OS, so **auto-update
	cannot deliver this release**: download and install 2.0.0 manually once
	(the old MuzicAI Companion can be uninstalled afterwards). Auto-update
	resumes normally from 2.0.0 onwards.
- **Settings carry over.** Electron `userData` moves to `mixai-companion`; on
	first start the companion copies forward `config.json` from
	`muzicai-companion` (or the older `mmo-companion`) — scan folders, device
	pairing, tunnel token and audio allowlist are preserved.
- **Defaults** now point at `mixai.ro` / `api.mixai.ro`. `*.muzicai.ro` stays
	in the built-in audio-origin allowlist for the transition period.
- Release asset names change to `MixAI Companion-Setup-<version>.exe` (and the
	matching mac/linux artifacts); tray, splash, mDNS TXT and log lines say
	"MixAI Companion". Logs: `%APPDATA%\mixai-companion\logs\main.log`.

## 1.0.47 — DSP: don't hang on silent/dead-decode files

- **DSP no longer hangs (and trips the 180s watchdog) on files that decode to
	silence.** Some files decode to all-zeros (genuinely silent, or a container
	soundfile/librosa can't really read); librosa's beat tracker can hang forever
	on that degenerate input. We now detect near-silence right after load and
	return early (no BPM/key) instead of hanging — turns a 183s watchdog kill into
	a clean ~4s skip.

## 1.0.46 — fingerprint: decode fallback for fpcalc failures

- **Fingerprinting no longer fails on files fpcalc can't decode.** Chromaprint's
	bundled `fpcalc` has no FFmpeg, so it errored ("fpcalc exited with status
	2/3") on some valid files. We now catch that, decode the audio ourselves
	(soundfile → librosa fallback), write a temporary WAV (which fpcalc decodes
	natively), and fingerprint that. Genuinely-unreadable files now fail with a
	clear combined error message.

## 1.0.45 — durable retry-failed + stems rename hardening

- **New `POST /analyze/retry-all-failed`** re-enqueues EVERY persisted errored
	job from sqlite (not just the last ~128 in the in-memory ring buffer), skipping
	jobs whose source file no longer exists. The web "Retry failed" button now uses
	this, so bulk failures actually get retried after restarts/cancel churn.
- **Stems: don't crash a job when a separated stem file is missing.** The output
	rename now tolerates a missing source (prefers an already-canonical file, else
	skips that stem) and uses `os.replace` — fixes `FileNotFoundError` aborting the
	whole stems job for some tracks.

## 1.0.44 — fix: jobs don't resume after restart/update

- **Rehydrated jobs now actually start processing after a restart/update.** The
	worker's `rehydrate()` loaded the persisted queue but never kicked the
	processing loop (only `enqueue()`/`resume()` did), so after an update the
	queue showed depth > 0 but "currently 0" forever. It now `pump()`s each lane
	after rehydration (unless the lane is paused).

## 1.0.43 — auto-updater diagnostics

- **Auto-updater logs now go to `main.log`** (previously `autoUpdater.logger =
	null`, so every update problem was invisible — the app would silently stay on
	the old version with no trace). All updater phases (checking / available /
	downloading / downloaded / up-to-date / error) are now logged, making stuck
	updates diagnosable. Note: the app installs a downloaded update on full quit
	(`autoInstallOnAppQuit`); since it runs in the tray, closing the window isn't
	a quit — use the "Install update & restart" button or quit from the tray.

## 1.0.42 — cancel a run + accurate batch counts

- **New `POST /analyze/batch/:batchId/cancel`** — cancels a whole run: drops all
	its queued sub-jobs across every lane and kills any in-flight sub-job of it.
- **Batch summaries now expose distinct-track counts** (`tracks`,
	`tracksFinished`) and a **per-category lane breakdown** (`lanes[]`) so the web
	app can show "X / Y tracks" (not just item sub-jobs) and compute an accurate
	parallel ETA (lanes run concurrently at different speeds).

## 1.0.41 — resync analyzed tracks endpoint

- **New `POST /analyze/resync`** — re-enqueues a cloud sync upsert for every
	track that already has analysis results (any of `analyzed_at`/`dsp_analyzed_at`
	/`stems_analyzed_at`/`bpm`/`acoustid_fingerprint`/`genre`/`artwork_url` set),
	WITHOUT recomputing. Scoped to the calling user. Lets the web app push
	previously analyzed results (that predate the 1.0.40 sync fix) up to the
	cloud library. Returns `{ queued, total }`.

## 1.0.40 — fix: analysis results never synced to cloud library

- **Analysis results (DSP/Stems/Fingerprint/Metadata) now round-trip to the
	cloud library.** `persistResult()` wrote the new fields into the companion's
	local SQLite `tracks` table but never enqueued a cloud sync change, so the web
	library (which reads from cloud Postgres) never showed updated songs —
	metadata, BPM, key, artwork, lyrics, etc. all stayed invisible online. It now
	enqueues a `tracks` upsert (LWW, keyed by sha256) after every successful
	persist, mirroring `routes.ts` `pushTrackChange`. Best-effort: a sync failure
	never breaks the analyzer.

## 1.0.39 — fix: "no such column: batch_id" on upgrade

- **Fixed a startup crash ("audio engine unavailable" / `no such column:
	batch_id`) when upgrading an existing library DB to 1.0.38.** The bootstrap
	`CREATE INDEX idx_analyzer_batch ON analyzer_jobs(batch_id)` ran before the
	`ALTER TABLE … ADD COLUMN batch_id` migration; on an existing DB the
	`CREATE TABLE IF NOT EXISTS` is a no-op, so the index hit a missing column.
	The batch index is now created by `migrate()` after the column is added.

## 1.0.38 — analysis runs grouped into one job (batches)

- **A "Start analysis" run is now one logical job containing many item
	sub-jobs.** `analyzer_jobs` rows carry `batch_id`/`batch_label`, `enqueue()`
	accepts a `batch`, and the new `GET /analyze/batches` endpoint returns one
	`BatchSummary` per run with live aggregate counts (queued/running/done/
	errored/progress/state). Surfaced via `Analyzer.batches()`.

## 1.0.37 — metadata analysis lane

- **Metadata/Artwork/Lyrics/BPM-from-web fetching is now a 4th in-process
	analyzer lane ("metadata")** instead of a client-side modal loop, so a run
	persists across page refreshes and survives serverless restarts.

## 1.0.36 — cloud sync moves to the gateway (api.muzicai.ro)

- **Cloud library sync now runs against the gateway** (`api.muzicai.ro`) instead
	of the Vercel web app, alongside the heartbeat. Same last-write-wins
	behaviour, identical conflict resolution (shared code), just served by the
	dedicated long-lived service. The control plane default is now the stable
	`api.muzicai.ro` custom domain. Existing pairings switch automatically.

## 1.0.35 — persistent WebSocket heartbeat to the gateway

- **The companion now keeps a persistent WebSocket open to the gateway** for
	its heartbeat + command channel instead of polling every few seconds.
	Benefits: the web app flips your device online/offline instantly (no more
	waiting for a stale "last seen" to expire), lower latency for folder
	pickers / audio enumeration, and far less chatter. If the socket can't be
	established it automatically falls back to the previous HTTP heartbeat, so
	connectivity is never worse than before. Reconnects with backoff across
	sleep / Wi-Fi roams.

## 1.0.34 — heartbeat moves to the new API gateway (off Vercel)

- **The device heartbeat / command channel now targets the dedicated MuzicAI
	gateway (Hono on Cloud Run) instead of posting directly to the Vercel web
	app.** The chatty ~10s announce loop was hitting serverless cold starts,
	causing `AbortError` timeouts and a stale "last seen" that made the web
	app show "Reconnecting to companion…" even while the companion was up. A
	new `gatewayUrl` setting (default the Cloud Run service URL; override via
	`MMO_GATEWAY_URL`) points the control plane at the long-lived gateway.
	Audio, sync and OAuth still use the web app — only the heartbeat moved.
	Existing pairings pick up the new default automatically; no re-pair needed.

## 1.0.33 — restore settings lost in the rebrand (fixes 403 / "can't reach companion")

- **Recovers your scan folders, pairing and tunnel settings after the rebrand.**
	Renaming the app (mmo-companion → muzicai-companion) moved Electron's data
	directory, orphaning the old `config.json`. Affected installs started with
	**empty scan folders**, so the companion rejected every audio request with
	`403 "Path not in allowed folders"` — the web app showed "can't reach the
	companion" / no playback even though metadata was present. On startup the
	companion now does a one-time, field-level restore from the legacy config:
	any setting missing in the new config (scan folders, device token, tunnel
	hostname, authorized audio devices, …) is copied over from the old one.
	Existing non-empty values are never overwritten.

## 1.0.32 — setup window stays open until you close it

- **The analyzer setup window no longer auto-closes.** When provisioning
	finishes it shows a green "All done" state with a **Close** button and waits
	for you — it won't vanish on its own. On error it stays open too, with a
	short explanation, so nothing disappears silently.
- Note: if the analyzer still shows "offline" in the web app, the **companion
	app simply isn't running** — launch it and the managed Python 3.12 env
	(already provisioned with stems + GPU) is used automatically.

## 1.0.31 — fully automatic analyzer setup (managed Python + stems + GPU)

- **Stems now work completely, automatically.** The companion provisions an
	isolated, managed **CPython 3.12** environment via `uv` (a dedicated venv
	under the app data dir — never touches system Python) so the heavy stem
	stack (`audio-separator`, `torch`, `onnxruntime`) installs from prebuilt
	wheels. This fixes the case where a too-new system Python (e.g. 3.14) made
	audio-separator's native deps fail to build.
- **A friendly setup window — you do nothing.** A small always-on-top progress
	window shows the one-time install (Python env → audio analysis → stems →
	GPU) with a live checklist. The main app keeps loading behind it; the window
	closes itself when done.
- **Non-blocking startup.** Provisioning runs after first paint, so the app
	opens immediately even on a brand-new machine (fixes the "app won't start
	after update" feeling).
- **Only installs what's missing.** A fully-provisioned machine shows no
	window at all; otherwise only the missing pieces are fetched. Idempotent and
	retried next launch on failure.
- **Automatic GPU acceleration.** When an NVIDIA GPU + CUDA runtime is present,
	`onnxruntime-gpu` is installed for faster stem separation (best-effort; CPU
	stems still work if it fails). Opt out of all of this with
	`MMO_ANALYZER_AUTOINSTALL=0`.

## 1.0.30 — silent analyzer dependency auto-install

- **Analyzer Python deps now install themselves, silently.** On startup the
	companion checks the analyzer health and, if the core packages are missing,
	pip-installs them in the background — no terminal, no button, no prompt. DSP
	(BPM/key/beats), loudness (LUFS) and AcoustID fingerprinting work out of the
	box on a fresh machine. Implemented as a new `deps_install` sidecar command
	+ `analyzer.ensureDepsInstalled()` invoked after first paint.
- **Two-tier, fault-isolated install.** The reliable pure-wheel core
	(`numpy`, `soundfile`, `librosa`, `pyloudnorm`, `pyacoustid`) installs as one
	group; the heavier stems engine (`audio-separator[cpu]`) installs separately
	and best-effort, so a stems build failure (e.g. on a bleeding-edge Python)
	never blocks DSP/loudness/fingerprint. Retries each launch; opt out with
	`MMO_ANALYZER_AUTOINSTALL=0`.

## 1.0.29 — stable tunnel transport

- **Cloudflare tunnel forced to HTTP/2 (TCP) instead of QUIC (UDP).** The
	default QUIC transport degraded mid-session on UDP-throttling networks
	(residential ISPs, VPNs, Wi-Fi) — `failed to run the datagram handler` /
	`control stream encountered a failure` — leaving the tunnel origin
	unreachable for up to ~1 minute and surfacing to the web app as HTTP 530
	(e.g. "Companion analyzer offline", audio stream drops). The companion now
	spawns cloudflared with `--protocol http2 --edge-ip-version 4`, which is far
	steadier. Overridable via `MMO_TUNNEL_PROTOCOL` / `MMO_TUNNEL_EDGE_IP`.

## 1.0.28 — rekordbox USB export + drive library management

- **Rekordbox plug-and-play USB export.** New native `rbexport` sidecar
	(bundled under `resources/bin`) writes a true CDJ/XDJ USB: `Contents/`
	audio + `export.pdb` + `exportExt.pdb` (Device Library Plus) + `USBANLZ`
	analysis (beatgrid, cues, full-res + color waveforms). Driven by
	`POST /library/rekordbox/export` (SSE progress), with track resolution,
	transcode policy and auto-crates. Fixed the DeviceSQL page-header
	row-count bitfield so rekordbox no longer reports a corrupted library.
- **Drive library management.** `GET /library/drives` now annotates each
	drive with its rekordbox status; added `POST /library/drives/rekordbox/clean`
	(remove DB/analysis, opt-in OneLibrary/Contents) and a
	`GET /library/drives/watch` SSE stream for live plug/unplug detection.

## 1.0.18 — instant picker open

- **Drive probe timeout 500 ms → 250 ms**: healthy local drives respond in <10 ms, so the previous 500 ms cap was over-conservative. With this change `/fs/drives` returns in <300 ms even if every drive letter is a stalled mount.
- Pairs with the web app's eager prefetch (web 0.3.5): the modal now paints from cache the instant it opens and a background refresh kicks in.

## 1.0.17 — unfreeze the folder picker

- **Critical perf fix**: a disconnected USB / empty optical drive / sleeping network share would make the picker take *minutes* to list drives or open a folder. Root cause: every existence / access check on the companion side (`fs.existsSync` in `listFolders()`, `fsp.access` in `listDrivesWin`, `fsp.stat` on symlinks in `listDirectory`) had no timeout, and Windows can sit on a request to a not-ready drive for tens of seconds while blocking the *entire* Node event loop — the same loop that serves `/fs/drives` and `/fs/list` over the tunnel. Symptom in the debug log: `[freeze] event-loop blocked for ~Xms` warnings stacking up while the picker spun.
- **What changed**: added `probeAccess` / `statBounded` wrappers that race the FS call against a short timeout (500 ms for drive probes, 500 ms for symlink stat, 300 ms for scan-folder existence). Added a 10 s `existsBounded` cache so the every-30-s `getCompanionFolders` poll doesn't re-probe the same dead drive every tick. Made `listFolders()` async and updated all callers (command worker + `/folders` + `/fs/add`) so a bad path on one scan folder no longer freezes the whole companion.
- **Web picker debug strip**: the "Add a library folder" modal now shows the transport (tunnel / queue), latency in ms, and entry count for the last request — makes it obvious at a glance whether the tunnel fast path is actually being used.

## 1.0.10 — push-based liveness + device name sync

- **Web /devices online status fix**: Vercel can't reach the user's LAN, so the old server-side `fetch(apiUrl + "/health")` probe always failed and every device rendered "Offline". Replaced with a push-based heartbeat: the companion now POSTs `/api/devices/announce` every 30 s (was 5 min) carrying `{ hostname, os, version }`; the cloud sets `status: "online"` + `lastSeenAt: now()`; `pingDevice` returns online when `lastSeenAt < 90 s`.
- **Device name sync**: the announce response now returns the user-chosen `name` from the cloud. The companion stores it and displays it as a new "Device name" stat in the UI (above Port). Rename on /devices → the companion picks it up on the next 30 s tick.
- The `deviceName` value is cleared alongside the other auth keys on logout and on the 1.0.9 auto-invalidate path.

## 1.0.9 — self-heal orphaned pairings + live status refresh

- **Critical fix**: when the cloud no longer recognises the device token (HTTP 401 from `/api/devices/announce` or `/api/sync` — typical cause: device row deleted server-side or pairing half-failed), the companion now wipes the local pairing, stops cloud-sync + LAN-announce, and pushes the renderer back to the auth view via a new `auth-invalidated` IPC event. Previously a stale token produced a silent perpetual 401 loop with no user-facing signal.
- **UI**: the renderer now subscribes to a new `status-changed` IPC push (fired after the HTTP server actually binds) and additionally polls `getStatus()` every 3 s as a safety net. Fixes the long-standing "Port: 0" stat that never updated to the real port (server boots asynchronously, status was only fetched at window-init time).
- **Web /devices**: auto-refresh dropped from 30 s → 5 s so a fresh pairing opened in a separate browser tab shows up on the existing /devices tab without manual reload.

## 1.0.8 — heal invalid serverPort, log actual bound port

- **Critical fix**: a `serverPort` of `0` persisted in some users' stores caused the HTTP server to silently bind to a random OS-chosen port. The companion logged "server started" but the web app's loopback discovery (which expects `17899`) found nothing, the LAN beacon URL pointed at port 0, and mDNS advertised garbage. `getSettings()` now validates the stored port (must be an integer in 1–65535) and resets to `17899` otherwise.
- **Recovery**: after `httpServer.listen()` the actual bound port is read back via `address()` so even if a request for port 0 slipped through, downstream consumers see the real number.
- **Log line**: `server started` now includes the bound port (e.g. `server started on port 17899`) so bug reports surface the issue at a glance.

## 1.0.7 — drop localhost:3000 default, heal stale pairings

- **Fix**: cloud-sync was silently failing for users whose `webAppUrl` had been pinned to `http://localhost:3000` by an early dev pairing — the web app moved to port `13789` ages ago and port 3000 is the Node ecosystem default (high collision risk with other services). The companion now detects the known-bad legacy values (`http://localhost:3000`, `http://127.0.0.1:3000`) on startup and rewrites them to the production default `https://muzicai.ro`, so cloud-sync starts working again without the user having to repair from settings.
- **Defaults**: built-in `audioOriginAllowlist` now uses `http://localhost:13789` / `http://127.0.0.1:13789` instead of the legacy port 3000 entries.
- **Tray menu**: "Open MMO in Browser" falls back to `https://muzicai.ro` instead of `http://localhost:3000` when no `webAppUrl` is set (should never happen, but defends against corrupted store).

## 1.0.6 — LAN beacon + mDNS broadcast

- **Cross-device discovery (LAN beacon)**: at startup and every 5 minutes the companion now posts its LAN URL (e.g. `http://192.168.1.42:17899`) to the paired account via `POST /api/devices/announce`. The web app then exposes a per-user `/api/devices/peers` endpoint that the browser uses as a discovery fallback when loopback probing fails — so a tablet on the couch finds the desktop companion without manual config.
- **mDNS / Bonjour broadcast**: companion publishes `_mmo-companion._tcp` on the local network with a TXT record (`product`, `version`, `api`). Native MMO shells (TV, mobile) can now discover the companion without going through the cloud.
- **Network interface picking**: prefers the user's real Wi-Fi / Ethernet IP and skips virtual adapters (`vEthernet`, `vmnet`, `vbox`, `docker`, `WSL`, `Tailscale`, `utun`, `tap`) to avoid announcing useless container bridges.
- **Pairing**: the LAN URL is announced immediately after the user completes web-app pairing, not just on the periodic tick.

## 1.0.5 — manual update check button

- **UI**: added a small refresh button (↻) next to the version footer that triggers an on-demand update check. Surfaces "Checking… / Up to date / Downloading… / Update ready" inline so the user can pull a release immediately instead of waiting for the 4-hour background recheck.

## 1.0.4 — simplified main view + audio setup consolidation

- **UI**: removed the "Music Folders" section and the "Folders" stat from the main view. Library folders are managed end-to-end from the web app at https://muzicai.ro/devices (pick, scan, remove, watch toggle, per-folder progress), so the companion no longer duplicates that UI.
- **UI**: moved the "Physical Audio Devices" section and the live engine metrics widget into the Audio Setup view next to the Virtual Devices list. Audio inventory is now lazy-loaded the first time the user opens that view, so the main view paints faster on cold start.

## 1.0.3 — CORS allowlist always merges defaults

- **Fix**: `audioOriginAllowlist` now always merges in the built-in defaults (`https://muzicai.ro`, `https://*.muzicai.ro`, `http://localhost:3000`, `http://127.0.0.1:3000`) on top of whatever the user has stored. Previous behaviour was "replace with stored value", which meant any installation that had been pointed at a different webAppUrl in the past (e.g. local dev or a sibling brand) would CORS-block the production muzicai.ro origin until the user manually fixed it in settings.

## 1.0.2 — tray-only startup fix

- **Critical**: the local HTTP server (`127.0.0.1:17899`) now starts even when `startMinimized` is enabled. Previously the post-paint task queue — which boots the Express server, audio inventory, virtual-audio reconcile and cloud-sync loop — only drained when the window was actually shown. Users running in tray-only mode never had a reachable companion, so the web app couldn't auto-detect it and pairing never completed. The queue now drains immediately on `ready-to-show` regardless of window visibility.

## 1.0.1 — auto-update polish

- **One-click install**: added an "Install update & restart" button that appears on the auth screen as soon as a new version has finished downloading. Clicking it bypasses the OS update dialog and immediately runs the installer + relaunches the freshly-installed binary.
- **Force-show after update**: the first launch after an update now always shows the main window, even when the user has `startMinimized` enabled. The flag is cleared after one launch so subsequent normal starts honour the preference again. Users explicitly asked for the update — they expect to see the new version come up.
- **New IPC**: `updater:install` (manual install trigger) and reuses the existing `updater:status` / `updater:check`. Exposed on `window.mmo.installUpdateNow()` via the preload bridge.

CI / build fixes that unblock the release pipeline:

- **Root `prepare` script** rewritten to a cross-platform Node one-liner. The previous `husky || true` broke Windows installs (`'true' is not recognized…`) which is why the 1.0.0 Windows `.exe` was never uploaded to the GitHub Release.
- **Companion CI**: explicit `pnpm rebuild better-sqlite3 audify` step so the native bindings exist when the test suite touches the SQLite-backed library catalog. Previously `pnpm approve-builds || true` left the bindings uncompiled and `vitest` crashed on `Could not locate the bindings file`.

## 1.0.0 — first stable release

First version published under the `muzicai.ro` domain. From this release the companion is considered API-stable: the device-pairing handshake, the device-token format and the audio-engine HTTP surface (`/api/devices/probe`, `/api/audio/local`, `/api/audio/device/:id`, `/api/library/*`, `/api/sse`) will only change in backwards-compatible ways within the 1.x line.

Highlights of the 0.x → 1.0 journey:

- **CORS**: production allowlist now covers `https://muzicai.ro` and `https://*.muzicai.ro`; localhost / 127.0.0.1 still allowed for development.
- **Device pairing**: tokens are hashed (HMAC-SHA256 with `MMO_SECRET_KEY`) before being persisted; the encrypted plaintext is kept only for re-display in the device-management UI.
- **Settings**: `getSettings()` now honors the stored `webAppUrl` instead of hardcoding the brand; the in-tray "Open web app" button respects per-user overrides.
- **Auto-updater**: electron-updater wired to the GitHub release pipeline (`companion-release.yml`) for Windows (NSIS), macOS (dmg + zip auto-update channel), Linux (AppImage + deb + rpm).
- **Bundled assets**: the in-process Python analysis worker, ffmpeg + ffprobe binaries, and the rekordbox-pdb parser are shipped inside the app bundle so the user doesn't need a separate install.
- **Logging**: ring-buffer log accessible from the system tray via "Open log folder"; sensitive fields (tokens, full filepaths under `$HOME`) are redacted on export.

Tagging this version (`v1.0.0`) triggers `companion-release.yml`, which runs electron-builder for win / mac / linux and uploads the artifacts to the GitHub Release page.

## 0.9.x — see git history

Prior 0.9.x development is tracked in the root [`CHANGELOG.md`](../CHANGELOG.md) under the "Companion" sections of each session entry.
