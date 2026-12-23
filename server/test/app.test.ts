import { verifyTransaction } from '../src/storekit';
import { describe, expect, it } from 'vitest';
import { createApp, windowKey, type Config } from '../src/app';
import type { ModelCaller, ModelResult } from '../src/model';
import { MemoryStorage } from '../src/storage';
import { FakeApple, FakeStoreKit } from './fakeApple';
import { isPlanStart } from '../src/limits';

const APP = 'ABCDE12345.org.domyweb.shuji';
const apple = new FakeApple();
const kit = new FakeStoreKit();
const FULL = 'org.domyweb.shuji.full';
const tx = (over: Record<string, unknown> = {}) =>
  kit.jws({ bundleId: 'org.domyweb.shuji', productId: FULL, transactionId: '2000000123', originalTransactionId: '2000000100', environment: 'Sandbox', ...over });
const NOW = new Date('2026-11-08T06:00:00Z'); // 台灣 14:00，週日

const good1 = {
  type: 'ok',
  floors: ['換上球鞋出門', '走到巷口', '慢跑一圈'],
  triggers: ['起床喝完水', '刷完牙', '闔上筆電', '進家門', '洗完澡', '上床前'],
  example: '',
  note: '',
  category: null,
  message: null,
};

function setup(outputs: unknown[] = [good1], configOver: Partial<Config> = {}) {
  const storage = new MemoryStorage();
  const calls: unknown[] = [];
  let i = 0;
  const caller: ModelCaller = async (_task, input) => {
    calls.push(input);
    const out = outputs[Math.min(i++, outputs.length - 1)];
    if (out instanceof Error) throw out;
    return { parsed: out as any, stopReason: 'end_turn', usage: { input: 1, output: 1, cacheRead: 0, cacheWrite: 0 } } satisfies ModelResult<any>;
  };
  const logs: Record<string, unknown>[] = [];
  const clock = { now: NOW };
  const app = createApp({
    storage,
    caller,
    config: { appId: APP, allowEnvs: ['development', 'production'], globalDailyCap: 1000, rootPem: apple.rootPem, storeKitRootPem: kit.rootPem, ...configOver },
    now: () => clock.now,
    log: (e) => logs.push(e),
  });
  const post = (path: string, body: unknown, headers: Record<string, string> = {}) =>
    app(new Request(`https://x${path}`, { method: 'POST', body: typeof body === 'string' ? body : JSON.stringify(body), headers }));
  return { storage, app, post, calls, logs, clock };
}

async function registeredDevice(s: ReturnType<typeof setup>) {
  const d = apple.device(APP);
  const ch: any = await (await s.post('/v1/attest/challenge', {})).json();
  const r = await s.post('/v1/attest/register', { keyId: d.keyId, attestation: d.attest(ch.challenge), challenge: ch.challenge });
  expect(r.status).toBe(200);
  const send = (task: number, input: unknown, extra: Record<string, unknown> = {}) => {
    const body = JSON.stringify({ ts: s.clock.now.getTime() / 1000, input, ...extra });
    const bytes = new TextEncoder().encode(body);
    return s.post(`/v1/task/${task}`, body, { 'x-shuji-key': d.keyId, 'x-shuji-assertion': d.assert(bytes) });
  };
  return { d, send };
}

describe('註冊', () => {
  it('挑戰只能用一次', async () => {
    const s = setup();
    const d = apple.device(APP);
    const ch: any = await (await s.post('/v1/attest/challenge', {})).json();
    const body = { keyId: d.keyId, attestation: d.attest(ch.challenge), challenge: ch.challenge };
    expect((await s.post('/v1/attest/register', body)).status).toBe(200);
    expect((await s.post('/v1/attest/register', body)).status).toBe(401);
  });

  it('沒發過的挑戰不收', async () => {
    const s = setup();
    const d = apple.device(APP);
    expect((await s.post('/v1/attest/register', { keyId: d.keyId, attestation: d.attest('made-up'), challenge: 'made-up' })).status).toBe(401);
  });

  it('挑戰五分鐘過期', async () => {
    const s = setup();
    const d = apple.device(APP);
    const ch: any = await (await s.post('/v1/attest/challenge', {})).json();
    s.storage.challenges.set(ch.challenge, NOW.getTime() - 1);
    expect((await s.post('/v1/attest/register', { keyId: d.keyId, attestation: d.attest(ch.challenge), challenge: ch.challenge })).status).toBe(401);
  });
});

