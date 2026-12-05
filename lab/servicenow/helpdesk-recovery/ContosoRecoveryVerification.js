// Script include: ContosoRecoveryVerification  (ADR 0042, chapter 27)
// -----------------------------------------------------------------------------
// The help desk's identity check before a sign-in method reset, as code. It
// says yes or no; nothing the CALLER says decides the outcome
// (lab/docs/runbooks/help-desk-identity-verification.md, Rules 1 to 6).
// Used by br_recovery_verified.js (blocks the "verified" state) and read by
// lab/scripts/powershell/helpdesk/Invoke-RecoveryTap.ps1 through the incident
// fields. ES5: ServiceNow server-side JavaScript.
//
// check(inc, hr) -> { ok: bool, level: 'V2' | 'V2-C' | '', reasons: [string] }
//   inc: the incident's recovery fields (fields.json), as plain values
//   hr:  the caller's HR record: { phone, manager_phone, unit_phone }
var ContosoRecoveryVerification = Class.create();
ContosoRecoveryVerification.prototype = {
    initialize: function () {},

    check: function (inc, hr) {
        var r = [];
        var level = String(inc.u_recovery_level || '');
        // Digits only, last 10 (a +1 country prefix or punctuation does not matter).
        var digits = function (s) { return String(s || '').replace(/[^0-9]/g, '').slice(-10); };

        // Who may NOT be recovered here at all.
        if (inc.u_target_privileged === true || inc.u_target_privileged === 'true') {
            r.push('Target holds an admin role, PIM eligibility or a role-assignable group: V3, transfer to IAM L2.');
        }
        if (/^bg-admin-[0-9]{2}@/i.test(String(inc.u_target_upn || ''))) {
            r.push('Break-glass accounts are never recovered through the help desk.');
        }
        if (level !== 'V2' && level !== 'V2-C') {
            r.push('A TAP needs level V2 or V2-C (V1 is a password reset only; V3 is IAM L2).');
        }

        // Rule 2: never contact details the caller gives.
        if (String(inc.u_callback_source || '') !== 'hr_record') {
            r.push('The callback number must come from the HR record, not from the caller, caller ID or an Entra phone method.');
        } else if (!digits(inc.u_callback_number) || digits(inc.u_callback_number) !== digits(level === 'V2-C' ? hr.unit_phone : hr.phone)) {
            r.push('The callback number does not match the HR record.');
        }
        if (!(inc.u_callback_reached === true || inc.u_callback_reached === 'true')) {
            r.push('The callback did not reach the person.');
        }

        // Rule 1: knowledge never verifies. A second, independent proof:
        if (level === 'V2') {
            if (!(inc.u_manager_confirmed === true || inc.u_manager_confirmed === 'true')) {
                r.push('V2: the manager must confirm on the manager\'s own HR-record number.');
            } else if (digits(inc.u_manager_callback_number) !== digits(hr.manager_phone)) {
                r.push('V2: the manager callback number does not match the HR record.');
            }
            var seen = String(inc.u_presence_check || '');
            if (seen !== 'video' && seen !== 'in_person') {
                r.push('V2: a live video call with the camera on, or the person at the desk with photo ID.');
            }
        }
        if (level === 'V2-C' && !(inc.u_unit_confirmed === true || inc.u_unit_confirmed === 'true')) {
            r.push('V2-C: the charge nurse or house supervisor confirms the clinician in person and checks the badge photo.');
        }

        // Rule 3: the result never goes to the caller.
        var delivery = String(inc.u_tap_delivery || '');
        if (['manager', 'in_person', 'charge_nurse'].indexOf(delivery) < 0) {
            r.push('The TAP goes to the manager, the charge nurse, or the person in person: never read out to the caller.');
        }

        // Rule 4: urgency or seniority raises the level by one.
        if ((inc.u_caller_pressure === true || inc.u_caller_pressure === 'true') && level === 'V2' &&
            String(inc.u_presence_check || '') !== 'in_person') {
            r.push('Urgency or seniority was claimed: raise to in-person verification.');
        }

        // Rule 6: a verifier is recorded and is not the caller.
        if (!inc.u_verified_by) {
            r.push('Record who verified.');
        } else if (String(inc.u_verified_by) === String(inc.caller_id)) {
            r.push('The caller cannot verify themselves.');
        }

        return { ok: r.length === 0, level: r.length === 0 ? level : '', reasons: r };
    },

    type: 'ContosoRecoveryVerification'
};
