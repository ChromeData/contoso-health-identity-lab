// readSecret (store.mjs): one secret read for the Mac, the Windows PC and WSL.
//   node --test lab/scripts/demo/signin/tests/store.test.mjs
// No Keychain and no Credential Manager: a stub `security` and a fake wincred
// (CONTOSO_WINCRED_CMD) stand in. The POSIX cases skip on native Windows.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { readSecret } from '../store.mjs';

const POSIX = process.platform !== 'win32';
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'store-test-'));

function withEnv(env, fn) {
  const old = {};
  for (const k of Object.keys(env)) { old[k] = process.env[k]; if (env[k] === undefined) delete process.env[k]; else process.env[k] = env[k]; }
  try { return fn(); } finally { for (const k of Object.keys(old)) { if (old[k] === undefined) delete process.env[k]; else process.env[k] = old[k]; } }
}

test('a security stub (the Mac path) is used as is, and the value is trimmed', { skip: !POSIX }, () => {
  const stub = path.join(tmp, 'security');
  fs.writeFileSync(stub, '#!/bin/sh\n[ "$1 $2 $3 $4" = "find-generic-password -s svc -w" ] || exit 9\nprintf "v4lue\\n"\n', { mode: 0o755 });
  assert.equal(withEnv({ CONTOSO_SECURITY_BIN: stub }, () => readSecret('svc')), 'v4lue');
});

test('a missing item is an empty string (security exit 44)', { skip: !POSIX }, () => {
  const stub = path.join(tmp, 'security44');
  fs.writeFileSync(stub, '#!/bin/sh\nexit 44\n', { mode: 0o755 });
  assert.equal(withEnv({ CONTOSO_SECURITY_BIN: stub }, () => readSecret('svc')), '');
});

test('any other failure throws, without the value', { skip: !POSIX }, () => {
  const stub = path.join(tmp, 'security1');
  fs.writeFileSync(stub, '#!/bin/sh\necho secret-ish >&2\nexit 1\n', { mode: 0o755 });
  assert.throws(() => withEnv({ CONTOSO_SECURITY_BIN: stub }, () => readSecret('svc')), (e) => !/secret-ish/.test(e.message));
});

test('with no security on PATH (WSL on the PC) it reads through keychain_shim.py', { skip: !POSIX || process.platform === 'darwin' }, () => {
  const store = fs.mkdtempSync(path.join(tmp, 'kc-'));
  fs.writeFileSync(path.join(store, 'contoso-lab-okta-token@token'), 'from-credential-manager');
  const fake = path.join(tmp, 'fake_wincred.py');
  fs.writeFileSync(fake, [
    'import os, sys',
    'store, svc = os.environ["FAKE_STORE"], sys.argv[2]',
    'hits = sorted(n for n in os.listdir(store) if n.startswith(svc + "@"))',
    'if sys.argv[1] != "read" or not hits: sys.exit(44)',
    'sys.stdout.write(open(os.path.join(store, hits[0])).read())', ''].join('\n'));
  const python = ['/usr/bin', '/bin'].map((d) => path.join(d, 'python3')).find((p) => fs.existsSync(p));
  const env = { CONTOSO_SECURITY_BIN: undefined, PATH: '/usr/bin:/bin', FAKE_STORE: store, CONTOSO_WINCRED_CMD: `${python} -I ${fake}` };
  assert.equal(withEnv(env, () => readSecret('contoso-lab-okta-token')), 'from-credential-manager');
  assert.equal(withEnv(env, () => readSecret('contoso-lab-not-there')), '');
});
