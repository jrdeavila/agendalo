// Sugerencias de "vuelve a agendar": clientes cuyo nextSuggestedAt ya llegó.
// nextSuggestedAt lo calcula la app al completar una cita
// (periodo elegido por el cliente > servicio > negocio > categoría de la plataforma).
import { Timestamp } from 'firebase-admin/firestore';
import { notificationIcon, rebookMessage } from './lib/logic.js';
import { sendToClient, DRY_RUN } from './lib/push.js';

export async function runRebookSuggestions(fb, now = new Date(), options = {}) {
  const { db } = fb;
  const snap = await db.collectionGroup('clients')
    .where('rebookReminderSent', '==', false)
    .where('nextSuggestedAt', '<=', Timestamp.fromDate(now))
    .limit(400)
    .get();

  const bizCache = new Map();
  let sent = 0;
  for (const doc of snap.docs) {
    const c = doc.data();
    const bizRef = doc.ref.parent.parent;
    if (!bizCache.has(bizRef.id)) bizCache.set(bizRef.id, (await bizRef.get()).data() ?? {});
    const biz = bizCache.get(bizRef.id);

    const msg = rebookMessage({
      businessName: biz.name ?? 'tu establecimiento',
      clientName: c.name,
      serviceName: c.lastServiceName,
      slug: biz.slug,
    });
    const delivered = await sendToClient(bizRef, await lastClientUid(bizRef, doc.id),
      { ...msg, icon: notificationIcon(biz.logo) }, { ttl: 43200, ...options });
    sent += delivered;

    // Si no hubo push, el cliente aparece en el panel "Clientes para recordar hoy"
    // para que el negocio le escriba por WhatsApp (wa.me, sin costo).
    if (!DRY_RUN) {
      await doc.ref.update({
        rebookReminderSent: true,
        rebookChannel: delivered > 0 ? 'push' : 'whatsapp_pending',
        rebookNotifiedAt: Timestamp.fromDate(now),
      });
    }
  }
  console.log(`rebook: ${snap.size} clientes, ${sent} push enviados`);
  return { candidates: snap.size, sent };
}

/** Sesión con la que el cliente reservó su última cita ya atendida (verificada por el negocio). */
async function lastClientUid(bizRef, clientId) {
  const snap = await bizRef.collection('appointments').where('clientId', '==', clientId).get();
  const attended = snap.docs.map((d) => d.data())
    .filter((a) => a.status === 'completada' && a.clientUid)
    .sort((a, b) => b.start.toMillis() - a.start.toMillis());
  return attended[0]?.clientUid ?? null;
}
