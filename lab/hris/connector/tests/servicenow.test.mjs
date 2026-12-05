// Tests for the ServiceNow HR source (ADR 0038): the view definition, the
// mapping from the view to the connector's rows, and the proof that a hire,
// a job change and a leaver made in ServiceNow HR give the SAME feed (and so
// the same SCIM payloads to Entra) as the same change made in OrangeHRM.
// No network: the ServiceNow answer is a recorded fixture
// (fixtures/servicenow-view-golive.json, recorded from dev467702 on
// 2026-12-03 as the integration user svc.hr-feed; fictional people).
//   node --test lab/hris/connector/tests/servicenow.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFile, writeFile, mkdtemp, rm } from 'node:fs/promises';
import { execFileSync } from 'node:child_process';
import { tmpdir } from 'node:os';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { parseFeed, serialiseFeed, reconcile, describe, FeedError, ORANGEHRM_WORDS } from '../lib/feed.mjs';
import { VIEW, VIEW_COLUMNS, SERVICENOW_WORDS, toHrisRows, fetchView, getWithRetry } from '../lib/servicenow.mjs';
import { SOURCES, sourceFor } from '../lib/sources.mjs';
import { VIEW_NAME, VIEW_TABLES, viewColumns, keyColumns } from '../../servicenow/lib/view.mjs';
import { desiredState, jobCode } from '../../servicenow/lib/roster.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const CSV = join(here, '..', '..', '..', 'scripts', 'mock-hr', 'hr_feed.csv');
const shipped = await readFile(CSV, 'utf8');
const FIXTURE = join(here, 'fixtures', 'servicenow-view-golive.json');
const recorded = JSON.parse(await readFile(FIXTURE, 'utf8')).result;
const TODAY = '2026-11-09';
const feed = () => parseFeed(shipped);

// The same worker as an OrangeHRM view row (connector.test.mjs's asView).
const asOrange = (w) => ({
  employee_id: w.employeeId, first_name: w.givenName, last_name: w.surname, department: w.dept,
  job_title: w.jobTitle, manager_id: w.manager || null, joined_date: w.startDate,
  termination_date: w.status === 'leaver' ? w.endDate : null,
});
// ... and as a ServiceNow view record (Table API JSON: '' for empty).
const asSnow = (o) => ({
  hrp_employee_number: o.employee_id, usr_first_name: o.first_name, usr_last_name: o.last_name,
  dep_name: o.department ?? '', job_business_title: o.job_title ?? '', mgp_employee_number: o.manager_id ?? '',
  hrp_employment_start_date: o.joined_date ?? '', hrp_employment_end_date: o.termination_date ?? '',
});
const snowRows = (records) => toHrisRows(records).rows;

// ---- The view ---------------------------------------------------------------

test('the view shows exactly the eight HR fields the connector reads; every other column is a join key', () => {
  assert.equal(VIEW_NAME, VIEW);
  assert.deepEqual([...viewColumns()].sort(), Object.values(VIEW_COLUMNS).sort());
  assert.equal(viewColumns().length, 8);
  // A view table with no field listed shows ALL its fields: every table lists some.
  for (const t of VIEW_TABLES) assert.ok(t.fields.length + t.keys.length > 0, t.prefix);
  // Join keys are record references or the primary-job flag, never HR data.
  assert.deepEqual(keyColumns().sort(), ['hrp_user', 'job_department', 'job_hr_profile', 'job_manager', 'job_primary', 'mgp_user']);
  const all = [...viewColumns(), ...keyColumns()].join(' ');
  assert.ok(!/birth|tax|salary|address|phone|email|ethnic|marital|national|bank|termination_.*reason/.test(all), all);
  // Booleans in a view where clause are 1 ("= true" matched nothing, measured).
  assert.match(VIEW_TABLES.find((t) => t.prefix === 'job').where, /job_primary = 1$/);
  // Every join column a where clause uses is listed (an unlisted one matches nothing, measured).
  const listed = new Set([...viewColumns(), ...keyColumns(), ...VIEW_TABLES.map((t) => `${t.prefix}_sys_id`)]);
  for (const t of VIEW_TABLES) for (const col of t.where.match(/\b[a-z]{3}_[a-z_]+\b/g) ?? []) assert.ok(listed.has(col), `${t.prefix}: ${col} is not listed`);
});

