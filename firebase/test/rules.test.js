// Tests de reglas contra el emulador: npm test (desde firebase/) → firebase emulators:exec
import { test, before, after, beforeEach } from 'node:test';
import { readFileSync } from 'node:fs';
import {
  initializeTestEnvironment, assertFails, assertSucceeds,
} from '@firebase/rules-unit-testing';
import {
  doc, getDoc, setDoc, updateDoc, writeBatch, Timestamp, serverTimestamp, increment, arrayRemove,
} from 'firebase/firestore';

let env;
const BIZ = 'biz1';
const future = () => Timestamp.fromMillis(Date.now() + 48 * 3600_000);
const futureEnd = () => Timestamp.fromMillis(Date.now() + 48 * 3600_000 + 30 * 60_000);

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-rules-test', // proyecto aparte: clearFirestore() nunca borra los datos de la app
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
});
after(() => env.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, `businesses/${BIZ}`), { name: 'Barbería', slug: 'barberia', ownerUid: 'owner', status: 'active' });
    await setDoc(doc(db, `businesses/${BIZ}/members/owner`), { role: 'owner' });
    await setDoc(doc(db, `businesses/${BIZ}/members/staff1`), { role: 'staff', staffId: 's1' });
    await setDoc(doc(db, `businesses/biz2/members/intruder`), { role: 'owner' });
    await setDoc(doc(db, `businesses/${BIZ}/clients/c1`), { name: 'Ana', phone: '+573001112233' });
    await setDoc(doc(db, `businesses/${BIZ}/appointments/a-otro`), { clientUid: 'otro', status: 'pendiente' });
  });
});

const as = (uid) => env.authenticatedContext(uid).firestore();

test('aislamiento: dueño de otro negocio no lee clientes', async () => {
  await assertFails(getDoc(doc(as('intruder'), `businesses/${BIZ}/clients/c1`)));
  await assertSucceeds(getDoc(doc(as('staff1'), `businesses/${BIZ}/clients/c1`)));
});

test('staff opera pero no configura servicios', async () => {
  await assertFails(setDoc(doc(as('staff1'), `businesses/${BIZ}/services/x`), { name: 'Corte', price: 20000 }));
  await assertSucceeds(setDoc(doc(as('owner'), `businesses/${BIZ}/services/x`), { name: 'Corte', price: 20000 }));
});

test('dueño no puede cambiarse el estado/plan', async () => {
  await assertFails(updateDoc(doc(as('owner'), `businesses/${BIZ}`), { status: 'active-pro' }));
  await assertSucceeds(updateDoc(doc(as('owner'), `businesses/${BIZ}`), { name: 'Barbería Nueva' }));
});

test('cliente no lee citas ajenas', async () => {
  await assertFails(getDoc(doc(as('cliente'), `businesses/${BIZ}/appointments/a-otro`)));
});

function onlineBooking(db, uid, overrides = {}) {
  const b = writeBatch(db);
  b.set(doc(db, `businesses/${BIZ}/bookingLocks/${uid}`), { lastBookingAt: serverTimestamp() });
  b.set(doc(db, `businesses/${BIZ}/appointments/ap-${uid}`), {
    clientUid: uid, status: 'pendiente', source: 'online',
    start: future(), end: futureEnd(), clientName: 'Luis', clientPhone: '+573001234567', total: 25000,
    ...overrides,
  });
  b.set(doc(db, `businesses/${BIZ}/busySlots/2026-12-23`), {
    date: '2026-12-23', slots: [{ staffId: 's1', start: 600, end: 630, apptId: `ap-${uid}` }],
  });
  return b.commit();
}

test('reserva online válida', async () => {
  await assertSucceeds(onlineBooking(as('cliente'), 'cliente'));
});

test('reserva online no puede venir confirmada ni con pago', async () => {
  await assertFails(onlineBooking(as('cliente'), 'cliente', { status: 'confirmada' }));
  await assertFails(onlineBooking(as('cliente'), 'cliente', { payment: { method: 'efectivo', amount: 0 } }));
});

test('reserva online exige teléfono colombiano', async () => {
  await assertFails(onlineBooking(as('cliente'), 'cliente', { clientPhone: '3001234567' }));
});

test('anti-spam: segunda reserva inmediata falla', async () => {
  const db = as('cliente');
  await assertSucceeds(onlineBooking(db, 'cliente'));
  const b = writeBatch(db);
  b.set(doc(db, `businesses/${BIZ}/bookingLocks/cliente`), { lastBookingAt: serverTimestamp() });
  b.set(doc(db, `businesses/${BIZ}/appointments/ap-2`), {
    clientUid: 'cliente', status: 'pendiente', source: 'online',
    start: future(), end: futureEnd(), clientName: 'Luis', clientPhone: '+573001234567', total: 25000,
  });
  await assertFails(b.commit());
});

