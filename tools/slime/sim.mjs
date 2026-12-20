// 史萊姆的數值模擬：六種假人各 200 組，每人 365 天，照 app 真正的規則跑。
// 用法：node tools/slime/sim.mjs（種子固定，每次跑出來都一樣）
// 規則照 Shuji/Core/Logic.swift 的 autoAsks、signals、Ledger.isReturn 和 Shuji/Core/Slime.swift 抄過來。
// 假設都在 ASSUME 裡，docs/史萊姆-數值模擬.md 有白話說明。

import { readFileSync } from 'node:fs';

const DAYS = 365, RUNS = 200, SEED = 20261221;

// 直接從 Swift 讀，數值和時機的選項不會兩邊不一樣
const src = (f) => readFileSync(new URL(`../../Shuji/Core/${f}`, import.meta.url), 'utf8');
const slimeSwift = src('Slime.swift');
const num = (name) => Number(slimeSwift.match(new RegExp(`static let ${name} = ([\\d.]+)`))[1]);
const RULE = { teen: num('teenNodes'), adult: num('adultNodes'), quick: num('quickDays'), maxFlowers: num('maxFlowers'), easeMin: 4 };
const strings = (s) => [...s.matchAll(/"([^"]+)"/g)].map((m) => m[1]);
const TRIGGERS = [...src('HabitPresets.swift').matchAll(/^\s+trigger: \[([^\]]+)\]/gm)].map((m) => strings(m[1]));
TRIGGERS.push(strings(src('Phrases.swift').match(/triggerExamples = \[([^\]]+)\]/)[1]));
if (TRIGGERS.length !== 8) throw new Error(`時機的選項應該有 8 類，讀到 ${TRIGGERS.length}`);

// 以下都是假設
const ASSUME = {
  medianDays: 66,   // 做幾次之後自動化走完 95%，中位數（Lally 等人 2010）
  spread: 0.6,      // 人跟人差多少（對數標準差），大約落在 18 到 254 之間
  start: [2, 0.4],  // 一開始四問的真實分數：平均、標準差
  top: [5.4, 0.7],  // 最後停在幾分
  topLow: [3, 0.4], // 四問一直答很低的人停在幾分
  noise: 0.6,       // 每一題憑感覺答的誤差
  busyWeek: 0.5,    // 問到忙的那週時，剛好有照做的機會
  tryLetgo: 0.7,    // 願意放手兩週的機會
};
// app 現在的規則（Logic.swift 的 reviewPending）：上次四問離回顧日滿 6 天，這週才再問
const REVIEW_GAP = 6;

const PEOPLE = [
  { name: '每天都做', p: () => 1 },
  { name: '做七成', p: () => 0.7 },
  { name: '週末不做', p: (d) => (d % 7 === 0 || d % 7 === 6 ? 0 : 1) },
  { name: '中途停兩週', p: () => 0.9, pause: true },
  { name: '四問答很低', p: () => 0.9, low: true },
  { name: '同時養兩個', p: () => 0.85, habits: 2 },
];

// --- 固定種子的亂數 ---
function makeRandom(seed) {
  let a = seed >>> 0;
  const next = () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
  const normal = () => Math.sqrt(-2 * Math.log(1 - next())) * Math.cos(2 * Math.PI * next());
  return { next, normal, pick: (list) => list[Math.floor(next() * list.length)] };
}
const clamp = (v, lo, hi) => Math.min(hi, Math.max(lo, v));

// --- 基因：跟 SlimeRule 一樣 ---
const has = (t, words) => words.some((w) => t.includes(w));
const timeOf = (t) => (has(t, ['睡', '上床', '晚', '躺']) ? '月光色' : has(t, ['起床', '早', '晨', '咖啡']) ? '晨光色' : '日光色');
const placeOf = (t) =>
  has(t, ['捷運', '公車', '開車', '路上', '通勤', '火車']) ? '小旗子' : has(t, ['公司', '辦公', '開會', '會議', '同事']) ? '鉛筆' : '小芽';

