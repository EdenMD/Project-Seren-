#!/usr/bin/env node
/**
 * cis.js - "Code Instant Sync"
 *
 * Pushes your LOCAL project folder to GitHub using Octokit (GitHub REST API),
 * without git and without cloning. Built for Termux, where a big repo makes
 * normal git/gh slow.
 *
 * How it works (one API round-trip per phase, ONE commit at the end):
 *   1. Ask GitHub for the remote file tree (file paths + blob SHAs) in one call.
 *   2. Hash every local file the same way git does (sha1 of "blob <size>\0<bytes>").
 *   3. Compare: only files whose hash differs (or are new) are uploaded.
 *   4. Create a tree + a single commit + move the branch to it.
 *
 * Setup (once):
 *   npm install
 *   export GITHUB_TOKEN=ghp_xxx          # needs "repo" (classic) or Contents: read/write (fine-grained)
 *   export GITHUB_REPO=MM2               # default: MM2
 *   export GITHUB_OWNER=your-user-or-org # optional, defaults to the owner of the token
 *   export GITHUB_BRANCH=master          # optional, defaults to the repo's default branch
 *
 * Usage:
 *   node cis.js                         # sync with a default commit message
 *   node cis.js -m "rename package"     # custom commit message
 *   node cis.js --dry-run               # show what WOULD change, touch nothing
 *   node cis.js --delete app/src/main/java/com/frogobox   # delete one remote file/folder (repeatable)
 *   node cis.js --prune                 # ALSO delete remote files that don't exist locally
 *   node cis.js --branch release/1.0    # override branch (created from default branch if missing)
 *
 * Safety:
 *   - The token is only read from the environment, never stored in a file.
 *   - Remote files missing locally are NOT deleted unless you pass --prune
 *     (so a trimmed local copy, e.g. without jars, can't wipe the repo).
 *   - Folders like .git, node_modules, build, .gradle are never uploaded.
 *     Add more in .cisignore (one path/pattern per line, # for comments).
 */

"use strict";

const fs = require("fs");
const path = require("path");
const crypto = require("crypto");

// ----------------------------------------------------------------------------
// Config
// ----------------------------------------------------------------------------

const ROOT = process.env.CIS_ROOT ? path.resolve(process.env.CIS_ROOT) : __dirname;
const CONCURRENCY = Number(process.env.CIS_CONCURRENCY || 6);
const MAX_FILE_BYTES = 90 * 1024 * 1024; // GitHub blob API limit is 100 MB

// Never uploaded, anywhere in the tree (matched against each path segment).
const ALWAYS_IGNORE_DIRS = new Set([
  ".git", "node_modules", ".gradle", "build", ".idea", ".cxx",
  ".externalNativeBuild", "captures",
]);
// Never uploaded (file names).
const ALWAYS_IGNORE_FILES = new Set([
  ".DS_Store", "local.properties", ".env", "Thumbs.db",
]);
// Remote-only folder written by the CI workflow; never prune it.
const PROTECTED_PREFIXES = ["buildActionResult/"];

function parseArgs(argv) {
  const out = { message: null, dryRun: false, prune: false, branch: null, deletes: [] };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === "-m" || a === "--message") out.message = argv[++i];
    else if (a === "--dry-run" || a === "-n") out.dryRun = true;
    else if (a === "--prune") out.prune = true;
    else if (a === "--delete" || a === "-d") out.deletes.push(String(argv[++i]).replace(/^\/|\/$/g, ""));
    else if (a === "--branch" || a === "-b") out.branch = argv[++i];
    else if (a === "-h" || a === "--help") {
      console.log(fs.readFileSync(__filename, "utf8").split("*/")[0].replace(/^\/\*\*?|\n \* ?|\n \*/g, "\n"));
      process.exit(0);
    } else {
      console.error(`Unknown option: ${a}`);
      process.exit(1);
    }
  }
  return out;
}

// ----------------------------------------------------------------------------
// Local file scanning
// ----------------------------------------------------------------------------

function loadCisIgnore() {
  const f = path.join(ROOT, ".cisignore");
  if (!fs.existsSync(f)) return [];
  return fs.readFileSync(f, "utf8").split(/\r?\n/)
    .map((l) => l.trim()).filter((l) => l && !l.startsWith("#"));
}

function globToRegex(g) {
  const esc = g.replace(/[.+^${}()|[\]\\]/g, "\\$&")
    .replace(/\*\*/g, "\u0000").replace(/\*/g, "[^/]*").replace(/\u0000/g, ".*");
  return new RegExp("^" + esc + "$");
}

