import { createHmac } from 'node:crypto';
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { verifyMercadoPagoSignature } from './mercadopago.client.js';

const secret = 'segredo-de-teste';
const ts = '1766458800';
const now = Number(ts) * 1000;
const sign = (m: string) => createHmac('sha256', secret).update(m).digest('hex');

test('aceita assinatura válida (data.id em minúsculas)', () => {
  const v1 = sign(`id:abc123;request-id:req-1;ts:${ts};`);
  assert.equal(verifyMercadoPagoSignature({ secret, now, signatureHeader: `ts=${ts},v1=${v1}`, requestId: 'req-1', dataId: 'ABC123' }), true);
});

test('recusa assinatura errada, sem header ou vencida', () => {
  const v1 = sign(`id:1;request-id:r;ts:${ts};`);
  assert.equal(verifyMercadoPagoSignature({ secret, now, signatureHeader: `ts=${ts},v1=${v1}`, requestId: 'r', dataId: '2' }), false);
  assert.equal(verifyMercadoPagoSignature({ secret, now, requestId: 'r', dataId: '1' }), false);
  assert.equal(verifyMercadoPagoSignature({ secret, now: now + 3600_000, signatureHeader: `ts=${ts},v1=${v1}`, requestId: 'r', dataId: '1' }), false);
});
