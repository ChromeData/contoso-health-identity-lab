#!/usr/bin/env node
// =============================================================================
// setup.mjs - prepare ServiceNow HR Service Delivery as the lab's HR system.
// ADR 0038. Idempotent: a second run changes nothing and says so.
// -----------------------------------------------------------------------------
//   node lab/hris/servicenow/setup.mjs --dry-run   show what would change; write nothing
//   node lab/hris/servicenow/setup.mjs             make the instance match
//   node lab/hris/servicenow/setup.mjs --rotate    also give the integration user a new password
//
// What it makes (each "ensure" reads first, creates what is missing, fixes a
// field that differs, and leaves the rest alone):
//  1. The go-live load (lib/roster.mjs): departments, the job catalogue (HR
//     job profiles), one user + one HR profile + one primary job per worker
//     on hr_feed.csv, and the clip characters as pre-hires (no job yet).
//  2. The connector's least-privilege read path (lib/view.mjs): the database
//     view u_contoso_worker_feed (eight HR fields + join keys), the role
//     contoso_hr_feed_reader, two ACLs that let that role read the view,
//     two Deny-Unless ACLs that keep a holder of the role out of every
//     other table, and HR Core's job data filter pointed at a new security
//     attribute that lets the role through (HR Core's own attribute is not
//     changed). The ACL and attribute writes elevate to security_admin.
//  3. The integration user svc.hr-feed: identity type MACHINE (that is what
//     lets REST basic auth pass the instance's MFA rule for integrations),
//     web services only (no UI sign-in), with that one role. Its password
//     is made here, set on the instance, and kept ONLY in Windows
//     Credential Manager (contoso-lab-servicenow-hrfeed-<instance>). A run
//     checks the stored password with one REST call and makes a new one
//     only when that call fails, when there is none, or with --rotate.
//
// Writes go through the admin's hidden-browser session (lib/admin-session.mjs:
// REST basic auth as admin is refused on this instance; why: ADR 0038).
// The result is written to setup-record.json: every record the load owns,
// with its sys_id, and what this run changed. No secret is in that file.
//
// Needs: the instance awake, the admin password in Credential Manager,
// Playwright (lab/setup/signup-assist, or PLAYWRIGHT_FROM in a worktree).
// =============================================================================
import { readFileSync, writeFileSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { randomBytes } from 'node:crypto';
import { openAdminSession, credService, secretStore, INSTANCE, instanceName } from './lib/admin-session.mjs';
import { desiredState } from './lib/roster.mjs';
import { VIEW_NAME, VIEW_LABEL, VIEW_TABLES, ROLE } from './lib/view.mjs';
import { INTEGRATION_USER, fetchView } from '../connector/lib/servicenow.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const LAB = join(here, '..', '..');
const args = process.argv.slice(2);
const dryRun = args.includes('--dry-run');
const rotate = args.includes('--rotate');

const say = (l) => console.log(l);
export const PLATFORM_ROLE = 'snc_required_script_writer_permission';
// Tables that get the confinement rule by name ("*" covers the rest).
// [table, the application that owns it ('' = Global)].
const CONFINE_TABLES = [['*', ''], ['sn_hr_core_profile', 'sn_hr_core']];
const changes = [];
const inventory = {};
const own = (kind, key, sysId) => { (inventory[kind] ||= []).push({ key, sys_id: sysId }); };

const desired = desiredState({
  csvText: readFileSync(join(LAB, 'scripts', 'mock-hr', 'hr_feed.csv'), 'utf8'),
  clips: JSON.parse(readFileSync(join(here, 'clip-characters.json'), 'utf8')),
  rules: JSON.parse(readFileSync(join(LAB, 'iga', 'birthright-rules.json'), 'utf8')),
});

const s = await openAdminSession();
const enc = encodeURIComponent;
const get = async (table, query, fields) => (await s.api('GET', `/api/now/table/${table}?sysparm_display_value=false&sysparm_exclude_reference_link=true&sysparm_limit=10&sysparm_fields=${enc(['sys_id', ...fields].join(','))}&sysparm_query=${enc(query)}`)).result;

// Make one record match. query finds it; fields are what it must hold.
// Returns its sys_id (a placeholder in a dry run when it does not exist).
async function ensure(kind, label, table, query, fields, { createOnly = {}, scope = '' } = {}) {
  // scope: write from that application (a record about a scoped app's table).
  const write = (fn) => (scope ? s.inScope(scope, fn) : fn());
  const found = await get(table, query, Object.keys(fields));
  if (found.length > 1) throw new Error(`${kind} "${label}": ${found.length} records match (${table}?${query}). Fix by hand: the load expects one.`);
  if (!found.length) {
    changes.push({ kind, label, action: 'create' });
    say(`${dryRun ? 'WOULD CREATE' : 'CREATE'}  ${kind}: ${label}`);
    if (dryRun) { own(kind, label, '(new)'); return `(new ${kind} ${label})`; }
    const r = (await write(() => s.api('POST', `/api/now/table/${table}?sysparm_exclude_reference_link=true&sysparm_fields=sys_id`, { ...fields, ...createOnly }))).result;
    own(kind, label, r.sys_id);
    return r.sys_id;
  }
  const rec = found[0];
  const diff = Object.fromEntries(Object.entries(fields).filter(([k, v]) => String(rec[k] ?? '') !== String(v ?? '')));
  own(kind, label, rec.sys_id);
  if (Object.keys(diff).length) {
    changes.push({ kind, label, action: 'update', fields: Object.keys(diff) });
    say(`${dryRun ? 'WOULD UPDATE' : 'UPDATE'}  ${kind}: ${label} (${Object.keys(diff).join(', ')})`);
    if (!dryRun) await write(() => s.api('PATCH', `/api/now/table/${table}/${rec.sys_id}?sysparm_fields=sys_id`, diff));
  }
  return rec.sys_id;
}

try {
  say(`ServiceNow HR setup on ${INSTANCE}${dryRun ? ' (dry run)' : ''}`);

  // ---- 1. The go-live load ------------------------------------------------
  const dept = {};
  for (const d of desired.departments) dept[d] = await ensure('department', d, 'cmn_department', `name=${d}`, { name: d, description: 'Contoso Health (lab roster, lab/hris/servicenow)' });
  for (const j of desired.jobProfiles) await ensure('job profile', j.title, 'sn_hr_core_job_profile', `job_code=${j.code}`, { job_code: j.code, job_title: j.title });

  const user = {};
  const profile = {};
  for (const w of desired.workers) {
    user[w.employeeId] = await ensure('user', `${w.givenName} ${w.surname}`, 'sys_user', `user_name=${w.userName}`, {
      user_name: w.userName, first_name: w.givenName, last_name: w.surname, email: w.email,
      employee_number: w.employeeId, active: String(!w.leaver),
      department: w.preHire ? '' : dept[w.dept], title: w.jobTitle,
    });
  }
  for (const w of desired.workers) {
    // HR Core may make a profile by itself when a user is created; the
    // query finds it by user, so the load adopts it rather than adding one.
    profile[w.employeeId] = await ensure('HR profile', `${w.givenName} ${w.surname} (${w.employeeId})`, 'sn_hr_core_profile', `user=${user[w.employeeId]}`, {
      user: user[w.employeeId], employee_number: w.employeeId,
      employment_start_date: w.startDate, employment_end_date: w.endDate,
    });
  }
  for (const w of desired.workers.filter((x) => !x.preHire)) {
    const mgr = w.manager ? user[w.manager] : '';
    await ensure('primary job', `${w.givenName} ${w.surname}: ${w.jobTitle} (${w.dept})`, 'sn_hr_core_job', `hr_profile=${profile[w.employeeId]}^primary=true`, {
      hr_profile: profile[w.employeeId], user: user[w.employeeId], primary: 'true',
      department: dept[w.dept], business_title: w.jobTitle, job_code: desired.jobProfiles.find((j) => j.title === w.jobTitle).code,
      manager: mgr, job_start_date: w.startDate, job_end_date: w.endDate, job_active: String(!w.leaver),
    });
    if (!dryRun) await ensure('user manager', `${w.givenName} ${w.surname}`, 'sys_user', `sys_id=${user[w.employeeId]}`, { manager: mgr });
  }

  // ---- 2. The read path: view, role, ACLs -------------------------------
  const view = await ensure('view', VIEW_NAME, 'sys_db_view', `name=${VIEW_NAME}`, { name: VIEW_NAME, label: VIEW_LABEL, plural: VIEW_LABEL, view_acl_enforcement_model: '1', description: 'The eight HR fields the HR connector may read (lab/hris/servicenow/lib/view.mjs, ADR 0038).' });
  for (const t of VIEW_TABLES) {
    const vt = await ensure('view table', `${VIEW_NAME}.${t.prefix}`, 'sys_db_view_table', `view=${view}^variable_prefix=${t.prefix}`, {
      view, table: t.table, variable_prefix: t.prefix, order: String(t.order), left_join: String(t.leftJoin), where_clause: t.where, active: 'true',
    });
    for (const f of [...t.fields, ...t.keys]) await ensure(t.fields.includes(f) ? 'view field' : 'view join key', `${VIEW_NAME}.${t.prefix}_${f}`, 'sys_db_view_table_field', `view_table=${vt}^field=${f}`, { view_table: vt, table: t.table, field: f });
    // A field this load did not list must not be in the view (it would leak).
    if (!vt.startsWith('(new')) {
      const extra = (await get('sys_db_view_table_field', `view_table=${vt}`, ['field'])).filter((r) => !t.fields.includes(r.field) && !t.keys.includes(r.field));
      if (extra.length) throw new Error(`The view lists fields the load does not own: ${extra.map((r) => `${t.prefix}_${r.field}`).join(', ')}. Remove them by hand.`);
    }
  }
  const role = await ensure('role', ROLE, 'sys_user_role', `name=${ROLE}`, { name: ROLE, description: 'Read the HR worker feed view only (eight fields). The HR connector integration user holds it. ADR 0038.' });
  // The reader role contains no other role.
  if (!role.startsWith('(new')) {
    const contains = (await get('sys_user_role_contains', `role=${role}`, ['contains'])).length;
    if (contains) throw new Error(`${ROLE} contains ${contains} other role(s). Remove them: it must grant the view and nothing else.`);
  }
  const read = (await get('sys_security_operation', 'name=read', ['name']))[0]?.sys_id;
  const recordType = (await get('sys_security_type', 'name=record', ['name']))[0]?.sys_id;
  if (!read || !recordType) throw new Error('ACL operation "read" or type "record" not found.');
  // ACL writes need the elevated security_admin role (as in the UI).
  if (!dryRun) await s.elevate('security_admin');
  for (const name of [VIEW_NAME, `${VIEW_NAME}.*`]) {
    const acl = await ensure('ACL', `read ${name}`, 'sys_security_acl', `name=${name}^operation=${read}^type=${recordType}`, {
      name, operation: read, type: recordType, decision_type: 'allow', active: 'true', admin_overrides: 'true', advanced: 'false',
      description: `Only ${ROLE} reads the HR worker feed view (ADR 0038).`,
    });
    await ensure('ACL role', `read ${name} <- ${ROLE}`, 'sys_security_acl_role', `sys_security_acl=${acl}^sys_user_role=${role}`, { sys_security_acl: acl, sys_user_role: role });
  }

  // CONFINEMENT. Many tables have read rules any signed-in user meets
  // (measured as svc.hr-feed before this ACL: sys_user gave 661 users with
  // email, sn_hr_core_profile gave every employee number, cmn_department
  // every department). One Deny-Unless ACL on every table ("*") denies a
  // read to a holder of the reader role unless the table is the view. For
  // everyone else its script answers true, so nothing changes for them; the
  // admin role overrides it.
  // A table with its OWN Deny-Unless read rule does not reach the "*" rule
  // (measured: sn_hr_core_profile still gave employee numbers), so that
  // table gets the same rule by name. The live test reads a list of HR and
  // platform tables as the connector and fails if any gives a row.
  const CONFINE_MARK = '[contoso-hr-feed confinement]';
  for (const [table, scope] of CONFINE_TABLES) {
    if (scope && !dryRun) await s.elevate('security_admin');
    await ensure('ACL', `confine read ${table} to the view`, 'sys_security_acl', `name=${table}^operation=${read}^type=${recordType}^decision_type=deny^descriptionSTARTSWITH${CONFINE_MARK}`, {
      name: table, operation: read, type: recordType, decision_type: 'deny', active: 'true', admin_overrides: 'true', advanced: 'true',
      script: `// ${CONFINE_MARK} lab/hris/servicenow/setup.mjs, ADR 0038.\n// Holders of ${ROLE} may read ${VIEW_NAME} and nothing else.\nanswer = !gs.getUser().hasRole('${ROLE}') || current.getTableName() == '${VIEW_NAME}';`,
      description: `${CONFINE_MARK} Deny-Unless: a holder of ${ROLE} (the HR connector) reads only ${VIEW_NAME}. Everyone else: no effect.`,
    }, { scope });
  }

  // HR Core hides job records with a security data filter: "Filter
  // sn_hr_core_job records unless user has sn_hr_core.manager or
  // sn_hr_core.profile_reader roles" (security attribute
  // sn_hr_core__HrHasManagerOrProfileReader). A data filter works at query
  // level, so it also empties the view's job columns for the connector
  // (measured 2026-12-03: the platform applies it to the view as "job_sys_id
  // ISNULL OR job_user is me OR job_manager is me", so the view gave the
  // connector only the one worker with no job). Both of those HR roles read
  // far more than eight fields, so the connector does not get them.
  // The platform does not let an active, used attribute change its
  // condition (business rule "Allow description update in active SA"). So:
  // a NEW attribute = the same two HR roles OR the reader role, and the job
  // data filter points to it. HR Core's own attribute stays as shipped. It
  // lifts the job filter only; the job table's ACLs still refuse a direct
  // read (the live test proves it). To undo: point the filter back to
  // sn_hr_core__HrHasManagerOrProfileReader.
  const HR_ATTR = 'sn_hr_core__HrHasManagerOrProfileReader';
  const NEW_ATTR = 'contoso_HrJobReadersOrHrFeed';
  const hrAttr = (await get('sys_security_attribute', `name=${HR_ATTR}`, ['condition']))[0];
  const filter = (await get('sys_security_data_filter', 'table_name=sn_hr_core_job', ['security_attribute', 'mode', 'active']));
  if (!hrAttr || filter.length !== 1) throw new Error(`HR Core's job data filter or ${HR_ATTR} is not as measured on 2026-12-03 (attribute ${hrAttr ? 'found' : 'missing'}, ${filter.length} job filters). Re-read them before going on.`);
  const hrRoles = String(hrAttr.condition).replace(/\^EQ$/, '');
  if (!/^Role=[0-9a-f]{32}(\^ORRole=[0-9a-f]{32})*$/.test(hrRoles)) throw new Error(`${HR_ATTR} is no longer a list of roles (${hrAttr.condition}). Re-read it before going on.`);
  if (!dryRun) await s.elevate('security_admin');
  const newAttr = await ensure('security attribute', NEW_ATTR, 'sys_security_attribute', `name=${NEW_ATTR}`, {
    name: NEW_ATTR, label: 'HR job readers or the HR feed connector', type: 'compound', active: 'true',
    condition: `${hrRoles}^ORRole=${role}^EQ`,
    description: `User has sn_hr_core.manager, sn_hr_core.profile_reader or ${ROLE} (the HR connector, ADR 0038). Used by HR Core's sn_hr_core_job data filter only.`,
  });
  if (filter[0].security_attribute !== newAttr) {
    changes.push({ kind: 'job data filter', label: `sn_hr_core_job -> ${NEW_ATTR}`, action: 'update', fields: ['security_attribute'] });
    say(`${dryRun ? 'WOULD UPDATE' : 'UPDATE'}  job data filter: sn_hr_core_job unless ${NEW_ATTR} (was ${filter[0].security_attribute === hrAttr.sys_id ? HR_ATTR : filter[0].security_attribute})`);
    // The filter belongs to HR Core: change it from that application.
    if (!dryRun) await s.inScope('sn_hr_core', () => s.api('PATCH', `/api/now/table/sys_security_data_filter/${filter[0].sys_id}?sysparm_fields=sys_id`, { security_attribute: newAttr }));
  }
  own('job data filter', `sn_hr_core_job unless ${NEW_ATTR}`, filter[0].sys_id);

  // ---- 3. The integration user -------------------------------------------
  const svc = await ensure('integration user', INTEGRATION_USER, 'sys_user', `user_name=${INTEGRATION_USER}`, {
    user_name: INTEGRATION_USER, first_name: 'HR feed', last_name: 'connector', active: 'true', locked_out: 'false',
    identity_type: 'machine', internal_integration_user: 'true', web_service_access_only: 'true', password_needs_reset: 'false',
  });
  await ensure('user role', `${INTEGRATION_USER} <- ${ROLE}`, 'sys_user_has_role', `user=${svc}^role=${role}`, { user: svc, role });
  // It holds that role and nothing else. One exception, made by the
  // platform: every user who holds any role also inherits
  // snc_required_script_writer_permission ("Role Inheritance Map"; seen
  // 2026-12-03, even after a fresh grant of a role that contains nothing).
  // Its own description: a pre-requisite for writing scripts that "does not
  // grant write access ... on its own". The live test proves the user
  // cannot read the HR tables, so it changes nothing here.
  if (!svc.startsWith('(new')) {
    const roles = (await s.api('GET', `/api/now/table/sys_user_has_role?sysparm_display_value=true&sysparm_exclude_reference_link=true&sysparm_fields=role,inherited&sysparm_query=user=${svc}`)).result;
    const other = roles.filter((r) => r.role !== ROLE && !(r.role === PLATFORM_ROLE && r.inherited === 'true')).map((r) => r.role);
    if (other.length) throw new Error(`${INTEGRATION_USER} holds other roles too: ${other.join(', ')}. Remove them: the connector needs ${ROLE} only.`);
  }

  const service = credService('hrfeed');
  const { winRead, winWrite } = await secretStore();
  const stored = winRead(service, INTEGRATION_USER);
  let works = false;
  if (stored && !rotate && !dryRun) {
    try { await fetchView({ password: stored, pageSize: 1 }); works = true; } catch (e) { say(`The stored password does not work (${e.message.slice(0, 120)}).`); }
  }
  if (dryRun) say(stored ? 'Integration password: stored (checked on a real run).' : 'WOULD SET  integration user password (none stored).');
  else if (works) say('Integration password: stored and works (no change).');
  else {
    // Upper, lower, digit and symbol for any password policy; 32 random chars.
    const pw = `${randomBytes(24).toString('base64url')}Aa7!`;
    await s.api('PATCH', `/api/now/table/sys_user/${svc}?sysparm_input_display_value=true&sysparm_fields=sys_id`, { user_password: pw, password_needs_reset: 'false' });
    winWrite(service, INTEGRATION_USER, pw);
    changes.push({ kind: 'integration password', label: INTEGRATION_USER, action: stored ? 'rotate' : 'create' });
    say(`SET  integration user password (in Credential Manager: ${service}). Checking it ...`);
    let ok = false;
    for (let i = 0; i < 6 && !ok; i++) {
      try { await fetchView({ password: pw, pageSize: 1 }); ok = true; } catch (e) { if (i === 5) throw new Error(`The new password was set and stored, but REST still refuses it: ${e.message}`); await new Promise((r) => setTimeout(r, 5000)); }
    }
    say('The integration user reads the view over REST.');
  }

  // ---- The record ----------------------------------------------------------
  const counts = Object.fromEntries(Object.entries(inventory).map(([k, v]) => [k, v.length]));
  say(`${changes.length ? `${changes.length} change(s)${dryRun ? ' would be made' : ' made'}` : 'No change: the instance already matches'}. Records the load owns: ${Object.entries(counts).map(([k, v]) => `${v} ${k}`).join(', ')}.`);
  // Rewritten only when something changed, so a run that changes nothing
  // leaves the file (and git) alone too.
  const recordFile = join(here, 'setup-record.json');
  let old = null;
  try { old = JSON.parse(readFileSync(recordFile, 'utf8')); } catch { /* first run */ }
  const same = old && old.instance === INSTANCE && JSON.stringify(old.records) === JSON.stringify(inventory);
  if (!dryRun && (changes.length || !same)) {
    writeFileSync(recordFile, JSON.stringify({
      _comment: 'Written by setup.mjs: every record the ServiceNow HR load owns, and what the last run changed. No secret is in this file.',
      instance: INSTANCE, instanceName: instanceName(), lastRun: new Date().toISOString().replace(/\.\d+Z$/, 'Z'),
      lastRunChanges: changes, counts, records: inventory,
    }, null, 2) + '\n');
  }
} finally {
  await s.close();
}
