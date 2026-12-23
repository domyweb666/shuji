import type { TaskId, TaskInput } from './tasks';

// 完整版一次買斷＋用量上限（多米 2026-12-23 定，docs/完整版買斷-規格.md）。
// 用自己電腦的 Claude（bridge/）不經過這裡，不算次數。

/** 規劃新習慣：免費終生 2 次，完整版每月 20 次 */
export const FREE_PLANS = 2;
export const FULL_PLANS_PER_MONTH = 20;
/** 全部任務加起來每月幾次 */
export const FREE_CALLS_PER_MONTH = 60;
export const FULL_CALLS_PER_MONTH = 200;

/** 終生次數的到期時間：9999 年，等於不會到期 */
export const FOREVER = Date.UTC(9999, 11, 31);

/** 這次呼叫算不算「規劃一個習慣」：任務 8 第一次問最小一步，或任務 7 的第一輪。換一批、後面幾步都不算 */
export function isPlanStart(id: TaskId, input: unknown): boolean {
  if (id === 8) {
    const i = input as TaskInput<8>;
    return i.step === 'floor' && i.exclude.length === 0;
  }
  return id === 7 && (input as TaskInput<7>).turns.length === 1;
}

/** 匿名帳號：app 產生的 UUID */
export const isAccount = (v: unknown): v is string => typeof v === 'string' && /^[A-Fa-f0-9-]{32,40}$/.test(v);
