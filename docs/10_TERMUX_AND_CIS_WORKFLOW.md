# 10 - Working from the phone: Termux, cis.js, tagging

The project is edited as zips delivered to the phone and pushed with `cis.js` (no git needed). Every push starts the build (doc 08).

## One-time setup
```
termux-setup-storage                 # makes ~/storage/downloads point at the phone's Download folder
pkg install nodejs unzip curl
cd ~/seren-work/Project-seren-
npm install                          # installs the GitHub client used by cis.js
export GITHUB_TOKEN=ghp_xxx          # a token with Contents: read + write on the repo (never commit it; keep it in ~/.bashrc)
export GITHUB_REPO=Project-Seren-    # note the capital S; cis.js defaults to "Project-seren-"
# optional: GITHUB_OWNER=EdenMD (defaults to the token's user), GITHUB_BRANCH=master (defaults to the repo's default branch)
```

## Push an update (the command used every time)
```
cd ~/seren-work/Project-seren- && unzip -o ~/storage/downloads/<ZIP NAME>.zip && export GITHUB_REPO=Project-Seren- && node cis.js -m "what changed"
```
* `unzip -o` overwrites files with the ones in the zip (paths inside the zip are repo-relative).
* `cis.js` hashes every local file, uploads only blobs GitHub does not have yet (cache: `~/.cis-uploaded.json`) and makes **one commit**.
* Nothing is deleted from GitHub unless you say so.

## Useful flags
| Command | Effect |
|---|---|
| `node cis.js --dry-run` | show what would change, touch nothing (do this first when unsure) |
| `node cis.js --delete tools/old_file.py` | delete a remote file or folder (repeatable); **also delete it locally first**, or the next push uploads it again |
| `node cis.js --prune` | delete remote files that do not exist locally (dangerous if your folder is incomplete) |
| `node cis.js --branch release/1.0` | push to another branch (created from the default if missing) |
| `.cisignore` | extra patterns never uploaded (e.g. `game/.godot/`, `game/assets/`); `.git`, `node_modules`, `build` are always skipped |
Limits: single files above 90 MB are refused (GitHub blob limit 100 MB). `PROTECTED_PREFIXES` in `cis.js` protects the CI-written folder.

## Delivered zips
Two kinds are produced: a **full** zip (whole repo) and an **update** zip (only files changed since the previous baseline).
Unzip either one over the project folder; unchanged files are skipped by `cis.js`. An update zip cannot express deletions:
list them with `--delete` as above.

## Tag a version
A *tag* is a permanent label on a commit (e.g. `v0.0.24`). Make it **after** the push has finished, so it points at the pushed commit.
```
cd ~/seren-work/Project-seren-
SHA=$(curl -s -H "Authorization: Bearer $GITHUB_TOKEN" https://api.github.com/repos/EdenMD/Project-Seren-/commits/master | grep -m1 '"sha"' | cut -d'"' -f4) && echo "commit: $SHA"
curl -s -X POST -H "Authorization: Bearer $GITHUB_TOKEN" https://api.github.com/repos/EdenMD/Project-Seren-/git/refs -d "{\"ref\":\"refs/tags/v0.0.24\",\"sha\":\"$SHA\"}"
```
* A good answer contains `"ref": "refs/tags/v0.0.24"`. `"Reference already exists"` means the tag exists (pick a new name; tags are not moved).
* The default branch of the repo is `master` (use `main` in the URL if you ever rename it).
* Tags starting with `v` do **not** start a build (`tags-ignore` in the workflow). The automatic releases are named `build-<n>`
  and only the newest 15 are kept; a plain git tag is never deleted by that cleanup. Do **not** create a GitHub *Release* for a
  version tag - the cleanup would remove it after 15 newer builds.
* Keep the tag name equal to the version in `export_presets.cfg` and `Game.VERSION`.
* List tags: `curl -s https://api.github.com/repos/EdenMD/Project-Seren-/tags | grep '"name"'`. Delete one:
  `curl -s -X DELETE -H "Authorization: Bearer $GITHUB_TOKEN" https://api.github.com/repos/EdenMD/Project-Seren-/git/refs/tags/v0.0.24`.

## Install a build on the phone
Open the newest release (`https://github.com/EdenMD/Project-Seren-/releases/latest`), download `Seren-arm64.apk`
(or `Seren-arm32.apk` on a 32-bit phone). Compare size and SHA-256 with the release notes. If Android says the package is invalid,
see [INSTALL_TROUBLESHOOTING](INSTALL_TROUBLESHOOTING.md). Debug-signed builds update in place as long as the version code goes up.

## Common problems
| Symptom | Cause / fix |
|---|---|
| `404` / `Not Found` from the API | wrong `GITHUB_REPO` case or missing token scope; the repo name is `Project-Seren-` |
| API `rate limit exceeded` | you are not sending the token; export `GITHUB_TOKEN` |
| `unzip: cannot find ... zip` | the download was renamed (`(1)`) or storage is not set up; `ls ~/storage/downloads \| grep -i seren` |
| A deleted file comes back | it still exists in your local folder; delete it locally and remotely |
| Build did not start | the push contained no changes, or you tagged with `v*` (tags never build); start it from the Actions tab (Run workflow) |