// --- 一個習慣 ---
function plant(day, parent, person, rnd, assume) {
  const [m, sd] = person.low ? assume.topLow : assume.top;
  return {
    planted: day, parent, generation: parent ? parent.generation + 1 : 1,
    trigger: rnd.pick(rnd.pick(TRIGGERS)),
    start: clamp(assume.start[0] + rnd.normal() * assume.start[1], 1, 4),
    top: clamp(m + rnd.normal() * sd, 1, 7),
    reach: clamp(assume.medianDays * Math.exp(rnd.normal() * assume.spread), 18, 254),
    reps: 0, done: new Set(), reviews: [], letgos: [], gapAsked: new Set(), asked: {},
    letgo: null, pressure: null, letgoResult: null, stageDay: {}, dug: null,
  };
}

const score = (h) => h.start + Math.max(0, h.top - h.start) * (1 - Math.exp((-3 * h.reps) / h.reach));
const inLetgo = (h, d) => h.letgos.some((r) => d >= r.start && d < (r.end ?? Infinity));
const lastDone = (h, before) => Math.max(-1, ...[...h.done].filter((d) => d < before));

function doneIn14(h, t) {
  let n = 0;
  for (let i = 1; i <= 14; i++) if (h.done.has(t - i)) n++;
  return n;
}

function daysWithoutLetgo(h, a, b) {
  let n = 0;
  for (let d = a + 1; d <= b; d++) if (!inLetgo(h, d)) n++;
  return n;
}

/** signals().s1：至少 6 次、最近三次相差 0.5 以內、最近一次 4 以上、14 天內、橫跨 21 天以內 */
function steady(h, t) {
  if (h.reviews.length < 6) return false;
  const l = h.reviews.slice(-3);
  const avg = l.map((r) => r.avg);
  return Math.max(...avg) - Math.min(...avg) <= 0.5 && avg[2] >= RULE.easeMin &&
    daysWithoutLetgo(h, l[2].day, t) <= 14 && daysWithoutLetgo(h, l[0].day, l[2].day) <= 21;
}

/** autoAsks：今天記好了才問，照順序。day 0 是星期日，也是回顧日 */
function asks(h, t, reviewGap) {
  // 停了一陣子之後接上的那天不問漏掉那段，其他的照問
  let anchor = lastDone(h, t);
  if (h.letgoResult) anchor = Math.max(anchor, h.letgoResult.day);
  const longBack = anchor >= 0 && t - anchor > 14;
  if (!longBack) {
    const gap = [];
    for (let d = t - 1; d >= h.planted && !h.done.has(d) && !inLetgo(h, d); d--) gap.push(d);
    if (gap.length && gap.length < 14 && !gap.some((d) => h.gapAsked.has(d))) return [{ kind: 'back', gap }];
  }
  if (t - h.planted < 7) return [];
  const reviewDay = t - (t % 7);
  const last = h.reviews.at(-1);
  if (t - reviewDay <= 3 && (!last || reviewDay - last.day >= reviewGap)) return [{ kind: 'review' }];
  if (!steady(h, t)) return [];
  if (h.pressure?.yes || h.letgoResult?.pass) return [{ kind: 'dig' }];
  if (!h.pressure || t - h.pressure.day >= 14) return [{ kind: 'pressure' }];
  if (!h.letgoResult || t - h.letgoResult.day >= 14) return [{ kind: 'letgo' }];
  return [];
}

const COOLDOWN = { back: 1, review: 1, pressure: 14, letgo: 14, dig: 14 };

