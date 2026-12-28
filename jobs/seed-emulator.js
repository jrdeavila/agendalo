// Siembra datos de prueba en los EMULADORES (nunca en producción).
// Uso: make seed   (o FIRESTORE_EMULATOR_HOST=localhost:8080 FIREBASE_AUTH_EMULATOR_HOST=localhost:9099 node seed-emulator.js)
//
// Genera un negocio con 60 días de historia (citas cobradas, inasistencias, resúmenes diarios),
// las citas de hoy, las de las próximas 2 semanas, ~40 clientes con su frecuencia y excepciones de horario.
// Es determinista (misma semilla → mismos datos) y borra el negocio demo antes de sembrar.
import { initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore, Timestamp } from 'firebase-admin/firestore';

if (!process.env.FIRESTORE_EMULATOR_HOST || !process.env.FIREBASE_AUTH_EMULATOR_HOST) {
  console.error('Abortado: define FIRESTORE_EMULATOR_HOST y FIREBASE_AUTH_EMULATOR_HOST (solo emuladores).');
  process.exit(1);
}

const PROJECT = process.env.GCLOUD_PROJECT ?? 'demo-citas';
const app = initializeApp({ projectId: PROJECT });
const auth = getAuth(app);
const db = getFirestore(app);

const BIZ = 'demo-barberia';
const SLUG = 'el-mono';
const HISTORY_DAYS = 60;
const FUTURE_DAYS = 14;

// ---------------------------------------------------------------- RNG determinista (mulberry32)
let seed = 20261220;
const rng = () => {
  seed |= 0;
  seed = (seed + 0x6d2b79f5) | 0;
  let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
};
const pickWeighted = (entries) => {
  const total = entries.reduce((t, [, w]) => t + w, 0);
  let r = rng() * total;
  for (const [v, w] of entries) if ((r -= w) < 0) return v;
  return entries[entries.length - 1][0];
};

// ---------------------------------------------------------------- Catálogo
const users = [
  { uid: 'demo-owner', email: 'dueno@demo.co', displayName: 'Andrés Maestre', role: 'owner', staffId: 's1' },
  { uid: 'demo-staff', email: 'barbero@demo.co', displayName: 'Kevin Ospino', role: 'staff', staffId: 's2' },
  { uid: 'demo-admin', email: 'admin@demo.co', displayName: 'Super Admin', role: null },
];

// Fotos base en Cloudinary (make cloudinary-setup): svc-corte.jpg → agendalo/base/svc-corte
const img = (f) => `agendalo/base/${f.replace(/\.[a-z]+$/, '')}`;
const services = [
  { id: 'corte', name: 'Corte clásico', price: 25000, duration: 30, rebookDays: 15, photo: img('svc-corte.jpg'), description: 'Tijera y máquina, lavado y peinado.' },
  { id: 'corte-barba', name: 'Corte + barba', price: 35000, duration: 45, rebookDays: 15, photo: img('svc-corte-barba.jpg'), description: 'El combo completo con toalla caliente.' },
  { id: 'barba', name: 'Arreglo de barba', price: 15000, duration: 20, rebookDays: 10, photo: img('svc-barba.jpg'), description: 'Perfilado con navaja y aceite.' },
  { id: 'cejas', name: 'Perfilado de cejas', price: 8000, duration: 15, rebookDays: 21, photo: img('svc-cejas.jpg'), description: 'Con cuchilla o hilo.' },
  { id: 'tinte', name: 'Tinte', price: 50000, duration: 60, rebookDays: 30, photo: img('svc-tinte.jpg'), description: 'Color completo o matizante.' },
  { id: 'manicure', name: 'Manicure', price: 22000, duration: 45, rebookDays: 15, photo: img('svc-manicure.jpg'), description: 'Limpieza, forma y esmaltado.' },
  { id: 'masaje', name: 'Masaje relajante', price: 70000, duration: 60, rebookDays: 30, photo: img('svc-masaje.jpg'), description: 'Espalda y cuello con aceites.' },
  { id: 'facial', name: 'Limpieza facial', price: 60000, duration: 60, rebookDays: 30, photo: img('svc-facial.jpg'), description: 'Limpieza profunda e hidratación.' },
];
const svc = Object.fromEntries(services.map((s) => [s.id, s]));

