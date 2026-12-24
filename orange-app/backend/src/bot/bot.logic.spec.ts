import assert from 'node:assert/strict';
import { createHmac } from 'node:crypto';
import { test } from 'node:test';
import { assinaturaValida, entender, janelaAberta, lerWebhook, linkWhatsApp, novoCodigo, podeMandarNovidade } from './bot.logic.js';
import { WhatsAppClient } from './whatsapp.client.js';

test('entende código de login, SAIR e QUERO', () => {
  assert.deepEqual(entender('Entrar na Orange: ORANGE-K7Q2X9', false), { tipo: 'login', codigo: 'K7Q2X9' });
  assert.deepEqual(entender('Sair', false), { tipo: 'sair' });
  assert.deepEqual(entender('PARAR!', false), { tipo: 'sair' });
  assert.deepEqual(entender('quero', false), { tipo: 'quero' });
  assert.deepEqual(entender('Voltar', false), { tipo: 'voltar' });
  assert.deepEqual(entender('sim', false), { tipo: 'sim' });
  assert.deepEqual(entender('Parar promoções', false), { tipo: 'sair' });
  assert.equal(entender('aceito', false).tipo, 'livre');
  assert.deepEqual(entender('Oi', false), { tipo: 'ajuda' });
});

test('comandos de equipe só para a equipe', () => {
  assert.deepEqual(entender('Anota: ligar pra Emater sexta', true), { tipo: 'anotar', texto: 'ligar pra Emater sexta' });
  assert.deepEqual(entender('pendência comprar garrafas', true), { tipo: 'anotar', texto: 'comprar garrafas' });
  assert.deepEqual(entender('pendências', true), { tipo: 'listar' });
  assert.deepEqual(entender('feito #12', true), { tipo: 'feito', numero: 12 });
  assert.equal(entender('anota: x', false).tipo, 'livre');
});

test('janela de 24 h', () => {
  const agora = new Date('2026-12-23T15:00:00Z');
  assert.equal(janelaAberta(new Date('2026-12-23T01:00:00Z'), agora), true);
  assert.equal(janelaAberta(new Date('2026-12-22T15:05:00Z'), agora), false); // dentro da margem de 10 min
  assert.equal(janelaAberta(null, agora), false);
});

test('novidade só com consentimento, horário comercial e intervalo', () => {
  const meioDia = new Date('2026-12-23T15:00:00Z'); // 12h em Brasília
  const noite = new Date('2026-12-24T00:30:00Z');   // 21h30 em Brasília
  assert.equal(podeMandarNovidade({ aceitaNovidades: false, ultimaNovidadeEm: null }, 14, meioDia).ok, false);
  assert.equal(podeMandarNovidade({ aceitaNovidades: true, ultimaNovidadeEm: null }, 14, meioDia).ok, true);
  assert.equal(podeMandarNovidade({ aceitaNovidades: true, ultimaNovidadeEm: null }, 14, noite).ok, false);
  assert.equal(podeMandarNovidade({ aceitaNovidades: true, ultimaNovidadeEm: new Date('2026-12-15T15:00:00Z') }, 14, meioDia).ok, false);
});

test('código e link', () => {
  assert.match(novoCodigo(), /^[A-HJKMNP-Z2-9]{6}$/);
  assert.equal(linkWhatsApp('+55 61 99999-0000', 'Entrar na Orange: ORANGE-AB12CD'), 'https://wa.me/5561999990000?text=Entrar%20na%20Orange%3A%20ORANGE-AB12CD');
});

test('assinatura do webhook', () => {
  const corpo = Buffer.from('{"a":1}');
  const sig = 'sha256=' + createHmac('sha256', 'segredo').update(corpo).digest('hex');
  assert.equal(assinaturaValida(corpo, sig, 'segredo'), true);
  assert.equal(assinaturaValida(corpo, sig, 'outro'), false);
  assert.equal(assinaturaValida(corpo, undefined, 'segredo'), false);
});

test('lê mensagens do webhook e ignora status', () => {
  const payload = { entry: [{ changes: [{ value: {
    contacts: [{ wa_id: '5561999990000', profile: { name: 'Ana Souza' } }],
    messages: [{ id: 'wamid.1', from: '5561999990000', type: 'text', text: { body: 'QUERO' } }],
    statuses: [{ id: 'wamid.0', status: 'delivered' }],
  } }] }] };
  assert.deepEqual(lerWebhook(payload), [{ id: 'wamid.1', de: '+5561999990000', nome: 'Ana Souza', texto: 'QUERO' }]);
  assert.deepEqual(lerWebhook({}), []);
});

test('cliente monta figurinha e vídeo com legenda', async () => {
  const corpos: Record<string, unknown>[] = [];
  const http = (async (_u: string, init: RequestInit) => { corpos.push(JSON.parse(String(init.body))); return new Response('{}', { status: 200 }); }) as typeof fetch;
  const wa = new WhatsAppClient({ token: 't', phoneNumberId: '1', graphVersion: 'v24.0' }, http);
  assert.equal(await wa.figurinha('+5561999990000', { id: 'm1' }), true);
  await wa.video('+5561999990000', { link: 'https://x/g.mp4' }, 'oi');
  assert.deepEqual(corpos[0].sticker, { id: 'm1' });
  assert.equal(corpos[0].to, '5561999990000');
  assert.deepEqual(corpos[1].video, { link: 'https://x/g.mp4', caption: 'oi' });
});
