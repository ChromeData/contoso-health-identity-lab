// Every on-camera step of the live demo, in order. Source: the run sheet
// (10 pieces: screens / do / say / point at) and the spoken script
// (showcase-build/script_lines.py), rewritten for live narration: short,
// plain, one idea per step.
//
// A step:
//   say       the line(s) the presenter reads (shown huge on the teleprompter)
//   do        what the cockpit does on NEXT, in order (see lib/engine.mjs)
//   wait      a live check polled after `do`; the light is yellow while it is
//             not ready (the recording PAUSES), green when the next screen is
//             ready (the recording RESUMES). `onReady` runs before resuming.
//   hand      what the presenter does with their own hands (shown in orange)
//   fallback  what to do if the automation can't (shown small)
//   write     on the step: it changes something (commit, push, PR, merge,
//             sign-in, workflow run). Dry run never does these; it says what
//             it would do.
//   preview   --preview only: the presenter's hand step, done by the cockpit
//             after `do` and labelled on screen (approve, Contain, Sam's setup).
// Values that only exist at run time (the PR, the apply run, Sam's id) are
// functions of the cockpit context `c`.
//
// Pieces carry `reset`: what the "retake this piece" key runs before the
// piece starts again (see lib/engine.mjs resetPiece).

import fs from 'node:fs';

// The first line of `file` that matches `re` (1 when the file or line is not
// there yet: the step still opens the file, at its top).
const lineOf = (file, re) => { try { const k = fs.readFileSync(file, 'utf8').split('\n').findIndex((l) => re.test(l)); return k >= 0 ? k + 1 : 1; } catch { return 1; } };

const E = 'https://entra.microsoft.com/#view/';
const GH = 'https://github.com/ChromeData/contoso-health-identity-lab';
const AWS_USERS = 'https://us-east-1.console.aws.amazon.com/singlesignon/home?region=us-east-1#/users';
// The staff window reaches the AWS console through the access portal's
// shortcut link (account + permission set + destination). The role is
// config: test-user-a's ViewOnlyAccess can NOT list Identity Center users
// (AccessDenied, seen 2026-11-05), so this view needs a role that can.
const AWS_ROLE = process.env.COCKPIT_AWS_ROLE || 'LabAdministrator';
const AWS_USERS_VIA_PORTAL = `https://d-90666212c7.awsapps.com/start/#/console?account_id=182002546409&role_name=${AWS_ROLE}&destination=${encodeURIComponent(AWS_USERS)}`;
const PKGS = `${E}Microsoft_AAD_ERM/DashboardBlade/~/elmEntitlement`;
const HR_APP = `${E}Microsoft_AAD_IAM/ManagedAppMenuBlade/~/ProvisioningManagement/appId/784ded74-ab2e-4f49-bece-e913a429ff59/objectId/876b6339-1332-422c-8c56-3783ad828d50`;
const userPage = (c) => `${E}Microsoft_AAD_UsersAndTenants/UserProfileMenuBlade/~/overview/userId/${c.sam.id}/hidePreviewBanner~/true`;
// The Contoso SOC team's Identity-SecOps channel (slice 5, drill.json "team").
// The web app's OWN route to the channel (/_#/l/channel/...). A /l/ link
// (even with &web=1) goes through Teams' launcher page, which asks Chrome to
// open the desktop app; the desktop app once opened signed in to the owner's
// own organisation (2026-11-05). This route opens the channel in web Teams
// directly: no launcher, no "Open Microsoft Teams?" (proven 2026-11-05).
const SOC_CHANNEL = 'https://teams.cloud.microsoft/_#/l/channel/19%3A4082dd6ec333491786083ed4b1299843%40thread.tacv2/Identity-SecOps?groupId=6bf33a4b-865b-43fb-9dba-c1a031e36bd0&tenantId=86a2e327-4951-4348-a3c4-6f4b79ffd8f2';
// The web client itself: a /l/ deep link goes through Teams' launcher page,
// which asks Chrome to open the desktop app ("Open Microsoft Teams?", seen on
// 2026-11-05 even with &web=1). The cockpit opens the web client and clicks to
// the channel instead.
const TEAMS_WEB = 'https://teams.microsoft.com/v2/?tenantId=86a2e327-4951-4348-a3c4-6f4b79ffd8f2';
const EVIDENCE = 'https://portal.azure.com/#@ContosoHealthLab.onmicrosoft.com/resource/subscriptions/de0b2a93-1c62-47b3-aaaf-1bdd1939a274/resourceGroups/rg-identity-lab/providers/Microsoft.Storage/storageAccounts/stidlabevidence20f1/containersList';

const VARS = 'lab/terraform/modules/entitlement/variables.tf';
const RULES = 'lab/iga/birthright-rules.json';
const CSV = 'lab/scripts/mock-hr/hr_feed.csv';
// Key Vault leak proof (lab PR #235): exists in the tour copy once #235 is merged
// and cockpit/.tour-main is moved to the new origin/main.
const LEAK = (c) => `${c.tourLab}/lab/evidence/keyvault-state-leak/20261107T014803Z/run.txt`;
// Bastion capture of 2026-11-07 (lab PR #247): the reviewer's playback frame, kept on this Mac.
const BASTION_SHOT = path.join(os.homedir(), 'contoso-demo/captures/bastion/2026-11-07/proof-playback/10-playback-whoami.png');
export const SAM_ROW = (c) => `400104,Sam,Rivera,Information Technology,Cloud Engineer,400100,joiner,${c.today},`;

export const PIECES = [
  { n: 1, slug: 'the-blueprints', title: 'The blueprints', reset: 'blueprints' },
  { n: 2, slug: 'hired', title: 'Hired', reset: 'hire' },
  { n: 3, slug: 'the-badge-list', title: 'The badge list', reset: null },
  { n: 4, slug: 'first-day-doors', title: 'First-day doors', reset: 'private-window' },
  { n: 5, slug: 'the-guard', title: 'The guard at every door', reset: null },
  // after: run between this piece's file and the next one's (never recorded).
  { n: 6, slug: 'the-master-key', title: 'The master key', reset: 'pim', after: [{ do: 'pim.deactivate', group: 'PIM-Tier1-Helpdesk', upn: 'adm-raj.patel@contosohealthlab.onmicrosoft.com' }] },
  { n: 7, slug: 'the-cameras', title: 'The cameras', reset: null },
  { n: 8, slug: 'second-camera-system', title: 'A second camera system', reset: null },
  { n: 9, slug: 'leaving', title: 'Leaving', reset: 'leave' },
  { n: 10, slug: 'the-logbook', title: 'The logbook', reset: null },
  { n: 11, slug: 'the-tour', title: 'The tour', reset: null },
];