function runPerson(person, seed, assume, reviewGap) {
  const rnd = makeRandom(seed);
  const first = rnd.pick([0, 1, 2, 3, 4, 5, 6]); // 星期幾開始
  const end = first + DAYS;
  const slots = person.habits ?? 1;
  const pauseAt = person.pause ? first + 30 + Math.floor(rnd.next() * 170) : Infinity;
  const family = [], dug = [];
  const growing = [];
  const add = (day) => {
    // 沒選過就自動接最近畢業那隻
    const h = plant(day, dug.at(-1) ?? null, person, rnd, assume);
    growing.push(h);
    family.push(h);
  };
  for (let i = 0; i < slots; i++) add(first);

  for (let t = first; t < end; t++) {
    while (growing.length < slots) add(t); // 挖出來的隔天種下一個
    if (t >= pauseAt && t < pauseAt + 14) {
      continue; // 那兩週完全沒打開
    }
    let asked = false; // 一天打開一次，最多問一張
    const order = growing.length > 1 && rnd.next() < 0.5 ? [...growing].reverse() : [...growing];
    for (const h of order) {
      if (h.letgo && t - h.letgo.start >= 14) {
        const recalled = h.letgo.did + Math.round(rnd.normal());
        h.letgos.at(-1).end = t;
        h.letgoResult = { day: t, pass: recalled >= h.letgo.prior - 2 };
        h.letgo = null;
      }
      const did = rnd.next() < person.p(t);
      if (did) h.reps++;
      if (h.letgo) {
        if (did) h.letgo.did++;
        continue; // 放手那兩週照常做，不記
      }
      if (!did) continue;
      h.done.add(t);
      for (const [k, n] of [['幼體', 1], ['少年', RULE.teen], ['成體', RULE.adult]]) {
        if (h.done.size === n) h.stageDay[k] = t - h.planted + 1;
      }
      if (asked) continue;
      const a = asks(h, t, reviewGap).find((x) => h.asked[x.kind] === undefined || t - h.asked[x.kind] >= COOLDOWN[x.kind]);
      if (!a) continue;
      asked = true;
      h.asked[a.kind] = t;
      if (a.kind === 'back') a.gap.forEach((d) => h.gapAsked.add(d));
      if (a.kind === 'review') {
        const q = [0, 0, 0, 0].map(() => clamp(Math.round(score(h) + rnd.normal() * assume.noise), 1, 7));
        h.reviews.push({ day: t, avg: (q[0] + q[1] + q[2] + q[3]) / 4 });
      }
      if (a.kind === 'pressure') h.pressure = { day: t, yes: rnd.next() < assume.busyWeek };
      if (a.kind === 'letgo' && rnd.next() < assume.tryLetgo) {
        h.letgo = { start: t, prior: doneIn14(h, t), did: 0 };
        h.letgos.push({ start: t, end: null });
      }
      if (a.kind === 'dig') {
        h.dug = t;
        dug.push(h);
        growing.splice(growing.indexOf(h), 1);
      }
    }
  }
  return { family, dug };
}

// --- 統計 ---
function returns(h) {
  const list = [...h.done].sort((a, b) => a - b);
  return list.slice(1).filter((d) => !h.done.has(d - 1) && !inLetgo(h, d - 1)).length;
}
const quantile = (list, q) => {
  if (!list.length) return null;
  const s = [...list].sort((a, b) => a - b);
  return s[Math.floor((s.length - 1) * q)];
};
const median = (list) => quantile(list, 0.5);
const mean = (list) => (list.length ? list.reduce((a, b) => a + b, 0) / list.length : 0);
const pct = (n, total) => (total ? `${Math.round((100 * n) / total)}%` : '沒有');
const dash = (v) => v ?? '沒有';
const grownDays = (h) => h.dug - h.planted + 1;

function simulate(assume = ASSUME, reviewGap = REVIEW_GAP) {
  return PEOPLE.map((person, i) => {
    const runs = [];
    for (let r = 0; r < RUNS; r++) runs.push(runPerson(person, SEED + i * 100003 + r * 7919, assume, reviewGap));
    return { person, runs, dug: runs.flatMap((x) => x.dug), family: runs.flatMap((x) => x.family) };
  });
}

const groups = simulate();
const table = (title, rows) => {
  console.log(`\n## ${title}`);
  console.table(Object.fromEntries(rows));
};

table('一年畢業幾隻', groups.map((g) => {
  const n = g.runs.map((r) => r.dug.length);
  return [g.person.name, { 平均: mean(n).toFixed(1), 中位數: median(n), 最少: Math.min(...n), 最多: Math.max(...n), 一隻都沒有的人: pct(n.filter((x) => x === 0).length, n.length) }];
}));

table('第幾天到（中位數，種下那天是第 1 天）', groups.map((g) => {
  const at = (k) => dash(median(g.family.map((h) => h.stageDay[k]).filter((x) => x !== undefined)));
  const d = g.dug.map(grownDays);
  return [g.person.name, { 幼體: at('幼體'), 少年: at('少年'), 成體: at('成體'), 畢業: dash(median(d)), 最快一成: dash(quantile(d, 0.1)), 最慢一成: dash(quantile(d, 0.9)) }];
}));