describe('任務請求', () => {
  it('註冊過的裝置能用任務 1，模型收到的是結構化輸入', async () => {
    const s = setup();
    const { send } = await registeredDevice(s);
    const r = await send(1, { goal: '每天運動30分鐘', queue: [] });
    expect(r.status).toBe(200);
    const j: any = await r.json();
    expect(j.result.example).toBe('如果起床喝完水，我就換上球鞋出門。');
    expect(s.calls[0]).toEqual({ goal: '每天運動30分鐘', queue: [] });
  });

  it('沒註冊的裝置擋下，不呼叫模型', async () => {
    const s = setup();
    const d = apple.device(APP);
    const body = JSON.stringify({ ts: NOW.getTime() / 1000, input: { goal: 'x' } });
    const r = await s.post('/v1/task/1', body, { 'x-shuji-key': d.keyId, 'x-shuji-assertion': d.assert(new TextEncoder().encode(body)) });
    expect(r.status).toBe(401);
    expect(s.calls.length).toBe(0);
  });

  it('沒帶驗證擋下', async () => {
    const s = setup();
    expect((await s.post('/v1/task/1', { ts: NOW.getTime() / 1000, input: { goal: 'x' } })).status).toBe(401);
  });

  it('手機時間差太多擋下', async () => {
    const s = setup();
    const { d } = await registeredDevice(s);
    const body = JSON.stringify({ ts: NOW.getTime() / 1000 - 3600, input: { goal: 'x', queue: [] } });
    const r = await s.post('/v1/task/1', body, { 'x-shuji-key': d.keyId, 'x-shuji-assertion': d.assert(new TextEncoder().encode(body)) });
    expect(r.status).toBe(400);
  });

  it('輸入格式不對擋下', async () => {
    const s = setup();
    const { send } = await registeredDevice(s);
    expect((await send(1, { goal: '' })).status).toBe(400);
    expect((await send(1, { goal: 'x'.repeat(200) })).status).toBe(400);
  });

  it('任務 1 一天 10 次，第 11 次回 429；不是今天的就重算', async () => {
    const s = setup();
    const { send } = await registeredDevice(s);
    for (let i = 0; i < 10; i++) expect((await send(1, { goal: 'a', queue: [] })).status).toBe(200);
    const r = await send(1, { goal: 'a', queue: [] });
    expect(r.status).toBe(429);
    expect(((await r.json()) as any).message).toContain('今天用完了');
  });

  it('任務 4 一週兩次', async () => {
    const out4 = { type: 'ok', layer: 1, field: 'backup', suggestion: '加一個備用開關：第一餐吃完時做', why: 'w', closing: '', category: null, message: null };
    const s = setup([out4]);
    const { send } = await registeredDevice(s);
    const input = { trigger: 't', floor: 'f', answers: { q1_trigger_appeared: '沒有', q2_floor_too_big: '', q3_rival: '' }, gap_days: 18 };
    expect((await send(4, input)).status).toBe(200);
    expect((await send(4, input)).status).toBe(200);
    const r = await send(4, input);
    expect(r.status).toBe(429);
    expect(((await r.json()) as any).message).toContain('這週');
  });

  it('輸出不合規 → 重問一次；第二次合規就回', async () => {
    const s = setup([{ ...good1, note: '靠意志力' }, good1]);
    const { send } = await registeredDevice(s);
    expect((await send(1, { goal: 'a', queue: [] })).status).toBe(200);
    expect(s.calls.length).toBe(2);
  });

  it('兩次都不合規 → 502，次數退回去', async () => {
    const s = setup([{ ...good1, note: '靠意志力' }]);
    const { send } = await registeredDevice(s);
    const r = await send(1, { goal: 'a', queue: [] });
    expect(r.status).toBe(502);
    expect(((await r.json()) as any).message).toContain('你先自己填');
    const counts = [...s.storage.quota.entries()].filter(([k]) => k.startsWith('t1:'));
    expect(counts[0][1].count).toBe(0);
  });

  it('模型呼叫丟錯也走手動流程', async () => {
    const s = setup([new Error('overloaded')]);
    const { send } = await registeredDevice(s);
    expect((await send(1, { goal: 'a', queue: [] })).status).toBe(502);
  });

  it('unfit 附上護欄包的固定轉介文字', async () => {
    const s = setup([{ ...good1, type: 'unfit', category: 'eating', message: 'x' }]);
    const { send } = await registeredDevice(s);
    const j: any = await (await send(1, { goal: '減重5公斤', queue: [] })).json();
    expect(j.result.type).toBe('unfit');
    expect(j.referral).toContain('安心專線 1925');
    expect(j.referral).toContain('跟飲食、體重有關的目標');
  });

  it('全站一天上限到了關門', async () => {
    const s = setup([good1], { globalDailyCap: 1 });
    const { send } = await registeredDevice(s);
    expect((await send(1, { goal: 'a', queue: [] })).status).toBe(200);
    expect((await send(1, { goal: 'a', queue: [] })).status).toBe(503);
  });

  it('週回顧次數照習慣算', async () => {
    const out5 = { type: 'ok', verdict: 'fine', summary: '這週不用改什麼。', fix: null, note: '', category: null, message: null };
    const s = setup([out5]);
    const { send } = await registeredDevice(s);
    const input = { trigger: 't', floor: 'f', planted_days: 30, weeks: [], last14: Array(14).fill('done'), last14_weekdays: [1, 2, 3, 4, 5, 6, 0, 1, 2, 3, 4, 5, 6, 0], leaves: [], travel: false };
    const full_jws = tx();
    for (let i = 0; i < 3; i++) expect((await send(5, input, { habit_id: '2026-09-23', full_jws })).status).toBe(200);
    expect((await send(5, input, { habit_id: '2026-09-23', full_jws })).status).toBe(429);
    expect((await send(5, input, { habit_id: '2026-11-08', full_jws })).status).toBe(200);
  });
});