test('the connector asks the view for the eight fields only, as the integration user, and pages through it', async () => {
  const calls = [];
  const page = (n, from) => Array.from({ length: n }, (_, i) => ({ ...recorded[0], hrp_employee_number: String(500000 + from + i) }));
  const fetchImpl = async (url, init) => { calls.push({ url, init }); const off = Number(new URL(url).searchParams.get('sysparm_offset')); return new Response(JSON.stringify({ result: off === 0 ? page(2, 0) : page(1, 2) }), { status: 200 }); };
  const out = await fetchView({ instance: 'https://example.service-now.com', password: 'pw', fetchImpl, pageSize: 2 });
  assert.equal(out.length, 3);
  assert.equal(calls.length, 2);
  const u = new URL(calls[0].url);
  assert.equal(u.pathname, `/api/now/table/${VIEW}`);
  assert.deepEqual(u.searchParams.get('sysparm_fields').split(',').sort(), Object.values(VIEW_COLUMNS).sort());
  assert.equal(calls[0].init.headers.Authorization, `Basic ${Buffer.from('svc.hr-feed:pw').toString('base64')}`);
  assert.ok(!calls[0].url.includes('pw'), 'the password is never in the URL');
});

test('fails closed: a refused read throws (never "no workers"); a 500 is tried again, then throws', async () => {
  const answer = (status, body) => async () => new Response(body, { status });
  await assert.rejects(fetchView({ password: 'x', fetchImpl: answer(401, '{"error":{"message":"User Not Authenticated"}}') }), /401.*User Not Authenticated/);
  await assert.rejects(fetchView({ password: 'x', fetchImpl: answer(403, '{"error":{"message":"Operation Failed"}}') }), /403/);
  await assert.rejects(fetchView({ password: undefined, fetchImpl: answer(200, '{"result":[]}') }), /No password/);
  const noWait = { wait: async () => {}, tries: 3 };
  let n = 0;
  const flaky = async () => { n += 1; return n < 3 ? new Response('<html>500 snow_adc</html>', { status: 500 }) : new Response(JSON.stringify({ result: recorded }), { status: 200 }); };
  assert.equal((await fetchView({ password: 'x', fetchImpl: flaky, retry: noWait })).length, recorded.length);
  assert.equal(n, 3);
  await assert.rejects(fetchView({ password: 'x', fetchImpl: answer(500, '<html>snow_adc</html>'), retry: noWait }), /500 .*every try/);
  // A 4xx is not retried.
  let m = 0;
  await getWithRetry('u', {}, { fetchImpl: async () => { m += 1; return new Response('', { status: 403 }); }, wait: async () => {} });
  assert.equal(m, 1);
});

// ---- Go-live and the pre-hire -------------------------------------------------

test('go-live: the recorded ServiceNow view, read against the shipped feed, sends NOTHING; the pre-hire is held in ServiceNow words', () => {
  const out = reconcile(feed(), snowRows(recorded), TODAY, SERVICENOW_WORDS);
  assert.deepEqual(out.changes, []);
  assert.equal(serialiseFeed(out.feed), serialiseFeed(feed()));
  assert.deepEqual(out.held.map((h) => h.employeeId), ['400104']);
  assert.match(out.held[0].why, /HR profile is not finished/);
  assert.deepEqual(out.notInHris, []);
});