export function steps(c) {
  const bp = (f) => `${c.bp}/${f}`;
  const hr = (f) => `${c.hr}/${f}`;
  const tout = (f) => `${c.tourOut}/${f}`;
  return [
    // ===================================================================== 1
    { id: '1-diff', piece: 1,
      say: ['Every change starts as code.', 'This file is the blueprint for who gets which apps.'],
      // The owner's view (2026-11-06): the finished file, not a red/green
      // diff; only the changed lines softly tinted, part by part.
      do: [{ do: 'code.open' }, { do: 'code.closeAll' }, { do: 'code.changes', file: bp(VARS), line: 59 }] },
    { id: '1-nurse', piece: 1,
      say: ["I'm fixing a real gap: nurses had AWS access they never use.", 'So AWS comes off the nurse package.'],
      do: [{ do: 'code.changes', file: bp(VARS), from: 60, to: 70 }] },
    { id: '1-cloud', piece: 1,
      say: ["Cloud engineers run the hospital's patient portal in AWS.", 'So they get a new package that has it.'],
      do: [{ do: 'code.changes', file: bp(VARS), from: 71, to: 95 }] },
    { id: '1-rule', piece: 1,
      say: ['And the rule: every cloud engineer gets that package on day one,', "straight from their job title in HR."],
      do: [{ do: 'code.closeAll' }, { do: 'code.changes', file: bp(RULES) }] },
    { id: '1-commit', piece: 1, write: true,
      say: ['I save the change, with a note that says why.'],
      do: [{ do: 'code.commit', folder: c.bp, files: [VARS, RULES], message: "Cloud engineers get AWS, nurses don't", allowBranch: c.bpBranchRe }] },
    { id: '1-push', piece: 1, write: true,
      say: ['And send it to GitHub.'],
      do: [{ do: 'code.push', folder: c.bp, branch: c.bpBranch }] },
    { id: '1-pr', piece: 1, write: true,
      say: ['On GitHub it becomes a pull request:', 'the change, line by line, before anything is built.'],
      do: [{ do: 'gh.createPr', branch: c.bpBranch, title: c.prTitle, body: c.prBody }],
      wait: { check: 'prChecks', waiting: 'GitHub is testing the change (about 3 minutes)', ready: 'Tests done, plan posted',
        onReady: [{ do: 'web.open', url: (x) => x.pr.url }] },
      fallback: 'If the browser is not signed in to GitHub, the cockpit makes the PR with gh and opens it.' },
    // The clean before-and-after, on GitHub (the owner's request, 2026-11-06).
    { id: '1-files', piece: 1,
      say: ['Here is the whole change on GitHub, line by line, before and after.'],
      do: [{ do: 'web.open', url: (x) => `${x.pr.url}/files`, settle: 6000 }, { do: 'web.highlight', target: { re: 'variables\\.tf$', nth: 0 }, tag: 'Before and after' }] },
    { id: '1-checks', piece: 1,
      say: ['GitHub tests it first: the plan, the automated tests, and two security scans.', 'All green.'],
      do: [{ do: 'web.open', url: (x) => x.pr.url }, { do: 'web.highlight', target: { re: 'All checks have passed|checks? passed|successful checks', block: 'div' }, tag: 'All green' }],
      fallback: 'Scroll to the checks box at the bottom of the conversation.' },
    { id: '1-plan', piece: 1,
      say: ['And it says in plain words what will change:', 'a new package for cloud engineers, and AWS comes off the nurse package.'],
      do: [{ do: 'web.open', url: (x) => x.planUrl || x.pr.url }, { do: 'web.highlight', target: { re: 'What this change does', block: "*[contains(@class,'comment-body')]" }, tag: 'In plain words' }] },
    { id: '1-merge', piece: 1, write: true, rehearsal: 'close', cloud: true, standIn: [{ do: 'web.open', url: (x) => x.pr.url }, { do: 'banner', text: 'PREVIEW · not merged: only the owner approves an apply, so a preview stops before it' }],
      say: ['A teammate would review it here.', 'I merge it, and that starts the build.'],
      do: [{ do: 'gh.merge' }],
      wait: { check: 'approvalIssue', waiting: 'The build is getting ready (about 3 minutes to the approval request)', ready: 'Approval request is open' },
      fallback: 'Click "Merge pull request", then "Confirm merge".' },
    { id: '1-gate', piece: 1,
      say: ['But the build stops at a human gate.', 'Nothing changes until a person types approve. Here, that person is me.'],
      hand: 'Type approve in the comment box, then click Comment.',
      // 2026-11-07 rule: the cockpit NEVER types an approval, in any mode.
      // A preview stops at the gate (cloud: its stand-in) and skips the apply.
      cloud: true, standIn: [{ do: 'banner', text: "PREVIEW · stops at the approval: only the owner approves; the apply is skipped" }],
      do: [{ do: 'web.open', url: (x) => x.issue.url }, { do: 'web.highlight', target: { re: 'is waiting for a human decision' }, tag: 'The human gate' }, { do: 'web.focus', target: { css: 'textarea' } }],
      wait: { check: 'applyDone', waiting: 'Waiting for your approve, then building (about 4 minutes)', ready: 'Built: the change is live',
        onReady: [{ do: 'web.open', url: (x) => x.applyRun.url }] } },
    { id: '1-applied', piece: 1, cloud: true, standIn: [{ do: 'banner', text: 'PREVIEW · skipped: there is no apply in a preview' }],
      say: ['Approved, and built.', 'The run says what changed, in plain words.'],
      do: [{ do: 'web.open', url: (x) => x.applyRun.url }, { do: 'web.highlight', target: { re: 'Applied:' }, tag: 'What changed' }],
      fallback: 'Scroll to the run summary.' },
    { id: '1-entra-new', piece: 1, cloud: true, standIn: [{ do: 'banner', text: 'PREVIEW · skipped: there is no apply in a preview' }],
      say: ['And here it is, live in Entra:', 'the new package for cloud engineers.'],
      do: [{ do: 'web.open', url: PKGS, settle: 6000 }, { do: 'web.highlight', target: { text: 'IT - Cloud Engineering Apps', row: true }, tag: 'New' }] },
    { id: '1-entra-nurse', piece: 1, cloud: true, standIn: [{ do: 'banner', text: 'PREVIEW · skipped: there is no apply in a preview' }],
      say: ['And the nurse package no longer has AWS.'],
      do: [{ do: 'web.click', target: { text: 'Nurse - Clinical Apps' } }, { do: 'web.click', target: { text: 'Resource roles', exact: true } }, { do: 'web.highlight', target: { re: 'ServiceNow', row: true }, tag: 'ServiceNow only' }],
      fallback: 'Open Nurse - Clinical Apps, then Resource roles.' },

    // ===================================================================== 2
    { id: '2-file', piece: 2,
      say: ["HR is the source of truth.", "This is HR's list of everyone who works here."],
      do: [{ do: 'code.open' }, { do: 'code.closeAll' }, { do: 'code.file', file: hr(CSV), line: 61, endLine: 61 }] },
    { id: '2-type', piece: 2, write: true,
      say: ['I add Sam Rivera, a new cloud engineer starting today.', "That's the only thing anyone does by hand."],
      do: [{ do: 'code.type', file: hr(CSV), text: SAM_ROW(c), trailingNewline: true }, { do: 'code.save', file: hr(CSV) }] },
    { id: '2-send', piece: 2, write: true,
      say: ['Save it, and send it.'],
      do: [{ do: 'code.commit', folder: c.hr, files: [CSV], message: 'HR: hire Sam Rivera, Cloud Engineer', allowBranch: '^hr-feed$' }, { do: 'code.push', folder: c.hr, branch: 'hr-feed' }],
      wait: { check: 'hrRunDone', waiting: 'GitHub is sending it to Microsoft (about 1 minute)', ready: 'Sent' } },
    { id: '2-run', piece: 2,
      say: ["GitHub sends it to Microsoft's front door for HR.", 'The run says it in plain words: hired, Sam Rivera, cloud engineer.'],
      do: [{ do: 'web.open', url: (x) => x.hrRun.url }, { do: 'web.highlight', target: { re: 'Hired:?\\s*Sam Rivera|Sam Rivera, Cloud Engineer', block: 'li' }, tag: 'Hired' }],
      wait: { check: 'samProvLog', waiting: "Microsoft's log catches up (5 to 10 minutes)", ready: "Sam is in the HR door's log" } },
    { id: '2-log', piece: 2,
      say: ["And Microsoft's own log shows Sam's account created, automatically."],
      do: [{ do: 'web.open', url: HR_APP, settle: 6000 }, { do: 'web.click', target: { text: 'Provisioning logs', exact: true } }, { do: 'web.highlight', target: { text: 'Create', exact: true, row: true }, tag: 'Sam Rivera (HR id 400104): created' }],
      // The HR door logs the HR id ("Source ID 400104"), not the name; newest
      // first, so the first Create row is this take's (preview 2: no highlight).
      wait: { check: 'samInEntra', waiting: 'Cloud Sync is copying Sam up to Entra (runs about every 20 minutes)', ready: 'Sam is in Entra' },
      fallback: 'Too slow? Entra > Cloud Sync > Provision on demand, for Sam.' },

    // ===================================================================== 3
    { id: '3-sam', piece: 3,
      say: ['Sam lands in the on-site directory first, the one hospital PCs use.', 'Cloud Sync copies him up to Entra. One account, both places.'],
      do: [{ do: 'find', what: 'sam' }, { do: 'web.open', url: userPage, settle: 6000 }, { do: 'web.click', target: { role: 'tab', name: 'Properties' } }, { do: 'web.highlight', target: { re: '^On-premises sync enabled', widen: 220 }, tag: 'Yes: synced from on-site' }],
      wait: { check: 'samHasPackage', waiting: "Entra is adding Sam's access package (a few minutes)", ready: 'Package delivered' } },

    // ===================================================================== 4
    { id: '4-package', piece: 4,
      say: ["Sam's job decides his access on day one, with no ticket.", 'The cloud engineering package was added to him automatically.'],
      do: [{ do: 'web.open', url: PKGS, settle: 6000 }, { do: 'web.click', target: { text: 'IT - Cloud Engineering Apps' } }, { do: 'web.click', target: { text: 'Assignments', exact: true } }, { do: 'web.highlight', target: { text: 'Sam Rivera', row: true }, tag: 'Added automatically' }],
      wait: { check: 'samInAws', waiting: 'AWS is adding Sam (up to 40 minutes; Provision on demand makes it seconds)', ready: 'Sam is in AWS', nudge: 'aws' },
      fallback: "Speed up AWS: Entra > Enterprise apps > AWS IAM Identity Center > Provision on demand > Sam, then the GROUP App-AWS-IdentityCenter-Users with Sam as its member (a user alone gets no account access)." },
    { id: '4-aws', piece: 4,
      say: ['He is in AWS too, where the hospital runs its patient portal.', 'AWS never stored a password for him. It trusts his hospital login.'],
      do: [{ do: 'web.open', ctx: 'aws', url: AWS_USERS_VIA_PORTAL, settle: 10000, deny: 'You need .*permission|not authorized|AccessDenied' }, { do: 'web.highlight', ctx: 'aws', target: { re: 'sam\\.rivera', row: true }, tag: 'Arrived by himself' }] },
    { id: '4-signin', piece: 4, write: true,
      say: ['Here is Sam signing in for the first time,', 'with a one-time pass instead of a password.'],
      do: [{ do: 'tap.signin', who: 'sam', url: 'https://d-90666212c7.awsapps.com/start' }],
      preview: [{ do: 'preview.secondCheck' }],
      hand: 'If Microsoft asks Sam to set up a second check, answer it on screen (Ask later / Skip setup).',
      fallback: 'The one-time pass is typed for you and never shown.' },
    // Sam's own console session, straight into the patient portal's bucket
    // (the access portal's shortcut link: account + his permission set +
    // destination); clicking the account row didn't open the role list.
    { id: '4-portal', piece: 4,
      say: ['He opens the AWS account,', 'and there is the patient portal his team runs.'],
      do: [{ do: 'private.open', url: `https://d-90666212c7.awsapps.com/start/#/console?account_id=182002546409&role_name=ViewOnlyAccess&destination=${encodeURIComponent('https://s3.console.aws.amazon.com/s3/buckets/contoso-health-patient-portal-182002546409?region=us-east-1&tab=objects')}`, settle: 12000 },
        { do: 'private.highlight', target: { re: 'contoso-health-patient-portal' }, tag: 'The patient portal, as Sam' }],
      hand: 'If AWS asks which role, pick ViewOnlyAccess.',
      wait: { check: 'snowReady', waiting: "ServiceNow is getting Sam's account (next provisioning cycle; Provision on demand is faster)", ready: 'Sam is in ServiceNow', nudge: 'snow' } },
    // ServiceNow, two views. Admin: the user list as the ServiceNow recovery
    // account (signed in by the cockpit as a setup step; never the owner's
    // account). Staff: a lab test user's real Entra sign-in through My Apps.
    { id: '4-snow-admin', piece: 4,
      say: ['The IT help desk, ServiceNow, got his account on its own.', 'Entra creates it there, and switches it off when he leaves.'],
      do: [{ do: 'require', check: 'snowReady' }, { do: 'snow.adminList' }, { do: 'web.highlight', target: { re: 'Sam Rivera|sam\\.rivera', row: true }, tag: 'Created by Entra' }],
      fallback: "Red light: ServiceNow hasn't received Sam yet. Entra > Enterprise apps > ServiceNow - Provisioning > Provision on demand > Sam." },
    // Review 1: land on a page that shows SAM's own signed-in session (his
    // ServiceNow profile), not the instance's start page.
    { id: '4-snow-staff', piece: 4,
      say: ['Sam opens ServiceNow, the IT help desk, from My Apps.', 'Same hospital login, no second password.'],
      do: [{ do: 'require', check: 'snowReady' }, { do: 'sam.servicenow' }],
      fallback: "If ServiceNow isn't in his My Apps yet: wait for the package, or Provision on demand in ServiceNow - Provisioning." },

    // ===================================================================== 5
    // Preview 2 review: 5-second played over the AWS error page left from
    // piece 4. It now shows the proof: Sam's sign-in with his one-time pass,
    // Authentication Details (the pass satisfied the MFA requirement); 5-log
    // the Conditional Access tab (the MFA policy, Success). The log is opened
    // only once Graph has THIS take's pass sign-in (camera off meanwhile).
    { id: '5-second', piece: 5,
      say: ['Even with the right password, Sam needs a second check.', 'Here, his one-time pass counted as that check.'],
      do: [{ do: 'require', check: 'samSignin' }, { do: 'activate', app: 'browser' }, { do: 'find', what: 'sam' }, { do: 'web.open', url: userPage, settle: 6000 },
        { do: 'web.click', target: { text: 'Sign-in logs', exact: true } },
        { do: 'signin.openTap' },
        { do: 'web.highlight', target: { text: 'Temporary Access Pass', row: true }, tag: 'One-time pass: his second check' }],
      fallback: 'Sign-in logs take a few minutes to show up.' },
    { id: '5-log', piece: 5,
      say: ['The sign-in log shows every rule that looked at him,', 'and why he got in.'],
      do: [{ do: 'web.click', target: [{ role: 'tab', name: 'Conditional Access' }, { text: 'Conditional Access', exact: true, nth: 1 }], timeout: 20000 },
        { do: 'web.highlight', target: { re: 'Require MFA for all users', row: true }, tag: 'MFA rule: Success' }],
      fallback: 'Sign-in logs take a few minutes to show up.' },

    // ===================================================================== 6
    { id: '6-signin', piece: 6, write: true,
      // Raj (help desk): PIM-Tier1-Helpdesk is self-service (MFA + reason, no
      // approver). Ava's groups are Tier 0 and wait for an approver.
      say: ['No IT admin here holds admin power all day.', 'Raj from the help desk signs in to his separate admin account.'],
      do: [{ do: 'identity.signin', id: 'adm-raj.patel', fallback: 'raj', url: `${E}Microsoft_Azure_PIMCommon/ActivationMenuBlade/~/aadgroup` }] },
    { id: '6-activate', piece: 6, write: true,
      say: ['He switches on help-desk power for one task, and gives a reason.'],
      do: [{ do: 'private.highlight', target: { text: 'PIM-Tier1-Helpdesk', row: true }, tag: 'Eligible: he may borrow it' }, { do: 'private.click', target: { role: 'button', name: 'Activate', exact: true } }, { do: 'private.type', target: { css: 'textarea' }, text: "INC-5102: unlock Sam Rivera's account before his first shift" }, { do: 'private.click', target: { role: 'button', name: 'Activate', exact: true, nth: 1 } }] },
    { id: '6-active', piece: 6,
      say: ["It's on now, with an end time.", 'When that passes, it switches off on its own.'],
      // Review 1: the Active tab was empty right after activating; refresh
      // until his row is there.
      do: [{ do: 'pim.showActive', group: 'PIM-Tier1-Helpdesk', tag: 'Active, ends on its own' }],
      fallback: 'PIM reloads the page once the activation finishes; wait for it.' },

    // ===================================================================== 7
    { id: '7-rule', piece: 7,
      say: ['Every sign-in and every change is watched.', 'This alarm rule is code I wrote.'],
      do: [{ do: 'code.open' }, { do: 'code.closeAll' }, { do: 'code.file', file: bp('lab/kql/pim-activation.kql'), line: 59, endLine: 67, highlight: true }],
      // The rule runs on a timer: the incident for Raj's activation may take
      // ~15 minutes (13 on 2026-11-05). The next step opens it directly.
      wait: { check: 'pimIncident', waiting: "Waiting for the alarm on Raj's activation (the rule runs on a timer, about 15 minutes)", ready: 'The incident is there' } },
    { id: '7-incident', piece: 7,
      say: ['And here it fired,', 'on the admin power Raj just switched on.'],
      // Review 1: the incident list is filtered (priority score) and showed 0;
      // the incident itself opens directly.
      // Preview 2: the heading is cut ("PIM activation (just-in…"): the
      // highlight matches its start, "ID <n>:" (the incident's own id).
      // Preview 2 review: the incident is the one whose Account entities
      // include Raj (pimIncident, Sentinel entities); on screen, its Assets >
      // Users list with Raj highlighted, not the title.
      do: [{ do: 'web.open', url: (x) => `https://security.microsoft.com/incidents/${x.pimIncident.providerIncidentId}/overview?tid=86a2e327-4951-4348-a3c4-6f4b79ffd8f2`, settle: 12000 },
        { do: 'web.click', target: [{ role: 'tab', name: /^Assets/ }, { re: '^Assets \\(\\d+\\)$', nth: 0 }], timeout: 20000, settle: 4000 },
        { do: 'web.click', target: { re: '^Users \\(\\d+\\)$', nth: 0 }, settle: 4000 },
        { do: 'web.highlight', target: [{ re: '^ADM Raj Patel$', nth: 0 }, { re: 'adm-raj\\.patel', nth: 0 }], tag: 'Raj, who switched it on' }],
      fallback: 'Alarm rules run on a timer: if it is not there yet, wait for the light.' },
    // Optional: the alarm acts, with a person's yes. ONLY against slice 5's
    // throwaway drill account (itdr-drill-*); the require step refuses
    // anything else, and the presenter presses the button, not the cockpit.
    { id: '7-teams', piece: 7, optional: true, write: true,
      say: ['An alarm about a stolen account goes to the security team in Teams.', 'Nothing happens to the account until an approver says yes. This one is a drill account.'],
      hand: 'Press "Contain (revoke + disable)" on the card.',
      // Preview 2 review: the card, with its Contain button in view and
      // highlighted, is on camera while this line plays; the press comes next
      // (the presenter's hand live; --preview presses it at the start of
      // 7-contained, on camera).
      do: [{ do: 'drill.ensure' }, { do: 'require', check: 'drillPending' }, { do: 'teams.guard', phase: 'before' }, { do: 'web.open', ctx: 'staff', url: SOC_CHANNEL, settle: 12000 },
        { do: 'teams.guard', phase: 'after' },
        { do: 'web.highlight', ctx: 'staff', target: [{ css: 'button', hasText: /^Contain \(revoke \+ disable\)$/, last: true }, { role: 'button', name: /^Contain \(revoke \+ disable\)$/ }], tag: 'Nothing happens until someone says yes' }],
      wait: { check: 'drillContained', waiting: 'Waiting for your Contain on the card (still recording)', ready: 'Drill account switched off', liveOnly: true },
      fallback: "Red light: no drill card is waiting. Arm slice 5's containment drill first (throwaway itdr-drill user + drill incident)." },
    { id: '7-contained', piece: 7, optional: true, needs: 'drill',
      say: ['Approved: the drill account is signed out everywhere and switched off.', 'The decision is written on the incident and the help desk ticket.'],
      // The answered card is rewritten to "Decision recorded - see the
      // Sentinel incident comments." (no incident number left on it): the
      // newest such card, the last in the channel, is this one; an older
      // card is never tagged (preview 2: the fallback picked the first one).
      // Preview 2 review: the line played while nothing had been approved.
      // Its claim is checked first, camera off: the drill account is off in
      // Entra (Graph) and the card shows the decision. Unchecked: no line.
      do: [{ do: 'preview.contain', previewOnly: true }, { do: 'require', check: 'drillContained' }, { do: 'web.highlight', ctx: 'staff', target: (x) => [...(x.drill?.cardMark ? [{ css: `[data-ck-decided="${x.drill.cardMark}"] div`, hasText: /^Decision recorded/, last: true }] : []), { css: 'div', hasText: /^Decision recorded/, last: true }], tag: 'Done, with a name on it' }] },

    // ===================================================================== 8
    { id: '8-rule', piece: 8,
      say: ['Some hospitals use Splunk instead of Sentinel.', 'Here is the same rule, written for Splunk.'],
      do: [{ do: 'code.file', file: bp('lab/splunk/detections/pim-activation.spl'), line: 73, endLine: 74, highlight: true }] },
    { id: '8-run', piece: 8,
      // Preview 2 review: "it found it" was tagged on "0 events" (the SPL looks
      // back one hour). Only a count above 0 AND a row with Raj as the actor
      // may be tagged; otherwise the step fails.
      say: ["In Splunk I run it on the live log, and it finds Raj's activation.", 'Twenty-two of my rules run here too, so the hospital keeps its alarms whichever tool it uses.'],
      do: [{ do: 'web.open', url: 'http://127.0.0.1:8000/en-US/app/search/search?s=' + encodeURIComponent('Contoso - PIM activation (just-in-time elevation)') + '&earliest=0&latest=now', settle: 8000 },
        { do: 'web.find', target: { re: '^[1-9][\\d,]* (events?|results?)\\b', nth: 0 }, timeout: 45000 },
        { do: 'web.highlight', target: { re: 'adm-raj\\.patel', nth: 0 }, tag: "It found Raj's activation" }],
      fallback: 'The Splunk rule looks back one hour (earliest=-1h is in the search): if it finds nothing, re-run pieces 6-8 back to back.' },

    // ===================================================================== 9
    { id: '9-edit', piece: 9, write: true,
      say: ['Sam leaves.', 'HR changes one word.'],
      do: [{ do: 'code.open' }, { do: 'code.closeAll' }, { do: 'code.type', file: hr(CSV), lineMatch: '^400104,', find: 'joiner', text: 'leaver' }, { do: 'code.type', file: hr(CSV), lineMatch: '^400104,', text: c.today }, { do: 'code.save', file: hr(CSV) }] },
    { id: '9-send', piece: 9, write: true,
      say: ['I send it, and start the clock.'],
      do: [{ do: 'code.commit', folder: c.hr, files: [CSV], message: 'HR: Sam Rivera leaves', allowBranch: '^hr-feed$' }, { do: 'code.push', folder: c.hr, branch: 'hr-feed' }, { do: 'stopwatch.start' }],
      wait: { check: 'hrRunDone', waiting: 'GitHub is sending it (about 1 minute)', ready: 'Sent',
        // --preview: start a Cloud Sync cycle as soon as HR has sent it.
        onReady: [{ do: 'cloudsync.restart', previewOnly: true }] } },
    { id: '9-run', piece: 9,
      say: ['The run says it plainly: left, Sam Rivera.'],
      do: [{ do: 'activate', app: 'browser' }, { do: 'web.open', url: (x) => x.hrRun.url }, { do: 'web.highlight', target: { re: 'Left:?\\s*Sam Rivera', block: 'li' }, tag: 'Left' }],
      // --preview: after a minute, push it through Cloud Sync on demand (his
      // on-site DN); the job restart alone didn't move him in 5 minutes.
      wait: { check: 'samOffEntra', waiting: 'Sam is being switched off in the cloud (under 3 minutes last time)', ready: 'Off in Entra', nudge: 'cloudsync', nudgeAfterMs: 60000,
        // --preview: the moment he is off in Entra, tell AWS and ServiceNow now.
        onReady: [{ do: 'pod', app: 'aws', previewOnly: true }, { do: 'pod', app: 'snow', previewOnly: true }] } },
    { id: '9-entra', piece: 9,
      say: ['In Entra, his account is already off.'],
      do: [{ do: 'stopwatch.lap', label: 'Entra' }, { do: 'web.open', url: userPage, settle: 6000 }, { do: 'web.click', target: { role: 'tab', name: 'Properties' } }, { do: 'web.highlight', target: { re: '^Account enabled', widen: 220 }, tag: 'No: switched off' }],
      wait: { check: 'samOffAws', waiting: 'AWS follows (9 minutes last time; Provision on demand is faster)', ready: 'Off in AWS', nudge: 'aws', nudgeAfterMs: 60000 } },
    { id: '9-aws', piece: 9,
      say: ['And AWS has switched him off too.', 'Nobody filed a ticket.'],
      do: [{ do: 'stopwatch.lap', label: 'AWS' }, { do: 'web.open', ctx: 'aws', url: AWS_USERS_VIA_PORTAL, settle: 10000, deny: 'You need .*permission|not authorized|AccessDenied' }, { do: 'web.highlight', ctx: 'aws', target: { re: 'sam\\.rivera', row: true }, tag: 'Disabled' }, { do: 'stopwatch.stop' }] },

    // ===================================================================== 10
    { id: '10-run', piece: 10, write: true,
      say: ['Every step leaves a record.', 'One click files the proof.'],
      do: [{ do: 'gh.runWorkflow', workflow: 'evidence-pack.yml' }],
      wait: { check: 'evidenceDone', waiting: 'Filing the evidence (a few minutes)', ready: 'Filed',
        onReady: [{ do: 'web.open', url: (x) => x.evRun.url }] } },
    { id: '10-summary', piece: 10,
      say: ['The run says what it filed.'],
      // Preview 2 review: the run still showed "Queued" while this line played.
      // Camera off until the run's summary says "Evidence pack filed - N
      // records"; then the line, and the tag on that heading only.
      do: [{ do: 'web.open', url: (x) => x.evRun.url }, { do: 'web.waitFor', target: { re: '^Evidence pack filed', nth: 0 }, timeout: 300000 }, { do: 'web.highlight', target: { re: '^Evidence pack filed', nth: 0 }, tag: 'Filed' }] },
    { id: '10-store', piece: 10,
      // Preview 2 review: the evidence container's version-level immutability
      // is in its UNLOCKED (trial) setting, so "not even me" was not true.
      say: ["Here it is in the write-once store: a filed record can't be changed or deleted.", 'In the lab the lock stays in its trial setting; production locks it for good.', 'So an auditor can check it, instead of taking my word.'],
      do: [{ do: 'web.open', url: EVIDENCE, settle: 9000 }, { do: 'web.highlight', target: { text: 'evidence', exact: true, row: true }, tag: 'Write once (trial lock)' }] },

    // ===================================================================== 11
    // The tour (2026-11-07): read-only stops. PAM is Microsoft-native now
    // (lab ADR 0036): the Vault and Guacamole stops are replaced by one
    // Bastion stop that shows the real 2026-11-07 capture (lab PR #247).
    // Bastion is deleted after each capture (Premium costs $0.45 an hour), so
    // the stop shows the recorded playback, not a live portal.
    { id: '11-bastion', piece: 11,
      say: ['Piece eleven, a quick tour of the rest. First, recorded admin sessions.', 'An admin could not open the domain controller until she turned on her admin role in PIM, for one hour.', 'Then she connected through Azure Bastion, which recorded the whole session, and a second admin played it back.', 'Bastion runs only for a capture, because it costs forty-five cents an hour.'],
      do: [{ do: 'code.open', ws: c.tourWs }, { do: 'code.closeAll' }, { do: 'code.file', file: BASTION_SHOT }] },
    { id: '11-review', piece: 11,
      say: ['Who-has-what reviews.', 'Every quarter, a named reviewer group checks who can borrow each admin role.', 'Anything nobody vouches for is removed automatically. The first round found no standing admins to review.'],
      do: [{ do: 'web.open', url: `${E}Microsoft_AAD_ERM/DashboardBlade/~/Controls`, settle: 8000 }, { do: 'web.click', target: { text: 'Access reviews', exact: true } },
        { do: 'web.highlight', target: { text: 'Privileged access review: PIM-Tier1-Helpdesk', row: true }, tag: 'Every quarter; no answer = removed' }] },
    { id: '11-request', piece: 11,
      say: ['Requested extras.', 'Test User C asked for ICU float access, with a reason.', 'Her manager approved it, and it expires on its own after a hundred and eighty days.'],
      do: [{ do: 'web.open', url: PKGS, settle: 8000 }, { do: 'web.click', target: { text: 'ICU - Float Access', exact: true } }, { do: 'web.click', target: { text: 'Requests', exact: true } },
        { do: 'web.highlight', target: { text: 'Test User C', row: true }, tag: 'Manager approved; ends after 180 days' }] },
    { id: '11-sod', piece: 11,
      say: ['Some doors never open together.', 'Pharmacy is marked incompatible with the nurse and ICU packages, so no one can hold both.', "The system enforces it, not a manager's memory."],
      do: [{ do: 'web.open', url: PKGS, settle: 8000 }, { do: 'web.click', target: { text: 'Pharmacy - Controlled Substances Apps', exact: true } }, { do: 'web.click', target: { re: '^Separation of duties' } },
        { do: 'web.highlight', target: { text: 'Nurse - Clinical Apps', row: true }, tag: 'Never together' }] },
    { id: '11-passkey', piece: 11,
      say: ["Each IT staff member's separate admin login has a passkey registered. The rule that requires it is still report-only."],
      do: [{ do: 'web.open', url: `${E}Microsoft_AAD_UsersAndTenants/UserProfileMenuBlade/~/UserAuthMethods/userId/3b1f4493-6390-4fd2-afcf-ac4e7fdc620c/hidePreviewBanner~/true`, settle: 8000 },
        { do: 'web.highlight', target: { text: 'Passkey', exact: true }, tag: 'Passkey (software)' }] },
    { id: '11-breakglass', piece: 11,
      say: ['The two emergency accounts sit outside every sign-in rule, so a bad rule can always be undone,', 'and any use raises an alarm.'],
      do: [{ do: 'web.open', url: `${E}Microsoft_AAD_ConditionalAccess/PolicyBlade/policyId/7817077c-7e46-4a45-a599-7ddf685e9a9c`, settle: 8000 },
        { do: 'web.click', target: { text: 'All users included and specific users excluded', exact: true } }, { do: 'web.click', target: { text: 'Exclude', exact: true } },
        { do: 'web.highlight', target: { text: 'Break-Glass-Admins' }, tag: 'Left out of all 11 rules' }] },
    { id: '11-robots', piece: 11,
      say: ['Robot accounts: the identities apps use to talk to each other.', "The everyday apps have two named admins as owners; the pipeline's own identities answer to the platform owner, by role."],
      do: [{ do: 'web.open', url: `${E}Microsoft_AAD_IAM/ManagedAppMenuBlade/~/Owners/objectId/8c181694-e578-42b4-8f42-f2ad4fc8f3f1/appId/f152e129-4c0e-45b1-bb5b-f92837abbb70`, settle: 8000 },
        { do: 'web.highlight', target: { text: 'ADM Ava Lin', exact: true }, tag: 'Named owners' }] },
    { id: '11-okta', piece: 11,
      say: ['Okta is the login of a clinic the hospital bought, and it trusts Entra.', 'A clinic user signs in once with her hospital login, through Entra, and lands in Okta.'],
      do: [{ do: 'okta.signin' }, { do: 'private.highlight', target: [{ text: 'My Apps', exact: true }, { re: '^Clinic Scheduling' }], tag: 'Signed in through Entra' }] },
    // The tour's extra stops (2026-11-06): what PRs #209-#212, #214 and #215
    // added, in the "Contoso Demo" VS Code profile, read only. The window is
    // the lab at origin/main (cockpit/.tour-main) plus the live read-only
    // checks that tools/tour-extra-checks.sh writes to cockpit/tour/out just
    // before recording; every line below was checked against that output.
    // Things that are off are said as off. `node cockpit.mjs --tour-extra`
    // records these four alone.
    { id: '11-rbac', piece: 11, tour: true,
      say: ['Four more stops, all new today.', 'A checker for Kubernetes, the system that runs app containers, flags roles that could grab more power:', 'eleven risky rules in a planted bad file, none in the clean one.'],
      do: [{ do: 'code.open', ws: c.tourWs }, { do: 'code.closeAll' }, { do: 'code.file', file: tout('1-rbac-lint.txt'), line: 1 },
        { do: 'code.highlight', file: tout('1-rbac-lint.txt'), line: lineOf(tout('1-rbac-lint.txt'), /planted bad file/), endLine: lineOf(tout('1-rbac-lint.txt'), /clean file +:/) }] },
    { id: '11-selftest', piece: 11, tour: true,
      say: ['A scanner that never fails proves nothing.', 'So on every change, GitHub feeds the two security scanners a deliberately unsafe file.', 'Today, both caught it and passed the clean one.'],
      do: [{ do: 'code.open', ws: c.tourWs }, { do: 'code.closeAll' }, { do: 'code.file', file: tout('2-scanner-selftest-ci.txt'), line: 1 },
        { do: 'code.highlight', file: tout('2-scanner-selftest-ci.txt'), line: lineOf(tout('2-scanner-selftest-ci.txt'), /^fixtures\/bad/), endLine: lineOf(tout('2-scanner-selftest-ci.txt'), /^RESULT PASS/) }] },
    { id: '11-leak', piece: 11, tour: true,
      say: ['Next, a measured leak. Terraform, the blueprint tool, can read passwords from Azure Key Vault.', 'The usual way leaves the password in plain text in three of its files;', 'the ephemeral way, used and never kept, in none. Measured on November seventh, against a real key vault.'],
      do: [{ do: 'code.open', ws: c.tourWs }, { do: 'code.closeAll' }, { do: 'code.file', file: LEAK(c), line: 1 },
        { do: 'code.highlight', file: LEAK(c), line: lineOf(LEAK(c), /^path +terraform\.tfstate/), endLine: lineOf(LEAK(c), /^ephemeral +0/) }] },
    { id: '11-notyet', piece: 11, tour: true,
      say: ['Last, three things built and tested, not switched on yet:', 'Azure rules, report-only, for a new permanent Owner or a key vault without delete protection;', 'an AWS audit trail of who did what; and two alarms, for an admin idle two weeks signing in again,', 'or a burst of key vault secret reads. A read-only check just before recording: none is on.'],
      do: [{ do: 'code.open', ws: c.tourWs }, { do: 'code.closeAll' }, { do: 'code.file', file: tout('4-not-yet-on.txt'), line: 1 },
        { do: 'code.highlight', file: tout('4-not-yet-on.txt'), line: lineOf(tout('4-not-yet-on.txt'), /^RESULT: none/), endLine: lineOf(tout('4-not-yet-on.txt'), /^  Two new alarms +: off/) }] },
  ];
}