const addons = [
  { id: 'diseno', name: 'Diseño / líneas', price: 5000, extraMinutes: 10 },
  { id: 'mascarilla', name: 'Mascarilla negra', price: 8000, extraMinutes: 15 },
  { id: 'cera', name: 'Cera o pomada', price: 12000, extraMinutes: 0 },
];

const block = (s, e) => ({ start: s, end: e });
const days = (b, except = [], sunday = []) =>
  Object.fromEntries(['lun', 'mar', 'mie', 'jue', 'vie', 'sab', 'dom'].map((k) => [k, k === 'dom' ? sunday : except.includes(k) ? [] : b]));

const staff = [
  {
    id: 's1', name: 'Andrés Maestre', role: 'Barbero · dueño',
    serviceIds: ['corte', 'corte-barba', 'barba', 'cejas', 'tinte'],
    weeklySchedule: days([block('08:00', '12:00'), block('14:00', '19:00')], [], [block('09:00', '14:00')]),
    mix: [['corte', 30], ['corte-barba', 28], ['barba', 15], ['cejas', 6], ['tinte', 5]],
  },
  {
    id: 's2', name: 'Kevin Ospino', role: 'Barbero',
    serviceIds: ['corte', 'corte-barba', 'barba', 'tinte'],
    weeklySchedule: days([block('09:00', '13:00'), block('15:00', '20:00')], [], [block('09:00', '13:00')]),
    mix: [['corte', 35], ['corte-barba', 25], ['barba', 18], ['tinte', 4]],
  },
  {
    id: 's3', name: 'Valentina Araújo', role: 'Esteticista',
    serviceIds: ['cejas', 'manicure', 'masaje', 'facial', 'tinte'],
    weeklySchedule: days([block('09:00', '17:00')], ['lun']),
    mix: [['manicure', 30], ['cejas', 20], ['facial', 18], ['masaje', 18], ['tinte', 6]],
  },
];

const firstNames = ['Carlos', 'Luis', 'Jorge', 'Iván', 'Diomedes', 'Rafael', 'Alejo', 'Poncho', 'Silvestre', 'Beto', 'Martín', 'Hernán',
  'Rosa', 'Patricia', 'Daniela', 'Mónica', 'Juliana', 'Karen', 'Andrea', 'Yuranis', 'Mabel', 'Sergio', 'Felipe', 'Camilo',
  'Elder', 'Jaime', 'Óscar', 'Wilfran', 'Nelson', 'Fabián', 'Leidy', 'Marcela', 'Tatiana', 'Gustavo', 'Emiro', 'Álvaro',
  'Kelly', 'Nayith', 'Yesid', 'Ricardo'];
const lastNames = ['Mendoza', 'Daza', 'Oñate', 'Villazón', 'Zuleta', 'Romero', 'Maestre', 'Gutiérrez', 'Araújo', 'Castro',
  'Molina', 'Pumarejo', 'Quintero', 'Baute', 'Fragozo', 'Montero', 'Ovalle', 'Mindiola', 'Arzuaga', 'Durán'];
const womenIdx = new Set([12, 13, 14, 15, 16, 17, 18, 19, 20, 30, 31, 32, 36, 37]);
const clients = firstNames.map((f, i) => ({
  id: `5730${String(10000000 + ((i * 7919 + 13) % 89999999)).padStart(8, '0')}`,
  name: `${f} ${lastNames[(i * 7) % lastNames.length]}`,
  women: womenIdx.has(i),
}));
const notes = {
  0: { notes: 'Le gusta el degradado bajo, máquina #1.', preferences: 'Degradado bajo · sin gel' },
  3: { notes: 'Siempre llega 10 minutos antes.', preferences: 'Barba en punta' },
  13: { notes: 'Piel sensible: usar productos sin fragancia.', preferences: 'Esmalte nude' },
};

