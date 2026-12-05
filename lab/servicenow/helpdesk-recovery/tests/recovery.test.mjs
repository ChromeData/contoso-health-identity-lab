// Offline tests for the help-desk recovery check (ADR 0042): the script
// include and the business rule run in a node:vm sandbox with small fakes of
// the ServiceNow globals. No instance, no tenant.
//   node --test lab/servicenow/helpdesk-recovery/tests/recovery.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const INCLUDE = fs.readFileSync(path.join(HERE, '..', 'ContosoRecoveryVerification.js'), 'utf8');
const RULE = fs.readFileSync(path.join(HERE, '..', 'br_recovery_verified.js'), 'utf8');
const plain = (o) => JSON.parse(JSON.stringify(o));

const HR = { phone: '+1 (555) 010-2000', manager_phone: '+1 555 010 3000', unit_phone: '555-010-4000' };

function sandbox(extra = {}) {
  const ctx = {
    Class: { create: () => function () { this.initialize && this.initialize.apply(this, arguments); } },
    ...extra,
  };
  vm.createContext(ctx);
  vm.runInContext(INCLUDE, ctx);
  return ctx;
}
const check = (inc, hr = HR) => plain(vm.runInContext('new ContosoRecoveryVerification().check(inc, hr)', Object.assign(sandbox(), { inc, hr })));

// A V2 recovery done the right way.
const good = {
  u_target_upn: 'nora.diaz@contosohealthlab.com', u_target_privileged: false, u_recovery_level: 'V2',
  u_callback_source: 'hr_record', u_callback_number: '5550102000', u_callback_reached: true,
  u_manager_confirmed: true, u_manager_callback_number: '+1-555-010-3000', u_presence_check: 'video',
  u_tap_delivery: 'manager', u_caller_pressure: false, u_verified_by: 'u-raj', caller_id: 'u-nora',
};

test('V2 done by the procedure is verified', () => {
  const r = check(good);
  assert.equal(r.ok, true, r.reasons.join(' | '));
  assert.equal(r.level, 'V2');
});

test('V2-C: unit number and charge nurse in person', () => {
  const r = check({ ...good, u_recovery_level: 'V2-C', u_callback_number: '555 010 4000', u_unit_confirmed: true, u_tap_delivery: 'charge_nurse', u_manager_confirmed: false, u_presence_check: '' });
  assert.equal(r.ok, true, r.reasons.join(' | '));
});

const refusals = [
  ['WRONG CASE: the caller gave the callback number', { u_callback_source: 'caller_supplied' }, /HR record, not from the caller/],
  ['WRONG CASE: caller ID used as the callback', { u_callback_source: 'caller_id' }, /HR record/],
  ['WRONG CASE: the callback number is not the HR number', { u_callback_number: '5559999999' }, /does not match the HR record/],
  ['WRONG CASE: the callback did not reach the person', { u_callback_reached: false }, /did not reach/],
  ['WRONG CASE: no manager confirmation for V2', { u_manager_confirmed: false }, /manager must confirm/],
  ['WRONG CASE: no video or in-person check', { u_presence_check: '' }, /live video call/],
  ['WRONG CASE: TAP read out to the caller', { u_tap_delivery: 'caller' }, /never read out to the caller/],
  ['WRONG CASE: a privileged target', { u_target_privileged: true }, /transfer to IAM L2/],
  ['WRONG CASE: a break-glass account', { u_target_upn: 'bg-admin-01@contosohealthlab.com' }, /Break-glass/],
  ['WRONG CASE: V1 asks for a TAP', { u_recovery_level: 'V1' }, /V2 or V2-C/],
  ['WRONG CASE: urgency claimed, only a video check', { u_caller_pressure: true }, /raise to in-person/],
  ['WRONG CASE: the caller verified themselves', { u_verified_by: 'u-nora' }, /cannot verify themselves/],
];
for (const [name, change, why] of refusals) {
  test(name, () => {
    const r = check({ ...good, ...change });
    assert.equal(r.ok, false);
    assert.ok(r.reasons.some((x) => why.test(x)), r.reasons.join(' | '));
  });
}

// ---- the business rule ------------------------------------------------------
function el(v) { const s = v === undefined || v === null ? '' : String(v); return { toString: () => s, getDisplayValue: () => (s === 'u-raj' ? 'Raj Patel' : s) }; }
function runRule(curVals, prevState, hrRows = { 'u-nora': { mobile_phone: HR.phone, u_unit_phone: HR.unit_phone, manager: 'u-mgr' }, 'u-mgr': { mobile_phone: HR.manager_phone } }) {
  const out = { errors: [], aborted: false, notes: '' };
  const current = new Proxy({ ...curVals }, {
    get(t, k) {
      if (k === 'setAbortAction') return (b) => { out.aborted = b; };
      if (k === 'getValue') return (f) => (t[f] === undefined ? null : t[f]);
      if (k === 'work_notes') return out.notes;
      return el(t[k]);
    },
    set(t, k, v) { if (k === 'work_notes') out.notes = v; else t[k] = v; return true; },
  });
  const previous = { u_recovery_state: el(prevState) };
  class GlideRecord {
    constructor(table) { this.t = table; this.rec = null; }
    get(f, v) { const r = hrRows[String(v)]; if (!r) return false; this.rec = r; this.user = { manager: r.manager }; return true; }
    getValue(f) { return this.rec[f] ?? null; }
  }
  const ctx = sandbox({ GlideRecord, gs: { addErrorMessage: (m) => out.errors.push(m) }, current, previous });
  vm.runInContext(RULE, ctx);
  return out;
}

test('business rule: a verified recovery passes and leaves a work note without any secret', () => {
  const out = runRule({ ...good, u_recovery_state: 'verified', number: 'INC0010042' }, 'requested');
  assert.equal(out.aborted, false, out.errors.join(' | '));
  assert.match(out.notes, /verified at V2 by Raj Patel/);
  assert.match(out.notes, /INC0010042/);
});

test('business rule WRONG CASE: "verified" with a caller-supplied number is blocked', () => {
  const out = runRule({ ...good, u_callback_source: 'caller_supplied', u_recovery_state: 'verified' }, 'requested');
  assert.equal(out.aborted, true);
  assert.match(out.errors[0], /Not verified/);
});

test('business rule WRONG CASE: "tap_issued" straight from "requested" is blocked', () => {
  const out = runRule({ ...good, u_recovery_state: 'tap_issued' }, 'requested');
  assert.equal(out.aborted, true);
});
