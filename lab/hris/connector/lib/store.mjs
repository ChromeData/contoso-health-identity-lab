// =============================================================================
// store.mjs - the connector's outbox (the feed file), and how it hears back.
// -----------------------------------------------------------------------------
// GitHubStore (the lab): the feed file on the hr-feed branch, read and
// written through the GitHub contents API with the `gh` CLI. Each sync that
// changes a worker is one commit. That commit is the outbound integration
// event: hr-feed.yml runs on it, signs in as HR-SYNC over GitHub OIDC (no
// secret) and sends only the changed workers to Entra's API-driven inbound
// provisioning API (bulkUpload). Why this route and not a direct call with
// a stored secret: ADR 0028, "Decision 3".
//
// Optimistic concurrency: the write carries the file's blob sha, so a write
// made on an old read cannot overwrite a newer file (GitHub answers 409; the
// connector re-reads on its next cycle).
//
// WHO WRITES (karen-review round 2, R10; owner decision 2026-11-08): `gh`
// on the connector host (the Windows PC since 2026-11-16; the Mac before)
// signs in ONLY as the lab bot (a GitHub App). So `gh` runs
// through lab/scripts/operator/github-bot/bot-gh, which mints a 1-hour
// installation token for THIS repo only from the App key in Credential
// Manager (the Keychain on a Mac). That bot also authors and merges the
// Terraform PRs: ADR 0038, risks (added 2026-12-05).
// The commit author is the bot, not the owner, and there is no long-lived
// personal token. There is no fallback to a plain `gh` login: if the bot
// cannot sign in, the save fails and says so (fail closed).
// No token passes through this process's argv: bot-gh hands it to gh in the
// child's environment. The request body goes over stdin.
//
// FileStore: a local file, for tests and an offline rehearsal. It sends
// nothing anywhere.
// =============================================================================
import { execFile } from 'node:child_process';
import { readFile, writeFile } from 'node:fs/promises';
import { createHash } from 'node:crypto';
import { fileURLToPath } from 'node:url';

const digest = (t) => createHash('sha256').update(t).digest('hex');

export const ROSTER_PATH = 'lab/scripts/mock-hr/hr_feed.csv';

export const BOT_GH = fileURLToPath(new URL('../../../scripts/operator/github-bot/bot-gh', import.meta.url));

function gh(args, input) {
  return new Promise((resolve, reject) => {
    const child = execFile(BOT_GH, ['gh', ...args], { maxBuffer: 8 * 1024 * 1024 }, (err, stdout, stderr) => {
      if (err) { err.stderr = String(stderr); return reject(err); }
      resolve(String(stdout));
    });
    if (input !== undefined) child.stdin.end(input); else child.stdin.end();
  });
}

export class GitHubStore {
  constructor({ repo, branch = 'hr-feed', path = ROSTER_PATH, run = gh, trailer = 'Entered in OrangeHRM; written by the HR connector (lab/hris/connector).' }) {
    Object.assign(this, { repo, branch, path, run, trailer });
  }

  async read() {
    const out = await this.run(['api', `repos/${this.repo}/contents/${this.path}?ref=${encodeURIComponent(this.branch)}`]);
    const j = JSON.parse(out);
    return { text: Buffer.from(j.content, 'base64').toString('utf8'), version: j.sha };
  }

  async write(text, version, message) {
    const body = JSON.stringify({
      message: `${message}\n\n${this.trailer}`,
      content: Buffer.from(text, 'utf8').toString('base64'),
      sha: version,
      branch: this.branch,
    });
    try {
      const out = await this.run(['api', '-X', 'PUT', `repos/${this.repo}/contents/${this.path}`, '--input', '-'], body);
      const j = JSON.parse(out);
      return { commit: j.commit.sha, at: j.commit.committer?.date ?? new Date().toISOString() };
    } catch (e) {
      if (/HTTP 409|HTTP 422.*sha|does not match/i.test(e.stderr ?? '')) { const c = new Error('conflict'); c.conflict = true; throw c; }
      throw e;
    }
  }

  // The delivery status of one outbox commit: the hr-feed run on that
  // commit (push runs only: a manual dry run on the same commit sends
  // nothing and must never read as delivered).
  async delivery(commit) {
    const out = await this.run(['api', `repos/${this.repo}/actions/workflows/hr-feed.yml/runs?head_sha=${commit}&event=push&per_page=1`]);
    const r = JSON.parse(out).workflow_runs?.[0];
    if (r && r.status !== 'completed') return { state: 'sending', run: r.html_url };
    // A green run means Microsoft accepted the change (202) and logged no
    // failure while the run waited. It does NOT mean Microsoft confirmed it:
    // Write-HrFeedSummary.ps1 stays green when the provisioning log is not
    // readable or has no entry yet. So the state is 'accepted', never
    // 'delivered'; the confirmation is IT's to read in the provisioning log.
    if (r?.conclusion === 'success') return { state: 'accepted', run: r.html_url, finishedAt: r.updated_at };
    // This save's own run failed, was cancelled (superseded in the queue),
    // or has not appeared. hr-feed.yml sends everything since the last
    // successful send, so a LATER successful push run whose commit contains
    // this save has sent it. Then the save is accepted, not failed.
    const later = await this.laterSend(commit);
    if (later) return { state: 'accepted', via: 'later', run: later.html_url, finishedAt: later.updated_at };
    if (!r) return { state: 'queued' };
    return { state: 'failed', run: r.html_url, finishedAt: r.updated_at };
  }

  // The newest successful hr-feed push run, if its commit contains `commit`
  // (compare: identical or ahead). Null when there is none or it does not.
  async laterSend(commit) {
    const out = await this.run(['api', `repos/${this.repo}/actions/workflows/hr-feed.yml/runs?branch=${encodeURIComponent(this.branch)}&event=push&status=success&per_page=1`]);
    const ok = JSON.parse(out).workflow_runs?.[0];
    if (!ok || !ok.head_sha) return null;
    if (ok.head_sha === commit) return ok;
    const cmp = JSON.parse(await this.run(['api', `repos/${this.repo}/compare/${commit}...${ok.head_sha}`, '--jq', '{status: .status}']));
    return cmp.status === 'ahead' || cmp.status === 'identical' ? ok : null;
  }

}

export class FileStore {
  constructor({ file }) { this.file = file; this.commits = 0; }
  async read() { const text = await readFile(this.file, 'utf8'); return { text, version: digest(text) }; }
  async write(text, version) {
    const cur = await readFile(this.file, 'utf8');
    if (digest(cur) !== version) { const c = new Error('conflict'); c.conflict = true; throw c; }
    await writeFile(this.file, text);
    this.commits += 1;
    return { commit: `local-${this.commits}`, at: new Date().toISOString() };
  }
  async delivery() { return { state: 'local', note: 'Rehearsal store: nothing is sent.' }; }
}