test('cliente no puede borrar ocupaciones ajenas en busySlots', async () => {
  await env.withSecurityRulesDisabled((ctx) => setDoc(doc(ctx.firestore(), `businesses/${BIZ}/busySlots/2026-12-24`), {
    date: '2026-12-24', slots: [{ staffId: 's1', start: 600, end: 630, apptId: 'a-otro' }],
  }));
  await assertFails(updateDoc(doc(as('cliente'), `businesses/${BIZ}/busySlots/2026-12-24`), { slots: [] }));
});

test('cliente solo puede cancelar su cita, no cambiarle el precio', async () => {
  await env.withSecurityRulesDisabled((ctx) => setDoc(doc(ctx.firestore(), `businesses/${BIZ}/appointments/mia`), {
    clientUid: 'cliente', status: 'confirmada', total: 30000,
  }));
  const ref = doc(as('cliente'), `businesses/${BIZ}/appointments/mia`);
  await assertFails(updateDoc(ref, { total: 0 }));
  await assertSucceeds(updateDoc(ref, { status: 'cancelada', cancelledBy: 'client' }));
});

test('auto-registro de negocio: negocio + miembro + slug en un batch', async () => {
  const db = as('nuevo');
  const b = writeBatch(db);
  b.set(doc(db, 'businesses/biz-n'), { name: 'Spa', slug: 'spa-luna', ownerUid: 'nuevo', status: 'trial', createdAt: serverTimestamp() });
  b.set(doc(db, 'businesses/biz-n/members/nuevo'), { role: 'owner' });
  b.set(doc(db, 'slugs/spa-luna'), { bizId: 'biz-n' });
  await assertSucceeds(b.commit());
});

test('no se puede auto-registrar con estado activo ni robar un slug', async () => {
  const db = as('nuevo');
  const b = writeBatch(db);
  b.set(doc(db, 'businesses/biz-n'), { name: 'Spa', slug: 'spa-luna', ownerUid: 'nuevo', status: 'active' });
  b.set(doc(db, 'businesses/biz-n/members/nuevo'), { role: 'owner' });
  b.set(doc(db, 'slugs/spa-luna'), { bizId: 'biz-n' });
  await assertFails(b.commit());

  await env.withSecurityRulesDisabled((ctx) => setDoc(doc(ctx.firestore(), 'slugs/tomado'), { bizId: BIZ }));
  await assertFails(setDoc(doc(as('nuevo'), 'slugs/tomado'), { bizId: 'biz-n' }));
});

test('nadie se hace dueño de un negocio existente', async () => {
  await assertFails(setDoc(doc(as('intruder'), `businesses/${BIZ}/members/intruder`), { role: 'owner' }));
});

// ---------------------------------------------------------------- Panel: cobro y cancelación

async function seedConfirmed() {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, `businesses/${BIZ}/appointments/a1`), {
      status: 'confirmada', staffId: 's1', clientId: '573001112233', clientName: 'Ana', clientPhone: '+573001112233',
      start: future(), end: futureEnd(), total: 25000,
    });
    await setDoc(doc(db, `businesses/${BIZ}/busySlots/2026-12-23`), {
      date: '2026-12-23',
      slots: [{ staffId: 's1', start: 600, end: 630, apptId: 'a1' }, { staffId: 's2', start: 600, end: 660, apptId: 'a2' }],
    });
  });
}

function checkout(db) {
  const b = writeBatch(db);
  b.update(doc(db, `businesses/${BIZ}/appointments/a1`), {
    status: 'completada', total: 30000, payment: { method: 'nequi', amount: 30000 }, completedAt: serverTimestamp(),
  });
  b.set(doc(db, `businesses/${BIZ}/dailySummaries/2026-12-23`), {
    income: increment(30000), appointments: increment(1), extras: increment(5000),
    byMethod: { nequi: increment(30000) }, byStaff: { s1: increment(30000) }, byService: { corte: increment(25000) },
  }, { merge: true });
  b.set(doc(db, `businesses/${BIZ}/clients/573001112233`), {
    name: 'Ana', phone: '+573001112233', visitCount: increment(1), totalSpent: increment(30000), rebookReminderSent: false,
  }, { merge: true });
  return b.commit();
}

test('empleado cobra una cita: cita + caja del día + cliente en un batch', async () => {
  await seedConfirmed();
  await assertSucceeds(checkout(as('staff1')));
  let income;
  await env.withSecurityRulesDisabled(async (ctx) => {
    income = (await getDoc(doc(ctx.firestore(), `businesses/${BIZ}/dailySummaries/2026-12-23`))).data().income;
  });
  if (income !== 30000) throw new Error(`la caja no sumó (${income})`);
});

