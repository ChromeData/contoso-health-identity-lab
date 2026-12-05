// =============================================================================
// admin-session.mjs - the ServiceNow admin's session, for the setup scripts.
// -----------------------------------------------------------------------------
// The setup scripts (setup.mjs) write as the instance's `admin`. On this
// personal developer instance, REST basic auth as `admin` answers 401: the
// instance has glide.authenticate.api.user.reset_password.mandatory=true and
// the admin password is marked "needs reset". The owner reads that password
// in the developer portal, so it is NOT changed here. Instead the scripts
// sign in to the UI in a HIDDEN browser (no window on the screen) and call
// the same Table API from inside that session, with the session's own CSRF
// token (g_ck, sent as X-UserToken). The admin role is used only for setup.
// The connector never uses this: it signs in as its own integration user.
//
// The password comes from Windows Credential Manager (winRead, store.mjs)
// into this process's memory. It is typed into the hidden page and never
// printed, logged or written to a file.
//
// Playwright: lab/setup/signup-assist (or PLAYWRIGHT_FROM in a worktree).
// =============================================================================
import { createRequire } from 'node:module';
import { join, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const LAB = join(here, '..', '..', '..');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

export const INSTANCE = (process.env.SN_HR_INSTANCE || 'https://dev467702.service-now.com').replace(/\/$/, '');
// Credential Manager service names: contoso-lab-servicenow-<who>-<instance>.
export const instanceName = (url = INSTANCE) => new URL(url).hostname.split('.')[0];
export const credService = (who, url = INSTANCE) => `contoso-lab-servicenow-${who}-${instanceName(url)}`;

export async function secretStore() {
  return import(pathToFileURL(join(LAB, 'scripts', 'demo', 'signin', 'store.mjs')).href);
}

function playwright() {
  const from = process.env.PLAYWRIGHT_FROM || join(LAB, 'setup', 'signup-assist');
  return createRequire(join(from, 'package.json'))('playwright');
}

export class SnError extends Error {
  constructor(status, message) { super(`ServiceNow ${status}: ${message}`); this.status = status; }
}

// Open the admin session. Returns { api, bg, close }.
//   api(method, path, body?)  -> parsed JSON (throws SnError on HTTP >= 400)
//   bg(script)                -> the text a background script printed (gs.print)
export async function openAdminSession({ instance = INSTANCE, user = 'admin' } = {}) {
  const { winRead } = await secretStore();
  const password = winRead(credService('admin', instance), user);
  if (!password) throw new Error(`No admin password in Credential Manager (${credService('admin', instance)}).`);
  const { chromium } = playwright();
  const browser = await chromium.launch({ headless: true });
  const page = await browser.newPage();
  try {
    // A sleeping or busy instance sometimes serves a page with no sign-in
    // form (on 2026-12-03 its load balancer answered 500 for minutes at a
    // time: field notes, 12). Try for about ten minutes, then say what the
    // page was.
    for (let attempt = 1; ; attempt++) {
      await page.goto(`${instance}/login.do`, { waitUntil: 'domcontentloaded', timeout: 120000 }).catch(() => {});
      if (await page.waitForSelector('#user_name', { state: 'attached', timeout: 40000 }).then(() => true, () => false)) break;
      if (attempt >= 12) {
        const body = (await page.innerText('body').catch(() => '')).replace(/\s+/g, ' ').slice(0, 160);
        throw new Error(`No sign-in form at ${page.url()} after ${attempt} tries (title "${await page.title().catch(() => '')}": ${body}). Wake the instance in the developer portal.`);
      }
      await sleep(10000);
    }
    await sleep(2000);
    await page.fill('#user_name', user);
    await page.fill('#user_password', password);
    await Promise.all([page.waitForLoadState('domcontentloaded'), page.click('#sysverb_login')]);
    await sleep(6000);
    // A light list page always defines g_ck once signed in.
    await page.goto(`${instance}/sys_properties_list.do?sysparm_query=name=glide.product.name`, { waitUntil: 'domcontentloaded', timeout: 120000 });
    let ck = null;
    for (let i = 0; i < 20 && !ck; i++) { ck = await page.evaluate(() => window.g_ck || null); if (!ck) await sleep(1000); }
    if (!ck) throw new Error('The UI sign-in did not give a session token (wrong password, or the instance is asleep: wake it in the developer portal).');
    // A GET that meets the load balancer's 500 (field notes, 12) is tried
    // again. A write is not: setup.mjs is re-run instead, and its "ensure"
    // finds what a write that did land made.
    const api = async (method, path, body) => {
      let r;
      for (let i = 1; ; i++) {
        r = await page.evaluate(async ({ method, path, body, ck }) => {
          const res = await fetch(path, { method, headers: { Accept: 'application/json', 'Content-Type': 'application/json', 'X-UserToken': ck }, body: body === undefined ? undefined : JSON.stringify(body) });
          return { status: res.status, text: await res.text() };
        }, { method, path, body, ck });
        if (r.status < 500 || method !== 'GET' || i >= 5) break;
        await sleep(1500 * i);
      }
      let j = null;
      try { j = r.text ? JSON.parse(r.text) : null; } catch { /* not JSON */ }
      if (r.status >= 400) throw new SnError(r.status, j?.error?.message || j?.error?.detail || r.text.slice(0, 200));
      return j;
    };
    // A background script (System Definition > Scripts - Background), for the
    // few things the Table API cannot do. Returns what gs.print() printed.
    const bg = async (script, scope = 'global') => {
      const r = await page.evaluate(async ({ script, ck, scope }) => {
        const f = new URLSearchParams({ script, runscript: 'Run script', sysparm_ck: ck, sys_scope: scope, record_for_rollback: 'on', quota_managed_transaction: 'on' });
        const res = await fetch('/sys.scripts.do', { method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded' }, body: f.toString() });
        return { status: res.status, text: await res.text() };
      }, { script, ck, scope });
      if (r.status >= 400) throw new SnError(r.status, 'background script refused');
      const pre = r.text.match(/<PRE>([\s\S]*?)<\/PRE>/i);
      const out = (pre ? pre[1] : r.text).replace(/<BR\/?>/gi, '\n').replace(/<[^>]+>/g, '').replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&amp;/g, '&').replace(/&quot;/g, '"').replace(/&#39;/g, "'");
      return out.split('\n').map((l) => l.replace(/^\*\*\* Script: ?/, '')).join('\n').trim();
    };
    // Elevate the session to a privileged role (security_admin: ACL writes),
    // the way the UI's own "Elevate role" dialog does: submit the
    // elevated_role_dialog UI page. It lasts for this session only.
    const elevate = async (roleName = 'security_admin') => {
      const r = await page.evaluate(async ({ roleName, ck }) => {
        const look = await fetch('/api/now/table/sys_ui_page?sysparm_fields=sys_id&sysparm_query=name=elevated_role_dialog', { headers: { Accept: 'application/json', 'X-UserToken': ck } });
        const id = (await look.json()).result?.[0]?.sys_id;
        if (!id) return { status: 404 };
        const f = new URLSearchParams({ sys_id: id, elevated_roles: roleName, sysparm_ck: ck });
        const res = await fetch('/ui_page_process.do', { method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded' }, body: f.toString(), redirect: 'manual' });
        return { status: res.status };
      }, { roleName, ck });
      if (r.status >= 400) throw new SnError(r.status, `could not elevate to ${roleName}`);
    };
    // Run fn with the session's current application set to another scope
    // (the UI's application picker), then set it back to Global. A record
    // that belongs to a scoped app (HR Core) can only be changed from it.
    const inScope = async (scopeName, fn) => {
      const pick = async (id) => {
        const r = await page.evaluate(async ({ id, ck }) => { const res = await fetch('/api/now/ui/concoursepicker/application', { method: 'PUT', headers: { Accept: 'application/json', 'Content-Type': 'application/json', 'X-UserToken': ck }, body: JSON.stringify({ app_id: id }) }); return res.status; }, { id, ck });
        if (r >= 400) throw new SnError(r, `could not switch the application to ${id}`);
      };
      const scope = (await api('GET', `/api/now/table/sys_scope?sysparm_fields=sys_id&sysparm_query=scope=${encodeURIComponent(scopeName)}`)).result[0]?.sys_id;
      if (!scope) throw new Error(`No application with scope ${scopeName}.`);
      await pick(scope);
      try { return await fn(); } finally { await pick('global'); }
    };
    return { api, bg, elevate, inScope, page, close: () => browser.close() };
  } catch (e) {
    await browser.close();
    throw e;
  }
}