// =============================================================================
// v2 (2026-11-07): the 18 parts of segments/V2-RUNNING-ORDER.md, N00 to N17.
// `node cockpit.mjs --v2` walks these instead of the 11 pieces above.
//
// Every line is the v2 script's line (segments/<part>/script-v2.md), split
// into teleprompter lines; a [BRACKETED] part is a placeholder that is shown,
// never read out (the narration leaves it out). Each part names its lab
// guide stop(s); a VS Code part opens its stop with the bridge's openStop
// (readiness/lab-guide/stops.json), so VS Code shows that stop's tabs.
//
// Step fields added for v2 (lib/engine.mjs):
//   cloud     the step changes the lab (merge, apply, PIM activation, drill,
//             evidence run). --v2 --preview never does it: it runs `standIn`
//             (read-only screens of an earlier real run, labelled PREVIEW on
//             screen) and skips the step's wait. The HR test hire is the one
//             change a preview makes (and cleans up, readiness/hr-flow.md).
//   standIn   what --v2 --preview shows instead of a cloud step.
//   hold      seconds the step is held at least (a line the owner says in
//             his own words, with no narration clip).
// Parts carry `status` ('built' | 'pending'), `stops`, `sessions` (the
// sites checked before the part, off camera) and `autoRetake` (view-only:
// a FAILED step retakes the part once, automatically).
// PENDING BUILD parts (N11, N13, N15) are stubs: their lines are here, their
// screens are `todo` actions, and the cockpit refuses to run them.
// =============================================================================
import os from 'node:os';
import path from 'node:path';

const V2 = {
  demo: path.join(os.homedir(), 'contoso-demo'),
  stops: path.join(os.homedir(), 'contoso-demo', 'readiness', 'lab-guide', 'stops.json'),
  card: new URL('./ui/card.html', import.meta.url).pathname,
};
const HR_FORM = 'http://127.0.0.1:8484/';
// The demo window (the owner's two folders): v2 steps name it, so a part that
// follows a part in another window (N16's tour window) comes back to it.
const DEMO_WS = path.join(os.homedir(), 'contoso-demo', 'contoso-demo.code-workspace');
const IDC = 'https://us-east-1.console.aws.amazon.com/singlesignon/home?region=us-east-1#';
const viaPortal = (role, dest) => `https://d-90666212c7.awsapps.com/start/#/console?account_id=182002546409&role_name=${role}&destination=${encodeURIComponent(dest)}`;
const CA_POLICIES = `${E}Microsoft_AAD_ConditionalAccess/ConditionalAccessBlade/~/Policies`;
const AWS_APP_OWNERS = `${E}Microsoft_AAD_IAM/ManagedAppMenuBlade/~/Owners/objectId/8c181694-e578-42b4-8f42-f2ad4fc8f3f1/appId/f152e129-4c0e-45b1-bb5b-f92837abbb70`;
const SPLUNK_PIM = 'http://127.0.0.1:8000/en-US/app/search/search?s=' + encodeURIComponent('Contoso - PIM activation (just-in-time elevation)') + '&earliest=0&latest=now';