test('nadie de afuera puede cobrar ni tocar la caja', async () => {
  await seedConfirmed();
  await assertFails(checkout(as('intruder')));
  await assertFails(checkout(as('cliente')));
});

test('la caja del día no acepta ingresos que no sean números', async () => {
  await assertFails(setDoc(doc(as('staff1'), `businesses/${BIZ}/dailySummaries/2026-12-23`), { income: 'mucho', appointments: 1 }));
});

test('empleado cancela y libera su rango en busySlots', async () => {
  await seedConfirmed();
  const db = as('staff1');
  const b = writeBatch(db);
  b.update(doc(db, `businesses/${BIZ}/appointments/a1`), { status: 'cancelada', cancelledAt: serverTimestamp() });
  b.update(doc(db, `businesses/${BIZ}/busySlots/2026-12-23`), {
    slots: arrayRemove({ staffId: 's1', start: 600, end: 630, apptId: 'a1' }),
  });
  await assertSucceeds(b.commit());
});

test('un cliente no puede liberar rangos de busySlots', async () => {
  await seedConfirmed();
  await assertFails(updateDoc(doc(as('cliente'), `businesses/${BIZ}/busySlots/2026-12-23`), {
    slots: arrayRemove({ staffId: 's2', start: 600, end: 660, apptId: 'a2' }),
  }));
});

// ---------------------------------------------------------------- Imágenes (Cloudinary)
const CLOUDINARY = 'https://res.cloudinary.com/yfyo77ma/image/upload';

test('el dueño guarda fotos de Cloudinary o de la galería base', async () => {
  const db = as('owner');
  await assertSucceeds(setDoc(doc(db, `businesses/${BIZ}/services/corte`), { name: 'Corte', photo: `${CLOUDINARY}/v17/agendalo/uploads/${BIZ}/services/abc.jpg` }));
  await assertSucceeds(setDoc(doc(db, `businesses/${BIZ}/services/barba`), { name: 'Barba', photo: 'agendalo/base/svc-barba' }));
  await assertSucceeds(setDoc(doc(db, `businesses/${BIZ}/staff/s9`), { name: 'Kevin', photo: null }));
  await assertSucceeds(updateDoc(doc(db, `businesses/${BIZ}`), { logo: `${CLOUDINARY}/v17/agendalo/uploads/${BIZ}/logo/x.png` }));
});

test('no se aceptan imágenes de otros dominios ni de otro cloud', async () => {
  const db = as('owner');
  await assertFails(setDoc(doc(db, `businesses/${BIZ}/services/corte`), { name: 'Corte', photo: 'https://malo.com/x.jpg' }));
  await assertFails(setDoc(doc(db, `businesses/${BIZ}/staff/s9`), { name: 'Kevin', photo: 'https://res.cloudinary.com/otro/image/upload/x.jpg' }));
  await assertFails(updateDoc(doc(db, `businesses/${BIZ}`), { logo: 'javascript:alert(1)' }));
});

const setStatus = (status) => env.withSecurityRulesDisabled((ctx) =>
  updateDoc(doc(ctx.firestore(), `businesses/${BIZ}`), { status }));

test('super-admin activa y suspende; nadie más', async () => {
  await env.withSecurityRulesDisabled((ctx) => setDoc(doc(ctx.firestore(), 'platformAdmins/admin'), {}));
  const ref = (uid) => doc(as(uid), `businesses/${BIZ}`);
  await assertSucceeds(updateDoc(ref('admin'), { status: 'suspended' }));
  await assertSucceeds(updateDoc(ref('admin'), { status: 'active' }));
  await assertFails(updateDoc(ref('admin'), { status: 'otro' }));
  await assertFails(updateDoc(ref('owner'), { status: 'suspended' }));
  await assertFails(setDoc(doc(as('owner'), 'platformAdmins/owner'), {}));
});

test('negocio suspendido: el equipo no opera ni edita', async () => {
  await setStatus('suspended');
  await assertFails(getDoc(doc(as('staff1'), `businesses/${BIZ}/clients/c1`)));
  await assertFails(setDoc(doc(as('owner'), `businesses/${BIZ}/services/x`), { name: 'Corte', price: 20000 }));
  await assertFails(updateDoc(doc(as('owner'), `businesses/${BIZ}`), { name: 'Otra' }));
});

test('negocio suspendido: no recibe reservas en línea', async () => {
  await setStatus('suspended');
  await assertFails(onlineBooking(as('cliente'), 'cliente'));
});

const setBiz = (data) => env.withSecurityRulesDisabled((ctx) =>
  updateDoc(doc(ctx.firestore(), `businesses/${BIZ}`), data));
const daysAgo = (n) => Timestamp.fromMillis(Date.now() - n * 86400_000);
const readClient = () => getDoc(doc(as('staff1'), `businesses/${BIZ}/clients/c1`));

