# Hosting chapters and live events

The game reads ONE file, `content.json`, and shows what is in it. Nothing else is needed server-side
for events and downloadable chapters.

## 1. Create a public content repo
Make a new **public** GitHub repo, e.g. `seren-content` (your game repo can stay private).

* `content.json`            -> served by GitHub Pages (Settings -> Pages -> deploy from `main`).
  URL looks like `https://YOUR_NAME.github.io/seren-content/content.json`
* chapter packs (`ch2.pck`)  -> attach to a **Release** of that repo (bare files, up to 2 GB each).
* event images              -> put in the repo (e.g. `events/dawnbreak.webp`) and link with the Pages URL.

Then set `MANIFEST_URL` in `game/scripts/content.gd` to the Pages URL of `content.json` and push a new build.
Until it is set, the game uses the bundled sample (`game/data/content_sample.gd`).

## 2. content.json format
```json
{
  "version": 1,
  "events": [
    {
      "id": "ev_dawnbreak",
      "title": "OPERATION DAWNBREAK",
      "subtitle": "Hold the line until first light",
      "description": "Short text shown on the event page.",
      "image": "https://YOUR_NAME.github.io/seren-content/events/dawnbreak.webp",
      "start": "2026-12-20T00:00:00",
      "end":   "2026-12-27T00:00:00",
      "reward_credits": 500,
      "reward_shards": 25,
      "leaderboard_url": "",
      "mission_ready": false,
      "sample_scores": [{"name": "Kestrel", "score": 48200}]
    }
  ],
  "chapters": [
    {
      "id": "ch2", "title": "CHAPTER TWO", "size_mb": 120,
      "url": "https://github.com/YOUR_NAME/seren-content/releases/download/ch2-v1/ch2.pck",
      "sha256": "hex checksum of ch2.pck"
    }
  ]
}
```
Times are UTC. An event shows on the menu while `start <= now < end`; no events = the big logo is shown.
A chapter shows DOWNLOAD while `url` is filled in; the file is checked against `sha256` before it is used.

## 3. Leaderboards
`leaderboard_url` must return a JSON list: `[{"name":"Kestrel","score":48200}, ...]`.
Until a score server exists the page shows `sample_scores` and the player's best score on the device.
A real world ranking needs a small score service (e.g. Supabase or Firebase free tier) - we pick one when the first
event mission is built. Scores sent from a phone can be faked, so the server must validate them.

## 4. Making a chapter pack
Chapter packs are Godot resource packs (`.pck`) containing scenes, images, audio and story data
(`godot --headless --export-pack "Android-arm64" ch2.pck`). Keep the game logic in the app itself.
