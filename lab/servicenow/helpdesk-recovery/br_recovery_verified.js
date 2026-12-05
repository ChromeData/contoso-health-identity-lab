// Business rule: "Contoso - recovery: verify before verified" (incident, before update)
// Condition: current.u_recovery_state.changesTo('verified') || current.u_recovery_state.changesTo('tap_issued')
// ADR 0042. The analyst cannot mark a recovery "verified" unless every check
// passes, and cannot record "tap_issued" on an incident that was not verified.
(function executeRule(current, previous) {
    if (String(current.u_recovery_state) === 'tap_issued' && String(previous.u_recovery_state) !== 'verified') {
        gs.addErrorMessage('A TAP can be recorded only after the recovery was verified.');
        current.setAbortAction(true);
        return;
    }
    if (String(current.u_recovery_state) !== 'verified') return;

    var hr = { phone: '', manager_phone: '', unit_phone: '' };
    var p = new GlideRecord('sn_hr_core_profile');
    if (p.get('user', current.caller_id)) {
        hr.phone = String(p.getValue('mobile_phone') || '');
        hr.unit_phone = String(p.getValue('u_unit_phone') || '');
        var m = new GlideRecord('sn_hr_core_profile');
        if (m.get('user', p.user.manager)) hr.manager_phone = String(m.getValue('mobile_phone') || '');
    }
    var fields = ['u_target_upn', 'u_target_privileged', 'u_recovery_level', 'u_callback_source', 'u_callback_number',
        'u_callback_reached', 'u_manager_confirmed', 'u_manager_callback_number', 'u_presence_check', 'u_unit_confirmed',
        'u_tap_delivery', 'u_caller_pressure', 'u_verified_by', 'caller_id'];
    var inc = {};
    for (var i = 0; i < fields.length; i++) inc[fields[i]] = current.getValue(fields[i]);
    var res = new ContosoRecoveryVerification().check(inc, hr);
    if (!res.ok) {
        gs.addErrorMessage('Not verified: ' + res.reasons.join(' '));
        current.setAbortAction(true);
        return;
    }
    current.work_notes = 'Recovery verified at ' + res.level + ' by ' + current.u_verified_by.getDisplayValue() +
        '. Callback on the HR-record number. The TAP is issued with Invoke-RecoveryTap.ps1 under a PIM activation that names ' + current.number + '.';
})(current, previous);