test('prueba de 15 días: vigente opera, vencida se bloquea, activado vuelve', async () => {
  await setBiz({ status: 'trial', createdAt: daysAgo(14) });
  await assertSucceeds(readClient());
  await setBiz({ createdAt: daysAgo(16) });
  await assertFails(readClient());
  await assertFails(onlineBooking(as('cliente'), 'cliente'));
  await setBiz({ status: 'active' });
  await assertSucceeds(readClient());
});

test('el dueño no puede alargarse la prueba', async () => {
  await setBiz({ status: 'trial', createdAt: daysAgo(10) });
  await assertFails(updateDoc(doc(as('owner'), `businesses/${BIZ}`), { createdAt: serverTimestamp() }));
});

test('registro: la fecha la pone el servidor', async () => {
  const register = (createdAt) => {
    const db = as('nuevo');
    return writeBatch(db)
      .set(doc(db, 'businesses/b9'), { name: 'Nueva', slug: 'nueva', ownerUid: 'nuevo', status: 'trial', createdAt })
      .set(doc(db, 'businesses/b9/members/nuevo'), { role: 'owner' })
      .set(doc(db, 'slugs/nueva'), { bizId: 'b9' })
      .commit();
  };
  await assertFails(register(Timestamp.fromMillis(Date.now() + 365 * 86400_000)));
  await assertSucceeds(register(serverTimestamp()));
});

const anon = (uid) => env.authenticatedContext(uid, { firebase: { sign_in_provider: 'anonymous' } }).firestore();

test('anónimo: reserva en un día que ya tiene ocupación', async () => {
  const taken = { staffId: 's1', start: 480, end: 510, apptId: 'previa' };
  await env.withSecurityRulesDisabled((ctx) =>
    setDoc(doc(ctx.firestore(), `businesses/${BIZ}/busySlots/2026-12-30`), { date: '2026-12-30', slots: [taken] }));
  const db = anon('visitante');
  const b = writeBatch(db);
  b.set(doc(db, `businesses/${BIZ}/bookingLocks/visitante`), { lastBookingAt: serverTimestamp() });
  b.set(doc(db, `businesses/${BIZ}/appointments/web-1`), {
    clientUid: 'visitante', status: 'pendiente', source: 'online', start: future(), end: futureEnd(),
    clientName: 'Luis', clientPhone: '+573001234567', total: 25000, addons: [], customExtras: [],
  });
  b.update(doc(db, `businesses/${BIZ}/busySlots/2026-12-30`), {
    slots: [taken, { staffId: 's1', start: 600, end: 630, apptId: 'web-1' }],
  });
  await assertSucceeds(b.commit());
});

test('anónimo: no registra negocios', async () => {
  const db = anon('visitante');
  const b = writeBatch(db);
  b.set(doc(db, 'businesses/b8'), { name: 'Spam', slug: 'spam', ownerUid: 'visitante', status: 'trial', createdAt: serverTimestamp() });
  b.set(doc(db, 'businesses/b8/members/visitante'), { role: 'owner' });
  b.set(doc(db, 'slugs/spam'), { bizId: 'b8' });
  await assertFails(b.commit());
});

const sub = (uid, over = {}) => ({
  uid, endpoint: 'https://fcm.googleapis.com/fcm/send/abc', p256dh: 'clave', auth: 'secreto',
  createdAt: serverTimestamp(), ...over,
});

test('push: cada cliente guarda solo su suscripción; el equipo la lee', async () => {
  const ref = (uid) => doc(as(uid), `businesses/${BIZ}/pushSubs/s1`);
  await assertFails(setDoc(ref('cliente'), sub('otro')));
  await assertSucceeds(setDoc(ref('cliente'), sub('cliente')));
  await assertSucceeds(getDoc(ref('cliente')));
  await assertSucceeds(getDoc(ref('staff1')));
  await assertFails(getDoc(ref('curioso')));
  await assertFails(getDoc(ref('intruder')));
});

test('push: el endpoint solo puede ser de un servicio push conocido', async () => {
  const ref = doc(as('cliente'), `businesses/${BIZ}/pushSubs/s2`);
  await assertFails(setDoc(ref, sub('cliente', { endpoint: 'https://atacante.example/x' })));
  await assertFails(setDoc(ref, sub('cliente', { endpoint: 'https://fcm.googleapis.com.atacante.example/x' })));
  await assertSucceeds(setDoc(ref, sub('cliente', { endpoint: 'https://web.push.apple.com/QWER' })));
});

test('perfil: cada quien guarda su nombre y celular', async () => {
  await assertSucceeds(setDoc(doc(as('cliente'), 'users/cliente'), { clientName: 'Ana', clientPhone: '+573001234567' }, { merge: true }));
  await assertFails(getDoc(doc(as('curioso'), 'users/cliente')));
});