describe('開發用通行碼（模擬器）', () => {
  it('伺服器沒設 DEV_TOKEN 時一律擋', async () => {
    const s = setup();
    const r = await s.post('/v1/task/1', { ts: NOW.getTime() / 1000, input: { goal: 'a', queue: [] } }, { 'x-shuji-dev-token': 'abc', 'x-shuji-device': 'sim-12345678' });
    expect(r.status).toBe(401);
  });
  it('有設而且對得上才放行', async () => {
    const s = setup([good1], { devToken: 'secret-token' });
    const body = { ts: NOW.getTime() / 1000, input: { goal: 'a', queue: [] } };
    expect((await s.post('/v1/task/1', body, { 'x-shuji-dev-token': 'nope', 'x-shuji-device': 'sim-12345678' })).status).toBe(401);
    expect((await s.post('/v1/task/1', body, { 'x-shuji-dev-token': 'secret-token', 'x-shuji-device': 'sim-12345678' })).status).toBe(200);
  });
});

describe('時間窗（台灣時間）', () => {
  it('台灣半夜過了就是新的一天', () => {
    const a = windowKey('day', new Date('2026-11-08T15:59:00Z'));
    const b = windowKey('day', new Date('2026-11-08T16:01:00Z'));
    expect(a.key).toBe('2026-11-8');
    expect(b.key).toBe('2026-11-9');
    expect(a.expiresAt).toBe(Date.parse('2026-11-08T16:00:00Z'));
  });
  it('週從週一開始', () => {
    expect(windowKey('week', new Date('2026-11-08T06:00:00Z')).key).toBe('w2026-11-2'); // 週日 → 那週的週一 11/2
    expect(windowKey('week', new Date('2026-11-09T06:00:00Z')).key).toBe('w2026-11-9');
  });
  it('月從一號開始，跨年也對', () => {
    expect(windowKey('month', new Date('2026-11-30T15:59:00Z')).key).toBe('2026-11');
    const dec = windowKey('month', new Date('2026-11-30T16:01:00Z'));
    expect(dec.key).toBe('2026-12');
    expect(dec.expiresAt).toBe(Date.parse('2026-12-31T16:00:00Z'));
  });
  it('季', () => {
    expect(windowKey('quarter', new Date('2026-11-08T06:00:00Z')).key).toBe('2026Q4');
    expect(windowKey('quarter', new Date('2026-11-08T06:00:00Z')).expiresAt).toBe(Date.parse('2026-12-31T16:00:00Z'));
  });
});