function makeIgnoreFn(patterns) {
  const rules = patterns.map((p) => {
    const dirOnly = p.endsWith("/");
    const clean = p.replace(/^\//, "").replace(/\/$/, "");
    const anchored = p.startsWith("/") || clean.includes("/");
    return { re: globToRegex(clean), dirOnly, anchored };
  });
  return (rel, isDir) => rules.some((r) => {
    if (r.dirOnly && !isDir) return false;
    if (r.anchored) return r.re.test(rel);
    return rel.split("/").some((seg) => r.re.test(seg));
  });
}

function gitBlobSha(buf) {
  const h = crypto.createHash("sha1");
  h.update(`blob ${buf.length}\0`);
  h.update(buf);
  return h.digest("hex");
}

function scanLocal(isIgnored) {
  const files = new Map(); // relPath -> { abs, mode, size }
  (function walk(dir) {
    for (const ent of fs.readdirSync(dir, { withFileTypes: true })) {
      const abs = path.join(dir, ent.name);
      const rel = path.relative(ROOT, abs).split(path.sep).join("/");
      if (ent.isSymbolicLink()) continue;
      if (ent.isDirectory()) {
        if (ALWAYS_IGNORE_DIRS.has(ent.name) || isIgnored(rel, true)) continue;
        walk(abs);
      } else if (ent.isFile()) {
        if (ALWAYS_IGNORE_FILES.has(ent.name) || isIgnored(rel, false)) continue;
        const st = fs.statSync(abs);
        files.set(rel, { abs, size: st.size, mode: st.mode & 0o111 ? "100755" : "100644" });
      }
    }
  })(ROOT);
  return files;
}

// ----------------------------------------------------------------------------
// Helpers
// ----------------------------------------------------------------------------

async function withRetry(fn, label, tries = 4) {
  let delay = 1500;
  for (let i = 1; ; i++) {
    try {
      return await fn();
    } catch (e) {
      const status = e.status || 0;
      const retriable = status >= 500 || status === 403 || status === 429 || !status;
      if (!retriable || i >= tries) throw e;
      const wait = Number(e.response?.headers?.["retry-after"]) * 1000 || delay;
      console.warn(`  ! ${label} failed (${status || e.code || e.message}), retry ${i}/${tries - 1} in ${Math.round(wait / 1000)}s`);
      await new Promise((r) => setTimeout(r, wait));
      delay *= 2;
    }
  }
}

async function pool(items, limit, worker) {
  let idx = 0;
  const runners = Array.from({ length: Math.min(limit, items.length) }, async () => {
    while (idx < items.length) {
      const my = idx++;
      await worker(items[my], my);
    }
  });
  await Promise.all(runners);
}

// ----------------------------------------------------------------------------
// Main
// ----------------------------------------------------------------------------

async function main() {
  const args = parseArgs(process.argv.slice(2));

  const token = process.env.GITHUB_TOKEN || process.env.GH_TOKEN;
  if (!token) {
    console.error("Missing GITHUB_TOKEN. Run:  export GITHUB_TOKEN=ghp_yourtoken");
    process.exit(1);
  }
  const repo = process.env.GITHUB_REPO || "MM2";

  // @octokit/rest v20+ is ESM-only, so load it with dynamic import from this CommonJS file.
  let Octokit;
  try {
    ({ Octokit } = await import("@octokit/rest"));
  } catch (e) {
    console.error("Octokit not installed. Run:  npm install");
    process.exit(1);
  }
  const octokit = new Octokit({ auth: token, userAgent: "edentech-cis/1.0" });

  const owner = process.env.GITHUB_OWNER || (await octokit.rest.users.getAuthenticated()).data.login;

  const { data: repoInfo } = await withRetry(() => octokit.rest.repos.get({ owner, repo }), "get repo");
  const branch = args.branch || process.env.GITHUB_BRANCH || repoInfo.default_branch;
  console.log(`Repo   : ${owner}/${repo}`);
  console.log(`Branch : ${branch}`);

  // --- find (or create) the branch head ------------------------------------
  let headSha;
  try {
    const r = await octokit.rest.git.getRef({ owner, repo, ref: `heads/${branch}` });
    headSha = r.data.object.sha;
  } catch (e) {
    if (e.status !== 404) throw e;
    const base = await octokit.rest.git.getRef({ owner, repo, ref: `heads/${repoInfo.default_branch}` });
    headSha = base.data.object.sha;
    if (!args.dryRun) {
      await octokit.rest.git.createRef({ owner, repo, ref: `refs/heads/${branch}`, sha: headSha });
      console.log(`Created branch ${branch} from ${repoInfo.default_branch}`);
    } else {
      console.log(`(dry run) would create branch ${branch} from ${repoInfo.default_branch}`);
    }
  }
  const headCommit = (await octokit.rest.git.getCommit({ owner, repo, commit_sha: headSha })).data;

  // --- remote tree: path -> { sha, mode } ----------------------------------
  const { data: remoteTree } = await withRetry(
    () => octokit.rest.git.getTree({ owner, repo, tree_sha: headCommit.tree.sha, recursive: "true" }),
    "get tree"
  );
  if (remoteTree.truncated) {
    console.error("Remote tree is too large for one call (truncated). Aborting to stay safe.");
    process.exit(1);
  }
  const remote = new Map();
  for (const t of remoteTree.tree) if (t.type === "blob") remote.set(t.path, { sha: t.sha, mode: t.mode });

  // --- local scan + diff ----------------------------------------------------
  const isIgnored = makeIgnoreFn(loadCisIgnore());
  const local = scanLocal(isIgnored);

  const toUpload = [];   // new or changed
  const modeOnly = [];   // content same, exec bit differs
  let unchanged = 0;
  const tooBig = [];
  for (const [rel, info] of local) {
    if (info.size > MAX_FILE_BYTES) { tooBig.push(rel); continue; }
    const buf = fs.readFileSync(info.abs);
    const sha = gitBlobSha(buf);
    const r = remote.get(rel);
    // Zips/Termux often lose the executable bit; never downgrade a file that is 755 on GitHub (e.g. gradlew).
    if (r && r.mode === "100755") info.mode = "100755";
    if (!r) toUpload.push({ rel, ...info, sha, status: "A" });
    else if (r.sha !== sha) toUpload.push({ rel, ...info, sha, status: "M" });
    else if (r.mode !== info.mode) modeOnly.push({ rel, ...info, sha, status: "M" });
    else unchanged++;
  }
  const toDelete = [];
  if (args.prune) {
    for (const rel of remote.keys()) {
      if (local.has(rel)) continue;
      if (PROTECTED_PREFIXES.some((p) => rel.startsWith(p))) continue;
      if (rel.startsWith(".git/")) continue;
      toDelete.push(rel);
    }
  }
  // Targeted deletes: exact remote file, or everything under a remote folder.
  for (const d of args.deletes) {
    const hits = [...remote.keys()].filter((r) => r === d || r.startsWith(d + "/"));
    if (!hits.length) console.warn(`  ! --delete ${d}: nothing found on remote`);
    for (const h of hits) if (!toDelete.includes(h)) toDelete.push(h);
  }
  const missingLocally = [...remote.keys()].filter((p) => !local.has(p) && !PROTECTED_PREFIXES.some((x) => p.startsWith(x))).length;

  for (const f of tooBig) console.warn(`  ! skipped (over 90 MB): ${f}`);
  const changes = [...toUpload, ...modeOnly];
  for (const c of changes) console.log(`  ${c.status} ${c.rel}`);
  for (const d of toDelete) console.log(`  D ${d}`);
  console.log(`\n${changes.length} to push, ${toDelete.length} to delete, ${unchanged} unchanged` +
    (!args.prune && missingLocally ? `, ${missingLocally} remote-only file(s) left alone (use --prune to delete)` : ""));

  if (!changes.length && !toDelete.length) { console.log("Nothing to push."); return; }
  if (args.dryRun) { console.log("Dry run - nothing was changed."); return; }

  // --- upload blobs (parallel, only what changed) ---------------------------
  const entries = [];
  let done = 0;
  await pool(toUpload, CONCURRENCY, async (f) => {
    const content = fs.readFileSync(f.abs).toString("base64");
    const { data } = await withRetry(
      () => octokit.rest.git.createBlob({ owner, repo, content, encoding: "base64" }),
      `upload ${f.rel}`
    );
    entries.push({ path: f.rel, mode: f.mode, type: "blob", sha: data.sha });
    process.stdout.write(`\r  uploaded ${++done}/${toUpload.length}`);
  });
  if (toUpload.length) process.stdout.write("\n");
  for (const f of modeOnly) entries.push({ path: f.rel, mode: f.mode, type: "blob", sha: f.sha });
  for (const d of toDelete) entries.push({ path: d, mode: "100644", type: "blob", sha: null });

  // --- tree + commit + move branch -----------------------------------------
  const { data: newTree } = await withRetry(
    () => octokit.rest.git.createTree({ owner, repo, base_tree: headCommit.tree.sha, tree: entries }),
    "create tree"
  );
  const message = args.message || `cis: sync ${changes.length} changed file(s) from Termux`;
  const { data: commit } = await withRetry(
    () => octokit.rest.git.createCommit({ owner, repo, message, tree: newTree.sha, parents: [headSha] }),
    "create commit"
  );
  // force:false => if someone pushed meanwhile, this fails instead of overwriting their work.
  await octokit.rest.git.updateRef({ owner, repo, ref: `heads/${branch}`, sha: commit.sha, force: false });

  console.log(`\nDone. Commit ${commit.sha.slice(0, 7)} -> ${repoInfo.html_url}/commit/${commit.sha}`);
}

main().catch((e) => {
  console.error("\ncis failed:", e.status ? `HTTP ${e.status} - ${e.message}` : e.message);
  if (e.status === 401) console.error("Token rejected - check GITHUB_TOKEN.");
  if (e.status === 404) console.error("Not found - check GITHUB_OWNER / GITHUB_REPO and that the token can access the repo.");
  if (e.status === 422 && /fast forward/i.test(e.message)) console.error("Remote branch moved (e.g. CI pushed a commit). Just run cis again.");
  process.exit(1);
});