test('the recorded view and the OrangeHRM go-live rows are the same rows (one HR contract)', () => {
  const orange = feed().workers.map(asOrange).sort((a, b) => a.employee_id.localeCompare(b.employee_id));
  const snow = snowRows(recorded).filter((r) => r.employee_id !== '400104').sort((a, b) => a.employee_id.localeCompare(b.employee_id));
  assert.deepEqual(snow, orange);
});

test('the go-live load (roster.mjs) holds every feed worker once, leavers with an end date, and the clip pre-hire with no job', async () => {
  const clips = JSON.parse(await readFile(join(here, '..', '..', 'servicenow', 'clip-characters.json'), 'utf8'));
  const rules = JSON.parse(await readFile(join(here, '..', '..', '..', 'iga', 'birthright-rules.json'), 'utf8'));
  const d = desiredState({ csvText: shipped, clips, rules });
  assert.equal(d.workers.length, feed().workers.length + 1);
  assert.equal(new Set(d.workers.map((w) => w.employeeId)).size, d.workers.length);
  assert.equal(d.workers.filter((w) => w.endDate).length, feed().workers.filter((w) => w.status === 'leaver').length);
  const sam = d.workers.find((w) => w.employeeId === '400104');
  assert.deepEqual([sam.preHire, sam.dept, sam.jobTitle, sam.manager, sam.startDate, sam.userName], [true, '', '', '', '', 'sam.rivera']);
  assert.ok(d.jobProfiles.some((j) => j.title === 'Cloud Engineer'), 'HR can pick the clip job on camera');
  assert.equal(jobCode('Registered Nurse'), 'CH-REGISTERED-NURSE');
  assert.throws(() => desiredState({ csvText: shipped, clips: { preHires: [{ employeeId: '100492', givenName: 'Dana', surname: 'Okafor' }] }, rules }), /already on the roster/);
});

// ---- Same change, same feed, same payload --------------------------------------
// The sender (Invoke-InboundProvisioning.ps1, run by hr-feed.yml) builds each
// SCIM payload from the feed row ALONE. So the same feed bytes and the same
// commit line from both sources mean the same payloads to Entra and the same
// run summary. Each case below checks exactly that.

function both(changeOrange, changeSnow, today = TODAY) {
  const base = feed().workers.map(asOrange);
  const o = reconcile(feed(), changeOrange(base), today, ORANGEHRM_WORDS);
  const s = reconcile(feed(), snowRows(changeSnow(recorded)), today, SERVICENOW_WORDS);
  return { o, s };
}
function same({ o, s }) {
  assert.equal(serialiseFeed(s.feed), serialiseFeed(o.feed), 'the same feed bytes');
  assert.deepEqual(s.changes.map((c) => [c.kind, c.worker, c.write]), o.changes.map((c) => [c.kind, c.worker, c.write]));
  assert.deepEqual(s.changes.map(describe), o.changes.map(describe), 'the same commit line');
}

test('hire: HR adds the primary Job and manager to the pre-hire in ServiceNow -> the same joiner row as an OrangeHRM hire', () => {
  const SAM = { employee_id: '400104', first_name: 'Sam', last_name: 'Rivera', department: 'Information Technology', job_title: 'Cloud Engineer', manager_id: '400100', joined_date: TODAY, termination_date: null };
  const r = both((v) => [...v, SAM], (rec) => rec.map((x) => (x.hrp_employee_number === '400104' ? asSnow(SAM) : x)));
  same(r);
  assert.equal(r.s.changes.length, 1);
  assert.equal(describe(r.s.changes[0]), 'HR: hire Sam Rivera, Cloud Engineer (Information Technology)');
  assert.match(serialiseFeed(r.s.feed), /\n400104,Sam,Rivera,Information Technology,Cloud Engineer,400100,joiner,2026-11-09,\n$/);
});

