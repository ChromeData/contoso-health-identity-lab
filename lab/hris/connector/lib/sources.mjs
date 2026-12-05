// =============================================================================
// sources.mjs - the HR systems the connector can read. The switch.
// -----------------------------------------------------------------------------
// Each source gives the same thing: rows in one shape (employee_id,
// first_name, last_name, department, job_title, manager_id, joined_date,
// termination_date), plus the words its HELD lines use and the commit
// trailer. Everything after the read (lib/feed.mjs, the hr-feed outbox,
// hr-feed.yml, Entra) is the same for both.
//
//   servicenow             ServiceNow HR Service Delivery (ADR 0038). The default.
//   orangehrm              OrangeHRM Open Source on the Mac (ADR 0028). Kept.
//   servicenow-file:PATH   a recorded answer of the ServiceNow view (Table API
//                          JSON, as in tests/fixtures/): the tests and an
//                          offline rehearsal. It reads nothing over the network.
//
// Each read module is imported only when it is used, so the OrangeHRM path
// needs no ServiceNow secret and the ServiceNow path no mysql2.
// =============================================================================
import { readFile } from 'node:fs/promises';
import { ORANGEHRM_WORDS } from './feed.mjs';
import { SERVICENOW_WORDS, toHrisRows } from './servicenow.mjs';

const SERVICENOW_TRAILER = 'Entered in ServiceNow HR; written by the HR connector (lab/hris/connector).';

export const SOURCES = {
  servicenow: {
    words: SERVICENOW_WORDS,
    trailer: SERVICENOW_TRAILER,
    read: async () => (await import('./servicenow.mjs')).readServiceNowHr(),
  },
  orangehrm: {
    words: ORANGEHRM_WORDS,
    trailer: 'Entered in OrangeHRM; written by the HR connector (lab/hris/connector).',
    read: async () => ({ rows: await (await import('./hris.mjs')).readHris(), notes: [] }),
  },
};

export function sourceFor(name) {
  if (name.startsWith('servicenow-file:')) {
    const file = name.slice('servicenow-file:'.length);
    return { words: SERVICENOW_WORDS, trailer: SERVICENOW_TRAILER, read: async () => toHrisRows(JSON.parse(await readFile(file, 'utf8')).result) };
  }
  return SOURCES[name];
}