table('成體跟畢業的先後', groups.map((g) => {
  const before = g.dug.filter((h) => h.stageDay['成體'] === undefined).length;
  const wait = g.dug.filter((h) => h.stageDay['成體'] !== undefined).map((h) => grownDays(h) - h.stageDay['成體']);
  return [g.person.name, { 還沒到成體就畢業: pct(before, g.dug.length), 畢業時幾節: dash(median(g.dug.map((h) => h.done.size))), 成體後等幾天: dash(median(wait)), 等最久一成: dash(quantile(wait, 0.9)) }];
}));

const all = groups.flatMap((g) => g.dug);
const share = (list, f) => pct(list.filter(f).length, list.length);
table('基因（畢業的裡面占多少）', [...groups, { person: { name: '全部' }, dug: all }].map((g) => {
  const d = g.dug;
  return [g.person.name, {
    畢業幾隻: d.length,
    晨光色: share(d, (h) => timeOf(h.trigger) === '晨光色'), 日光色: share(d, (h) => timeOf(h.trigger) === '日光色'), 月光色: share(d, (h) => timeOf(h.trigger) === '月光色'),
    小芽: share(d, (h) => placeOf(h.trigger) === '小芽'), 小旗子: share(d, (h) => placeOf(h.trigger) === '小旗子'), 鉛筆: share(d, (h) => placeOf(h.trigger) === '鉛筆'),
    跳得快: share(d, (h) => grownDays(h) <= RULE.quick), 慢慢彈: share(d, (h) => grownDays(h) > RULE.quick),
  }];
}));
table('花紋（畢業的裡面占多少）', [...groups, { person: { name: '全部' }, dug: all }].map((g) => {
  const n = g.dug.map(returns);
  return [g.person.name, { 沒有花紋: share(n, (x) => x === 0), '1 到 5 朵': share(n, (x) => x > 0 && x < RULE.maxFlowers), '6 朵（滿）': share(n, (x) => x >= RULE.maxFlowers), 回來次數中位數: dash(median(n)) }];
}));

table('一年後家譜到第幾代', groups.map((g) => {
  const n = g.runs.map((r) => Math.max(...r.family.map((h) => h.generation)));
  return [g.person.name, { 中位數: median(n), 最多: Math.max(...n), 到第三代以上的人: share(n, (x) => x >= 3) }];
}));

console.log('\n## 快慢門檻怎麼選（畢業的裡面「跳得快」占多少）');
const candidates = [56, 63, 70, 77, 84, 91, 98];
console.table(Object.fromEntries([...groups.filter((g) => g.dug.length), { person: { name: '全部' }, dug: all }].map((g) =>
  [g.person.name, Object.fromEntries(candidates.map((c) => [`${c} 天`, share(g.dug, (h) => grownDays(h) <= c)]))])));

console.log('\n## 如果假設錯了：養成的速度換掉，結果差多少（全部的人合起來）');
console.table(Object.fromEntries([45, 66, 90].map((m) => {
  const d = simulate({ ...ASSUME, medianDays: m }).flatMap((g) => g.dug);
  return [`中位數 ${m} 天`, { 畢業幾隻: d.length, 畢業天數中位數: median(d.map(grownDays)), 跳得快: share(d, (h) => grownDays(h) <= RULE.quick), 還沒到成體就畢業: share(d, (h) => h.stageDay['成體'] === undefined) }];
})));
console.log('\n## 四問改成滿 4 天就再問，會差多少');
const fixed = simulate(ASSUME, 4);
console.table(Object.fromEntries(fixed.map((g, i) => {
  const count = (x) => mean(x.runs.map((r) => r.dug.length)).toFixed(1);
  const d = g.dug.map(grownDays);
  return [g.person.name, { 現在一年幾隻: count(groups[i]), 改了一年幾隻: count(g), 現在畢業天數: dash(median(groups[i].dug.map(grownDays))), 改了畢業天數: dash(median(d)), '改了後 77 天內': pct(d.filter((x) => x <= 77).length, d.length) }];
})));
const fixedDays = fixed.flatMap((g) => g.dug).map(grownDays);
console.log(`改了之後全部合起來：畢業天數中位數 ${median(fixedDays)} 天，跳得快占 ${pct(fixedDays.filter((x) => x <= RULE.quick).length, fixedDays.length)}`);
console.log(`\n門檻：少年 ${RULE.teen} 節、成體 ${RULE.adult} 節、跳得快 ${RULE.quick} 天以內`);
