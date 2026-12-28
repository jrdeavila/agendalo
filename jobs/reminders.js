// Recordatorios de cita (24h y 2h antes). Lo ejecuta el cron cada 30 min.
import { Timestamp } from 'firebase-admin/firestore';
import { classifyReminder, notificationIcon, reminderMessage } from './lib/logic.js';
import { sendToClient, DRY_RUN } from './lib/push.js';

const DAY_MS = 24 * 60 * 60 * 1000;

export async function runReminders(fb, now = new Date(), options = {}) {
  const { db } = fb;
  const horizon = Timestamp.fromDate(new Date(now.getTime() + DAY_MS));

  // Dos consultas (una por flag) usando los índices compuestos de collectionGroup.
  const [q24, q2] = await Promise.all([
    db.collectionGroup('appointments')
      .where('status', '==', 'confirmada').where('reminder24hSent', '==', false)
      .where('start', '<=', horizon).get(),
    db.collectionGroup('appointments')
      .where('status', '==', 'confirmada').where('reminder2hSent', '==', false)
      .where('start', '<=', horizon).get(),
  ]);
  const docs = new Map([...q24.docs, ...q2.docs].map((d) => [d.ref.path, d]));

  const bizCache = new Map();
  let sent = 0;
  for (const doc of docs.values()) {
    const a = doc.data();
    const decision = classifyReminder(
      { start: a.start.toDate(), reminder24hSent: !!a.reminder24hSent, reminder2hSent: !!a.reminder2hSent },
      now,
    );
    const marks = { ...decision.markFields };
    if (decision.send) {
      const bizRef = doc.ref.parent.parent;
      if (!bizCache.has(bizRef.id)) bizCache.set(bizRef.id, (await bizRef.get()).data() ?? {});
      const biz = bizCache.get(bizRef.id);
      const msg = reminderMessage(decision.send, {
        businessName: biz.name ?? 'tu establecimiento',
        serviceName: a.serviceNames?.[0],
        start: a.start.toDate(),
        now,
        slug: biz.slug,
        apptId: doc.id,
      });
      // Solo las reservas hechas en línea tienen clientUid; las del panel se avisan por WhatsApp.
      const delivered = await sendToClient(bizRef, a.clientUid, { ...msg, icon: notificationIcon(biz.logo) },
        // Urgencia alta: que no espere a que el celular salga del reposo.
        { ttl: decision.send === '2h' ? 7200 : 43200, urgency: 'high', ...options });
      sent += delivered;
      // El panel muestra esto para saber a quién escribirle por WhatsApp.
      marks[`reminder${decision.send}Push`] = delivered > 0 ? 'enviado' : 'sin_push';
    }
    if (!DRY_RUN && Object.keys(marks).length) await doc.ref.update(marks);
  }
  console.log(`reminders: ${docs.size} candidatas, ${sent} push enviados`);
  return { candidates: docs.size, sent };
}

async function linkedUidOf(bizRef, clientId) {
  if (!clientId) return null;
  const c = await bizRef.collection('clients').doc(clientId).get();
  return c.exists ? c.get('linkedUid') ?? null : null;
}
