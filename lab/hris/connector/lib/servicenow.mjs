// =============================================================================
// servicenow.mjs - read ServiceNow HR Service Delivery's worker feed view
// (and nothing else). ADR 0038.
// -----------------------------------------------------------------------------
// HR works in ServiceNow HR Service Delivery (HR Core): an HR profile per
// worker (sn_hr_core_profile: employee number, employment start and end
// date), linked to the worker's user record (sys_user: first and last name)
// and a primary job (sn_hr_core_job: department, business title, manager).
//
// The connector signs in as its own integration user (setup.mjs makes it).
// That user has ONE role, contoso_hr_feed_reader, and that role can read ONE
// database view, u_contoso_worker_feed: the same eight HR fields per worker as
// the OrangeHRM view (lab/hris/orangehrm/connector-view.sql). ServiceNow's
// access controls refuse the HR tables themselves, so a date of birth, a
// national ID or a salary cannot reach the connector, whatever its code asks.
// The live test (tests/servicenow-live.test.mjs) proves both sides.
//
// The secret: Windows Credential Manager (contoso-lab-servicenow-hrfeed-
// <instance>) or, on a Mac, the login Keychain (same service name). It is
// read into memory only: never argv, never the environment, never printed.
//
// toHrisRows() is pure: it turns the view's JSON rows into the row shape
// lib/hris.mjs returns for OrangeHRM, so lib/feed.mjs (the rules) and
// everything after it do not change. One HR change in ServiceNow therefore
// makes the same feed row, and so the same SCIM payload to Entra, as the
// same change in OrangeHRM (tests/servicenow.test.mjs proves it).
// =============================================================================
import { execFile } from 'node:child_process';
import { join, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));

export const VIEW = 'u_contoso_worker_feed';
// The view's eight columns (lab/hris/servicenow/lib/view.mjs defines the
// view; prefixes: hrp = HR profile, usr = the worker's user, job = the
// primary job, dep = its department, mgp = the manager's HR profile).
// Key: the row shape of lib/hris.mjs.
export const VIEW_COLUMNS = {
  employee_id: 'hrp_employee_number',
  first_name: 'usr_first_name',
  last_name: 'usr_last_name',
  department: 'dep_name',
  job_title: 'job_business_title',
  manager_id: 'mgp_employee_number',
  joined_date: 'hrp_employment_start_date',
  termination_date: 'hrp_employment_end_date',
};
export const INTEGRATION_USER = 'svc.hr-feed';
export const DEFAULT_INSTANCE = 'https://dev467702.service-now.com';

export const instanceUrl = () => (process.env.SN_HR_INSTANCE || DEFAULT_INSTANCE).replace(/\/$/, '');
export const secretService = (instance = instanceUrl()) => `contoso-lab-servicenow-hrfeed-${new URL(instance).hostname.split('.')[0]}`;

// The words a HELD line uses: ServiceNow HR's own screens (HR profile, Job).
export const SERVICENOW_WORDS = {
  system: 'ServiceNow HR',
  jobUnfinished: 'the HR profile is not finished (a primary Job with Department and Business title, and the profile\'s Employment start date, are all needed)',
  badJobText: 'the Department or Business title has a character the feed cannot hold',
  noSupervisor: 'no manager on the primary Job yet',
  badEmployeeId: (id) => `the HR profile's Employee number "${id}" is not the 6-digit hospital number`,
};

const cell = (v) => (v === undefined || v === null || v === '' ? null : String(v));

// PURE. View rows (Table API JSON, display_value=false) -> { rows, notes }.
// rows: the lib/hris.mjs shape. notes: workers the source itself cannot
// read cleanly (for now: more than one active primary job). Such a worker
// keeps their name and dates but loses the job fields, so reconcile() holds
// a new hire; a due leaver still goes out (feed.mjs checks leavers first).
export function toHrisRows(records) {
  const byId = new Map();
  const notes = [];
  for (const r of records) {
    const row = Object.fromEntries(Object.entries(VIEW_COLUMNS).map(([k, col]) => [k, cell(r[col])]));
    if (row.joined_date) row.joined_date = row.joined_date.slice(0, 10);
    if (row.termination_date) row.termination_date = row.termination_date.slice(0, 10);
    const id = row.employee_id ?? '';
    const seen = byId.get(id);
    if (!seen) { byId.set(id, row); continue; }
    const same = ['department', 'job_title', 'manager_id'].every((k) => seen[k] === row[k]);
    if (!same && !seen.conflict) {
      Object.assign(seen, { department: null, job_title: null, manager_id: null, conflict: true });
      notes.push({ employeeId: id, who: `${row.first_name ?? ''} ${row.last_name ?? ''}`.trim(), why: 'the HR profile has more than one active primary Job; HR keeps one' });
    }
  }
  return { rows: [...byId.values()].map(({ conflict, ...r }) => r), notes };
}

