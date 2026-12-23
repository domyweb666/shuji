import { b64 } from './attest/appattest';
import { ab, parseCertificate, pemToDer, verifySignedBy } from './attest/x509';

// StoreKit 2 的交易簽章（JWS，x5c 三張憑證）。app 有買完整版時每個任務請求都帶那筆交易，伺服器每次驗。

/** 完整版（非消耗型內購）。App Store Connect 要建一樣的 Product ID */
export const FULL_PRODUCT = 'org.domyweb.shuji.full';

/** full_jws 最長幾個字 */
export const MAX_JWS = 6000;

/** Apple Root CA - G3 的 SHA-256 指紋。沙盒實測前要再核對一次（Apple PKI 頁面） */
export const APPLE_ROOT_G3_SHA256 = '63343abfb89a6a03ebb57e9b3f5fa7be7c4f5c756f3017b3a8c488c3653e9179';
/** 葉憑證、中繼憑證上 Apple 放的標記 */
const LEAF_OID = '1.2.840.113635.100.6.11.1';
const INTER_OID = '1.2.840.113635.100.6.2.1';

export interface StoreKitOptions {
  bundleId: string;
  now: Date;
  /** 測試用：換掉 Apple 根憑證（給了就只信這一張） */
  rootPem?: string;
  /** 正式環境收不收沙盒的交易（TestFlight 是沙盒） */
  allowSandbox: boolean;
}

export interface Transaction {
  transactionId: string;
  /** 恢復購買、換手機都不變的那個編號；交易裡沒有就是 transactionId */
  originalTransactionId: string;
  productId: string;
  environment: string;
}

export class StoreKitError extends Error {}

const b64url = (s: string) => b64.decode(s.replace(/-/g, '+').replace(/_/g, '/') + '='.repeat((4 - (s.length % 4)) % 4));

async function sha256Hex(b: Uint8Array): Promise<string> {
  const d = new Uint8Array(await crypto.subtle.digest('SHA-256', ab(b)));
  return [...d].map((x) => x.toString(16).padStart(2, '0')).join('');
}

/** 驗 app 送來的 Transaction.jwsRepresentation，回傳交易內容；不對就丟 StoreKitError */
export async function verifyTransaction(jws: string, opt: StoreKitOptions): Promise<Transaction> {
  const parts = jws.split('.');
  if (parts.length !== 3) throw new StoreKitError('不是 JWS');
  let header: any;
  let payload: any;
  try {
    header = JSON.parse(new TextDecoder().decode(b64url(parts[0])));
    payload = JSON.parse(new TextDecoder().decode(b64url(parts[1])));
  } catch {
    throw new StoreKitError('JWS 讀不出來');
  }
  if (header.alg !== 'ES256' || !Array.isArray(header.x5c) || header.x5c.length !== 3) throw new StoreKitError('JWS 標頭不對');
  const ders = header.x5c.map((c: string) => b64.decode(c));
  const [leaf, inter, root] = ders.map(parseCertificate);

  // 根：測試給了就比對那張，正式比對 Apple Root CA - G3 的指紋
  if (opt.rootPem) {
    const want = pemToDer(opt.rootPem);
    if (want.length !== ders[2].length || !want.every((x, i) => x === ders[2][i])) throw new StoreKitError('根憑證不是 Apple 的');
  } else if ((await sha256Hex(ders[2])) !== APPLE_ROOT_G3_SHA256) {
    throw new StoreKitError('根憑證不是 Apple 的');
  }
  if (!leaf.extensions.has(LEAF_OID) || !inter.extensions.has(INTER_OID)) throw new StoreKitError('憑證少了 Apple 的標記');
  // 效期跟「簽章當下」比（Apple 的 app-store-server-library 離線驗證也這樣做）：買斷的交易很多年後還要能用，
  // 跟現在比的話，憑證到期那天付過錢的人會變回免費。時間在簽章裡改不了，寫未來的不收；沒有就跟現在比
  const at = typeof payload.signedDate === 'number' ? new Date(payload.signedDate) : opt.now;
  if (!(at.getTime() <= opt.now.getTime() + 5 * 60e3)) throw new StoreKitError('簽章時間不對');
  for (const c of [leaf, inter, root]) {
    if (at < c.notBefore || at > c.notAfter) throw new StoreKitError('憑證過期');
  }
  if (!(await verifySignedBy(leaf, inter)) || !(await verifySignedBy(inter, root))) throw new StoreKitError('憑證鏈對不上');

  // JWS 的簽章是 r‖s，直接給 WebCrypto
  const key = await crypto.subtle.importKey('spki', ab(leaf.spki), { name: 'ECDSA', namedCurve: leaf.curve }, false, ['verify']);
  const signed = new TextEncoder().encode(`${parts[0]}.${parts[1]}`);
  const ok = await crypto.subtle.verify({ name: 'ECDSA', hash: 'SHA-256' }, key, ab(b64url(parts[2])), ab(signed));
  if (!ok) throw new StoreKitError('簽章不對');

  if (payload.bundleId !== opt.bundleId) throw new StoreKitError('不是這個 app 的交易');
  if (payload.revocationDate) throw new StoreKitError('這筆已經退款');
  if (payload.environment !== 'Production' && !opt.allowSandbox) throw new StoreKitError('沙盒交易');
  if (typeof payload.transactionId !== 'string' || typeof payload.productId !== 'string') throw new StoreKitError('交易欄位不全');
  const original = payload.originalTransactionId;
  return {
    transactionId: payload.transactionId,
    originalTransactionId: typeof original === 'string' && original ? original : payload.transactionId,
    productId: payload.productId,
    environment: String(payload.environment),
  };
}