// ---------------------------------------------------------------- Fechas (Colombia UTC-5, sin horario de verano)
const nowCot = new Date(Date.now() - 5 * 3600_000);
const [Y, M, D] = [nowCot.getUTCFullYear(), nowCot.getUTCMonth(), nowCot.getUTCDate()];
const nowMinute = nowCot.getUTCHours() * 60 + nowCot.getUTCMinutes();
const keyOf = (off) => new Date(Date.UTC(Y, M, D + off)).toISOString().slice(0, 10);
const weekdayOf = (off) => ['dom', 'lun', 'mar', 'mie', 'jue', 'vie', 'sab'][new Date(Date.UTC(Y, M, D + off)).getUTCDay()];
const at = (off, minute) => new Date(Date.UTC(Y, M, D + off, 5) + minute * 60_000);
const toMin = (hhmm) => Number(hhmm.slice(0, 2)) * 60 + Number(hhmm.slice(3));

const exceptions = [
  { id: 'navidad', date: '2026-12-25', staffId: null, closed: true, blocks: [], label: 'Navidad' },
  { id: 'nochebuena', date: '2026-12-24', staffId: null, closed: false, blocks: [block('08:00', '14:00')], label: 'Nochebuena' },
  { id: 'ano-nuevo', date: '2027-01-01', staffId: null, closed: true, blocks: [], label: 'Año Nuevo' },
  { id: 'permiso-kevin', date: keyOf(5), staffId: 's2', closed: true, blocks: [], label: 'Cita médica' },
];
const blocksFor = (st, off) => {
  const k = keyOf(off);
  const ex = exceptions.find((e) => e.date === k && e.staffId === st.id) ?? exceptions.find((e) => e.date === k && e.staffId == null);
  const list = ex ? (ex.closed ? [] : ex.blocks) : st.weeklySchedule[weekdayOf(off)];
  return list.map((b) => [toMin(b.start), toMin(b.end)]);
};

// ---------------------------------------------------------------- Escritura en lotes (máx. 500 operaciones)
class Writer {
  constructor() { this.batch = db.batch(); this.n = 0; this.total = 0; this.pending = []; }
  set(ref, data) {
    this.batch.set(ref, data);
    if (++this.n >= 450) this.flush();
  }
  flush() {
    if (this.n === 0) return;
    this.pending.push(this.batch.commit());
    this.total += this.n;
    this.batch = db.batch();
    this.n = 0;
  }
  async done() { this.flush(); await Promise.all(this.pending); return this.total; }
}

// La app solo ingresa con Google: cada usuario queda vinculado a ese proveedor para
// que aparezca en la ventana de ingreso del emulador de Auth.
async function upsertUser(u) {
  const props = { email: u.email, displayName: u.displayName, emailVerified: true };
  try {
    await auth.updateUser(u.uid, props);
  } catch {
    await auth.createUser({ uid: u.uid, ...props });
  }
  await auth.updateUser(u.uid, {
    providerToLink: { providerId: 'google.com', uid: u.uid, email: u.email, displayName: u.displayName },
  });
}

// Clientes que dejaron de venir hace N días (para que haya a quién recordarle volver).
const lapsedDays = Object.fromEntries([[2, 18], [5, 24], [9, 16], [11, 30], [16, 22], [21, 20], [24, 35], [27, 17], [33, 26], [38, 19]]);

// Clientes frecuentes aparecen más (sesgo hacia los primeros); Valentina atiende sobre todo mujeres.
const pickClient = (st, off) => {
  const ok = (i) => !(lapsedDays[i] && off > -lapsedDays[i]);
  for (let tries = 0; tries < 10; tries++) {
    const i = Math.floor(Math.pow(rng(), 1.7) * clients.length);
    if (ok(i) && ((st.id === 's3') === clients[i].women || rng() < 0.15)) return clients[i];
  }
  let i = Math.floor(rng() * clients.length);
  while (!ok(i)) i = (i + 1) % clients.length;
  return clients[i];
};
const method = () => pickWeighted([['efectivo', 45], ['nequi', 30], ['daviplata', 15], ['transferencia', 5], ['tarjeta', 5]]);

