// LIVE, read-only test of the connector's access in ServiceNow HR (ADR 0038).
// It signs in as the integration user svc.hr-feed (its password from
// Credential Manager or the Keychain) and proves both sides:
//   ALLOWED  the worker feed view, with the eight HR fields;
//   REFUSED  a birthday, a salary, the HR tables, the user and department
//            tables, and any write.
// It writes nothing. It SKIPS (it does not fail) when the password is not on
// this machine (CI) or the instance does not answer (asleep, reclaimed).
//   node --test lab/hris/connector/tests/servicenow-live.test.mjs
//   SN_HR_INSTANCE=https://devNNNNNN.service-now.com  (default: dev467702)
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { parseFeed } from '../lib/feed.mjs';
import { VIEW, VIEW_COLUMNS, INTEGRATION_USER, instanceUrl, secretService, integrationSecret, getWithRetry, toHrisRows } from '../lib/servicenow.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const INSTANCE = instanceUrl();
let auth = null;
let skip = false;

async function call(method, path, body) {
  const init = { method, headers: { Authorization: auth, Accept: 'application/json', 'Content-Type': 'application/json' }, body: body === undefined ? undefined : JSON.stringify(body) };
  const res = method === 'GET' ? await getWithRetry(`${INSTANCE}${path}`, init) : await fetch(`${INSTANCE}${path}`, { ...init, signal: AbortSignal.timeout(60000) });
  const text = await res.text();
  let json = null;
  try { json = JSON.parse(text); } catch { /* not JSON */ }
  return { status: res.status, json, text };
}
const rowsOf = (r) => (Array.isArray(r.json?.result) ? r.json.result : []);
// Refused = 401/403, or 200 with no row at all (ServiceNow removes the rows a
// user may not read; the count header may still show how many exist).
function assertRefused(r, what) {
  assert.ok(r.status === 403 || r.status === 401 || (r.status === 200 && rowsOf(r).length === 0), `${what}: expected refused, got ${r.status} with ${rowsOf(r).length} row(s)`);
}

before(async () => {
  let password = null;
  try { password = await integrationSecret(secretService(INSTANCE)); } catch { password = null; }
  if (!password) { skip = `no password for ${INTEGRATION_USER} on this machine (${secretService(INSTANCE)})`; return; }
  auth = 'Basic ' + Buffer.from(`${INTEGRATION_USER}:${password}`).toString('base64');
  try {
    const r = await call('GET', `/api/now/table/${VIEW}?sysparm_limit=1&sysparm_fields=${VIEW_COLUMNS.employee_id}`);
    if (r.status >= 500 || !r.json) skip = `the instance ${INSTANCE} does not answer (HTTP ${r.status}; asleep or reclaimed)`;
  } catch (e) { skip = `the instance ${INSTANCE} does not answer (${e.message})`; }
});

const live = (name, fn) => test(name, async (t) => { if (skip) { t.skip(skip); return; } await fn(); });

live('ALLOWED: the worker feed view gives every worker with exactly the eight HR fields', async () => {
  const fields = Object.values(VIEW_COLUMNS).join(',');
  const r = await call('GET', `/api/now/table/${VIEW}?sysparm_limit=500&sysparm_fields=${fields}&sysparm_display_value=false`);
  assert.equal(r.status, 200, r.text.slice(0, 200));
  const rows = rowsOf(r);
  assert.ok(rows.length > 0, 'the view gives rows');
  for (const row of rows) assert.deepEqual(Object.keys(row).sort(), Object.values(VIEW_COLUMNS).sort());
  const feed = parseFeed(await readFile(join(here, '..', '..', '..', 'scripts', 'mock-hr', 'hr_feed.csv'), 'utf8'));
  const ids = new Set(toHrisRows(rows).rows.map((x) => x.employee_id));
  for (const w of feed.workers) assert.ok(ids.has(w.employeeId), `worker ${w.employeeId} is in ServiceNow HR`);
  // Job data comes through (the job data filter lets the reader role pass).
  assert.ok(rows.some((x) => x[VIEW_COLUMNS.department] && x[VIEW_COLUMNS.job_title] && x[VIEW_COLUMNS.manager_id]), 'department, job title and manager are read');
});

live('REFUSED: a birthday, through the view or the HR profile', async () => {
  const v = await call('GET', `/api/now/table/${VIEW}?sysparm_limit=5&sysparm_fields=hrp_date_of_birth,hrp_national_tax_id_encrypted`);
  assert.ok(rowsOf(v).every((x) => !x.hrp_date_of_birth && !x.hrp_national_tax_id_encrypted), 'the view holds no birthday or tax id');
  assertRefused(await call('GET', '/api/now/table/sn_hr_core_profile?sysparm_limit=5&sysparm_fields=date_of_birth,employee_number'), 'HR profile birthday');
});

live('REFUSED: a salary and the other compensation and bank tables', async () => {
  const salary = await call('GET', '/api/now/table/sn_hr_core_salary?sysparm_limit=5');
  assert.equal(salary.status, 403, `salary: ${salary.status}`);
  for (const t of ['sn_hr_core_compensation', 'sn_hr_core_profile_bank_account', 'sn_hr_core_direct_deposit']) assertRefused(await call('GET', `/api/now/table/${t}?sysparm_limit=5`), t);
});

live('REFUSED: the tables behind the view and the platform tables (only the view is open)', async () => {
  for (const t of ['sn_hr_core_profile', 'sn_hr_core_job', 'sys_user', 'cmn_department', 'sys_user_has_role', 'incident']) {
    assertRefused(await call('GET', `/api/now/table/${t}?sysparm_limit=5`), t);
  }
});

live('REFUSED: any write, even to the view', async () => {
  assert.ok([400, 401, 403, 405].includes((await call('POST', `/api/now/table/${VIEW}`, { hrp_employee_number: '999999' })).status), 'write to the view');
  const me = await call('POST', '/api/now/table/sys_user', { user_name: 'should.not.exist' });
  assert.ok([401, 403].includes(me.status), `create a user: ${me.status}`);
});