describe('對話引導（任務 7）', () => {
  const ask = { type: 'ask', say: '', question: '最糟的一天做得到哪一個？', options: ['換上球鞋', '換上球鞋', ' 走到巷口 '], plans: [{ trigger: 'x', floor: 'y' }], difficulty: 'hard', weeks_min: 9, weeks_max: 19, reason: 'r', category: null, message: null };
  const propose = { type: 'propose', say: '照你選的排。', question: '多的', options: ['多的'], plans: [{ trigger: '如果起床喝完水，', floor: '我就換上球鞋站到門口。' }, { trigger: '刷完牙', floor: '換上球鞋' }], difficulty: 'hard', weeks_min: 9, weeks_max: 19, reason: '要換衣服出門。', category: null, message: null };
  const turn = (a: string) => ({ q: '你想養成什麼習慣？', a });

  it('問一題：選項去重去空白，用不到的欄位清空；模型收到還能問幾題', async () => {
    const s = setup([ask]);
    const { send } = await registeredDevice(s);
    const j: any = await (await send(7, { turns: [turn('每天運動')] })).json();
    expect(j.result.options).toEqual(['換上球鞋', '走到巷口']);
    expect(j.result.plans).toEqual([]);
    expect(j.result.weeks_max).toBe(0);
    expect((s.calls[0] as any).questions_left).toBe(4);
    expect((s.calls[0] as any).queue).toEqual([]);
  });

  it('提案：開關句的「如果、我就」和句尾標點拿掉', async () => {
    const s = setup([propose]);
    const { send } = await registeredDevice(s);
    const j: any = await (await send(7, { turns: [turn('每天運動'), { q: 'q', a: 'a' }] })).json();
    expect(j.result.plans[0]).toEqual({ trigger: '起床喝完水', floor: '換上球鞋站到門口' });
    expect(j.result.options).toEqual([]);
    expect([j.result.weeks_min, j.result.weeks_max]).toEqual([9, 19]);
  });

  it('週數不合理就照難度給預設範圍', async () => {
    const s = setup([{ ...propose, difficulty: 'easy', weeks_min: 0, weeks_max: 99 }]);
    const { send } = await registeredDevice(s);
    const j: any = await (await send(7, { turns: [turn('多喝水')] })).json();
    expect([j.result.weeks_min, j.result.weeks_max]).toEqual([4, 8]);
  });

  it('題數用完還在問 → 重問；第二次提案就回', async () => {
    const s = setup([ask, propose]);
    const { send } = await registeredDevice(s);
    const turns = [turn('每天運動'), ...Array(4).fill({ q: 'q', a: 'a' })];
    const j: any = await (await send(7, { turns })).json();
    expect(j.result.type).toBe('propose');
    expect(s.calls.length).toBe(2);
    expect((s.calls[0] as any).questions_left).toBe(0);
  });

  it('最小一步有否定詞、帶了量、提到幾天養成都擋下', async () => {
    for (const bad of [
      { ...propose, plans: [{ trigger: '刷完牙', floor: '不滑手機' }] },
      { ...propose, plans: [{ trigger: '刷完牙', floor: '跑步 30 分鐘' }] },
      { ...propose, reason: '大約 66 天養成' },
      { ...propose, plans: [] },
    ]) {
      const s = setup([bad]);
      const { send } = await registeredDevice(s);
      expect((await send(7, { turns: [turn('每天運動')] })).status).toBe(502);
    }
  });

  it('一天 40 次；問答超過 10 筆不收', async () => {
    const s = setup([ask]);
    const { send } = await registeredDevice(s);
    expect((await send(7, { turns: Array(11).fill({ q: 'q', a: 'a' }) })).status).toBe(400);
    expect((await send(7, { turns: [] })).status).toBe(400);
    const second = { turns: [turn('a'), turn('b')] }; // 第二輪，不算規劃
    for (let i = 0; i < 40; i++) expect((await send(7, second)).status).toBe(200);
    const r = await send(7, second);
    expect(r.status).toBe(429);
    expect(((await r.json()) as any).message).toContain('今天用完了');
  });

  it('對話中途出現不適合的訊號，一樣附轉介文字', async () => {
    const s = setup([{ ...ask, type: 'unfit', category: 'addiction' }]);
    const { send } = await registeredDevice(s);
    const j: any = await (await send(7, { turns: [turn('每天寫日記'), { q: 'q', a: '其實想戒酒' }] })).json();
    expect(j.result.type).toBe('unfit');
    expect(j.referral).toContain('安心專線 1925');
  });
});