// A script line as teleprompter lines: one sentence each, none over 120
// characters (long ones break at a comma or colon).
const S = (...texts) => texts.flatMap((t) => {
  const out = [];
  for (let x of t.split(/(?<=[.!?])\s+(?=[A-Z[])/)) {
    x = x.trim();
    while (x.length > 120) { const k = Math.max(x.lastIndexOf(', ', 118), x.lastIndexOf(': ', 118), x.lastIndexOf('; ', 118)); const cut = k > 40 ? k + 1 : 118; out.push(x.slice(0, cut).trim()); x = x.slice(cut).trim(); }
    if (x) out.push(x);
  }
  return out;
});
// A drawn screen (ui/card.html), the whole card in the URL's hash.
const cardUrl = (spec) => `file://${V2.card}#${Buffer.from(JSON.stringify(spec), 'utf8').toString('base64').replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '')}`;
const card = (spec) => ({ do: 'card', url: cardUrl(spec), title: spec.title || spec.kicker || 'card' });
const banner = (text, ctx) => ({ do: 'banner', text, ctx });
// The setup map (stops 1-5) and the lab map (6-15), from the lab guide's
// stops.json; lit = the stop numbers (or tile indexes) to light.
const stopsJson = () => { try { return JSON.parse(fs.readFileSync(V2.stops, 'utf8')); } catch { return { stops: [] }; } };
const mapCard = (row, lit, sub) => {
  const st = stopsJson().stops.filter((s) => s.row === row);
  return card({ kicker: row === 'setup' ? 'The setup' : 'The lab', title: row === 'setup' ? 'The pieces, and how they connect' : 'The lab, in the order a person moves through it', sub,
    tiles: st.map((s) => ({ k: `Stop ${s.n}`, t: s.short || s.title })), lit: lit == null ? null : [].concat(lit).map((n) => st.findIndex((s) => s.n === n)).filter((i) => i >= 0) });
};
const SETUP_TILES = [{ k: 'Accounts', t: 'Entra ID' }, { k: 'Cloud', t: 'Azure' }, { k: 'Source', t: 'HR' }, { k: 'App', t: 'AWS' }, { k: 'App', t: 'ServiceNow' }, { k: 'App', t: 'Okta' }, { k: 'Code', t: 'GitHub' }];
const stop1 = (lit) => card({ kicker: 'Setup · stop 1', title: 'The accounts', tiles: SETUP_TILES, lit });
const CONNECT = ['HR', 'Active Directory', 'Entra ID', 'AWS + ServiceNow'];
// N07: the one-page table of the 24 rules, from that part's deep dive.
const rulesTable = () => {
  try {
    const rows = fs.readFileSync(path.join(V2.demo, 'segments', '08-second-camera-system', 'script-deep.md'), 'utf8').split('\n')
      .filter((l) => /^\| \d+ \|/.test(l)).map((l) => l.split('|').slice(1, -1).map((x) => x.trim()));
    return rows.length ? { head: ['#', 'Rule', 'What it catches'], rows } : null;
  } catch { return null; }
};
const todo = (what) => ({ do: 'todo', what });
// The lab guide (guide/index.html; before 2026-11-15 the v24 map): go to a stop or a piece (engine map.focus, window.__mapFocus).
const M = (target) => ({ do: 'map.focus', target });

export const PIECES_V2 = [
  { n: 0, slug: 'N00-intro', title: 'Who I am, and the whole lab on one map', status: 'built', stops: ['1-21'], sessions: [], autoRetake: true, reset: null },
  { n: 1, slug: 'N01-the-blueprints', title: 'The blueprints', status: 'built', stops: ['pipeline'], sessions: ['entra'], reset: 'blueprints' },
  { n: 2, slug: 'N02-hired', title: 'Hired', status: 'built', stops: ['hr-to-entra', 'people'], sessions: ['entra'], autoRetake: true, reset: null },
  { n: 3, slug: 'N03-one-account-two-directories', title: 'One account, two directories', status: 'built', stops: ['ad-to-entra'], sessions: ['entra'], autoRetake: true, reset: null },
  { n: 4, slug: 'N04-first-day-doors', title: 'First-day doors and the guard', status: 'built', stops: ['joiner', 'apps', 'signin'], sessions: ['entra'], autoRetake: true, reset: 'private-window' },
  { n: 4.5, slug: 'N04b-the-service-desk', title: 'The service desk: what staff ask IT for', status: 'built', stops: ['apps', 'joiner', 'leaver'], sessions: ['entra'], autoRetake: true, reset: null },
  { n: 5, slug: 'N05-the-master-key', title: 'The master key', status: 'built', autoRetake: true, stops: ['privileged'], sessions: [], reset: 'pim',
    after: [{ do: 'pim.deactivate', group: 'PIM-Tier1-Helpdesk', upn: 'adm-raj.patel@contosohealthlab.onmicrosoft.com', liveOnly: true }] },
  { n: 6, slug: 'N06-the-cameras', title: 'The cameras (Sentinel)', status: 'built', autoRetake: true, stops: ['detect'], sessions: ['entra'], reset: null },
  // The Windows PC shows N07's search result from an earlier run (no Splunk sign-in): see n07-run.
  { n: 7, slug: 'N07-the-second-camera', title: 'The second camera (Splunk)', status: 'built', stops: ['detect'], sessions: process.platform === 'win32' ? [] : ['splunk'], autoRetake: true, reset: null },
  { n: 8, slug: 'N08-leaving', title: 'Leaving', status: 'built', stops: ['leaver'], sessions: ['entra'], autoRetake: true, reset: null },
  { n: 9, slug: 'N09-the-logbook', title: 'The logbook', status: 'built', stops: ['proof'], sessions: ['entra'], autoRetake: true, reset: null },
  { n: 10, slug: 'N10-microsoft-features', title: 'The Microsoft features showcase', status: 'built', stops: ['joiner', 'signin', 'privileged'], sessions: ['entra'], autoRetake: true, reset: null },
  { n: 11, slug: 'N11-admin-passwords-and-sessions', title: 'Admin passwords and recorded sessions, the Microsoft way', status: 'built', autoRetake: true, stops: ['pam-microsoft'], sessions: [], reset: null },
  { n: 12, slug: 'N12-hardening-ad', title: 'Hardening Active Directory', status: 'built', stops: ['ad-hardening'], sessions: [], autoRetake: true, reset: null },
  { n: 13, slug: 'N13-adfs-to-entra', title: 'Moving an app off AD FS', status: 'built', autoRetake: true, stops: ['adfs'], sessions: [], reset: null },
  { n: 14, slug: 'N14-okta', title: 'Okta: the clinic the hospital bought', status: 'built', stops: ['okta', 'apps'], sessions: [], autoRetake: true, reset: null },
  { n: 15, slug: 'N15-aws-server-access-and-azure-least-privilege', title: 'Server access in AWS, and least privilege in Azure', status: 'built', autoRetake: true, stops: ['ssm-least-priv'], sessions: [], reset: null },
  { n: 16, slug: 'N16-code-checks', title: 'Checks that prove the code is safe', status: 'built', stops: ['delivery'], sessions: [], autoRetake: true, reset: null },
  { n: 17, slug: 'N17-close-vscode-github', title: 'Close: the whole lab from VS Code and GitHub', status: 'built', stops: ['delivery', 'pipeline'], sessions: [], autoRetake: true, reset: null },
  // Parts N18-N22 (2026-11-14): one clip for each README chapter that had none. They were written on a
  // Windows PC from the lab's files and the patterns above, and have NOT run against the tenant yet:
  // check each with `node cockpit.mjs --check N18` (and so on) before a take, then `npm run points`.
  { n: 18, slug: 'N18-conditional-access', title: 'Conditional Access and MFA', status: 'built', stops: ['signin'], sessions: ['entra'], autoRetake: true, reset: null },
  { n: 19, slug: 'N19-break-glass', title: 'Break-glass accounts', status: 'built', stops: ['signin', 'privileged'], sessions: [], autoRetake: true, reset: null },
  { n: 20, slug: 'N20-the-employee-changes-jobs', title: 'The employee changes jobs', status: 'built', stops: ['joiner'], sessions: [], autoRetake: true, reset: null },
  { n: 21, slug: 'N21-service-accounts', title: 'Service accounts and robots', status: 'built', stops: ['privileged'], sessions: [], autoRetake: true, reset: null },
  { n: 22, slug: 'N22-contain-an-account', title: 'Contain a compromised account', status: 'built', autoRetake: true, stops: ['detect'], sessions: ['entra', 'staff', 'teams'], reset: null },
  // 2026-12-01: README chapter 24. Files only (the detection proof, branch evidence/detection-proof, read only in .v2/detect).
  { n: 24, slug: 'N24-prove-the-alarms-work', title: 'Prove the alarms work', status: 'built', stops: ['detect'], sessions: [], autoRetake: true, reset: null },
];

// c.hire: who is hired in N02 and leaves in N08. Live: Sam Rivera, Cloud
// Engineer (needs N01's package applied). --v2 --preview: a clearly named
// test nurse (the nurse package exists today), labelled on screen, removed
// afterwards.
export function stepsV2(c) {
  const bp = (f) => `${c.bp}/${f}`;
  const tout = (f) => `${c.tourOut}/${f}`;
  const h = c.hire || { first: 'Sam', last: 'Rivera', dept: 'Information Technology', job: 'Cloud Engineer', pkg: 'IT - Cloud Engineering Apps', name: 'Sam Rivera' };
  const hireRe = h.name.replace(/\s+/g, '\\s+');
  const P = (t) => `PREVIEW · ${t}`;
  // The date of an earlier run, for a caption that says it shows one (2026-12-02: no on-screen label).
  const day = (iso) => (iso ? new Date(iso).toLocaleDateString('en-US', { month: 'long', day: 'numeric', timeZone: 'UTC' }) : 'an earlier date');
  const ad = (f) => `${c.v2?.ad}/lab/evidence/ad-hardening/20261107T0057Z/${f}`;
  const okta = (f) => `${c.v2?.okta}/${f}`;
  const v2f = (k, f) => `${c.v2?.[k]}/${f}`;
  // N18-N22: files as they are on main (the .v2/ssm checkout follows origin/main).
  const onMain = (f) => v2f('ssm', f);
  const CAMAIN = onMain('lab/terraform/modules/conditional-access/main.tf');
  const CABASE = onMain('lab/terraform/modules/conditional-access/baseline.tf');
  const TFVARS = onMain('lab/terraform/envs/dev/lab.tfvars');
  const BGKQL = onMain('lab/kql/break-glass-signin.kql');
  const BGDRILL = onMain('lab/evidence/drills/2026-11-05T1041Z-break-glass-drill.json');
  const BGRUNBOOK = onMain('lab/docs/runbooks/break-glass-drill.md');
  const MOVER = onMain('lab/scripts/powershell/03-Mover.ps1');
  const BIRTHRIGHT = onMain('lab/iga/birthright-rules.json');
  const CAPLOG = onMain('lab/evidence/capture-log.csv');
  const NHISCRIPT = onMain('lab/scripts/powershell/06-NHI-Inventory.ps1');
  const NHISUM = onMain('lab/evidence/nhi/20261105T101425Z/nhi-summary.json');
  const APPPOLICY = onMain('lab/scripts/powershell/post-apply/Set-AppGovernancePolicy.ps1');
  const CONTAIN = onMain('lab/monitoring/playbook-contain.json');
  // N24: the detection proof, read only (.v2/detect follows branch evidence/detection-proof, then main once it is merged).
  const DET = (f) => v2f('detect', f);
  const DP = (f) => DET(`lab/evidence/detection-proof/20261201T051529Z/${f}`);
  const KQLRM = DET('lab/kql/README.md');
  const DCCASES = DET('lab/monitoring/kusto-harness/cases/dcsync-replication-request.json');
  const KRBKQL = DET('lab/kql/kerberoast-rc4-service-ticket.kql');
  const KRBSPL = DET('lab/splunk/detections/kerberoast-rc4-service-ticket.spl');
  const FIXRM = DP('fix-in-repo/README.md');
  const CAPOL = `${E}Microsoft_AAD_ConditionalAccess/ConditionalAccessBlade/~/Policies`;
  const BASTION = (f) => `file://${path.join(V2.demo, 'captures', 'bastion', '2026-11-07', f)}`;
  // N02/N08: the captured OrangeHRM run (2026-11-07, E170-E173) and OrangeHRM itself.
  const OHRMEV_F = (f) => path.join(V2.demo, 'captures', 'E170-E173-orangehrm', f);
  // OrangeHRM's own screens, recaptured for Sam Rivera (400104) with the connector stopped (nothing sent).
  const NURSEEV = (f) => `file://${path.join(V2.demo, 'captures', 'test-nurse-run-2026-11-07', f)}`;
  const RULES_MD = path.join(V2.demo, 'segments', '08-second-camera-system', 'script-deep.md');
  const SAMSIGNIN = path.join(V2.demo, 'captures', 'sam-signin-2026-11-07', 'sam-first-signin.json');
  const DRILLEV = (f) => `file://${path.join(V2.demo, 'captures', 'drill-2026-11-05', f)}`;
  const SAMHR = (f) => `file://${path.join(V2.demo, 'captures', 'orangehrm-sam-2026-11-07', f)}`;
  // N07/N09 (2026-12-01): frames of the published clips of 2026-11-17 and 2026-11-15, for pages that no longer answer.
  // 2026-12-02: those frames have callouts burned in, so the clips show repo files in their place.
  const SPLUNKLIVE = onMain('lab/evidence/splunk/20261105T164502Z-live/results.json');
  const STORETF = onMain('lab/terraform/modules/evidence-store/main.tf');
  const OHRMEV = (f) => `file://${OHRMEV_F(f)}`;
  const OHRM_LIST = 'http://127.0.0.1:8585/web/index.php/pim/viewEmployeeList';
  const GHR = 'https://github.com/ChromeData/contoso-health-identity-lab';
  // N04b: the live proof's captured ServiceNow screens and read-back (PR #254 copy).
  const SNOWEV = (f) => `file://${c.v2?.snow}/lab/evidence/servicenow/${f}`;
  const SNOWRB = `${c.v2?.snow}/lab/evidence/servicenow/20261107T182703Z/readback.json`;
  return [
    // ================================================================= N00
    // The on-camera intro (2026-11-11): the only spoken part. The rest of the
    // video is silent captioned clips, so this walks every stop of the lab
    // guide (1-21) on the v24 map, in order: what it is, why it is there, and
    // what it hands to the next. Guide stop -> map target: 1-5 setup:1-5,
    // 6 tile:HR, 7-15 lab:6-14, 16-20 tile:KV/ADTIER/ADFS/OKTAMIG/SSM,
    // 21 delivery. Every fact is from the checked N01-N17 lines, the lab guide
    // (readiness/lab-guide/stops.json) or the lab repo.
    { id: 'n00-hello', piece: 0, hold: 14, say: S("Hi, I'm Michael.", "I'm an identity and privileged access engineer. I build IAM, PAM and cloud security labs, and this is my biggest one.", "IAM is identity and access management. PAM is privileged access management: how admin power is guarded."),
      hand: 'Say this in your own words (the owner on camera, over the map).', do: [M('overview')] },
    { id: 'n00-lab', piece: 0, say: S("This is my identity lab. It runs the logins and the access for Contoso Health, a made-up hospital of about five thousand staff. Identity means who you are. Access means what you may open."), do: [M('overview')] },
    { id: 'n00-four', piece: 0, say: S('The lab proves four things. Access follows HR. Admin power is borrowed, not kept. Misuse gets caught. And an auditor can check all of it.'), do: [M('overview')] },
    { id: 'n00-map', piece: 0, say: S("This guide is the whole lab. Stops one to five are how it was built. Stops six to fifteen are the lab running, from hire to leaving."), do: [M('overview')] },
    // guide 1: the sign-ups
    { id: 'n00-signups', piece: 0, say: S("Stop one: the sign-ups. Each piece is a real account, on a free trial or a free developer edition. AWS is pay as you go."), do: [M('setup:1')] },
    { id: 'n00-entra', piece: 0, say: S("The center is Microsoft Entra ID, Microsoft's cloud login. It is the work badge every other app trusts. A nurse signs in once, and the badge opens what she needs."), do: [M('setup:1.2')] },
    { id: 'n00-pieces', piece: 0, say: S("Around it: OrangeHRM for HR, ServiceNow for the IT service desk, and Azure, Microsoft's cloud. AWS, Amazon's cloud, and Okta trust the Entra login. GitHub holds the code, and builds the rest."), do: [M('setup:1')] },
    // guide 2: the pipeline
    { id: 'n00-pipeline', piece: 0, say: S("Stop two: the pipeline. The lab is written as code, and Terraform makes each real system match it. Every change is a pull request. GitHub runs a dry run and two security scans. Then nothing changes until I approve it."), do: [M('setup:2')] },
    { id: 'n00-gate', piece: 0, say: S("Why: an auditor sees what changed and who approved it. To be plain, the domain controller scripts, and fourteen applies from branches before merge, ran outside that gate. The change record lists each one."), do: [M('setup:2.3')] },
    // guide 3: the directory
    { id: 'n00-dc01', piece: 0, say: S("Stop three: the directory. Hospital PCs still sign in to Active Directory, an older on-site login system. Here it runs on DC01, a Windows server in Azure. Cloud Sync copies each account up to Entra, so one person has one login, on old PCs and in cloud apps."), do: [M('setup:3')] },
    // guide 4: the people
    { id: 'n00-people', piece: 0, say: S("Stop four: the people. The staff come from HR, and three of them are IT admins. Each IT admin also has a separate admin account, only for admin work, so an everyday login never carries admin power."), do: [M('setup:4')] },
    // guide 5: the watchers
    { id: 'n00-watchers', piece: 0, say: S("Stop five: the watchers. A SIEM, a security information and event management system, collects logs and runs alarm rules on them. Microsoft Sentinel is one. I wrote the rules as code. Fifteen run there, plus Microsoft's Fusion rule. Each matches a technique in MITRE ATT&CK, a public catalog of how attackers work."), do: [M('setup:5')] },
    { id: 'n00-splunk', piece: 0, say: S("Splunk is another SIEM. It gets the same logs every five minutes, and twenty-two rules ran there. Why both: the rules move with the hospital, whichever tool it owns."), do: [M('setup:5.2')] },
    // guide 6: the HR form
    { id: 'n00-hr', piece: 0, say: S("Now the lab, in the order a person moves through it. It starts in HR. HR works in OrangeHRM, an open-source HR system that stands in for the hospital's own. HR sets the job, the department and the manager. There is no password field. Why: HR is the source of truth for who works here."), do: [M('tile:HR')] },
    // guide 7: HR to Entra
    { id: 'n00-feed', piece: 0, say: S("A connector reads one view of eight fields from HR, once each minute, so private HR data stays in HR. It signs in as a robot identity with no stored password. An agent on DC01 creates the account in Active Directory. In the test run, that took about a minute and a half."), do: [M('lab:6')] },
    // guide 8: Active Directory to Entra
    { id: 'n00-onelogin', piece: 0, say: S("Cloud Sync carries the account up to Entra. One account, one password, two directories. Disable it in Active Directory, and it is disabled in the cloud too."), do: [M('lab:7')] },
    // guide 9: access by job
    { id: 'n00-joiner', piece: 0, say: S("Access by job. An access package is a bundle of app access for one job, given on day one, with no ticket. Extras need a manager's approval, and they expire. Nurse and pharmacy packages are incompatible, so no one holds both."), do: [M('lab:8')] },
    // guide 10: the outside systems
    { id: 'n00-apps', piece: 0, say: S("The outside systems: AWS, ServiceNow and Okta. Entra creates the accounts in AWS and ServiceNow. Each app accepts only a sign-in that Entra signed. So one switch in Entra stops new sign-ins everywhere."), do: [M('lab:9')] },
    // guide 11: sign-in rules
    { id: 'n00-ca', piece: 0, say: S("Sign-in rules. Conditional Access, or CA, checks every sign-in: who, from where, and how it was proven. Ten rules are enforced, so a stolen password alone gets nobody in."), do: [M('lab:10')] },
    { id: 'n00-ca-report', piece: 0, say: S("New rules start report-only: they log what they would block, and block nothing. CA002, a phishing-proof sign-in for admins, and CA021, an extra check when the top admins switch on their power, are still report-only. Two emergency accounts sit outside every rule, so a bad rule can be undone."), do: [M('tile:CAPR')] },
    // guide 12: admin power
    { id: 'n00-pim', piece: 0, say: S("Admin power. PIM, Privileged Identity Management, lends it for a few hours, with a reason and a second check. When the time ends, it switches off on its own. Why: a stolen admin account that holds nothing gets nothing. In Entra, no IT admin holds an admin role all day. In Active Directory, four Domain Admin accounts are still standing, and PIM cannot reach them."), do: [M('lab:11')] },
    // guide 13: alarms
    { id: 'n00-detect', piece: 0, say: S("Alarms. My Sentinel rule caught that admin power-up and opened an incident, and the same rule runs in Splunk. Nothing is locked until a person approves it in Teams, because a wrong lockout can stop a nurse at a bedside."), do: [M('lab:12')] },
    // guide 14: leaving
    { id: 'n00-leaver', piece: 0, say: S("Leaving. HR ends the job, and in the test run Active Directory switched the account off within a minute. Entra, ServiceNow and AWS followed, each on its own sync. IT's leaver workflow is live, and a Logic App removes the access that came from the job."), do: [M('lab:13')] },
    // guide 15: proof
    { id: 'n00-proof', piece: 0, say: S("Proof. One click runs the evidence workflow. It files each record with a fingerprint, into a write-once store in Azure. In the lab, its lock stays in its unlocked trial mode, so the lab can be torn down. Why: an auditor can check, instead of taking my word."), do: [M('lab:14')] },
    // guide 16: admin passwords and recorded sessions
    { id: 'n00-kv', piece: 0, say: S("Now the newer pieces. Key Vault holds the lab's secrets, so no password sits in the code. Azure Bastion recorded an admin session for replay. It is created only to show that, then deleted, because it costs money every hour."), do: [M('tile:KV')] },
    // guide 17: hardening Active Directory
    { id: 'n00-tiers', piece: 0, say: S("Hardening Active Directory. A tier is a trust zone for admin work. A policy denies the top admin accounts any sign-in to lower-tier computers. Those tiers hold no computers yet, so today it denies nothing. PingCastle, a free scanner, scored the domain fifty-eight before and fifty after. Lower is better."), do: [M('tile:ADTIER')] },
    // guide 18: moving an app off AD FS
    { id: 'n00-adfs', piece: 0, say: S("AD FS, Active Directory Federation Services, is an older sign-in server. Its signing key can forge a sign-in for anyone, which is why companies move off it. One app's move off it, to Entra, is built and tested. The cut-over has not run yet."), do: [M('tile:ADFS')] },
    // guide 19: Okta
    { id: 'n00-okta', piece: 0, say: S("Okta is the login of a clinic the hospital bought. The first of its three apps is cut over to Entra. The other two are next."), do: [M('tile:OKTAMIG')] },
    // guide 20: server access in AWS, least privilege in Azure
    { id: 'n00-ssm', piece: 0, say: S("Server access in AWS goes through Session Manager, only during a PIM loan, with no SSH key and no open port. SSH is the usual way to log in to a server. The test server ran, and was then torn down. In Azure, a narrow operator role can start a server but not change its network. It is borrowed through PIM too."), do: [M('tile:SSM')] },
    // guide 21: delivery
    { id: 'n00-delivery', piece: 0, say: S("Last, delivery. A scanner that never fails proves nothing, so on every change, GitHub feeds the scanners a deliberately unsafe file. More than a hundred and thirty changes are merged. Three things are built but switched off: Azure Policy in audit mode, an AWS audit trail, and two new alarms."), do: [M('delivery')] },
    // close
    { id: 'n00-close', piece: 0, say: S("I built this with an AI coding assistant, and I own every decision. The rest of this video shows each piece working, with on-screen text. Let's start."), do: [M('overview')] },

    // ================================================================= N01
    // 2026-12-02: captions in the builder's own voice (the owner): what I built, a decision and its reason,
    // what went wrong or a limit, and a measured result, each from the repo (ADRs, field notes, capture log).
    { id: 'n01-file', piece: 1, say: S('I built the lab as code. Terraform reads files like this one and makes Entra match them. Scripts cover what Terraform cannot set.'),
      do: [{ do: 'code.open', ws: DEMO_WS }, { do: 'code.stop', stop: 'pipeline' }, { do: 'code.changes', file: bp(VARS), line: 54 }] },
    { id: 'n01-block', piece: 1, say: S("This block lists the access packages: one bundle of apps for each job. Today's change starts here."),
      do: [{ do: 'code.changes', file: bp(VARS), from: 50, to: 58 }] },
    { id: 'n01-nurse', piece: 1, say: S('I found a real gap. Nurses had AWS access they never used. So I take AWS off the nurse package.'),
      do: [{ do: 'code.changes', file: bp(VARS), from: 60, to: 70 }] },
    { id: 'n01-cloud', piece: 1, say: S('Cloud engineers run the patient portal in AWS. So I add a package for them that has it.'),
      do: [{ do: 'code.changes', file: bp(VARS), from: 71, to: 95 }] },
    { id: 'n01-rules', piece: 1, say: S('The second tab is my rules file. A script reads it right after Terraform runs. This rule gives every cloud engineer that package on day one, from the job title HR sends.'),
      do: [{ do: 'code.changes', file: bp(RULES) }] },
    { id: 'n01-commit', piece: 1, write: true, cloud: true,
      say: S('I commit the change with a note that says why.'),
      do: [{ do: 'code.commit', folder: c.bp, files: [VARS, RULES], message: "Cloud engineers get AWS, nurses don't", allowBranch: c.bpBranchRe }, { do: 'code.command', id: 'workbench.view.scm' }],
      standIn: [{ do: 'code.command', id: 'workbench.view.scm' }] },
    { id: 'n01-push', piece: 1, write: true, cloud: true, say: S('Then I push it to GitHub.'),
      do: [{ do: 'code.push', folder: c.bp, branch: c.bpBranch }], standIn: [{ do: 'code.command', id: 'workbench.view.scm' }] },
    { id: 'n01-pr', piece: 1, write: true, cloud: true,
      say: S('I open a pull request. Nothing in the lab changes yet.'),
      previewSay: S('This is the pull request for the same change, from an earlier run: pull request 204. Nothing in the lab changes yet.'),
      do: [{ do: 'gh.createPr', branch: c.bpBranch, title: c.prTitle, body: c.prBody }, { do: 'web.open', url: (x) => x.pr.url }],
      wait: { check: 'prChecks', waiting: 'GitHub is testing the change (about 3 minutes)', ready: 'Tests done, plan posted' },
      standIn: [{ do: 'web.open', url: (x) => x.pr.url }] },
    { id: 'n01-checks', piece: 1, say: S('I designed the pipeline with two identities and no stored secret. On every pull request, the plan runs with a read-only identity. It lists what would change, and changes nothing.'),
      do: [{ do: 'web.open', url: (x) => `${x.pr.url}/checks` }, { do: 'web.highlight', target: [{ re: '^Terraform plan', nth: 0 }, { re: 'plan', nth: 0 }], tag: 'The plan: a dry run' }] },
    { id: 'n01-scanners', piece: 1, say: S('Then my tests and two scanners run: Checkov for unsafe settings, TruffleHog for secrets. A failed Checkov check blocks the merge.'),
      do: [{ do: 'web.open', url: (x) => x.pr.url }, { do: 'web.highlight', target: { re: 'All checks have passed|checks? passed|successful checks', block: 'div' }, tag: 'Tests and two scanners: green' }] },
    { id: 'n01-plan', piece: 1, say: S('I read every plan before I merge. Once, every plan showed six owner changes that nobody made. I fixed the cause, because noise in a plan hides a real change. This plan shows only my change.'),
      do: [{ do: 'web.open', url: (x) => x.planUrl || x.pr.url }, { do: 'web.highlight', target: { re: 'What this change does', block: "*[contains(@class,'comment-body')]" }, tag: 'In plain words' }] },
    { id: 'n01-merge', piece: 1, write: true, cloud: true, say: S('I merge it, and the apply starts. The limit: in this lab I am the only reviewer. Production needs a second person.'),
      do: [{ do: 'gh.merge' }],
      wait: { check: 'approvalIssue', waiting: 'The build is getting ready (about 3 minutes to the approval request)', ready: 'Approval request is open' },
      standIn: [{ do: 'web.open', url: (x) => x.pr.url }] },
    // PENDING BUILD (N01 note): Review deployments is not available on this
    // private repo (readiness/approve-howto.md); the gate is the "Approve:
    // apply" issue, and PR #228 (open) makes the owner name the exact saved
    // plan. The approval is ALWAYS the owner's own hand, never the cockpit's.
    { id: 'n01-gate', piece: 1, cloud: true,
      say: S('The apply stops and waits for me. Only my approval gives the pipeline its write identity. The write identity is still Tier 0, and I recorded that risk.'),
      previewSay: S(`The apply stops and waits for me. This is an earlier gate, from ${day(c.issue?.created)}. Only my approval gives the pipeline its write identity. The write identity is still Tier 0, and I recorded that risk.`),
      hand: 'Approve in GitHub yourself: open the run, click Review deployments, then Approve and deploy.',
      do: [{ do: 'web.open', url: (x) => x.issue.url }, { do: 'web.highlight', target: { re: 'is waiting for a human decision|waiting for' }, tag: 'The human gate' }, { do: 'web.focus', target: { css: 'textarea' } }],
      wait: { check: 'applyDone', waiting: 'Waiting for your approval, then building (about 4 minutes)', ready: 'Built: the change is live', onReady: [{ do: 'web.open', url: (x) => x.applyRun.url }] },
      standIn: [{ do: 'web.open', url: (x) => x.issue.url }] },
    { id: 'n01-applied', piece: 1, say: S("Approved and applied. This is the apply run's own log of what changed."),
      do: [{ do: 'web.open', url: (x) => x.applyRun.url }, { do: 'web.highlight', target: { re: 'Applied:' }, tag: 'What changed' }],
      // signedOut (win/record.mjs only): GitHub hides a run's summary from a
      // reader who is not signed in. The hidden recorder then shows the run's
      // own log (gh CLI, read only): here, the apply run of this change.
      signedOut: [{ do: 'gh.log', run: (x) => (x.changeRun || x.applyRun).id, name: 'terraform-apply', job: 'terraform apply', from: '^Apply complete!' }] },
    { id: 'n01-entra', piece: 1, cloud: true, say: S('In Entra, my new package appears in this list once the apply runs, next to the nurse package without AWS.'),
      do: [{ do: 'web.open', url: PKGS, settle: 6000 }, { do: 'web.highlight', target: { text: 'IT - Cloud Engineering Apps', row: true }, tag: 'New' }],
      standIn: [{ do: 'web.open', url: PKGS, settle: 6000 }] },
    // 2026-12-01: the lab guide's recap step (n01-strip) left the clip. It told no new fact.

    // ================================================================= N02
    // OrangeHRM (PR #255, ADR 0028; readiness/hr-flow.md). HR clicks in
    // OrangeHRM by hand in the take (the presenter, or hr-clicks.mjs). A
    // preview hires nobody: it shows the captured OrangeHRM run of
    // 2026-11-07 (captures/E170-E173-orangehrm) and the real chain after it.
    // Times: AD about 1.5 min after HR's save; Entra "on its next sync cycle".
    // 2026-12-01: no lab guide in the clips. The guide steps' lines moved to the real screens next to them.
    { id: 'n02-list', piece: 2, cloud: true, say: S("I built the hire flow so that a person starts in HR and nowhere else. HR works in OrangeHRM, the open-source edition. It stands in for the hospital's own HR system. These HR screens are from an earlier run, on November 7. This is HR's employee list. IT numbers start with 400."),
      hand: 'OrangeHRM (signed in before recording, zoom 110%): PIM > Employee List.',
      do: [{ do: 'web.open', url: OHRM_LIST, settle: 2000 }], standIn: [{ do: 'web.show', url: SAMHR('hire-01-employee-list.png'), settle: 400 }] },
    { id: 'n02-add', piece: 2, cloud: true, say: S('HR types the name and the employee number, 400104.'),
      hand: 'PIM > Add Employee: Sam, Rivera, Employee Id 400104 (replace the pre-filled counter), Save.',
      do: [{ do: 'web.open', url: OHRM_LIST, settle: 1000 }], standIn: [{ do: 'web.show', url: SAMHR('hire-02-add-employee.png'), settle: 400 }] },
    { id: 'n02-job', piece: 2, cloud: true, say: S('On the Job tab, HR sets the start date, the job title and the department. There is no password field. HR never sees a password.'),
      hand: 'Add Employee: Sam Rivera, Employee Id 400104, Save. Job tab: Joined Date today, Job Title Cloud Engineer, Sub Unit Information Technology, Full-Time Permanent, Save.',
      do: [{ do: 'web.open', url: OHRM_LIST, settle: 1000 }], standIn: [{ do: 'web.show', url: SAMHR('hire-03-job.png'), settle: 400 }] },
    { id: 'n02-manager', piece: 2, cloud: true, say: S('HR sets the manager. I made the connector wait until the job and the manager are both saved, so the hire goes out once, complete.'),
      hand: 'Report-to tab: Assigned Supervisors + Add, Joan Ferris, Direct, Save. This Save is the last HR click.',
      do: [{ do: 'web.open', url: OHRM_LIST, settle: 1000 }], standIn: [{ do: 'web.show', url: SAMHR('hire-04-report-to.png'), settle: 400 }] },
    { id: 'n02-saved', piece: 2, cloud: true, say: S('HR saves. That is the last click a person makes.'),
      do: [{ do: 'web.open', url: OHRM_LIST, settle: 1000 }], standIn: [{ do: 'web.show', url: SAMHR('hire-05-report-to-saved.png'), settle: 400 }] },
    { id: 'n02-connector', piece: 2, say: S("Within a minute, my connector sends the change through HR-SYNC, a robot identity with no stored password. The limit: the connector still needs a GitHub sign-in to write the change. This log is from a test run of the same chain, with a test worker."),
      do: [{ do: 'code.open', ws: c.v2?.ws }, { do: 'code.closeAll' }, { do: 'code.file', file: OHRMEV_F('connector.log'), line: lineOf(OHRMEV_F('connector.log'), /SEND {2}hire/), endLine: lineOf(OHRMEV_F('connector.log'), /ACCEPTED {2}HR: hire/), highlight: true }] },
    { id: 'n02-least', piece: 2, say: S("I gave the connector one view of eight fields and nothing else. I tested it: a request for a birthday or a salary is refused."),
      do: [{ do: 'code.file', file: OHRMEV_F('least-data-proof.txt'), line: 1, endLine: 6, highlight: true }] },
    { id: 'n02-run', piece: 2, say: S("I chose Microsoft's API-driven HR provisioning. Only the HR source is a stand-in. Here the API answered: accepted."),
      do: [{ do: 'web.open', url: `${GHR}/actions/runs/42398357477`, settle: 4000 }] },
    { id: 'n02-ad', piece: 2, say: S("The provisioning agent on DC01 created the account in Active Directory. In the test run, that took about a minute and a half from HR's last click."),
      do: [{ do: 'code.file', file: OHRMEV_F('watch-hire.log'), line: 1, endLine: 2, highlight: true }] },
    { id: 'n02-entra', piece: 2, say: S("Entra picked it up on its next sync cycle. Group rules, the job's package, ServiceNow and AWS followed. Code review found one flaw: when the feed could not read its own history, it guessed. I changed it to stop instead."),
      do: [{ do: 'code.file', file: OHRMEV_F('watch-hire.log'), line: 3, endLine: lineOf(OHRMEV_F('watch-hire.log'), /AWS IdC user/), highlight: true }] },

    // ================================================================= N03
    // 2026-12-02: no on-screen stand-in label, so the line names the stand-in person.
    { id: 'n03-sam', piece: 3, say: S('I built one account for two directories. Sam lives in Active Directory, for hospital PCs, and in Entra, for cloud apps.'),
      previewSay: c.sam?.standIn ? S(`I built one account for two directories. Sam is not hired in the lab now, so this is ${c.sam.standIn}, hired the same way: in Active Directory and in Entra.`) : undefined,
      do: [{ do: 'find', what: 'sam' }, { do: 'web.open', url: userPage, settle: 6000 }, { do: 'web.click', target: { role: 'tab', name: 'Properties' } }, { do: 'web.highlight', target: { re: '^On-premises sync enabled', widen: 220 }, tag: 'One account, both places' }] },
    // 2026-12-01: no lab guide in the clips. The two guide steps became one step on the Cloud Sync log of the test hire (N02's evidence, read only).
    { id: 'n03-sync', piece: 3, say: S("I chose Cloud Sync: one light agent writes HR's hires into Active Directory and syncs them to Entra, with no sync server. This log shows both jobs. It broke twice: DC01 shuts down at night, and sync paused, once for an evening and once for six days. Now a pre-flight check clears it."),
      do: [{ do: 'code.open', ws: c.v2?.ws }, { do: 'code.closeAll' }, { do: 'code.file', file: OHRMEV_F('watch-hire.log'), line: 1, endLine: lineOf(OHRMEV_F('watch-hire.log'), /CloudSync .* create success/), highlight: true }] },

    // ================================================================= N04
    // v24 (2026-11-07): Sam (a Cloud Engineer) has no package until N01's
    // change is applied (the owner's approval). In the walk-down (2026-12-05)
    // chapter 19 runs on Day 3, before the hire, so a live take shows Sam's
    // own package. In the 2026-11-07 capture AWS and ServiceNow are shown
    // from the earlier real test-nurse run (captures/test-nurse-run-2026-11-07),
    // and the lines say so. Sam's own first sign-in and his Conditional Access
    // log are real. Timings: hr-flow.md (ServiceNow ~27 min, AWS ~46 min).
    // 2026-12-01: no lab guide in the clips. The guide steps' lines moved to the real screens next to them.
    // 2026-12-02 (no marks in the clips): the Mac captures of the test-nurse run have labels, rings and a
    // pointer circle burned in. 01: replaced by the live Entra page (read only). 02, 03, 05: cropped so the
    // mark is outside the frame. 04 (a ring around the key row): dropped; its line is on the hire log.
    { id: 'n04-nurse', piece: 4, say: S("I built access from the job, not from tickets. This is the nurse package in Entra. An automatic policy gives it to each nurse on day one, from HR's department and job title. Sam's own package comes from the code change in chapter 19, which I make before his hire."),
      do: [{ do: 'web.open', url: PKGS, settle: 8000 }, { do: 'web.click', target: { text: 'Nurse - Clinical Apps', exact: true } }, { do: 'web.click', target: { text: 'Assignments', exact: true } }] },
    { id: 'n04-aws', piece: 4, say: S('This is from an earlier run, on November 7. A nurse hired the same way signed in to the AWS access portal with the hospital login. I set up AWS IAM Identity Center to trust Entra, and Entra creates each user there.'),
      do: [{ do: 'web.show', url: NURSEEV('02-aws-access-portal.png'), crop: [0, 136, 1856, 1044], settle: 400 }] },
    { id: 'n04-portal', piece: 4, say: S('The patient portal is a stand-in: one private storage bucket with no patient data. I gave her read-only access, the smallest access that does the job.'),
      do: [{ do: 'web.show', url: NURSEEV('03-aws-patient-portal-readonly.png'), crop: [0, 246, 1662, 935], settle: 400 }] },
    { id: 'n04-snow', piece: 4, say: S('ServiceNow got the account from Entra, with no ticket. This is the same step in the test hire\'s log.'),
      do: [{ do: 'code.open', ws: c.v2?.ws }, { do: 'code.closeAll' }, { do: 'code.file', file: OHRMEV_F('watch-hire.log'), line: lineOf(OHRMEV_F('watch-hire.log'), /PROVLOG ServiceNow .* create success/), endLine: lineOf(OHRMEV_F('watch-hire.log'), /PROVLOG ServiceNow .* create success/), highlight: true }] },
    { id: 'n04-snow-own', piece: 4, say: S('The nurse signs in to ServiceNow with the same hospital login, from the same earlier run. In my test runs, ServiceNow got the account within about half an hour, and AWS within about forty-five minutes.'),
      do: [{ do: 'web.show', url: NURSEEV('05-servicenow-signed-in.png'), crop: [0, 136, 1500, 844], settle: 400 }] },
    // 2026-12-02: silent clips skip this line (its action changes the lab, so a preview shows nothing new); n04-guard carries it.
    { id: 'n04-signin', piece: 4, write: true, silentSkip: true,
      say: S('Now Sam himself. He signs in for the first time with a Temporary Access Pass. That is a one-time code IT issues for a first sign-in. It also counts as his second check.'),
      do: [{ do: 'tap.signin', who: 'sam', url: 'https://myapps.microsoft.com/' }], preview: [{ do: 'preview.secondCheck' }],
      hand: 'If Microsoft asks Sam to set up a second check, answer it on screen (Ask later / Skip setup).' },
    // Preview: the presenter's portal view of sign-in logs answered 401 on
    // 2026-11-07, so a preview shows Sam's real first sign-in as Entra logged
    // it (read-only by the lab operator: captures/sam-signin-2026-11-07).
    { id: 'n04-guard', piece: 4, say: S("Now the guard. Conditional Access rules check every sign-in: who, from where, and how it was proven. Sam's sign-in log lists each rule that looked at him."),
      previewSay: S("Then I guard the sign-in. This is Sam's real first sign-in, on November 7, as Entra logged it. He used a Temporary Access Pass, a one-time code that also counts as his second check."),
      previewStandIn: true, standIn: [{ do: 'code.open', ws: c.v2?.ws }, { do: 'code.closeAll' }, { do: 'code.file', file: SAMSIGNIN, line: lineOf(SAMSIGNIN, /"authenticationDetails"/), endLine: lineOf(SAMSIGNIN, /"Temporary Access Pass"/) + 2, highlight: true }],
      do: [{ do: 'require', check: 'samSignin' }, { do: 'activate', app: 'browser' }, { do: 'find', what: 'sam' }, { do: 'web.open', url: userPage, settle: 6000 }, { do: 'web.click', target: { text: 'Sign-in logs', exact: true } }, { do: 'signin.openTap' },
        { do: 'web.click', target: [{ role: 'tab', name: 'Conditional Access' }, { text: 'Conditional Access', exact: true, nth: 1 }], timeout: 20000 }, { do: 'web.highlight', target: { re: 'Require MFA for all users', row: true }, tag: 'Every rule that looked at him' }] },
    // 2026-12-05: in the walk-down, chapter 3 is Day 4 and the policies are enforced on Day 9 (chapter 7, part 2),
    // so the live line says report-only. The previewSay is the 2026-11-07 capture, when both were enforced.
    { id: 'n04-ca', piece: 4, lineWithAction: true, say: S('CA001 asks everyone for a second check. CA003 blocks old sign-in methods that cannot do one. Today both are report-only: they log, and block nothing. I enforce them on Day 9, one pull request each. Why these rules? HIPAA requires each person to be proven. NIST and the CIS Controls name a second check as the standard way.'),
      previewSay: S('CA001 asks everyone for a second check, and his pass met it. CA003 blocks old sign-in methods. My first try to enforce a policy failed: security defaults were still on. I turned them off, and CA001 was on 66 minutes later. Three other policies went on before it.'),
      previewStandIn: true, standIn: [{ do: 'code.file', file: SAMSIGNIN, line: lineOf(SAMSIGNIN, /CA001 - Require MFA/) - 1, endLine: lineOf(SAMSIGNIN, /CA003 - Block legacy/) + 1, highlight: true }],
      do: [{ do: 'web.highlight', target: { re: 'CA001 - Require MFA for all users', row: true }, tag: 'CA001' }, { do: 'pause', ms: 3500 }, { do: 'web.highlight', target: { re: 'CA003 - Block legacy authentication', row: true }, tag: 'CA003' }] },

    // ================================================================= N04b
    // ServiceNow depth (readiness/servicenow-depth.md, PR #254, read-only copy
    // .v2/snow). The tickets of the live proof (2026-11-07) were deleted after
    // it, so a preview shows its captured ServiceNow screens and its read-back;
    // the take runs it live after the owner applies #254. ServiceNow asks,
    // Entra decides and grants: never "ServiceNow grants".
    // 2026-12-01: no lab guide in the clips. The guide steps' lines moved to the real screens next to them.
    { id: 'n04b-form', piece: 4.5, say: S("I connected ServiceNow so staff ask for access in one place, with the hospital login. These screens are from an earlier run, on November 7. Sofia, a nurse, asks for the ICU apps for two weeks of night shifts. She gives a reason and an end date. No patient details go in here."),
      do: [{ do: 'web.show', url: SNOWEV('20261107T182703Z/01-nurse-request-form.png'), settle: 400 }] },
    { id: 'n04b-req', piece: 4.5, say: S('She gets a request number. Her manager must approve.'), do: [{ do: 'web.show', url: SNOWEV('20261107T182703Z/02-nurse-request-submitted.png'), settle: 400 }] },
    { id: 'n04b-approve', piece: 4.5, say: S('ServiceNow knows Grace is her manager because Entra sends it, from HR. So there is one org chart, not two. Grace approves.'),
      do: [{ do: 'web.show', url: SNOWEV('20261107T182703Z/03-manager-my-approvals.png'), settle: 400 }] },
    { id: 'n04b-sent', piece: 4.5, say: S("My design: ServiceNow grants nothing itself. It asks Entra for the ICU float package, with the ticket number as the reason. Entra added her within a few minutes, and the ticket closed by itself."),
      do: [{ do: 'code.open', ws: c.v2?.ws }, { do: 'code.closeAll' }, { do: 'code.file', file: SNOWRB, line: lineOf(SNOWRB, /"work_notes"/), endLine: lineOf(SNOWRB, /Closed automatically/), highlight: true }] },
    { id: 'n04b-why', piece: 4.5, say: S("Entra's record names the ticket and the manager, and the access ends on the end date. I gave ServiceNow's app one role on one catalog, and a certificate, not a password. The limit: if ServiceNow were broken into, that catalog would be too."),
      do: [{ do: 'code.file', file: SNOWRB, line: lineOf(SNOWRB, /"justification"/), endLine: lineOf(SNOWRB, /"requestor"/), highlight: true }] },
    { id: 'n04b-test', piece: 4.5, say: S('That first run used a test app, which I deleted. With the lasting app, a later run passed on November 8: the grant reached Entra 3 seconds after the approval.'),   // capture log E182
      do: [{ do: 'web.open', url: PKGS, settle: 6000 }, { do: 'web.highlight', target: [{ text: 'ICU - Float Access', row: true }, { re: '^ICU - Float', row: true }], tag: 'The package she asked for' }] },
    { id: 'n04b-queue', piece: 4.5, say: S('Ava, the IAM engineer, gets what automation cannot finish. Here a nurse in ICU asked for pharmacy dispensing. Her manager said yes. Entra said no, because I made ICU and pharmacy dispensing a forbidden pair. Nothing was granted.'),
      do: [{ do: 'web.show', url: SNOWEV('20261107T185146Z/20-iam-queue.png'), settle: 400 }] },
    { id: 'n04b-inc', piece: 4.5, say: S('A sign-in ticket: Marcus lost his phone, so his second check is gone. Raj on the help desk takes it. In the next part, Raj gives a ticket number as his reason for admin power.'),
      do: [{ do: 'web.show', url: SNOWEV('20261107T180451Z/20-iam-queue.png'), settle: 400 }] },
    { id: 'n04b-leaver', piece: 4.5, say: S("When someone leaves, Entra's leaver workflow removes the standard access. Extras that someone asked for, Ava removes from here with one button."),
      do: [{ do: 'web.show', url: SNOWEV('20261107T180451Z/10-iam-leaver-task.png'), settle: 400 }] },
    { id: 'n04b-leaver-sent', piece: 4.5, say: S('The task number goes into Entra as the reason.'), do: [{ do: 'web.show', url: SNOWEV('20261107T180451Z/11-iam-leaver-task-sent.png'), settle: 400 }] },
    { id: 'n04b-report', piece: 4.5, say: S('The IAM lead sees requests by status, and how long each took. Staff ask, managers approve, Entra decides, and the IAM queue catches the rest.'),
      do: [{ do: 'web.show', url: SNOWEV('20261107T185146Z/21-access-requests-by-status.png'), settle: 400 }] },

    // ================================================================= N05
    // 2026-12-01: no lab guide in the clips. The guide steps' lines moved to the real screens next to them.
    { id: 'n05-signin', piece: 5, write: true, say: S("I gave each IT admin a separate admin account. This is Raj's, adm-raj.patel. Nobody shares it, so the log always shows who acted. In the lab I play every person, so one machine holds the test accounts' keys. In a hospital, Raj holds his own hardware key."),
      do: [{ do: 'identity.signin', id: 'adm-raj.patel', fallback: 'raj', url: `${E}Microsoft_Azure_PIMCommon/ActivationMenuBlade/~/aadgroup` }] },
    { id: 'n05-eligible', piece: 5, say: S('I chose PIM for Groups, so the account holds no admin power until Raj switches it on. A stolen admin account that holds nothing gets nothing.'),
      do: [{ do: 'private.highlight', target: { text: 'PIM-Tier1-Helpdesk', row: true }, tag: 'Eligible: he may borrow it' }] },
    // Karen A4: Raj's reason names a REAL ServiceNow incident (--raj-ticket).
    { id: 'n05-activate', piece: 5, write: true, cloud: true,
      say: S('He switches on help-desk power for his shift, up to eight hours. He types a reason and passes a second check.'),
      previewSay: S('Here he would switch on help-desk power for his shift, up to eight hours, with a reason and a second check. A preview does not switch it on.'),
      do: [{ do: 'require', check: 'rajTicket' }, { do: 'private.click', target: { role: 'button', name: 'Activate', exact: true } }, { do: 'private.type', target: { css: 'textarea' }, text: (x) => `${x.rajTicket}: help-desk shift` }, { do: 'private.click', target: { role: 'button', name: 'Activate', exact: true, nth: 1 } }],
      standIn: [{ do: 'private.highlight', target: { role: 'button', name: 'Activate', exact: true }, tag: 'Activate: a reason, then a second check' }] },
    { id: 'n05-active', piece: 5, cloud: true, say: S('It is on now, with an end time. When that passes, it switches off on its own. In Entra, no IT admin holds an admin role all day. The exceptions are the build account, the two emergency accounts, and the robot identities that build and run the lab. In Active Directory, four Domain Admin accounts are still standing, and PIM cannot reach them.'),
      do: [{ do: 'pim.showActive', group: 'PIM-Tier1-Helpdesk', tag: 'Active, ends on its own' }],
      previewSay: S('This is from an earlier run, on November 7: Ava turned on a role the same way, here an Azure reader role, and it shows as active. When its hour passes, it switches off on its own. I measured it: 2 of my 3 named admins hold admin rights only through activation, and I play all three. The build account still holds a standing role, and four Domain Admin accounts in Active Directory are still standing.'),
      standIn: [{ do: 'web.show', url: BASTION('proof-admin/04-pim-active.png'), settle: 400 }] },

    // ================================================================= N06
    { id: 'n06-header', piece: 6, say: S('I wrote my alarm rules as code, in KQL. The header says what this rule catches and which log it reads.'),
      do: [{ do: 'code.open', ws: DEMO_WS }, { do: 'code.stop', stop: 'detect' }, { do: 'code.file', file: bp('lab/kql/pim-activation.kql'), line: 5, endLine: 20, highlight: true }] },
    { id: 'n06-filter', piece: 6, say: S('It reads the AuditLogs table, where PIM writes every activation, and keeps the completed ones.'),
      do: [{ do: 'code.highlight', file: bp('lab/kql/pim-activation.kql'), line: 58, endLine: 67 }] },
    // 2026-12-01: no lab guide in the clips. The guide step's line moved here (n06-strip).
    { id: 'n06-output', piece: 6, say: S('It returns who, which role, the reason and when, with its MITRE ATT&CK tag. Terraform turns each rule file into one Sentinel rule, through the same pull request and approval as everything else.'),
      do: [{ do: 'code.highlight', file: bp('lab/kql/pim-activation.kql'), line: 86, endLine: 90 }],
      wait: { check: 'pimIncident', waiting: "Waiting for the alarm on Raj's activation (the rule runs every 5 minutes; about 13 minutes last time)", ready: 'The incident is there' } },
    // 07.4: the incident's Alerts tab first, then the user. A preview has no
    // activation of its own: pimIncident then finds the newest earlier
    // incident about Raj (read only), and the banner says so.
    { id: 'n06-incident', piece: 6, say: S("Raj's activation wrote a row in AuditLogs. The rule runs every five minutes. It found the row, and Sentinel opened this incident. Last time, that took about thirteen minutes end to end."),
      previewSay: S(`This incident is from an earlier activation of Raj's, on ${day(c.pimIncident?.created)}. My rule found the row and Sentinel opened it. My first rules ran for nine hours on empty tables: I had skipped the step that sends Entra's logs. Now my setup script keeps that step.`),
      do: [{ do: 'web.open', url: (x) => `https://security.microsoft.com/incidents/${x.pimIncident.providerIncidentId}/alerts?tid=86a2e327-4951-4348-a3c4-6f4b79ffd8f2`, settle: 12000 },
        // 2026-11-15: Defender's incident page is now a "case" page. Alerts and Assets are tree items on the left, not tabs.
        { do: 'web.click', target: [{ role: 'treeitem', name: /^Alerts/ }, { role: 'tab', name: /^Alerts/ }, { re: '^Alerts \\(\\d+\\)$', nth: 0 }], timeout: 30000, settle: 4000 },
        { do: 'web.highlight', target: [{ re: '^Contoso - PIM activation', nth: 0, row: true }, { re: 'PIM activation \\(just-in-time', nth: 1, row: true }], tag: 'The alert' }] },
    { id: 'n06-entities', piece: 6, say: S("The alert names Raj's account. Today every activation opens an incident. At hospital scale that is too noisy, so a pending change raises only the risky ones."),
      do: [{ do: 'web.click', target: [{ role: 'treeitem', name: /^Assets/ }, { role: 'tab', name: /^Assets/ }, { re: '^Assets \\(\\d+\\)$', nth: 0 }], timeout: 30000, settle: 4000 },
        { do: 'web.click', target: { re: '^Users \\(\\d+\\)$', nth: 0 }, settle: 4000 },
        { do: 'web.highlight', target: [{ re: '^ADM Raj Patel$', nth: 0 }, { re: 'adm-raj\\.patel', nth: 0 }], tag: 'Raj, who switched it on' }] },

    // ================================================================= N07
    // On the Windows PC (win/record.mjs) Splunk runs in WSL and has no
    // five-minute feed: its rows come from one replay before the recording
    // (lab/splunk/query-as-operator.mjs). The line says what is true there.
    // 2026-12-01: no lab guide in the clips; the guide step's line (n07-strip) moved here.
    { id: 'n07-rule', piece: 7, say: S("I gave each KQL rule a twin in SPL, Splunk's search language, so the rules move with the hospital, whichever SIEM it owns. A script turns the SPL files into Splunk settings."),
      do: [{ do: 'code.open', ws: DEMO_WS }, { do: 'code.stop', stop: 'detect' }, { do: 'code.file', file: bp('lab/splunk/detections/pim-activation.spl'), line: 73, endLine: 74, highlight: true }] },
    { id: 'n07-run', piece: 7, say: S("It finds Raj's activation too. Twenty-two rules ran here at recording, and each one fired on test events."),
      do: [{ do: 'web.open', url: SPLUNK_PIM, settle: 8000 }, { do: 'web.find', target: { re: '^[1-9][\\d,]* (events?|results?)\\b', nth: 0 }, timeout: 45000 }, { do: 'web.highlight', target: { re: 'adm-raj\\.patel', nth: 0 }, tag: "It found Raj's activation" }],
      // The rule looks back one hour: only a take with Raj's activation (N05)
      // within the hour has his row. A preview activates nothing, so it shows
      // the live search and its count, labelled.
      previewStandIn: true,
      // The Windows PC (2026-12-02): the tenant's audit logs stopped reaching Log Analytics at the trial
      // end (2026-11-26), so the rule's one-hour search finds 0 events now. The frame of the 2026-11-17
      // run has a callout burned in, so it is not used. The PC shows the record of the live feed (E113).
      standIn: process.platform === 'win32'
        ? [{ do: 'code.open', ws: c.v2?.ws }, { do: 'code.closeAll' }, { do: 'code.file', file: SPLUNKLIVE, line: lineOf(SPLUNKLIVE, /"parity_09_15Z"/), endLine: lineOf(SPLUNKLIVE, /"splunk_livefeed"/) + 5, highlight: true }]
        : [{ do: 'web.open', url: SPLUNK_PIM, settle: 8000 }, { do: 'web.highlight', target: { re: '^\\d[\\d,]* (events?|results?)\\b', nth: 0 }, tag: 'The same rule, on the live log' }],
      previewSay: S(process.platform === 'win32'
        ? 'On November 5 I fed Splunk the tenant\'s live logs every five minutes. I measured the copy against Log Analytics: the same count in each table. Then the Splunk twin of my failed sign-in rule fired on real events, as the Sentinel rule did.'
        : "This is the same rule, run on the live log. Twenty-two rules ran here at recording, and each one fired on test events.") },
    { id: 'n07-both', piece: 7, say: S('The limit: that feed was a script on my laptop, and it stopped when the laptop slept. Production uses Microsoft\'s add-on, with an alert when the newest event is too old.'), do: [] },
    { id: 'n07-table', piece: 7, say: S('This table lists my first twenty-four rules and what each one catches. Five more came later.'),   // lab/kql has 29 rule files (24 until 2026-11-07)
      do: [{ do: 'code.open', ws: c.v2?.ws }, { do: 'code.closeAll' }, { do: 'code.file', file: RULES_MD, line: lineOf(RULES_MD, /^\| 1 \|/) - 2, endLine: lineOf(RULES_MD, /^\| 24 \|/), highlight: true }] },

    // ================================================================= N08
    // OrangeHRM leaver (readiness/hr-flow.md): HR to Active Directory took
    // 39 s; Entra on its next Cloud Sync cycle. A preview shows the captured
    // run of 2026-11-07. Do not say "a leaver gets no new access" (the ICU
    // package gap in hr-flow.md).
    { id: 'n08-record', piece: 8, cloud: true, say: S('One HR click starts my leaver flow. These HR screens are from an earlier run, November 7. Sam leaves.'),
      hand: 'OrangeHRM: PIM > Employee List, Sam Rivera, Job tab.',
      do: [{ do: 'web.open', url: OHRM_LIST, settle: 2000 }], standIn: [{ do: 'web.show', url: SAMHR('leave-00-job-tab.png'), settle: 400 }] },
    { id: 'n08-terminate', piece: 8, cloud: true, say: S('HR clicks Terminate Employment, picks the reason, and saves.'),
      hand: 'Terminate Employment: date today, reason Resigned, Save.',
      do: [{ do: 'web.open', url: OHRM_LIST, settle: 1000 }], standIn: [{ do: 'web.show', url: SAMHR('leave-01-terminate.png'), settle: 400 }] },
    { id: 'n08-past', piece: 8, cloud: true, say: S('OrangeHRM now lists him as a past employee.'),
      do: [{ do: 'web.open', url: OHRM_LIST, settle: 1000 }], standIn: [{ do: 'web.show', url: SAMHR('leave-02-terminated.png'), settle: 400 }] },
    { id: 'n08-connector', piece: 8, say: S('Within seconds, my connector sends one fact: not active. The reason stays in HR. These logs are from a test run.'),
      do: [{ do: 'code.open', ws: c.v2?.ws }, { do: 'code.closeAll' }, { do: 'code.file', file: OHRMEV_F('connector.log'), line: lineOf(OHRMEV_F('connector.log'), /SEND {2}Test Hris leaves/), endLine: lineOf(OHRMEV_F('connector.log'), /ACCEPTED {2}HR: Test Hris leaves/), highlight: true }] },
    { id: 'n08-ad', piece: 8, say: S('In this test run, on November 7, Active Directory switched the account off 39 seconds after HR saved.'),   // capture log E176 (lab/hris/README.md, Measured times)
      do: [{ do: 'code.file', file: OHRMEV_F('watch-leave.log'), line: lineOf(OHRMEV_F('watch-leave.log'), /HR->AD .* other skipped/), endLine: lineOf(OHRMEV_F('watch-leave.log'), /HR->AD .* update success/), highlight: true }] },
    { id: 'n08-entra', piece: 8, say: S('Entra followed on its next sync cycle: 10 minutes 37 seconds after HR, in this run.'),   // E176
      do: [{ do: 'code.file', file: OHRMEV_F('watch-leave.log'), line: lineOf(OHRMEV_F('watch-leave.log'), /enabled=False/), endLine: lineOf(OHRMEV_F('watch-leave.log'), /enabled=False/) + 1, highlight: true }] },
    { id: 'n08-apps', piece: 8, say: S('ServiceNow and AWS followed at their next sync: 20 minutes and 39 minutes in this run. In my first leaver, my script said FAILED after AWS had already disabled the account: it read the wrong field. I fixed it.'),   // E176; field note 3
      do: [{ do: 'code.file', file: OHRMEV_F('watch-leave.log'), line: lineOf(OHRMEV_F('watch-leave.log'), /ServiceNow .* disable success/), endLine: lineOf(OHRMEV_F('watch-leave.log'), /PROVLOG AWS .* disable success/), highlight: true }] },
    // 2026-12-01: no lab guide in the clips. This line stays on the leave log (do: [] keeps the screen).
    { id: 'n08-two', piece: 8, say: S('Two things are separate. The HR change switches the account off. The leaver workflow then removes access packages and ends sessions. I added a Logic App for the packages that came from the job; its test passed on November 10.'), do: [] },

    // ================================================================= N09
    { id: 'n09-run', piece: 9, write: true, cloud: true, say: S('Every step leaves a record. One click runs the evidence workflow. It reads Entra with a read-only identity.'),
      previewSay: S(`I built the audit evidence as one workflow. It reads Entra with a read-only identity. A preview does not start it, so the next screens show an earlier run, from ${day(c.evRun?.created)}.`),
      do: [{ do: 'gh.runWorkflow', workflow: 'evidence-pack.yml' }],
      wait: { check: 'evidenceDone', waiting: 'Filing the evidence (a few minutes)', ready: 'Filed', onReady: [{ do: 'web.open', url: (x) => x.evRun.url }] },
      standIn: [{ do: 'web.open', url: `${GH}/actions/workflows/evidence-pack.yml`, settle: 5000 }, { do: 'web.highlight', target: { re: '^Run workflow$', nth: 0 }, tag: 'One click' }],
      // Signed out there is no Run workflow button: the workflow's manual trigger is shown in its file.
      signedOut: [{ do: 'code.open', ws: c.tourWs }, { do: 'code.closeAll' }, { do: 'code.file', file: `${c.tourLab}/.github/workflows/evidence-pack.yml`, line: lineOf(`${c.tourLab}/.github/workflows/evidence-pack.yml`, /^\s*workflow_dispatch:/), highlight: true }] },
    { id: 'n09-summary', piece: 9, say: S('It files seven records: PIM activations, live admin assignments, the PIM audit trail, access review decisions, sign-in rules, MFA registration, and who holds admin roles.'),
      do: [{ do: 'web.open', url: (x) => x.evRun.url }, { do: 'web.waitFor', target: { re: '^Evidence pack filed', nth: 0 }, timeout: 300000 }, { do: 'web.highlight', target: { re: '^Evidence pack filed', nth: 0 }, tag: 'Seven records' }],
      signedOut: [{ do: 'gh.log', run: (x) => x.evRun.id, name: 'evidence-pack', from: '^## Evidence pack filed', to: '^\\| Everyone with a powerful role' }] },
    { id: 'n09-hashes', piece: 9, say: S('Each file gets a SHA-256 hash, and the run downloads every file again to compare. Code review found a gap: a timed-out download did not fail the run. I made it fail.'),
      do: [{ do: 'web.clickIf', target: { re: 'SHA-?256|fingerprint', nth: 0 } }, { do: 'web.highlight', target: [{ re: 'SHA-?256', nth: 0 }, { re: 'fingerprint', nth: 0 }], tag: 'A fingerprint per file' }],
      signedOut: [{ do: 'gh.log', run: (x) => x.evRun.id, name: 'evidence-pack', from: 'Fingerprints \\(SHA-256\\)', to: '`manifest\\.json`' }] },
    { id: 'n09-store', piece: 9, lineWithAction: true, say: S("Here is the store. It has three folders. The evidence folder holds the packs. The change feed is Azure's own ordered log of every add, change or delete. The logs folder is Azure's older logging; the lab sends its access logs to Log Analytics instead."),
      do: [{ do: 'web.open', url: EVIDENCE, settle: 9000 }, { do: 'web.highlight', target: { text: 'evidence', exact: true, row: true }, tag: 'The packs' }, { do: 'pause', ms: 5000 }, { do: 'web.highlight', target: { text: '$blobchangefeed', exact: true, row: true }, tag: "Azure's ordered change log" }, { do: 'pause', ms: 5000 }, { do: 'web.highlight', target: { text: '$logs', exact: true, row: true }, tag: 'Older logging (unused)' }],
      // The Windows PC (2026-12-02): the Azure subscription is disabled and the Containers page answers
      // ContainerOperationFailure (400). The frames of the 2026-11-15 clip have callouts burned in, so the
      // PC shows the store's own Terraform.
      previewStandIn: process.platform === 'win32',
      standIn: [{ do: 'code.open', ws: c.v2?.ws }, { do: 'code.closeAll' }, { do: 'code.file', file: STORETF, line: lineOf(STORETF, /^\s*blob_properties \{/), endLine: lineOf(STORETF, /change_feed_retention_in_days/), highlight: true }],
      previewSay: S('I wrote the store in Terraform. Versioning keeps an overwrite as a new version, and the change feed is a second, ordered record of every change. In my test, a delete was refused and an overwrite kept the old version.') },
    // BLOCKER (2026-11-07 dry run): adm-presenter has no blob read on the
    // evidence container ("Showing all 0 items" with an error). Until the
    // owner grants a read-only data role (Storage Blob Data Reader on that
    // container, a lab change), the pack's contents are shown on the run's
    // own summary, which lists what it filed.
    { id: 'n09-pack', piece: 9, say: S('At first the pack was one record short: the PIM history needed a write permission. I read it from the audit log instead, so the identity stays read-only.'),
      do: [{ do: 'web.open', url: (x) => x.evRun.url, settle: 5000 }, { do: 'web.highlight', target: [{ re: 'SUMMARY\\.md', nth: 0 }, { re: 'SHA256SUMS', nth: 0 }, { re: '^Evidence pack filed', nth: 0 }], tag: 'Records, fingerprints, summary' }],
      signedOut: [{ do: 'gh.log', run: (x) => x.evRun.id, name: 'evidence-pack', from: '\\[\\+\\] evidence-packs/.*pim_activation_history\\.json', to: '\\[\\+\\] evidence-packs/.*manifest\\.json' }] },
    { id: 'n09-lock', piece: 9, say: S('The store is set to write-once. In the lab the lock stays in its trial setting, so the lab can be torn down. A hospital locks it for good. So an auditor can check it, instead of taking my word.'),
      do: [{ do: 'web.open', url: EVIDENCE, settle: 9000 }, { do: 'web.highlight', target: { text: 'evidence', exact: true, row: true }, tag: 'Write once (trial lock: Unlocked)' }],
      previewStandIn: process.platform === 'win32',
      standIn: [{ do: 'code.file', file: STORETF, line: lineOf(STORETF, /^\s*immutability_policy \{/), endLine: lineOf(STORETF, /error_message = "immutability_state = \\"Locked\\" is irreversible/), highlight: true }],
      previewSay: S('The store is write-once. In the lab the policy stays Unlocked, so the lab can be torn down. A lock cannot be undone, so my code needs a second, explicit step. A hospital locks it.') },

    // ================================================================= N10
    // 2026-12-01: no lab guide in the clips. The title step left; the robots line moved to the owners page.
    { id: 'n10-review', piece: 10, say: S("I set up Entra's governance features as code. This access review runs every quarter on help-desk admin power. I chose: no answer means removed. For a nurse's job access, no answer means kept, so a silent reviewer never locks a nurse out."),
      do: [{ do: 'web.open', url: `${E}Microsoft_AAD_ERM/DashboardBlade/~/Controls`, settle: 8000 }, { do: 'web.click', target: { text: 'Access reviews', exact: true } }, { do: 'web.highlight', target: { text: 'Privileged access review: PIM-Tier1-Helpdesk', row: true }, tag: 'Every quarter; no answer = removed' }] },
    { id: 'n10-request', piece: 10, say: S('Requested extras: Test User C, a nurse, asked for ICU float access. Her manager approved it. It expires by itself after 180 days.'),
      hand: "Read Test User C's request reason off this screen (11.3).",
      do: [{ do: 'web.open', url: PKGS, settle: 8000 }, { do: 'web.click', target: { text: 'ICU - Float Access', exact: true } }, { do: 'web.click', target: { text: 'Requests', exact: true } }, { do: 'web.highlight', target: { text: 'Test User C', row: true }, tag: 'Manager approved; ends after 180 days' }] },
    { id: 'n10-sod', piece: 10, say: S("Blocked combinations: I marked pharmacy dispensing incompatible with the nurse and ICU packages. In my test, the nurse's request was refused, and my report found 0 people holding both."),
      do: [{ do: 'web.open', url: PKGS, settle: 8000 }, { do: 'web.click', target: { text: 'Pharmacy - Controlled Substances Apps', exact: true } }, { do: 'web.click', target: { re: '^Separation of duties' } }, { do: 'web.highlight', target: { text: 'Nurse - Clinical Apps', row: true }, tag: 'Never together' }] },
    { id: 'n10-passkey', piece: 10, say: S('Passkeys: each IT admin account has one, because admins are the biggest target. A passkey works only on the real site, so a fake site cannot use it.'),
      do: [{ do: 'web.open', url: `${E}Microsoft_AAD_UsersAndTenants/UserProfileMenuBlade/~/UserAuthMethods/userId/3b1f4493-6390-4fd2-afcf-ac4e7fdc620c/hidePreviewBanner~/true`, settle: 8000 }, { do: 'web.highlight', target: { text: 'Passkey', exact: true }, tag: 'Passkey (software)' }] },
    { id: 'n10-ca002', piece: 10, say: S('The limit: in the lab these are software passkeys on one computer. So the rule that requires them stays report-only until hardware keys exist.'),
      do: [{ do: 'web.open', url: CA_POLICIES, settle: 8000 }, { do: 'web.highlight', target: { re: '^CA002 - Require phishing-resistant MFA for admins', row: true }, tag: 'Report-only' }] },
    { id: 'n10-breakglass', piece: 10, say: S('My two break-glass accounts sit outside every sign-in rule, so a bad rule cannot lock everyone out. Any use raises an alarm.'),
      do: [{ do: 'web.open', url: `${E}Microsoft_AAD_ConditionalAccess/PolicyBlade/policyId/7817077c-7e46-4a45-a599-7ddf685e9a9c`, settle: 8000 }, { do: 'web.click', target: { text: 'All users included and specific users excluded', exact: true } }, { do: 'web.click', target: { text: 'Exclude', exact: true } }, { do: 'web.highlight', target: { text: 'Break-Glass-Admins' }, tag: 'Outside every sign-in rule' }] },
    { id: 'n10-owners', piece: 10, say: S("Robot identities need owners too. The AWS app's owners can change how people sign in, so I named two admins, plus the pipeline identity that manages it as code."),
      do: [{ do: 'web.open', url: AWS_APP_OWNERS, settle: 8000 }, { do: 'web.highlight', target: { text: 'ADM Ava Lin', exact: true, row: true }, tag: 'Named owners' }] },

    // ================================================================= N11
    // 2026-11-07 (readiness/pam-microsoft.md, ADR 0036): Key Vault for
    // Kubernetes RAN (PR #232), the Key Vault leak measured (PR #235, E132),
    // Bastion session recording RAN once (PR #247, E133; Bastion is deleted
    // after each capture, so the screens are that run's own frames and the
    // reviewer's playback video), Windows LAPS on DC01 RAN (PR #225), Intune
    // EPM RAN on a test PC (E188, PR #293: default-response approval; the
    // per-app rule never reached the PC), PC LAPS backed up to Entra. Lines from the hand-off's fixes; never
    // "a few minutes" for EPM (an approval lasts 24 hours).
    // 2026-12-01: no lab guide in the clips. The guide steps' lines moved to the real screens next to them.
    { id: 'n11-k8s', piece: 11, say: S('I moved privileged access to Microsoft products, because the hospital already runs on Microsoft. PIM stays the core, and Key Vault holds the secrets. Here an app in Kubernetes reads one secret with no stored password, and is refused the secret next to it.'),
      do: [{ do: 'code.open', ws: c.v2?.ws }, { do: 'code.stop', stop: 'pam-microsoft' }, { do: 'code.file', file: v2f('k8skv', 'lab/evidence/k8s-keyvault/20261107T013045Z/run.log'), line: 1304, endLine: 1326, highlight: true }] },
    { id: 'n11-leak', piece: 11, say: S('Terraform writes a state file as it works. I measured it on Key Vault: the usual read left the password in three files. The ephemeral read left it in none.'),
      do: [{ do: 'code.file', file: v2f('kvleak', 'lab/evidence/keyvault-state-leak/20261107T014803Z/run.txt'), line: 18, endLine: 21, highlight: true }] },
    { id: 'n11-bastion-pim', piece: 11, lineWithAction: true, say: S('This is from an earlier run, on November 7. An admin could not open the domain controller page until she turned on a read-only role in PIM, with no approval. The admin power came from a shared password.'),
      do: [{ do: 'web.show', url: BASTION('proof-admin/01-before-pim-no-access.png'), settle: 400 }, { do: 'pause', ms: 3500 }, { do: 'web.show', url: BASTION('proof-admin/04-pim-active.png'), settle: 400 }] },
    { id: 'n11-bastion', piece: 11, say: S('Then she connected through Azure Bastion from the browser. Bastion recorded the session, and a second admin played it back.'),
      do: [{ do: 'web.video', url: BASTION('proof-playback/video-reviewer/page@36c5d32a298a0a846569c4ac6b57b052.webm'), at: 38 }] },
    { id: 'n11-premium', piece: 11, say: S('Recording needs the Premium tier, at about forty-five cents an hour. So I create Bastion to show it, then delete it. In the lab it is a demonstration, not an always-on control.'),
      do: [{ do: 'web.show', url: BASTION('proof-admin/08-recordings-list.png'), settle: 400 }] },
    { id: 'n11-laps', piece: 11, say: S('Windows LAPS gives a computer a long random admin password and rotates it. On DC01 it now rotates the repair password.'),
      do: [{ do: 'code.open', ws: c.v2?.ws }, { do: 'code.file', file: ad('06-laps-apply-and-rotation.log'), line: 7, endLine: 10, highlight: true }] },
    { id: 'n11-epm', piece: 11, say: S('Intune Endpoint Privilege Management lets a standard user run one approved app as admin. On a test PC, an IT admin approved one request, and the app ran elevated while the user stayed standard. The rule for that app never reached the PC, so the request used the default approval setting.'),
      do: [{ do: 'code.file', file: v2f('bastion', 'lab/scripts/intune/New-IntuneEpmAndLaps.ps1'), line: 142, endLine: 173, highlight: true }] },
    { id: 'n11-lost', piece: 11, say: S('What I lost: a PAM vault checks out one shared password to one person, and Microsoft has no direct match. So each admin has a named account and borrows power through PIM. The exception: the built-in domain administrator is still shared, and the recorded session used it.'),
      do: [] },   // stays on the EPM script (no lab guide in the clips since 2026-12-01)

    // ================================================================= N12
    // RAN · tenant on DC01 (E116-E118). The DC01 console screens (Active
    // Directory Users and Computers, Group Policy Management) have no cockpit
    // driver yet: these steps show the run's own evidence (PR #225, read
    // only, cockpit/.v2/ad) in the v2 VS Code window.
    // 2026-12-01: no lab guide in the clips. The tiers line moved to the first log; the why and what-is-left
    // lines stay on the log before them (do: [] keeps the screen).
    { id: 'n12-built', piece: 12, say: S('I hardened Active Directory with admin tiers. Tier 0 controls Active Directory, Tier 1 runs the servers, and Tier 2 is the help desk and staff PCs. On DC01 I built the three tiers: folders, groups, and one admin account per tier.'),
      do: [{ do: 'code.open', ws: c.v2?.ws }, { do: 'code.closeAll' }, { do: 'code.file', file: ad('07-verify-and-signin.log'), line: 3, endLine: 19, highlight: true }] },
    { id: 'n12-why', piece: 12, say: S('Why tiers: an admin sign-in leaves a reusable credential on the computer. A domain admin on an infected nurse PC can lose the whole domain. With tiers, a Tier 0 login never touches a lower tier.'),
      do: [] },
    { id: 'n12-gpo', piece: 12, say: S('My Group Policy denies Tier 0 accounts any sign-in to Tier 1 and Tier 2 computers. No computer sits in those tiers yet. In a short test, a Tier 2 PC refused the Tier 0 admin, but the test sent Tier 0 passwords to that PC, so I rotated them.'),
      do: [{ do: 'code.file', file: ad('03-tiering-apply.log'), line: 12, endLine: 16, highlight: true }] },
    { id: 'n12-protected', piece: 12, say: S('I put the new admins in Protected Users, which blocks weaker sign-in methods. Three older admins stay out, because the remote path to DC01 still needs NTLM.'),
      do: [{ do: 'code.file', file: ad('03-tiering-apply.log'), line: 9, endLine: 11, highlight: true }] },
    { id: 'n12-laps', piece: 12, say: S("Windows LAPS now rotates DC01's repair password every thirty days, encrypted in Active Directory. I forced one rotation and logged it."),
      do: [{ do: 'code.file', file: ad('06-laps-apply-and-rotation.log'), line: 7, endLine: 10, highlight: true }] },
    { id: 'n12-score', piece: 12, say: S('I measured it with PingCastle: 58 before, 50 after. Lower is better. My own 35 checks passed, and normal users still sign in.'),
      do: [{ do: 'code.file', file: ad('08-pingcastle-after.log'), line: 3, endLine: 3, highlight: true }] },
    { id: 'n12-left', piece: 12, say: S('What is left: move the remote path to Kerberos. Then the older admins can join Protected Users.'),
      do: [] },

    // ================================================================= N13
    // 2026-11-07 (readiness/adfs-migration.md): PR #221 merged (the code);
    // steps 1-6 RAN on DC01 (PR #237, E140): AD FS installed, the app's five
    // claim rules, 5 real sign-ins with valid signatures. The Entra side and
    // the cut-over are BUILT. The Connect Health readiness report is NOT
    // registered yet (ADR 0031). Never say "migrated" or "identical".
    // 2026-12-01: no lab guide in the clips. The what line moved to the first file; the why and next lines
    // stay on the file before them (do: [] keeps the screen).
    { id: 'n13-ran', piece: 13, say: S('I built the move of one app off AD FS. AD FS signs staff in to web apps, and its signing key can forge a sign-in for anyone. For this exercise it runs on our domain controller; production uses a separate server. The test app got all five claims: five real sign-ins, each with a valid signature.'),
      do: [{ do: 'code.open', ws: c.v2?.ws }, { do: 'code.stop', stop: 'adfs' }, { do: 'code.file', file: v2f('adfs', 'lab/evidence/adfs-migration/20261107T0131Z/06-before-adfs.json'), line: 1, endLine: 38, highlight: true }] },
    { id: 'n13-why', piece: 13, say: S('That forged sign-in is the Golden SAML attack. I planned the move in phases, and each phase has its own way back.'),
      do: [] },
    { id: 'n13-rule', piece: 13, say: S('This custom AD FS claim rule cuts the domain off the sign-in name.'),
      do: [{ do: 'code.file', file: v2f('ssm', 'lab/adfs/claims-viewer.rules.txt'), line: 21, endLine: 23, highlight: true }] },
    { id: 'n13-entra', piece: 13, say: S('Entra has no free-form rule, so my Entra app, written as code, uses its built-in step instead.'),
      do: [{ do: 'code.file', file: v2f('ssm', 'lab/terraform/modules/apps/claims_viewer.tf'), line: 183, endLine: 189, highlight: true }] },
    { id: 'n13-next', piece: 13, say: S("The limits: Microsoft's readiness report needs its agent registered on DC01, and it is not yet. One command points the app at Entra, and one points it back. That cut-over has not run."),
      do: [] },
    { id: 'n13-refuse', piece: 13, say: S('My removal script refuses to remove AD FS while it still has sign-ins. Only after a quiet period does it go.'),
      do: [{ do: 'code.file', file: v2f('ssm', 'lab/adfs/scripts/19-Remove-Adfs.ps1'), line: 114, endLine: 117, highlight: true }] },

    // ================================================================= N14
    // RAN · tenant for the clinic estate (E115); the Okta admin console has
    // no cockpit sign-in (no Okta admin in the sign-in tool), so its screens
    // show the code that built them (PR #222, cockpit/.v2/okta). Rows 7 and
    // 8 (cut-over, rollback): wave 1 ran on 2026-11-08 (see n14-cutover).
    { id: 'n14-tracker', piece: 14, say: S('I built the move of a clinic from Okta to Entra. The hospital bought the clinic, and it has three apps in Okta. My script reads Okta and Entra and builds this tracker, so nobody types a status by hand.'),
      // 2026-11-16: the tracker of main (the tour's read-only checkout), not of
      // the older okta branch: main has the wave-1 cut-over of 2026-11-08.
      do: [{ do: 'web.open', url: (x) => `file://${x.tourLab}/lab/okta-migration/status.html`, settle: 3000 }] },
    { id: 'n14-apps', piece: 14, say: S('Each app signs in a different way: Lab Results uses OpenID Connect, Billing uses SAML, and Scheduling is only a bookmark.'),
      do: [{ do: 'code.open', ws: c.v2?.ws }, { do: 'code.closeAll' }, { do: 'code.file', file: okta('lab/terraform/okta/clinic-apps.tf'), line: 117, endLine: 125, highlight: true }] },
    { id: 'n14-policy', piece: 14, say: S("Okta's policy, as code: clinic staff need two factors and sign in again after eight hours, one shift. Anyone else is denied."),
      do: [{ do: 'code.file', file: okta('lab/terraform/okta/clinic-apps.tf'), line: 81, endLine: 100, highlight: true }] },
    { id: 'n14-rules', piece: 14, say: S("I found a trap in Okta's group rules. The clinic-staff rule matches every hospital address. Copied to Entra, it would give lab results to the whole hospital. So I used an assigned group."),
      do: [{ do: 'code.file', file: okta('lab/okta-migration/tracker.md'), line: 31, endLine: 37, highlight: true }] },
    { id: 'n14-before', piece: 14, say: S("I measured the before: a clinic user opens Lab Results, Okta sends her to Entra for her password and code, and the app checks Okta's token. It took twenty-four seconds."),
      do: [{ do: 'code.file', file: okta('lab/okta-migration/results/2026-11-07T005908Z-clinic-lab-results-okta.json'), line: 1, endLine: 14, highlight: true }] },
    { id: 'n14-plan', piece: 14, say: S('I wrote the Entra side as code: one app, one group, one Conditional Access rule. The plan adds five things and changes nothing else.'),
      do: [{ do: 'gh.planComment', pr: 219 }, { do: 'web.highlight', target: { re: '5 to add, 0 to change, 0 to destroy|Plan: 5 to add', nth: 0 }, tag: '5 to add, 0 to change' }] },
    // Rows 7 and 8: the wave-1 cut-over ran on 2026-11-08 (capture log E184,
    // PR #283; results/*-entra.json on main). The line said "has not run yet"
    // until 2026-11-16. The tracker row of main is the proof on screen.
    { id: 'n14-cutover', piece: 14, say: S('I cut over the first app with a script. The cut-over took 30 seconds end to end, and the test sign-in through Entra passed. I ran the rollback too: 34 seconds. The other two apps are next.'),
      do: [{ do: 'code.open', ws: c.tourWs }, { do: 'code.closeAll' },
        // 2026-12-01: the lab guide no longer follows the tracker row: the row is the proof.
        { do: 'code.file', file: `${c.tourLab}/lab/okta-migration/tracker.md`, line: lineOf(`${c.tourLab}/lab/okta-migration/tracker.md`, /^\| Clinic Lab Results/), highlight: true }] },

    // ================================================================= N15
    // 2026-11-07 (readiness/cloud-least-priv.md): Session Manager RAN, then
    // torn down (PR #234 merged, E125-E127): no server runs now, so the
    // screens are that run's transcript and record. Azure least privilege:
    // the custom role, PIM and locks RAN (PR #246, open); the pipeline's
    // narrower scope is BUILT. The honest gaps are said.
    { id: 'n15-ssm', piece: 15, say: S("For people, AWS admin work has one path: a PIM activation in Entra. Session Manager opens a shell with no SSH key and no open port, and logs every command under the person's name."),
      do: [{ do: 'code.open', ws: c.v2?.ws }, { do: 'code.stop', stop: 'ssm-least-priv' }, { do: 'code.file', file: v2f('ssm', 'lab/evidence/aws-session-manager/20261107T0113Z/session-terminal.txt'), line: 1, endLine: 12, highlight: true }] },
    { id: 'n15-refused', piece: 15, say: S("I tested the limits: port forwarding, remote commands, an untagged server and someone else's session were all refused."),
      do: [{ do: 'code.file', file: v2f('ssm', 'lab/evidence/aws-session-manager/20261107T0113Z/record.json'), line: 60, endLine: 76, highlight: true }] },
    { id: 'n15-gaps', piece: 15, say: S('The gaps, plainly. When the activation ends, AWS refuses new access within about eight minutes, but an issued token can last up to an hour, and an open shell stays open. The server user can use sudo. My own automation role still had standing admin and opened a shell with no activation; its deny is written, not applied.'),
      do: [{ do: 'code.file', file: v2f('ssm', 'lab/evidence/aws-session-manager/20261107T0113Z/record.json'), line: 111, endLine: 117, highlight: true }] },
    { id: 'n15-azure', piece: 15, say: S('In Azure I wrote a narrow operations role: start and stop the lab servers and read their logs, but not change their network or run commands. Nobody holds it all day; it is activated in PIM with MFA and a reason.'),
      do: [{ do: 'code.file', file: v2f('azlp', 'lab/evidence/azure-least-privilege/20261107T0230Z/pim-vm-operator.txt'), line: 2, endLine: 13, highlight: true }] },
    { id: 'n15-locks', piece: 15, say: S('Code review found that my own admin robot could escape its AWS guardrails by creating a new role. I added an account-wide deny on IAM changes. The key vaults also have delete locks the pipeline cannot remove.'),
      do: [] },   // stays on the role record (no lab guide in the clips since 2026-12-01)

    // ================================================================= N16
    // Stop 15 (fixed 2026-11-07): its leak tab is the Key Vault record now.
    { id: 'n16-rbac', piece: 16, say: S('I wrote a checker for Kubernetes roles. It flags seven kinds of risky permission, for example a role that can give itself more power, act as someone else, or read every secret.'),
      do: [{ do: 'code.open', ws: c.tourWs }, { do: 'code.stop', stop: 'delivery' }, { do: 'code.file', file: tout('1-rbac-lint.txt'), line: 1 }] },
    { id: 'n16-count', piece: 16, say: S('On a deliberately bad test file it found eleven risky lines. On the clean file, none.'),
      do: [{ do: 'code.highlight', file: tout('1-rbac-lint.txt'), line: lineOf(tout('1-rbac-lint.txt'), /planted bad file/), endLine: lineOf(tout('1-rbac-lint.txt'), /clean file +:/) }] },
    { id: 'n16-scanners', piece: 16, say: S('My rule: a check that never fails proves nothing. So on every change, GitHub feeds both scanners an unsafe file. Both must fail on it, and pass a clean one.'),
      do: [{ do: 'gh.openJob', workflow: 'lab-tests.yml', job: 'scanner positive control' }, { do: 'web.highlight', target: [{ text: 'Self-test (pinned images, as the gate runs them)', row: true }, { re: '^scanner positive control', nth: 0 }, { re: 'must fail on bad', nth: 0 }], tag: 'Must fail on the unsafe file, pass the clean one' }] },
    { id: 'n16-off', piece: 16, say: S('Three things are built and tested, but switched off: Azure Policy in audit mode, an AWS audit trail, and two new alarms. A read-only check showed none is on.'),
      do: [{ do: 'code.open', ws: c.tourWs }, { do: 'code.closeAll' }, { do: 'code.file', file: tout('4-not-yet-on.txt'), line: 1 }, { do: 'code.highlight', file: tout('4-not-yet-on.txt'), line: lineOf(tout('4-not-yet-on.txt'), /^RESULT: none/), endLine: lineOf(tout('4-not-yet-on.txt'), /^  Two new alarms +: off/) }] },

    // ================================================================= N17
    { id: 'n17-tree', piece: 17, lineWithAction: true, say: S('This is everything I built, in VS Code: Terraform for Entra, Azure, AWS and Okta, scripts for what Terraform cannot set, the workflows, and alarm rules in two languages.'),
      do: [{ do: 'code.open', ws: DEMO_WS }, { do: 'code.closeAll' }, { do: 'code.tree', folder: c.bp, reveal: ['lab/terraform', 'lab/scripts', '.github/workflows', 'lab/kql', 'lab/splunk'] }] },
    { id: 'n17-check', piece: 17, silentSkip: true, // silent clips: the servers are off to save cost, so the check is red (owner, 2026-11-11)
      say: S('I run a read-only check from here. It reads the live lab and changes nothing. Here is the result.'),
      do: [{ do: 'code.check', check: 'preflight' }] },
    { id: 'n17-actions', piece: 17, say: S('GitHub Actions runs it all: plans, applies, the HR sync, the nightly drift check and the evidence pack.'),
      do: [{ do: 'web.open', url: `${GH}/actions`, settle: 5000 }, { do: 'web.highlight', target: { re: '^\\d[\\d,]* workflow runs?$', nth: 0 }, tag: 'Every run' }] },
    { id: 'n17-pr', piece: 17, say: S('Every change is a pull request. More than a hundred and thirty are merged, each with its required checks.'),
      do: [{ do: 'web.open', url: `${GH}/pulls?q=is%3Apr+is%3Amerged`, settle: 5000 }, { do: 'web.highlight', target: { re: '^\\d[\\d,]* Closed$|Closed', nth: 0 }, tag: 'Merged, each with checks and a plan' }] },
    { id: 'n17-gate', piece: 17, cloud: true, say: S('And every Terraform apply waits for my approval, here.'),
      previewSay: S(`And every Terraform apply waits for my approval, here. This is an earlier gate, from ${day(c.issue?.created)}.`),
      do: [{ do: 'web.open', url: (x) => x.issue.url }, { do: 'web.highlight', target: { re: 'is waiting for a human decision|waiting for' }, tag: 'My approval' }],
      standIn: [{ do: 'web.open', url: (x) => x.issue.url }] },
    { id: 'n17-thanks', piece: 17, hold: 15, say: S('I built this with an AI coding assistant, and the history says so. I set the goals, made the design calls, and I own every decision. Thanks for watching.'),
      do: [M('overview')] },

    // ================================================================= N18
    // Conditional Access and MFA (README chapter 7; capture-log E12, E30). Read only.
    // 2026-12-01: no lab guide in the clips (the owner). A guide step's line moved to the real screen next to it.
    { id: 'n18-code', piece: 18, say: S('I wrote the Conditional Access policies as Terraform. Two safety rules sit at the top: every policy excludes the break-glass accounts, and every policy starts in report-only mode.'),
      do: [{ do: 'code.open', ws: c.v2?.ws }, { do: 'code.closeAll' }, { do: 'code.file', file: CAMAIN, line: lineOf(CAMAIN, /^# SAFETY: every policy excludes break-glass/), endLine: lineOf(CAMAIN, /^# SAFETY: every policy excludes break-glass/) + 2, highlight: true }] },
    { id: 'n18-states', piece: 18, say: S('This list sets each policy\'s state. Report-only logs what a policy would block, and blocks nothing. So I saw who it would block before it blocked anyone.'),
      do: [{ do: 'code.file', file: TFVARS, line: lineOf(TFVARS, /^ca_policy_states = \{/), endLine: lineOf(TFVARS, /^\s*CA021\s*=/), highlight: true }] },
    { id: 'n18-graduate', piece: 18, say: S('One pull request enforces one policy. This one enforced CA001, the second check for all users. Its report-only data showed no sign-in that it would block. The limit: report-only ran about a day, not 14 days, under a recorded exception for the trial tenant.'),
      do: [{ do: 'web.open', url: `${GH}/pull/79`, settle: 5000 }, { do: 'web.highlight', target: [{ re: 'CA001: report-only to enabled', nth: 0 }, { re: 'report-only to enabled', nth: 0 }], tag: 'One policy, one pull request' }] },
    { id: 'n18-portal', piece: 18, say: S('In Entra, 10 of my 12 policies are on.'),   // live read 2026-11-16: 12 policies, 10 enabled (CA061, the clinic app, came on 2026-11-08), 2 report-only
      do: [{ do: 'web.open', url: CAPOL, settle: 8000 }, { do: 'web.highlight', target: [{ re: 'CA001 - Require MFA for all users', row: true }, { re: '^CA001', nth: 0 }], tag: 'On: enforced' }] },
    { id: 'n18-reportonly', piece: 18, say: S('Two stay report-only. CA002 needs a hardware key for each admin first, and the lab has none. CA021 is dormant: PIM asks for its context only once it is enforced, so today the MFA check in PIM guards activation. The goal of all twelve: a stolen password alone must not open an account.'),
      do: [{ do: 'web.highlight', target: [{ re: '^CA002', row: true }, { re: '^CA002', nth: 0 }], tag: 'Report-only: logs, blocks nothing' }] },

    // ================================================================= N19
    // Break-glass accounts (README chapter 8; capture-log E49, ADR 0003). Files only: no sign-in.
    // 2026-12-01: no lab guide in the clips. The first line moved to the code; the last line stays on the runbook (do: []).
    { id: 'n19-exclude', piece: 19, say: S('I built two break-glass accounts for one case: a bad policy locks out every admin. I made them cloud-only, so they do not depend on Active Directory or sync. In the code, every policy excludes their group.'),
      do: [{ do: 'code.open', ws: c.v2?.ws }, { do: 'code.closeAll' }, { do: 'code.file', file: CABASE, line: lineOf(CABASE, /excluded_groups = \[var\.break_glass_group_object_id\]/), endLine: lineOf(CABASE, /excluded_groups = \[var\.break_glass_group_object_id\]/), highlight: true }] },
    { id: 'n19-alarm', piece: 19, say: S('I wrote an alarm for any sign-in by these accounts, success or failure. One sign-in is enough.'),
      do: [{ do: 'code.file', file: BGKQL, line: lineOf(BGKQL, /^\/\/ WHAT IT CATCHES/), endLine: lineOf(BGKQL, /^\/\/ WHAT IT CATCHES/) + 7, highlight: true }] },
    { id: 'n19-drill', piece: 19, say: S('I ran the first drill on November 5. Each check passed: two accounts, 11 of 11 policies excluding them, and one passkey each.'),
      do: [{ do: 'code.file', file: BGDRILL, line: lineOf(BGDRILL, /"postDrillChecks"/), endLine: lineOf(BGDRILL, /"Keys bg-admin-02"/) + 2, highlight: true }] },
    { id: 'n19-result', piece: 19, say: S('Both accounts signed in with a passkey only. Sentinel raised a high incident 10 minutes after the sign-ins reached the workspace.'),
      do: [{ do: 'code.file', file: BGRUNBOOK, line: lineOf(BGRUNBOOK, /Status: RAN/), endLine: lineOf(BGRUNBOOK, /Status: RAN/) + 5, highlight: true }] },
    { id: 'n19-limit', piece: 19, say: S('The limits: the passkeys are software keys on one computer, and the first passwords were never rotated. Production uses two hardware keys for each account, in separate safes.'),
      do: [] },

    // ================================================================= N20
    // The employee changes jobs (README chapter 5; capture-log E52, its correction E52-corr, and E175). Files only.
    // 2026-12-01: no lab guide in the clips. The first line moved to the script; the last line stays on the capture log (do: []).
    { id: 'n20-script', piece: 20, say: S("I built the mover flow: HR changes the department, and no ticket goes to IT. My script does not write the department. It waits for HR's value to arrive, then checks the access."),
      do: [{ do: 'code.open', ws: c.v2?.ws }, { do: 'code.closeAll' }, { do: 'code.file', file: MOVER, line: lineOf(MOVER, /^\.SYNOPSIS/), endLine: lineOf(MOVER, /^\.SYNOPSIS/) + 6, highlight: true }] },
    { id: 'n20-rules', piece: 20, say: S("Access follows the job. Each birthright package has one automatic policy, which reads HR's department and job title. Requested access does not follow a move: it stays until it expires."),
      do: [{ do: 'code.file', file: BIRTHRIGHT, line: lineOf(BIRTHRIGHT, /"jobProfiles"/), endLine: lineOf(BIRTHRIGHT, /"jobProfiles"/) + 8, highlight: true }] },
    { id: 'n20-run', piece: 20, say: S('In the first live run, Marcus Bello moved from Nursing to ICU. Active Directory had it first, and Entra at the next Cloud Sync cycle. That run waited: DC01 had shut down for the night. Its HR send time was not recorded; this correction row says so.'),
      do: [{ do: 'code.file', file: CAPLOG, line: lineOf(CAPLOG, /^E52-corr,/), endLine: lineOf(CAPLOG, /^E52-corr,/), highlight: true }] },
    { id: 'n20-grace', piece: 20, say: S('The old access does not stop at once. Entra sets it to expire after 72 hours.'),
      do: [] },

    // ================================================================= N21
    // Service accounts and robots (README chapter 14; capture-log E21, E70, ADR 0018). Files only.
    // 2026-12-01: no lab guide in the clips. The first line moved to the script; the owner line stays on the summary (do: []).
    { id: 'n21-script', piece: 21, say: S('I wrote an inventory of the app registrations, managed identities and outside apps: the pipeline, the HR connector and the rest. It checks owners, secrets, permissions and the last sign-in.'),
      do: [{ do: 'code.open', ws: c.v2?.ws }, { do: 'code.closeAll' }, { do: 'code.file', file: NHISCRIPT, line: lineOf(NHISCRIPT, /^\.SYNOPSIS/), endLine: lineOf(NHISCRIPT, /^\.SYNOPSIS/) + 7, highlight: true }] },
    { id: 'n21-findings', piece: 21, say: S('My first run in the tenant found 19 identities and 27 findings: 3 critical, 2 high, 19 medium and 3 low.'),
      do: [{ do: 'code.file', file: NHISUM, line: lineOf(NHISUM, /"findingsBySeverity"/), endLine: lineOf(NHISUM, /"findingsBySeverity"/) + 4, highlight: true }] },
    { id: 'n21-owasp', piece: 21, say: S('Each finding carries an ID from the OWASP Non-Human Identities Top 10.'),
      do: [{ do: 'code.highlight', file: NHISUM, line: lineOf(NHISUM, /"findingsByOwasp"/), endLine: lineOf(NHISUM, /"findingsByOwasp"/) + 10 }] },
    { id: 'n21-owner', piece: 21, say: S('Eight identities had no named owner. I assigned owners, and a second run the same day found none. Five pipeline identities are owned by a role, on purpose.'),   // capture log E70a (the second run, after the owner work)
      do: [] },
    { id: 'n21-policy', piece: 21, say: S('Then I blocked the fault on new apps: a new app cannot have a client secret, and a new certificate lives 180 days at most.'),
      do: [{ do: 'code.file', file: APPPOLICY, line: lineOf(APPPOLICY, /^\.SYNOPSIS/), endLine: lineOf(APPPOLICY, /^\.SYNOPSIS/) + 6, highlight: true }] },

    // ================================================================= N22
    // Contain a compromised account (README chapter 18; capture-log E40, E41, ADR 0017).
    // The three drill steps came from N06 and keep their n06- ids, so their speech points still match.
    // The drill (slice 5): a throwaway itdr-drill account and one test
    // incident. Arming it creates both: a lab change, so a preview shows the
    // newest answered drill card instead.
    // 2026-12-01: no lab guide in the clips. The first line (n22-respond) moved to the drill card.
    { id: 'n06-drill', piece: 22, write: true, cloud: true, say: S('Detection is the first half. The response is the second half. Next is a drill. A script makes a throwaway account and raises one test incident about it. Nothing was stolen.'),
      do: [{ do: 'drill.ensure' }, { do: 'require', check: 'drillPending' }, { do: 'teams.guard', phase: 'before' }, { do: 'web.open', ctx: 'staff', url: SOC_CHANNEL, settle: 12000 }, { do: 'teams.guard', phase: 'after' }],
      standIn: [{ do: 'web.show', url: DRILLEV('01-drill-card-contain.png') }],
      previewSay: S("I built containment so that no account is locked without a person's yes. This is the card from an earlier drill, on November 5. A script made a throwaway account and one test incident. Nothing was stolen.") },
    { id: 'n06-contain', piece: 22, write: true, cloud: true,
      say: S('The alert goes to the security team in Teams. The playbook never acts on its own. A person must press Contain, because a wrong lockout of a clinician hurts patient care.'),
      hand: 'Press "Contain (revoke + disable)" on the card.',
      do: [{ do: 'web.highlight', ctx: 'staff', target: [{ css: 'button', hasText: /^Contain \(revoke \+ disable\)$/, last: true }, { role: 'button', name: /^Contain \(revoke \+ disable\)$/ }], tag: 'Nothing happens until someone says yes' }],
      wait: { check: 'drillContained', waiting: 'Waiting for your Contain on the card (still recording)', ready: 'Drill account switched off' },
      previewSay: S('The alert goes to the security team in Teams. My playbook never acts alone, because a wrong lockout of a clinician hurts patient care. A preview presses nothing.'),
      standIn: [{ do: 'web.show', url: DRILLEV('01-drill-card-contain.png') }] },
    { id: 'n06-contained', piece: 22, needs: 'drill', cloud: true,
      say: S('Approved. The drill account is signed out everywhere and switched off. The decision is written on the incident and on the ServiceNow ticket.'),
      do: [{ do: 'require', check: 'drillContained' }, { do: 'web.highlight', ctx: 'staff', target: (x) => [...(x.drill?.cardMark ? [{ css: `[data-ck-decided="${x.drill.cardMark}"] div`, hasText: /^Decision recorded/, last: true }] : []), { css: 'div', hasText: /^Decision recorded/, last: true }], tag: 'Done, with a name on it' }],
      previewSay: S('In that drill, a person approved: the account was signed out and switched off, and the decision went on the incident and the ticket. A Contain from someone not on the approver list was ignored.'),
      standIn: [{ do: 'web.show', url: DRILLEV('02-decision-recorded.png') }] },
    { id: 'n22-playbook', piece: 22, say: S('The playbook is code. After the approval, it revokes the sessions and marks the user as compromised.'),
      do: [{ do: 'code.open', ws: c.v2?.ws }, { do: 'code.closeAll' }, { do: 'code.file', file: CONTAIN, line: lineOf(CONTAIN, /"Revoke_sessions": \{/), endLine: lineOf(CONTAIN, /"Confirm_compromised": \{/) + 3, highlight: true }] },
    { id: 'n22-disable', piece: 22, say: S('Then it disables the account. Entra cannot disable an account that comes from Active Directory, so that one gets a flag for a person.'),
      do: [{ do: 'code.highlight', file: CONTAIN, line: lineOf(CONTAIN, /"Disable_user": \{/), endLine: lineOf(CONTAIN, /"Disable_user": \{/) + 4 }] },
    { id: 'n22-protected', piece: 22, say: S('It refuses a protected account, such as break-glass. I match break-glass by object ID, not by name, because a name can be faked.'),
      do: [{ do: 'code.file', file: CONTAIN, line: lineOf(CONTAIN, /"Filter_protected_prefixes": \{/), endLine: lineOf(CONTAIN, /"Filter_protected_prefixes": \{/) + 10, highlight: true }] },

    // ================================================================= N24
    // Prove the alarms work (README chapter 24, 2026-12-01). Files only: the
    // detection proof (lab/evidence/detection-proof/20261201T051529Z) and the
    // fixed Kerberoasting rule. The order of the story is fixed: six rules never
    // fired; five pass their tests and stay quiet on the real rows; one was
    // broken on rows in the real log shape, then fixed; the fix is NOT deployed
    // (the Azure subscription is disabled); no live alert is shown.
    { id: 'n24-zero', piece: 24, say: S('Six of my Sentinel rules run, but they have never fired. Zero alerts proves nothing.'),
      do: [{ do: 'code.open', ws: c.v2?.ws }, { do: 'code.closeAll' }, { do: 'code.file', file: KQLRM, line: lineOf(KQLRM, /^\| Legacy authentication attempts \| Y \| 0/), endLine: lineOf(KQLRM, /^\| Member added to a privileged group outside PIM \| Y \| 0/), highlight: true }] },
    { id: 'n24-off', piece: 24, say: S('The Azure subscription is now disabled, so no new logs reach Sentinel. A live test is not possible.'),
      do: [{ do: 'code.file', file: DP('tenant-state.json'), line: lineOf(DP('tenant-state.json'), /"azureSubscription"/), endLine: lineOf(DP('tenant-state.json'), /"dataIngestionStatus"/), highlight: true }] },
    { id: 'n24-same', piece: 24, say: S('First, I checked: the rules in Sentinel equal the files in the repo.'),
      do: [{ do: 'code.file', file: DP('deployed-rule-match.json'), line: lineOf(DP('deployed-rule-match.json'), /"blocked-country-signin"/), endLine: lineOf(DP('deployed-rule-match.json'), /"equalAfterPlaceholderBlanking": true/), highlight: true }] },
    { id: 'n24-cases', piece: 24, say: S('So I test the code: test events that must fire each rule, and look-alikes that must not.'),
      do: [{ do: 'code.file', file: DCCASES, line: lineOf(DCCASES, /"id": "three-requests-one-row"/) - 1, endLine: lineOf(DCCASES, /"expectRows": 1/) + 1, highlight: true },
        { do: 'code.highlight', file: DCCASES, line: lineOf(DCCASES, /"id": "second-dc-not-in-dchosts"/) - 1, endLine: lineOf(DCCASES, /"id": "older-than-lookback"/) - 2 }] },
    { id: 'n24-run', piece: 24, say: S('The tests run on the real Log Analytics engine, read-only. All 66 pass.'),
      do: [{ do: 'code.file', file: DP('harness-workspace/run.log'), line: lineOf(DP('harness-workspace/run.log'), /^RESULT PASS/), highlight: true }] },
    { id: 'n24-dcsync', piece: 24, say: S('Then the real logs that are still kept: 66 replication requests by the domain controller itself. No alert.'),
      do: [{ do: 'code.file', file: DP('dcsync-replication-request/real-data.json'), line: lineOf(DP('dcsync-replication-request/real-data.json'), /"inputEventsInRealData"/), endLine: lineOf(DP('dcsync-replication-request/real-data.json'), /"deployedQueryWidenedCount"/) + 3, highlight: true }] },
    { id: 'n24-pim', piece: 24, say: S('26 real PIM activations added people to admin groups. No alert, because PIM made them.'),
      do: [{ do: 'code.file', file: DP('pim-group-member-added-outside-pim/real-data.json'), line: lineOf(DP('pim-group-member-added-outside-pim/real-data.json'), /"realRowsThatNameAPrivilegedGroupId"/), endLine: lineOf(DP('pim-group-member-added-outside-pim/real-data.json'), /"Identity": "MS-PIM"/) + 1, highlight: true }] },
    { id: 'n24-empty', piece: 24, say: S('But the Kerberoasting rule reads the Status column. In the real domain controller logs, it is empty in all 597 rows.'),
      do: [{ do: 'code.file', file: DP('kerberoast-rc4-service-ticket/real-data.json'), line: lineOf(DP('kerberoast-rc4-service-ticket/real-data.json'), /"columnsOfReal4769Rows"/), endLine: lineOf(DP('kerberoast-rc4-service-ticket/real-data.json'), /"EncValues"/), highlight: true }] },
    { id: 'n24-shape', piece: 24, say: S('I made test events in that real shape. The old rule misses both attacks. My first tests had filled that column.'),
      do: [{ do: 'code.file', file: DP('kerberoast-rc4-service-ticket/real-shape-vs-current-rule/run.log'), line: 1, endLine: 6, highlight: true }] },
    { id: 'n24-fix', piece: 24, say: S('The fix reads the value from the event text when the column is empty. The Splunk twin has the same fix.'),
      do: [{ do: 'code.file', file: KRBKQL, line: lineOf(KRBKQL, /extend ServiceName +=\s*coalesce/), endLine: lineOf(KRBKQL, /extend IpAddress +=\s*coalesce/), highlight: true }, { do: 'pause', ms: 2000 },
        { do: 'code.file', file: KRBSPL, line: lineOf(KRBSPL, /rex field=EventData "Name=\\"ServiceName/), endLine: lineOf(KRBSPL, /^\| eval ServiceName=if/), highlight: true }] },
    { id: 'n24-pass', piece: 24, say: S('All 15 Kerberoasting tests now pass. The 597 real tickets still give no alert. The fix is not deployed: the subscription is off.'),
      do: [{ do: 'code.file', file: FIXRM, line: lineOf(FIXRM, /^\| Run \| Tree \| Cases/), endLine: lineOf(FIXRM, /^- Kerberoasting after the fix/), highlight: true },
        { do: 'code.highlight', file: FIXRM, line: lineOf(FIXRM, /^\| Rule \| With all filters/), endLine: lineOf(FIXRM, /^So the fixed rule reads the real rows/) }] },
    { id: 'n24-sum', piece: 24, say: S('Five rules: proven on test events, quiet on real logs. One rule: broken on the real log shape, then fixed. No live alert was shown.'),
      do: [{ do: 'code.file', file: KQLRM, line: lineOf(KQLRM, /^\| Rule \| Fires on its events\?/), endLine: lineOf(KQLRM, /^\| Member added to a privileged group outside PIM \| Synthetic/), highlight: true }] },
  ];
}
