#!/usr/bin/env node
// =============================================================================
// hr-actions.mjs - rehearse HR's work in ServiceNow HR without a person.
// The ServiceNow counterpart of orangehrm/hr-clicks.mjs. ADR 0038.
// -----------------------------------------------------------------------------
//   node hr-actions.mjs hire  --id 400104 --job "Cloud Engineer" --dept "Information Technology" --manager 400100 [--start YYYY-MM-DD] [--no-manager]
//   node hr-actions.mjs move  --id 400104 [--job "IAM Engineer"] [--dept ICU]
//   node hr-actions.mjs leave --id 400104 --date YYYY-MM-DD
//   node hr-actions.mjs reset --id 400104     (a clip pre-hire only: back to "no job yet")
//
// It saves the same records HR saves in the HR Agent Workspace: the HR
// profile's Employment start / end date and the PRIMARY Job (Department,
// Business title, Manager). It prints the UTC time of the save that
// finishes the task (the start of a timing). On camera, HR does these in
// the ServiceNow screens; this is for rehearsals and the live test run.
// It writes as the admin through the hidden-browser session
// (lib/admin-session.mjs), never as the connector's user, which can only read.
// =============================================================================
import { readFileSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { openAdminSession } from './lib/admin-session.mjs';
import { jobCode } from './lib/roster.mjs';
import { hospitalToday } from '../connector/lib/feed.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const [action, ...rest] = process.argv.slice(2);
const opt = (n, d = '') => { const i = rest.indexOf(n); return i >= 0 ? rest[i + 1] : d; };
const id = opt('--id');
if (!['hire', 'move', 'leave', 'reset'].includes(action) || !/^\d{6}$/.test(id)) {
  console.error('usage: hr-actions.mjs hire|move|leave|reset --id <6-digit employee number> [options] (see the header)');
  process.exit(2);
}
const preHires = JSON.parse(readFileSync(join(here, 'clip-characters.json'), 'utf8')).preHires.map((p) => p.employeeId);
if (action === 'reset' && !preHires.includes(id)) { console.error(`reset is for the clip pre-hires only (${preHires.join(', ')}).`); process.exit(2); }

const s = await openAdminSession();
const enc = encodeURIComponent;
const one = async (table, query, fields) => {
  const r = (await s.api('GET', `/api/now/table/${table}?sysparm_exclude_reference_link=true&sysparm_display_value=false&sysparm_limit=2&sysparm_fields=${enc(fields)}&sysparm_query=${enc(query)}`)).result;
  if (r.length > 1) throw new Error(`${table}: more than one record for ${query}`);
  return r[0] ?? null;
};
const need = (v, what) => { if (!v) throw new Error(`${what} not found.`); return v; };
const saved = (what) => console.log(`${new Date().toISOString().replace(/\.\d+Z$/, 'Z')}  SAVED  ${what}`);

try {
  const profile = need(await one('sn_hr_core_profile', `employee_number=${id}`, 'sys_id,user,employment_start_date,employment_end_date'), `HR profile ${id}`);
  const job = await one('sn_hr_core_job', `hr_profile=${profile.sys_id}^primary=true`, 'sys_id,department,business_title,manager');
  const dept = async (name) => need(await one('cmn_department', `name=${name}`, 'sys_id'), `department ${name}`).sys_id;
  const mgrUser = async (num) => need(await one('sn_hr_core_profile', `employee_number=${num}`, 'user'), `manager ${num}`).user;

  if (action === 'hire') {
    const start = opt('--start', hospitalToday());
    if (profile.employment_start_date !== start) await s.api('PATCH', `/api/now/table/sn_hr_core_profile/${profile.sys_id}`, { employment_start_date: start });
    const fields = { hr_profile: profile.sys_id, user: profile.user, primary: 'true', job_active: 'true', department: await dept(opt('--dept')), business_title: opt('--job'), job_code: jobCode(opt('--job')), job_start_date: start, manager: rest.includes('--no-manager') ? '' : await mgrUser(opt('--manager')) };
    if (job) await s.api('PATCH', `/api/now/table/sn_hr_core_job/${job.sys_id}`, fields); else await s.api('POST', '/api/now/table/sn_hr_core_job', fields);
    saved(`hire ${id}: primary Job ${opt('--job')} (${opt('--dept')})${fields.manager ? ', manager set' : ', NO manager yet'}, start ${start}`);
  } else if (action === 'move') {
    const j = need(job, `primary Job of ${id}`);
    const fields = {};
    if (opt('--dept')) fields.department = await dept(opt('--dept'));
    if (opt('--job')) Object.assign(fields, { business_title: opt('--job'), job_code: jobCode(opt('--job')) });
    await s.api('PATCH', `/api/now/table/sn_hr_core_job/${j.sys_id}`, fields);
    saved(`move ${id}: ${Object.keys(fields).join(', ')}`);
  } else if (action === 'leave') {
    const date = need(opt('--date'), '--date');
    await s.api('PATCH', `/api/now/table/sn_hr_core_profile/${profile.sys_id}`, { employment_end_date: date });
    if (job) await s.api('PATCH', `/api/now/table/sn_hr_core_job/${job.sys_id}`, { job_end_date: date });
    saved(`leave ${id}: Employment end date ${date}`);
  } else {
    if (job) await s.api('DELETE', `/api/now/table/sn_hr_core_job/${job.sys_id}`);
    await s.api('PATCH', `/api/now/table/sn_hr_core_profile/${profile.sys_id}`, { employment_start_date: '', employment_end_date: '' });
    await s.api('PATCH', `/api/now/table/sys_user/${profile.user}`, { department: '', title: '', manager: '', active: 'true' });
    saved(`reset ${id}: pre-hire again (no primary Job, no dates)`);
  }
} finally {
  await s.close();
}
