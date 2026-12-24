import assert from 'node:assert/strict';
import { test } from 'node:test';
import { OtpSendError, WhatsAppSender } from './whatsapp.sender.js';

const cfg = { token: 't', phoneNumberId: '123', template: 'orange_login', lang: 'pt_BR', graphVersion: 'v24.0', timeoutMs: 1000 };
const reply = (status: number, body: unknown) => async () => new Response(JSON.stringify(body), { status });

test('monta o template de autenticação com o código no corpo e no botão', () => {
  const p = new WhatsAppSender(cfg).buildPayload('+5561987654321', '042137');
  assert.equal(p.to, '5561987654321');
  assert.equal(p.template.name, 'orange_login');
  assert.equal(p.template.components[0].parameters[0].text, '042137');
  assert.equal(p.template.components[1].parameters[0].text, '042137');
});

test('envia para a URL certa com o token', async () => {
  let url = '', auth = '';
  const http = (async (u: string, init: RequestInit) => {
    url = u; auth = (init.headers as Record<string, string>).Authorization;
    return new Response('{"messages":[{"id":"wamid.x"}]}', { status: 200 });
  }) as unknown as typeof fetch;
  await new WhatsAppSender(cfg, http).send('+5561987654321', '123456');
  assert.equal(url, 'https://graph.facebook.com/v24.0/123/messages');
  assert.equal(auth, 'Bearer t');
});

test('sem configuração não chama a Meta', async () => {
  await assert.rejects(new WhatsAppSender({ ...cfg, token: '' }).send('+5561987654321', '1'),
    (e: OtpSendError) => e.reason === 'not_configured');
});

test('traduz os erros da Meta', async () => {
  const s = (st: number, code: number) => new WhatsAppSender(cfg, reply(st, { error: { code } }) as unknown as typeof fetch);
  await assert.rejects(s(400, 131026).send('+5561987654321', '1'), (e: OtpSendError) => e.reason === 'not_on_whatsapp' && e.retryable);
  await assert.rejects(s(400, 131056).send('+5561987654321', '1'), (e: OtpSendError) => e.reason === 'meta_rate_limited');
  await assert.rejects(s(400, 132001).send('+5561987654321', '1'), (e: OtpSendError) => e.reason === 'meta_rejected' && !e.retryable);
});
