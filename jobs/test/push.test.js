import { test } from 'node:test';
import assert from 'node:assert/strict';
import { sendToClient } from '../lib/push.js';
import { manifest, cloudinaryPath, validSlug } from '../../functions/n/[slug]/[[path]].js';

function fakeBiz(subs) {
  const deleted = [];
  const docs = subs.map((s) => ({ data: () => s, ref: { delete: async () => deleted.push(s.endpoint) } }));
  const ref = {
    collection: () => ({ where: (_f, _op, uid) => ({
      get: async () => {
        const mine = docs.filter((d) => d.data().uid === uid);
        return { docs: mine, size: mine.length, empty: mine.length === 0 };
      },
    }) }),
  };
  return { ref, deleted };
}

test('push: entrega a los dispositivos del cliente y borra los que ya no existen', async () => {
  const biz = fakeBiz([
    { uid: 'u1', endpoint: 'ok' }, { uid: 'u1', endpoint: 'muerto' }, { uid: 'u2', endpoint: 'ajeno' },
  ]);
  const sentTo = [];
  const send = async (sub, _payload, options) => {
    assert.equal(options.urgency, 'high');
    if (sub.endpoint === 'muerto') throw Object.assign(new Error('gone'), { statusCode: 410 });
    sentTo.push(sub.endpoint);
  };
  assert.equal(await sendToClient(biz.ref, 'u1', { title: 't' }, { send, urgency: 'high' }), 1);
  assert.deepEqual(sentTo, ['ok']);
  assert.deepEqual(biz.deleted, ['muerto']);
  assert.equal(await sendToClient(biz.ref, null, { title: 't' }, { send }), 0);
});

test('manifest: cada negocio es una app distinta', () => {
  const a = manifest('el-mono', { name: 'Barbería El Mono' });
  const logo = 'https://res.cloudinary.com/yfyo77ma/image/upload/v1/agendalo/uploads/b/logo/x.png';
  const b = manifest('spa-luna', { name: 'Spa Luna', logo });
  assert.equal(a.id, '/n/el-mono/');
  assert.equal(a.short_name, 'Barbería El Mono');
  assert.equal(a.start_url, '/n/el-mono/reservar');
  assert.notEqual(a.scope, b.scope);
  assert.equal(a.icons[0].src, '/icons/Icon-192.png');
  assert.match(b.icons[0].src, /w_192,h_192,f_png\/v1\/agendalo\/uploads/);
  assert.equal(cloudinaryPath('https://otro.example/x.png'), null);
  assert.equal(validSlug('../x'), false);
});