// The integration user's password, from the OS secret store.
export async function integrationSecret(service = secretService(), account = INTEGRATION_USER) {
  if (process.platform === 'win32') {
    const { winRead } = await import(pathToFileURL(join(here, '..', '..', '..', 'scripts', 'demo', 'signin', 'store.mjs')).href);
    return winRead(service, account);
  }
  return new Promise((resolve) => {
    execFile('security', ['find-generic-password', '-s', service, '-a', account, '-w'], (err, stdout) => resolve(err ? null : String(stdout).replace(/\n$/, '')));
  });
}

// A GET is safe to repeat. The developer instance's load balancer
// ("snow_adc") answered about 4 in 10 requests with an instant 500 on
// 2026-12-03 (field notes, 12), so a 5xx is tried again a few times. Any
// other status, or a 5xx on every try, still throws.
export async function getWithRetry(url, init, { fetchImpl = fetch, tries = 5, waitMs = 1500, wait = (ms) => new Promise((r) => setTimeout(r, ms)) } = {}) {
  for (let i = 1; ; i++) {
    let res;
    try { res = await fetchImpl(url, { ...init, signal: AbortSignal.timeout(60000) }); } catch (e) { if (i >= tries) throw e; await wait(waitMs * i); continue; }
    if (res.status < 500 || i >= tries) return res;
    await wait(waitMs * i);
  }
}

// One Table API read of the view, in pages. fetchImpl is injectable for
// the recorded-fixture tests. Fails closed: any HTTP error throws, so a
// refused or broken read never looks like "no workers".
export async function fetchView({ instance = instanceUrl(), user = INTEGRATION_USER, password, fetchImpl = fetch, pageSize = 500, retry = {} } = {}) {
  if (!password) throw new Error(`No password for ${user} in the secret store (${secretService(instance)}). Run lab/hris/servicenow/setup.mjs.`);
  const auth = 'Basic ' + Buffer.from(`${user}:${password}`).toString('base64');
  const fields = Object.values(VIEW_COLUMNS).join(',');
  const out = [];
  for (let offset = 0; ; offset += pageSize) {
    const url = `${instance}/api/now/table/${VIEW}?sysparm_fields=${fields}&sysparm_display_value=false&sysparm_exclude_reference_link=true&sysparm_limit=${pageSize}&sysparm_offset=${offset}&sysparm_query=ORDERBYhrp_employee_number`;
    const res = await getWithRetry(url, { headers: { Authorization: auth, Accept: 'application/json' } }, { fetchImpl, ...retry });
    const text = await res.text();
    if (res.status !== 200) {
      let msg = text.slice(0, 160);
      try { const j = JSON.parse(text); msg = j.error?.message || msg; } catch { /* an HTML page: a sleeping instance */ }
      throw new Error(`ServiceNow HR answered ${res.status} for the worker view: ${msg}${res.status === 401 ? ' (wrong password, or the user is locked)' : ''}${res.status >= 500 ? ' on every try (the developer instance may be asleep: wake it in the developer portal)' : ''}`);
    }
    const page = JSON.parse(text).result ?? [];
    out.push(...page);
    if (page.length < pageSize) return out;
  }
}

// What sync.mjs calls: { rows (the lib/hris.mjs shape), notes (held by the source) }.
export async function readServiceNowHr(opts = {}) {
  const password = opts.password ?? await integrationSecret(secretService(opts.instance ?? instanceUrl()));
  return toHrisRows(await fetchView({ ...opts, password }));
}