test('a hire goes out once: a primary Job with no manager yet is held (ServiceNow words), then sent once the manager is saved', () => {
  const SAM = { employee_id: '400104', first_name: 'Sam', last_name: 'Rivera', department: 'Information Technology', job_title: 'Cloud Engineer', manager_id: null, joined_date: TODAY, termination_date: null };
  const noMgr = reconcile(feed(), snowRows(recorded.map((x) => (x.hrp_employee_number === '400104' ? asSnow(SAM) : x))), TODAY, SERVICENOW_WORDS);
  assert.deepEqual(noMgr.changes, []);
  assert.equal(noMgr.held[0].why, 'no manager on the primary Job yet');
  const done = reconcile(feed(), snowRows(recorded.map((x) => (x.hrp_employee_number === '400104' ? asSnow({ ...SAM, manager_id: '400100' }) : x))), TODAY, SERVICENOW_WORDS);
  assert.equal(done.changes.length, 1);
  assert.equal(reconcile(done.feed, snowRows(recorded.map((x) => (x.hrp_employee_number === '400104' ? asSnow({ ...SAM, manager_id: '400100' }) : x))), TODAY, SERVICENOW_WORDS).changes.length, 0, 'the next sync sends nothing');
});

test('job change: a new Department on the primary Job -> the same mover row as OrangeHRM', () => {
  const r = both((v) => v.map((x) => (x.employee_id === '100310' ? { ...x, department: 'Nursing' } : x)),
    (rec) => rec.map((x) => (x.hrp_employee_number === '100310' ? { ...x, dep_name: 'Nursing' } : x)));
  same(r);
  assert.equal(describe(r.s.changes[0]), 'HR: Marcus Bello moves from Registered Nurse (ICU) to Registered Nurse (Nursing)');
});

test('leaver: an Employment end date today -> the same leaver row; a future date waits for that day', () => {
  const today = both((v) => v.map((x) => (x.employee_id === '100488' ? { ...x, termination_date: TODAY } : x)),
    (rec) => rec.map((x) => (x.hrp_employee_number === '100488' ? { ...x, hrp_employment_end_date: TODAY } : x)));
  same(today);
  assert.equal(today.s.changes[0].kind, 'left');
  const later = both((v) => v.map((x) => (x.employee_id === '100488' ? { ...x, termination_date: '2026-11-20' } : x)),
    (rec) => rec.map((x) => (x.hrp_employee_number === '100488' ? { ...x, hrp_employment_end_date: '2026-11-20' } : x)));
  same(later);
  assert.deepEqual(later.s.changes.filter((c) => c.write), []);
  same(both((v) => v.map((x) => (x.employee_id === '100488' ? { ...x, termination_date: '2026-11-20' } : x)),
    (rec) => rec.map((x) => (x.hrp_employee_number === '100488' ? { ...x, hrp_employment_end_date: '2026-11-20' } : x)), '2026-11-20'));
});

test('rehire: HR clears the Employment end date of a leaver -> the same active row', () => {
  const r = both((v) => v.map((x) => (x.employee_id === '100205' ? { ...x, termination_date: null } : x)),
    (rec) => rec.map((x) => (x.hrp_employee_number === '100205' ? { ...x, hrp_employment_end_date: '' } : x)));
  same(r);
  assert.equal(r.s.changes[0].kind, 'rehired');
});

test('the same mass-change limit: 11 leavers in one ServiceNow sync write nothing and name ServiceNow', () => {
  const extra = Array.from({ length: 11 }, (_, i) => ({ employeeId: String(100600 + i), givenName: 'Test', surname: `Worker${'abcdefghijk'[i]}`, dept: 'Nursing', jobTitle: 'Registered Nurse', manager: '200015', status: 'active', startDate: '2024-01-01', endDate: '' }));
  const big = { ...feed(), workers: [...feed().workers, ...extra] };
  const rec = [...recorded, ...extra.map((w) => asSnow({ ...asOrange(w), termination_date: TODAY }))];
  assert.throws(() => reconcile(big, snowRows(rec), TODAY, SERVICENOW_WORDS), (e) => e instanceof FeedError && /11 leavers or job changes/.test(e.message) && /Check ServiceNow HR/.test(e.message));
});