async function main() {
  for (const u of users) await upsertUser(u);
  const biz = db.doc(`businesses/${BIZ}`);
  await db.recursiveDelete(biz);

  const w = new Writer();
  w.set(db.doc('platform/config'), {
    categories: {
      barberia: { label: 'Barbería', rebookDays: 15 },
      peluqueria: { label: 'Peluquería', rebookDays: 30 },
      spa: { label: 'Spa', rebookDays: 30 },
      unas: { label: 'Uñas', rebookDays: 21 },
      estetica: { label: 'Estética', rebookDays: 30 },
      otro: { label: 'Otro', rebookDays: 30 },
    },
    rebookOptions: [7, 15, 21, 30],
  });
  w.set(db.doc('platformAdmins/demo-admin'), { email: 'admin@demo.co' });
  w.set(biz, {
    name: 'Barbería El Mono', slug: SLUG, category: 'barberia', status: 'active', ownerUid: 'demo-owner',
    whatsapp: '+573001234567', address: 'Cra 9 #16-25, Centro, Valledupar', timezone: 'America/Bogota',
    rebookOptions: [7, 15, 21, 30], createdAt: Timestamp.fromDate(at(-HISTORY_DAYS - 10, 9 * 60)),
  });
  w.set(db.doc(`slugs/${SLUG}`), { bizId: BIZ });
  for (const u of users.filter((x) => x.role)) {
    w.set(biz.collection('members').doc(u.uid), { role: u.role, staffId: u.staffId, name: u.displayName, email: u.email });
    w.set(db.doc(`users/${u.uid}`), { name: u.displayName, email: u.email, defaultBizId: BIZ, bizIds: [BIZ] });
  }
  w.set(db.doc('users/demo-admin'), { name: 'Super Admin', email: 'admin@demo.co', bizIds: [] });

  for (const { mix, ...st } of staff) w.set(biz.collection('staff').doc(st.id), { ...st, active: true });
  for (const s of services) w.set(biz.collection('services').doc(s.id), { ...s, active: true });
  for (const { id, ...a } of addons) w.set(biz.collection('addons').doc(id), { ...a, active: true });
  for (const { id, ...e } of exceptions) w.set(biz.collection('scheduleExceptions').doc(id), e);

  // Agregados por cliente (se escriben al final).
  const agg = Object.fromEntries(clients.map((c) => [c.id, { visits: 0, spent: 0, noShows: 0, last: null, lastSvc: null, first: null }]));
  let count = 0;

  for (let off = -HISTORY_DAYS; off <= FUTURE_DAYS; off++) {
    const dk = keyOf(off);
    const summary = { income: 0, appointments: 0, noShows: 0, extras: 0, byMethod: {}, byStaff: {}, byService: {} };
    const busy = [];
    let n = 0;
    // Más movimiento los viernes y sábados.
    const busyness = { vie: 0.82, sab: 0.9 }[weekdayOf(off)] ?? 0.62;

    for (const st of staff) {
      for (const [bs, be] of blocksFor(st, off)) {
        let t = bs;
        while (t < be) {
          if (rng() > busyness) { t += 15 * (1 + Math.floor(rng() * 3)); continue; }
          const ids = [pickWeighted(st.mix)];
          if (ids[0] === 'corte' && rng() < 0.1) ids.push('cejas');
          const addon = st.id !== 's3' && rng() < 0.16 ? addons[Math.floor(rng() * addons.length)] : null;
          const custom = rng() < 0.05 ? [{ desc: 'Producto para el cabello', price: 18000 }] : [];
          const minutes = ids.reduce((s, id) => s + svc[id].duration, 0) + (addon?.extraMinutes ?? 0);
          if (t + minutes > be) break;
          const start = at(off, t);
          const end = at(off, t + minutes);
          const c = pickClient(st, off);
          const extrasTotal = (addon?.price ?? 0) + custom.reduce((s, e) => s + e.price, 0);
          const total = ids.reduce((s, id) => s + svc[id].price, 0) + extrasTotal;
          const past = off < 0 || (off === 0 && t + minutes <= nowMinute);
          let status;
          if (past) status = pickWeighted([['completada', 90], ['no_asistio', 6], ['cancelada', 4]]);
          else status = off === 0 && t < nowMinute ? 'confirmada' : pickWeighted([['confirmada', 70], ['pendiente', 22], ['cancelada', 8]]);
          const online = rng() < (status === 'pendiente' ? 0.9 : 0.25);
          const id = `${dk}-${st.id}-${String(++n).padStart(2, '0')}`;
          const doc = {
            clientId: c.id, clientName: c.name, clientPhone: `+${c.id}`,
            staffId: st.id, staffName: st.name,
            serviceIds: ids, serviceNames: ids.map((x) => svc[x].name),
            addons: addon ? [{ id: addon.id, name: addon.name, price: addon.price, extraMinutes: addon.extraMinutes }] : [],
            customExtras: custom, total,
            start: Timestamp.fromDate(start), end: Timestamp.fromDate(end),
            status, source: online ? 'online' : 'panel', notes: '',
            reminder24hSent: off >= 0 && off <= 1 && online && status !== 'pendiente',
            reminder2hSent: off === 0 && online && t - nowMinute < 120 && status !== 'pendiente',
            createdAt: Timestamp.fromDate(at(Math.min(off, 0) - 2, 10 * 60)),
          };
          if (status === 'completada') {
            const m = method();
            doc.payment = { method: m, amount: total };
            doc.completedAt = Timestamp.fromDate(end);
            summary.income += total;
            summary.appointments += 1;
            summary.extras += extrasTotal;
            summary.byMethod[m] = (summary.byMethod[m] ?? 0) + total;
            summary.byStaff[st.id] = (summary.byStaff[st.id] ?? 0) + total;
            for (const x of ids) summary.byService[x] = (summary.byService[x] ?? 0) + svc[x].price;
            const a = agg[c.id];
            a.visits += 1;
            a.spent += total;
            if (!a.last || start > a.last) { a.last = start; a.lastSvc = ids[0]; }
            if (!a.first || start < a.first) a.first = start;
          } else if (status === 'no_asistio') {
            summary.noShows += 1;
            agg[c.id].noShows += 1;
          }
          if (off >= 0 && status !== 'cancelada') busy.push({ staffId: st.id, start: t, end: t + minutes, apptId: id });
          w.set(biz.collection('appointments').doc(id), doc);
          count++;
          t += minutes + (rng() < 0.5 ? 0 : 15);
        }
      }
    }
    if (off <= 0 && (summary.appointments > 0 || summary.noShows > 0)) w.set(biz.collection('dailySummaries').doc(dk), summary);
    if (off >= 0 && busy.length) w.set(biz.collection('busySlots').doc(dk), { date: dk, slots: busy });
  }

  // Clientes con sus agregados; algunos con WhatsApp pendiente, otros ya recordados.
  let due = 0;
  clients.forEach((c, i) => {
    const a = agg[c.id];
    const preferred = i % 9 === 4 ? 21 : null;
    const days = preferred ?? (a.lastSvc ? svc[a.lastSvc].rebookDays : 15);
    const next = a.last ? new Date(a.last.getTime() + days * 86400_000) : null;
    const isDue = Boolean(next && next <= new Date());
    const reminded = isDue && i % 5 === 0;
    if (isDue && !reminded) due++;
    w.set(biz.collection('clients').doc(c.id), {
      name: c.name, phone: `+${c.id}`, visitCount: a.visits, totalSpent: a.spent, noShows: a.noShows,
      lastVisitAt: a.last ? Timestamp.fromDate(a.last) : null,
      lastServiceId: a.lastSvc, lastServiceName: a.lastSvc ? svc[a.lastSvc].name : null,
      nextSuggestedAt: next ? Timestamp.fromDate(next) : null,
      rebookReminderSent: reminded,
      ...(isDue && !reminded && i % 4 === 1 ? { rebookChannel: 'whatsapp_pending' } : {}),
      ...(preferred ? { preferredRebookDays: preferred } : {}),
      notes: notes[i]?.notes ?? '', preferences: notes[i]?.preferences ?? '',
      createdAt: Timestamp.fromDate(a.first ?? at(-3, 10 * 60)),
    });
  });

  const writes = await w.done();
  console.log(`Sembrado en ${PROJECT}: ${count} citas (${HISTORY_DAYS} días atrás → ${FUTURE_DAYS} adelante), ` +
    `${clients.length} clientes (${due} por recordar), ${writes} escrituras. Hoy: ${keyOf(0)}.`);
  console.log('Usuarios (elegirlos en la ventana de Google del emulador):');
  for (const u of users) console.log(`  ${u.email.padEnd(18)} ${u.role ?? 'super-admin'}`);
}

await main();