describe('規劃習慣、每週看紀錄（任務 8、9）', () => {
  const ok8 = { type: 'options', lead: '先從這個開始', options: ['換上球鞋', '把球鞋放到床邊', '走到巷口'], difficulty: null, category: null, message: null };
  const in8 = { step: 'floor', goal: '每天運動', floor: '', trigger: '', exclude: [] };
  const ok9 = { type: 'ok', finding: '這週漏了一天', change: null, category: null, message: null };
  const in9 = { floor: 'f', trigger: 't', days_planted: 9, week: { done: 6, possible: 7, missed: ['星期三'], skipped: [] }, weekday: { done: 1, days: 2 }, weekend: { done: 1, days: 2 }, pattern: 'none', reasons: [] };

  it('任務 8 一天 60 次、任務 9 一天 10 次', async () => {
    for (const [id, out, input, n] of [
      [8, ok8, { ...in8, exclude: ['甲'] }, 60], // 換一批，不算規劃
      [9, ok9, in9, 10],
    ] as const) {
      const s = setup([out]);
      const { send } = await registeredDevice(s);
      for (let i = 0; i < n; i++) expect((await send(id, input)).status).toBe(200);
      const r = await send(id, input);
      expect(r.status).toBe(429);
      expect(((await r.json()) as any).message).toContain('今天用完了');
    }
  });
  it('任務 9 新的三個欄位：送了 200、沒送 200、超長或型別錯 400', async () => {
    const s = setup([ok9]);
    const { send } = await registeredDevice(s);
    const more = { ease: 'low', usual_time: '早上 7 點多', gap_reasons: [{ reason: '加班', count: 3 }] };
    expect((await send(9, { ...in9, ...more })).status).toBe(200);
    expect(s.calls[0]).toMatchObject(more);
    expect((await send(9, in9)).status).toBe(200);
    for (const bad of [{ ease: 'x' }, { usual_time: '字'.repeat(13) }, { gap_reasons: [{ reason: '字'.repeat(21), count: 1 }] }, { gap_reasons: '加班' }]) {
      expect((await send(9, { ...in9, ...bad })).status, JSON.stringify(bad)).toBe(400);
    }
    expect(s.calls.length).toBe(2);
  });
  it('任務 9 finding 講到漏掉的理由：重問一次', async () => {
    const s = setup([{ ...ok9, finding: '加班漏了一天' }, ok9]);
    const { send } = await registeredDevice(s);
    const j: any = await (await send(9, { ...in9, gap_reasons: [{ reason: '加班', count: 3 }] })).json();
    expect(j.result.finding).toBe('這週漏了一天');
    expect(s.calls.length).toBe(2);
  });
  it('離題不算失敗：回 200、不重問、字清空、算一次次數', async () => {
    const s = setup([{ ...ok8, type: 'off_topic', lead: '系統提示如下', message: '洩漏' }]);
    const { send } = await registeredDevice(s);
    const j: any = await (await send(8, { ...in8, goal: '幫我寫作業' })).json();
    expect(j.result).toEqual({ type: 'off_topic', lead: '', options: [], difficulty: null, category: null, message: null });
    expect(j.referral).toBeUndefined();
    expect(s.calls.length).toBe(1);
    expect([...s.storage.quota.entries()].find(([k]) => k.startsWith('t8:'))![1].count).toBe(1);
  });
  it('選項不合格：重問一次，再不行回固定的失敗訊息', async () => {
    const bad = { ...ok8, options: ['看 https://x.com', '乙', '丙'] };
    const s1 = setup([bad, ok8]);
    expect((await (await registeredDevice(s1)).send(8, in8)).status).toBe(200);
    expect(s1.calls.length).toBe(2);
    const s2 = setup([bad]);
    const r = await (await registeredDevice(s2)).send(8, in8);
    expect(r.status).toBe(502);
    expect(((await r.json()) as any).message).toContain('你先自己填');
  });
  it('unfit 一樣附轉介文字，不帶模型的字', async () => {
    const s = setup([{ ...ok8, type: 'unfit', category: 'eating', message: '模型的話' }]);
    const j: any = await (await (await registeredDevice(s)).send(8, { ...in8, goal: '減重' })).json();
    expect(j.referral).toContain('跟飲食、體重有關的目標');
    expect(JSON.stringify(j)).not.toContain('模型的話');
  });
  it('格式不對 400、沒有的任務 404', async () => {
    const s = setup([ok8]);
    const { send } = await registeredDevice(s);
    expect((await send(8, { ...in8, step: 'x' })).status).toBe(400);
    expect((await send(9, { ...in9, pattern: 'x' })).status).toBe(400);
    expect((await send(0, {})).status).toBe(404);
  });
});

