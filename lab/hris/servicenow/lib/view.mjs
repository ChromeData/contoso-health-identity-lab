// =============================================================================
// view.mjs - the ONE thing the connector may read: a database view with the
// eight feed fields. The ServiceNow twin of orangehrm/connector-view.sql.
// -----------------------------------------------------------------------------
// A ServiceNow database view joins tables and shows only the fields listed
// for each table. A table with NO field listed shows ALL its fields, so every
// table below lists its fields, and the unit test checks that the HR fields
// are exactly the eight columns the connector reads (connector/lib/
// servicenow.mjs VIEW_COLUMNS) and that the rest are join keys only.
//
// Access: "Strict View ACL Isolation" (view_acl_enforcement_model 1): only
// the view's own ACLs decide who reads it. Two ACLs (the view, and its
// fields) allow the role contoso_hr_feed_reader. The integration user holds
// that role and no HR role, so the HR tables themselves stay closed to it.
//
// Joins (left joins keep a pre-hire with no job yet; the connector then
// holds them):
//   hrp  sn_hr_core_profile   every HR profile (the worker's HR record)
//   usr  sys_user             the worker's user: first and last name
//   job  sn_hr_core_job       the PRIMARY job: department, business title, manager
//   dep  cmn_department       the job's department name
//   mgp  sn_hr_core_profile   the manager's HR profile: the manager's employee number
// The manager's number comes from the manager's HR profile, not from the
// user record, so all job data is read from HR's own tables. (Entra
// provisioning writes the user records; reading job data from them would
// make ServiceNow both ends of one loop. ADR 0038.)
// =============================================================================
export const VIEW_NAME = 'u_contoso_worker_feed';
export const VIEW_LABEL = 'Contoso worker feed (HR connector)';
export const ROLE = 'contoso_hr_feed_reader';

// fields: the HR data (eight in all). keys: the join columns. A join can use
// only a column the view lists (measured 2026-12-03: with hrp.user not
// listed, "usr_sys_id = hrp_user" matched nothing and the view was empty),
// so the keys are listed too. Each key is a record reference (an opaque
// sys_id) or the primary-job flag: no HR data. The platform also adds each
// table's sys_id and domain columns. A boolean in a where clause is 1, not
// true ("job_primary = true" matched nothing).
export const VIEW_TABLES = [
  { prefix: 'hrp', table: 'sn_hr_core_profile', order: 100, leftJoin: false, where: '', fields: ['employee_number', 'employment_start_date', 'employment_end_date'], keys: ['user'] },
  { prefix: 'usr', table: 'sys_user', order: 200, leftJoin: false, where: 'usr_sys_id = hrp_user', fields: ['first_name', 'last_name'], keys: [] },
  { prefix: 'job', table: 'sn_hr_core_job', order: 300, leftJoin: true, where: 'job_hr_profile = hrp_sys_id && job_primary = 1', fields: ['business_title'], keys: ['hr_profile', 'primary', 'department', 'manager'] },
  { prefix: 'dep', table: 'cmn_department', order: 400, leftJoin: true, where: 'dep_sys_id = job_department', fields: ['name'], keys: [] },
  { prefix: 'mgp', table: 'sn_hr_core_profile', order: 500, leftJoin: true, where: 'mgp_user = job_manager', fields: ['employee_number'], keys: ['user'] },
];

// The column names the Table API returns for the view: <prefix>_<field>.
export const viewColumns = () => VIEW_TABLES.flatMap((t) => t.fields.map((f) => `${t.prefix}_${f}`));
export const keyColumns = () => VIEW_TABLES.flatMap((t) => t.keys.map((f) => `${t.prefix}_${f}`));
