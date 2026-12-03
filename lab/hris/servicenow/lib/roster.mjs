// =============================================================================
// roster.mjs - what ServiceNow HR must hold after the go-live load. PURE.
// -----------------------------------------------------------------------------
// The go-live load is the same one OrangeHRM had (orangehrm/seed.mjs): the
// roster Entra already holds (lab/scripts/mock-hr/hr_feed.csv, identical on
// main and hr-feed) goes into the new HR system once. A faithful load means
// the connector's first sync finds NOTHING to send, so go-live changes no
// account (tests/servicenow.test.mjs proves it on the view this load makes).
//
// Plus the clip characters (clip-characters.json): pre-hires with an HR
// profile and no job, so HR can finish the hire on camera.
// =============================================================================
import { parseFeed, accountName } from '../../connector/lib/feed.mjs';

export const MAIL_DOMAIN = 'contosohealthlab.com';

export const jobCode = (title) => `CH-${title.toUpperCase().replace(/[^A-Z0-9]+/g, '-').replace(/^-|-$/g, '')}`;

// csvText: hr_feed.csv. clips: clip-characters.json. rules: lab/iga/
// birthright-rules.json (its job profiles are jobs HR may give, so they are
// in the job catalogue even when nobody holds them today).
export function desiredState({ csvText, clips = { preHires: [] }, rules = { jobProfiles: [] }, mailDomain = MAIL_DOMAIN }) {
  const feed = parseFeed(csvText);
  const workers = feed.workers.map((w) => ({
    employeeId: w.employeeId,
    givenName: w.givenName,
    surname: w.surname,
    userName: accountName(w.givenName, w.surname),
    email: `${accountName(w.givenName, w.surname)}@${mailDomain}`,
    dept: w.dept,
    jobTitle: w.jobTitle,
    manager: w.manager,
    startDate: w.startDate,
    endDate: w.status === 'leaver' ? w.endDate : '',
    leaver: w.status === 'leaver',
    preHire: false,
  }));
  const ids = new Set(workers.map((w) => w.employeeId));
  for (const p of clips.preHires ?? []) {
    if (ids.has(p.employeeId)) throw new Error(`Clip character ${p.givenName} ${p.surname} (${p.employeeId}) is already on the roster.`);
    workers.push({
      employeeId: p.employeeId, givenName: p.givenName, surname: p.surname,
      userName: accountName(p.givenName, p.surname), email: `${accountName(p.givenName, p.surname)}@${mailDomain}`,
      dept: '', jobTitle: '', manager: '', startDate: '', endDate: '', leaver: false, preHire: true,
    });
  }
  const clipJobs = (clips.preHires ?? []).map((p) => p.job).filter(Boolean);
  const departments = [...new Set([...rules.jobProfiles.map((p) => p.department), ...workers.map((w) => w.dept), ...clipJobs.map((j) => j.dept)].filter(Boolean))].sort();
  const titles = [...new Set([...rules.jobProfiles.map((p) => p.jobTitle), ...workers.map((w) => w.jobTitle), ...clipJobs.map((j) => j.jobTitle)].filter(Boolean))].sort();
  return { departments, jobProfiles: titles.map((t) => ({ title: t, code: jobCode(t) })), workers };
}
