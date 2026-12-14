/**
 * PB-055 — D1 entegrasyonu: `wrangler dev` (yerel D1) üzerinde API uçları.
 *
 * Yalnız CI'da koşar (C-025: yerelde derleme/test yok) — `worker-d1` işi önce
 * şemayı ve test kullanıcılarını yerel D1'e yükler, sonra worker'ı başlatır.
 * Oturum jetonu testte üretilir (`jwt.ts`, aynı gizli anahtar): sağlayıcı
 * girişi gerçek kimlik belirteci ve ağ gerektirdiği için yalnız negatif yolu
 * sınanır. `scores.sub` kullanıcıya yabancı anahtarla bağlıdır (üretimde
 * hesap girişte açılır) — bu yüzden test kullanıcıları önceden eklenir.
 * Hız sınırı kullanıcı başına 10 istek/dk: her kullanıcı en fazla 6 istek
 * yapar. Senaryolar sırayla koşar (node:test varsayılanı) ve öncekilerin
 * yazdığı skorları okur.
 */
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { signSession } from '../../src/jwt.ts';

const BASE = process.env.WORKER_URL ?? 'http://127.0.0.1:8787';
const SECRET = process.env.SESSION_SECRET ?? 'test-secret';

function tokenFor(sub: string, name: string): Promise<string> {
  return signSession(SECRET, sub, name, Math.floor(Date.now() / 1000));
}

function call(path: string, init: RequestInit = {}): Promise<Response> {
  return fetch(BASE + path, init);
}

function authed(token: string, path: string, init: RequestInit = {}): Promise<Response> {
  return call(path, {
    ...init,
    headers: {
      authorization: `Bearer ${token}`,
      'content-type': 'application/json',
      ...(init.headers ?? {}),
    },
  });
}

const post = (body: unknown): RequestInit => ({
  method: 'POST',
  body: JSON.stringify(body),
});

test('oturumsuz istek 401', async () => {
  const res = await call('/me');
  assert.equal(res.status, 401);
  assert.deepEqual(await res.json(), { error: 'unauthorized' });
});

test('idToken yok: 400; geçersiz idToken: 401', async () => {
  const missing = await call('/auth/google', post({}));
  assert.equal(missing.status, 400);
  const bad = await call('/auth/apple', post({ idToken: 'not-a-jwt' }));
  assert.equal(bad.status, 401);
  assert.deepEqual(await bad.json(), { error: 'invalid_token' });
});

test('bozuk imzalı oturum reddedilir', async () => {
  const token = await tokenFor('test-sub-1', 'Test1');
  const res = await authed(`${token.slice(0, -3)}xxx`, '/me');
  assert.equal(res.status, 401);
});

test('/me oturum yükünü döndürür', async () => {
  const res = await authed(await tokenFor('test-sub-1', 'Test1'), '/me');
  assert.equal(res.status, 200);
  assert.equal(res.headers.get('cache-control'), 'no-store');
  const body = await res.json();
  assert.equal(body.sub, 'test-sub-1');
  assert.equal(body.name, 'Test1');
});

test('skor: yalnız rekor kabul edilir; geçersizler yok sayılır', async () => {
  const token = await tokenFor('test-sub-1', 'Test1');
  let res = await authed(token, '/score', post({
    entries: [
      { board: 'endless', score: 120 },
      { board: 'endless', score: 50 }, // aynı anda düşük: sayılmaz
    ],
  }));
  assert.equal(res.status, 200);
  assert.deepEqual(await res.json(), { accepted: 1 });

  res = await authed(token, '/score', post({
    entries: [
      { board: 'endless', score: -5 },
      { board: 'endless', score: 100001 },
      { board: 'endless', score: 'abc' },
    ],
  }));
  assert.deepEqual(await res.json(), { accepted: 0 });

  res = await authed(token, '/score', post({ entries: [{ board: 'endless', score: 200 }] }));
  assert.deepEqual(await res.json(), { accepted: 1 });
  res = await authed(token, '/score', post({ entries: [{ board: 'endless', score: 7 }] }));
  assert.deepEqual(await res.json(), { accepted: 0 });

  const board = await (await authed(token, '/leaderboard?board=endless')).json();
  assert.equal(board.score, 200);
  assert.equal(board.rank, 1);
});

test('tahta: sıralama, kendi sırası ve tek "me" bayrağı', async () => {
  const high = await tokenFor('test-sub-2', 'Test2');
  const low = await tokenFor('test-sub-3', 'Test3');
  const first = await authed(high, '/score', post({ entries: [{ board: 'endless', score: 300 }] }));
  assert.deepEqual(await first.json(), { accepted: 1 });
  const second = await authed(low, '/score', post({ entries: [{ board: 'endless', score: 100 }] }));
  assert.deepEqual(await second.json(), { accepted: 1 });

  const board = await (await authed(low, '/leaderboard?board=endless')).json();
  assert.equal(board.board, 'endless');
  assert.equal(board.day, -1);
  assert.equal(board.rank, 3);
  assert.equal(board.score, 100);
  assert.deepEqual(
    board.rows.map((r: { name: string; score: number }) => [r.name, r.score]),
    [
      ['Test2', 300],
      ['Test1', 200],
      ['Test3', 100],
    ],
  );
  assert.equal(board.rows.filter((r: { me: boolean }) => r.me).length, 1);
  assert.equal(board.rows[2].me, true);
});

test('günlük tahta: gün sunucuda UTC hesaplanır', async () => {
  const token = await tokenFor('test-sub-2', 'Test2');
  const saved = await authed(token, '/score', post({ entries: [{ board: 'daily', score: 99 }] }));
  assert.deepEqual(await saved.json(), { accepted: 1 });
  const board = await (await authed(token, '/leaderboard?board=daily')).json();
  assert.equal(board.board, 'daily');
  assert.equal(board.day, Math.floor(Date.now() / 86400000));
  assert.equal(board.rank, 1);
  assert.equal(board.score, 99);
  assert.equal(board.rows[0].name, 'Test2');
});

test('hesap silme: skorlar ve kullanıcı gider', async () => {
  const gone = await authed(
    await tokenFor('test-sub-3', 'Test3'),
    '/account',
    { method: 'DELETE' },
  );
  assert.deepEqual(await gone.json(), { deleted: true });
  const board = await (
    await authed(await tokenFor('test-sub-2', 'Test2'), '/leaderboard?board=endless')
  ).json();
  assert.deepEqual(board.rows.map((r: { name: string }) => r.name), ['Test2', 'Test1']);
  assert.equal(board.rank, 1);
});

test('ön uçuş 204 (CORS); bilinmeyen yol 404', async () => {
  const pre = await call('/me', { method: 'OPTIONS' });
  assert.equal(pre.status, 204);
  assert.ok(pre.headers.get('access-control-allow-origin'));
  const res = await authed(await tokenFor('test-sub-2', 'Test2'), '/nope');
  assert.equal(res.status, 404);
});
