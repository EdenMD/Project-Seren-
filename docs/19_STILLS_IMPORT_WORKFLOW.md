# 19 - Importing story stills from the vitePlay asset pack (GitHub Actions)

The story pictures ("stills") are made outside this repo and delivered as zip packs in **`EdenMD/vitePlay`**.
This workflow downloads a pack, copies the stills that are **missing** here into `game/art/still/`, commits them and starts the APK build.
No phone, PC or manual copying needed.

## 1. What is in the pack

`seren_assets_v7_new_only.zip` (7 MB, in the root of `EdenMD/vitePlay`): `NOTES.txt` + `still/` with **23 stills**, WebP q88, **2400 x 1080** (about 300 - 365 KB each):

| Group | Files |
|---|---|
| Level 4 (fills the 2 pictures the story was missing) | `still_l04_03`, `still_l04_04` |
| Levels 5 - 10 | `l05_01..03`, `l06_01..03`, `l07_01`, `l07_03`, `l08_01..03`, `l09_01..03`, `l10_01..04` |
| Finale | `final_01..03` |

With our existing 26 (prologue 8, l01 6, l02 4, l03 5, l04_01/02, l07_02) that makes **49 stills = every still of Chapter One**.
Notes from the pack (`NOTES.txt`): `l09_02` = the Colossus; `l10_01` = Sentinel Prime; `l10_02` = archive recording with Elias and EIDOLON; `l10_04` = the facility exploding;
`final_02` = radio-static on black; `final_03` is a ruined night city (meant as an "empty dark title card" - darken it or regenerate it if you want it emptier); `l08_03` (Commander Lyra) is soft (enlarged from 1024 px).

## 2. Files

| File | Role |
|---|---|
| `.github/workflows/import-stills.yml` | The workflow |
| `.github/scripts/import_stills.py` | The importer (also runnable on any computer) |
| `tools/import_stills.json` | Settings: which repo / zip / folder / destination |

```json
{ "repo": "EdenMD/vitePlay", "ref": "HEAD", "zip": "seren_assets_v7_new_only.zip",
  "zip_folder": "still", "dest": "game/art/still", "overwrite": false }
```
`ref: "HEAD"` = the default branch of the source repo (a branch name or tag also works).

## 3. How to run it

| Way | Steps |
|---|---|
| **Automatically** | Push a change to `tools/import_stills.json`. The first push of this update does it (the workflow file and the json arrive together). For the next pack (say v8) edit `zip` in the json and push |
| **By hand** | GitHub -> **Actions** -> *Import stills (vitePlay asset pack)* -> **Run workflow**. Options: another `zip` path, `overwrite` (replace existing stills), `dry_run` (report only, change nothing), `build` (start the APK build afterwards, default on) |

When it finishes, open the run: the **Summary** tab shows a table of every file (size, KB, ADDED / kept existing / replaced), the stills the story uses that are still missing, and imported stills no scene uses yet.

## 4. What the workflow does, step by step

1. **Read settings** from `tools/import_stills.json` (dispatch inputs override the zip name and overwrite flag).
2. **Download** `https://raw.githubusercontent.com/<repo>/<ref>/<zip>` and test the zip. If the source repo is private, add a repository secret **`VITEPLAY_TOKEN`** (a token that can read that repo's contents); the workflow then uses the GitHub API instead.
3. **Import** (`import_stills.py`):
   * picks every `still/still_*.webp` in the zip (an extra top folder in the zip is fine; other names and paths are ignored);
   * opens every image with Pillow first - if **any** is corrupt, **nothing** is imported and the run fails with an error naming the file;
   * warns (does not fail) if a size is not 2400 x 1080 or a file is over 6 MB;
   * copies only the **missing** stills; existing files are never touched unless `overwrite` is on, so running it twice changes nothing;
   * cross-checks `game/scripts/story_data.gd` and warns about any still the story uses that does not exist.
4. **Commit and push** `game/art/still/` as `github-actions[bot]` (`git pull --rebase` first, so a push of yours in the meantime is safe). Nothing is committed when there is nothing new.
5. **Start the APK build** (`gh workflow run godot-android.yml`). This explicit step is needed because a push made by the workflow's own token does **not** start other workflows.

Permissions used: `contents: write` (commit) and `actions: write` (start the build).

## 5. Result you should see

* Commit: `assets: import 23 stills from EdenMD/vitePlay (seren_assets_v7_new_only.zip)`; `game/art/still/` goes from 26 to **49** files (about +7 MB in the repo).
* The two story pictures that were missing (`still_l04_03`, `still_l04_04`) now exist, so the level-4 story shows real art instead of the labelled placeholder.
* The other 21 stills are not used by any scene yet (levels 5 - 10 and the finale have no story data, doc 12). They are in the repo and ready: when you add a scene, reference it as
  `{"still": "still_l05_01", ...}` in `game/scripts/story_data.gd` (doc 04).
* APK size grows by roughly the size of the new files (the game loads stills from the APK; see the size table in doc 08).

## 6. Run the importer yourself (optional)

```bash
pip install pillow
python3 .github/scripts/import_stills.py --zip seren_assets_v7_new_only.zip --dry-run     # report only
python3 .github/scripts/import_stills.py --zip seren_assets_v7_new_only.zip                # really copy
```
Flags: `--dest game/art/still`, `--folder still` (folder inside the zip), `--overwrite`, `--root <repo>`.

## 7. Tested before delivery

Run against the real zip on a copy of the repo: dry run (26 stay 26), real import (26 -> 49, all 2400 x 1080), second run (0 changes), a zip with a corrupt member
(nothing imported, exit 1), a zip without stills (error), a zip with a wrapper folder (works), a non-zip (error), and the commit -> `pull --rebase` -> push sequence
against a remote that received another commit in between. The real download from `raw.githubusercontent.com` (HTTP 200, 7,050,589 bytes) and the workflow's own
shell steps were executed locally. What could **not** be tested here: the run on GitHub's servers itself (it needs this update pushed first).

## 8. Troubleshooting

| Symptom | Cause / fix |
|---|---|
| `curl: (22) ... 404` in *Download the zip* | wrong `zip` / `ref` in `tools/import_stills.json`, or the source repo is private -> add `VITEPLAY_TOKEN` |
| Run says "no still/still_*.webp files found" | the zip has a different folder name -> set `zip_folder` |
| "corrupt image(s) - nothing was imported" | re-export that file in the pack repo and run again |
| Push step fails (protected branch) | allow GitHub Actions to push, or run the importer by hand (section 6) and push with `cis.js` |
| No APK build after the import | you ran with `build` off, or the import found nothing new (no commit, no build) |