test('two active primary jobs: the worker is held by the source, a due leaver still goes out', () => {
  const dana = recorded.find((x) => x.hrp_employee_number === '100488');
  const { rows, notes } = toHrisRows([...recorded, { ...dana, dep_name: 'ICU' }]);
  assert.equal(notes.length, 1);
  assert.match(notes[0].why, /more than one active primary Job/);
  const row = rows.find((r) => r.employee_id === '100488');
  assert.equal(row.department, null);
  assert.deepEqual(reconcile(feed(), rows, TODAY, SERVICENOW_WORDS).changes, []);
  const leaving = toHrisRows([...recorded.map((x) => (x.hrp_employee_number === '100488' ? { ...x, hrp_employment_end_date: TODAY } : x)), { ...dana, dep_name: 'ICU', hrp_employment_end_date: TODAY }]).rows;
  assert.equal(reconcile(feed(), leaving, TODAY, SERVICENOW_WORDS).changes[0].kind, 'left');
});

// ---- The switch and the logging -------------------------------------------------

test('the switch: both sources exist; OrangeHRM keeps its words and trailer; ServiceNow is the default', async () => {
  assert.deepEqual(Object.keys(SOURCES).sort(), ['orangehrm', 'servicenow']);
  assert.match(SOURCES.orangehrm.trailer, /^Entered in OrangeHRM/);
  assert.match(SOURCES.servicenow.trailer, /^Entered in ServiceNow HR/);
  assert.equal(SOURCES.orangehrm.words, ORANGEHRM_WORDS);
  assert.equal(sourceFor('nope'), undefined);
  const sync = await readFile(join(here, '..', 'sync.mjs'), 'utf8');
  assert.match(sync, /process\.env\.HR_SOURCE \|\| 'servicenow'/);
});

test('sync.mjs end to end on a recorded ServiceNow answer: same lines, same log, one commit to a local feed', async () => {
  const dir = await mkdtemp(join(tmpdir(), 'snow-sync-'));
  try {
    const feedFile = join(dir, 'hr_feed.csv');
    await writeFile(feedFile, shipped);
    const SAM = { employee_id: '400104', first_name: 'Sam', last_name: 'Rivera', department: 'Information Technology', job_title: 'Cloud Engineer', manager_id: '400100', joined_date: '2026-11-09', termination_date: null };
    const hired = join(dir, 'view.json');
    await writeFile(hired, JSON.stringify({ result: recorded.map((x) => (x.hrp_employee_number === '400104' ? asSnow(SAM) : x)) }));
    const run = (src) => execFileSync(process.execPath, [join(here, '..', 'sync.mjs'), '--source', src, '--store', `file:${feedFile}`], { encoding: 'utf8', env: { ...process.env, HR_SOURCE: '' } });
    const first = run(`servicenow-file:${FIXTURE}`);
    assert.match(first, /HR connector: ServiceNow HR -> file:/);
    assert.match(first, /HELD  Sam Rivera \(employee 400104\): the HR profile is not finished/);
    assert.match(first, /No change in ServiceNow HR \(14 records read, 1 held\)/);
    const second = run(`servicenow-file:${hired}`);
    assert.match(second, /SEND  hire Sam Rivera, Cloud Engineer \(Information Technology\)/);
    assert.match(second, /Written to the feed: commit local-1/);
    assert.match(await readFile(feedFile, 'utf8'), /\n400104,Sam,Rivera,Information Technology,Cloud Engineer,400100,joiner,/);
    assert.match(run(`servicenow-file:${hired}`), /No change in ServiceNow HR \(14 records read, 0 held\)/, 'sent once');
  } finally {
    await rm(dir, { recursive: true, force: true });
  }
});