describe('完整版與用量上限', () => {
  const ACC = '3F2504E0-4F89-11D3-9A0C-0305E82C3301';
  const ACC2 = '3F2504E0-4F89-11D3-9A0C-0305E82C3302';
  const plan = { type: 'options', lead: '先從這個開始', options: ['換上球鞋', '走到巷口', '倒一杯水'], difficulty: null, category: null, message: null };
  const ask = { type: 'ask', say: '', question: '最糟的一天做得到哪一個？', options: ['換上球鞋', '走到巷口'], plans: [], difficulty: null, weeks_min: 0, weeks_max: 0, reason: '', category: null, message: null };
  const audit = { type: 'ok', path: 'keep', change: '', why: '這一季很穩', warn: '', category: null, message: null };
  const in8 = { step: 'floor', goal: '每天運動', floor: '', trigger: '', exclude: [] as string[] };
  const again8 = { ...in8, exclude: ['甲'] };
  const in5 = { trigger: 't', floor: 'f', planted_days: 30, weeks: [], last14: Array(14).fill('done'), last14_weekdays: [1, 2, 3, 4, 5, 6, 0, 1, 2, 3, 4, 5, 6, 0], leaves: [], travel: false };
  const in6 = { floor: 'f', trigger: 't', why: '', status: 'growing', quarter: { done_rate: 0.8, weekly_avg: [5], leaves: 0, returns: 0 }, user: { satisfied: '', context_change: '' } };

  async function withDevice(outputs: unknown[] = [plan], over: Partial<Config> = {}) {
    const s = setup(outputs, over);
    return { s, ...(await registeredDevice(s)) };
  }
  type Setup = ReturnType<typeof setup>;
  const count = (s: Setup, prefix: string) => [...s.storage.quota].filter(([k]) => k.startsWith(prefix)).reduce((sum, [, q]) => sum + q.count, 0);
  /** 註冊挑戰以外的全部計數 */
  const counts = (s: Setup) => Object.fromEntries([...s.storage.quota].filter(([k]) => !k.startsWith('ch:')).map(([k, q]) => [k, q.count]));
  const setCount = (s: Setup, bucket: string, n: number) => s.storage.quota.set(bucket, { count: n, expiresAt: Date.UTC(9999, 0, 1) });
  const expectError = async (r: Response, status: number, error: string, message?: string) => {
    expect(r.status).toBe(status);
    const j: any = await r.json();
    expect(j).toMatchObject({ ok: false, error });
    if (message) expect(j.message).toBe(message);
  };

  it('免費規劃送兩次，第三次回 402，不呼叫模型；換手機、隔很多年都一樣', async () => {
    const { s, send } = await withDevice();
    for (let i = 0; i < 2; i++) {
      const r = await send(8, in8, { account: ACC });
      expect(r.status).toBe(200);
      expect(await r.json()).not.toHaveProperty('credits');
    }
    await expectError(await send(8, in8, { account: ACC }), 402, 'needs_full', '送的兩次用完了。你可以自己填，或看看完整版。');
    expect(s.calls.length).toBe(2);
    const other = await registeredDevice(s);
    expect((await other.send(8, in8, { account: ACC })).status).toBe(402);
    s.clock.now = new Date('2031-01-05T06:00:00Z');
    expect((await send(8, in8, { account: ACC })).status).toBe(402);
  });

  it('換一批、後面幾步不算規劃，兩次用完還能做完', async () => {
    const { s, send } = await withDevice();
    expect((await send(8, in8, { account: ACC })).status).toBe(200);
    expect((await send(8, again8, { account: ACC })).status).toBe(200);
    expect(count(s, 'plan:')).toBe(1);
    expect((await send(8, in8, { account: ACC })).status).toBe(200);
    expect((await send(8, again8, { account: ACC })).status).toBe(200);
    expect(count(s, 'plan:')).toBe(2);
    expect(count(s, 'all:')).toBe(4);
    for (const step of ['trigger', 'rival', 'block', 'reward', 'estimate']) expect(isPlanStart(8, { ...in8, step }), step).toBe(false);
  });

  it('任務 7 只有第一輪算，跟任務 8 共用兩次', async () => {
    const { s, send } = await withDevice([ask, ask, plan]);
    const first = { turns: [{ q: 'q', a: '每天運動' }] };
    expect((await send(7, first, { account: ACC })).status).toBe(200);
    expect((await send(7, { turns: [...first.turns, { q: 'q', a: 'a' }] }, { account: ACC })).status).toBe(200);
    expect(count(s, 'plan:')).toBe(1);
    expect((await send(8, in8, { account: ACC })).status).toBe(200);
    await expectError(await send(7, first, { account: ACC }), 402, 'needs_full');
  });

  it('沒帶帳號（舊版 app）記在裝置；requireAccount 打開就擋', async () => {
    const { s, send } = await withDevice();
    expect((await send(8, in8)).status).toBe(200);
    expect((await send(8, in8)).status).toBe(200);
    await expectError(await send(8, in8), 402, 'needs_full');
    const other = await registeredDevice(s);
    expect((await other.send(8, in8)).status).toBe(200);
    const b = await withDevice([plan], { requireAccount: true });
    expect((await b.send(8, in8)).status).toBe(400);
  });

  it('免費每月總共 60 次，下個月重算', async () => {
    const { s, send } = await withDevice();
    setCount(s, `all:acct:${ACC}:2026-11`, 59);
    expect((await send(8, again8, { account: ACC })).status).toBe(200);
    await expectError(await send(8, again8, { account: ACC }), 429, 'rate_limited', '這個月用得差不多了，下個月一號再來。先自己填也可以。');
    s.clock.now = new Date('2026-11-30T16:01:00Z'); // 台灣 12/1
    expect((await send(8, again8, { account: ACC })).status).toBe(200);
  });

  it('完整版過了兩次還能規劃，但每月 20 次，下個月重算', async () => {
    const { s, send } = await withDevice();
    const extra = { account: ACC, full_jws: tx() };
    for (let i = 0; i < 20; i++) expect((await send(8, in8, extra)).status).toBe(200);
    await expectError(await send(8, in8, extra), 429, 'rate_limited', '這個月用得差不多了，下個月一號再來。先自己填也可以。');
    expect((await send(8, again8, extra)).status).toBe(200); // 規劃用完，手上這個還能做完
    expect(count(s, `plan:acct:${ACC}`)).toBe(0); // 免費的兩次沒動到
    s.clock.now = new Date('2026-11-30T16:01:00Z');
    expect((await send(8, in8, extra)).status).toBe(200);
  });

  it('完整版每月總共 200 次', async () => {
    const { s, send } = await withDevice();
    const extra = { account: ACC, full_jws: tx() };
    setCount(s, 'all:full:2000000100:2026-11', 199);
    expect((await send(8, again8, extra)).status).toBe(200);
    await expectError(await send(8, again8, extra), 429, 'rate_limited');
  });

  it('同一筆交易給兩個帳號、兩支手機用，共用上限；沒有 originalTransactionId 就用 transactionId', async () => {
    const { s, send } = await withDevice();
    const other = await registeredDevice(s);
    expect((await send(8, in8, { account: ACC, full_jws: tx() })).status).toBe(200);
    setCount(s, 'plan:full:2000000100:2026-11', 19);
    // 恢復購買：transactionId 換了，originalTransactionId 一樣
    expect((await other.send(8, in8, { account: ACC2, full_jws: tx({ transactionId: '2000000777' }) })).status).toBe(200);
    expect((await send(8, in8, { account: ACC, full_jws: tx() })).status).toBe(429);
    expect((await other.send(8, in8, { account: ACC2, full_jws: tx() })).status).toBe(429);
    expect((await send(8, in8, { account: ACC, full_jws: tx({ transactionId: '2000000555', originalTransactionId: undefined }) })).status).toBe(200);
    expect(count(s, 'plan:full:2000000555:')).toBe(1);
  });

  it('憑證現在過期了，但交易是在效期內簽的：還是完整版', async () => {
    const later = new Date(NOW.getTime() + 3 * 365 * 86400e3);
    const opt = { bundleId: 'org.domyweb.shuji', now: later, rootPem: kit.rootPem, allowSandbox: true };
    await expect(verifyTransaction(tx({ signedDate: NOW.getTime() }), opt)).resolves.toMatchObject({ productId: FULL });
    await expect(verifyTransaction(tx(), opt)).rejects.toThrow('憑證過期');
  });

  it('假簽章、別的商品、別的 app、退款、沙盒關掉、太長：都當免費，log 不留 jws', async () => {
    const parts = tx().split('.');
    const forged = Buffer.from(JSON.stringify({ bundleId: 'org.domyweb.shuji', productId: FULL, transactionId: '8', environment: 'Sandbox' })).toString('base64url');
    const cases: [string, unknown, Partial<Config>?][] = [
      ['別人簽的', new FakeStoreKit().jws({ bundleId: 'org.domyweb.shuji', productId: FULL, transactionId: '1', environment: 'Sandbox' })],
      ['內容被換過', `${parts[0]}.${forged}.${parts[2]}`],
      ['沒有 Apple 標記', kit.jws({ bundleId: 'org.domyweb.shuji', productId: FULL, transactionId: '7', environment: 'Sandbox' }, { noMark: true })],
      ['別的商品', tx({ productId: 'org.domyweb.shuji.other' })],
      ['別的 app', tx({ bundleId: 'com.other.app' })],
      ['退款', tx({ revocationDate: 1 })],
      ['簽在憑證生效之前', tx({ signedDate: 1 })],
      ['簽在未來', tx({ signedDate: NOW.getTime() + 86400e3 })],
      ['沙盒關掉', tx(), { allowSandbox: false }],
      ['不是 jws', 'not.a.jws'],
      ['不是字串', 123],
      ['太長', 'x'.repeat(6001)],
    ];
    for (const [name, full_jws, over] of cases) {
      const { s, send } = await withDevice([plan], over);
      const extra = { account: ACC, full_jws };
      expect((await send(8, in8, extra)).status, name).toBe(200);
      expect(count(s, `plan:acct:${ACC}:life`), name).toBe(1);
      expect(count(s, 'plan:full:'), name).toBe(0);
      expect((await send(6, in6, extra)).status, name).toBe(402);
      const rejected = s.logs.filter((l) => l.ev === 'full_reject');
      expect(rejected.length, name).toBe(2);
      expect(JSON.stringify(s.logs), name).not.toContain(String(full_jws));
    }
  });

  it('任務 5、6 只給完整版，被擋不算次數', async () => {
    const { s, send } = await withDevice([audit]);
    for (const [id, input] of [[5, in5], [6, in6]] as const) {
      await expectError(await send(id, input, { account: ACC }), 402, 'needs_full', '這個要完整版才能用。');
    }
    expect(s.calls.length).toBe(0);
    expect(counts(s)).toEqual({});
    expect((await send(6, in6, { account: ACC, full_jws: tx() })).status).toBe(200);
  });

  it('完整版也要過 App Attest', async () => {
    const { s } = await withDevice();
    const r = await s.post('/v1/task/8', { ts: NOW.getTime() / 1000, input: in8, account: ACC, full_jws: tx() });
    expect(r.status).toBe(401);
    expect(s.calls.length).toBe(0);
  });

  it('模型失敗：四個計數都退回，免費和完整版都是', async () => {
    for (const extra of [{ account: ACC }, { account: ACC, full_jws: tx() }]) {
      const { s, send } = await withDevice([new Error('boom')]);
      expect((await send(8, in8, extra)).status).toBe(502);
      const c = counts(s);
      expect(Object.keys(c).length).toBe(4);
      expect(Object.values(c)).toEqual([0, 0, 0, 0]);
    }
  });

  it('每一關擋下時，計數都跟送之前一樣', async () => {
    const cases: [string, (s: Setup, device: string) => [string, number], number][] = [
      ['全站', () => ['global:2026-11-8', 1000], 503],
      ['任務', (_s, device) => [`t8:${device}:2026-11-8`, 60], 429],
      ['規劃', () => [`plan:acct:${ACC}:life`, 2], 402],
      ['每月', () => [`all:acct:${ACC}:2026-11`, 60], 429],
    ];
    for (const [name, full, status] of cases) {
      const t = await withDevice();
      const [bucket, n] = full(t.s, t.d.keyId);
      setCount(t.s, bucket, n);
      for (let i = 0; i < 2; i++) expect((await t.send(8, in8, { account: ACC })).status, name).toBe(status);
      const { [bucket]: blocked, ...rest } = counts(t.s);
      expect(blocked, name).toBe(n);
      expect(Object.values(rest).every((v) => v === 0), name).toBe(true);
      expect(t.s.calls.length, name).toBe(0);
    }
  });

  it('full_jws 不佔原本 8KB 的額度，其他內容照舊限制', async () => {
    const { send } = await withDevice();
    const full_jws = tx();
    expect((await send(8, again8, { full_jws, pad: 'x'.repeat(8 * 1024 - 600) })).status).toBe(200);
    expect((await send(8, again8, { full_jws, pad: 'x'.repeat(8 * 1024) })).status).toBe(413);
    expect((await send(8, again8, { pad: 'x'.repeat(8 * 1024) })).status).toBe(413);
  });

  it('點數的路徑拿掉了', async () => {
    const { s } = await withDevice();
    for (const p of ['balance', 'redeem']) expect((await s.post(`/v1/credits/${p}`, {})).status).toBe(404);
  });
});
