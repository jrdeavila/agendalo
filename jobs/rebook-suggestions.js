// Sugerencias de "vuelve a agendar": clientes cuyo nextSuggestedAt ya llegó.
// nextSuggestedAt lo calcula la app al completar una cita
// (periodo elegido por el cliente > servicio > negocio > categoría de la plataforma).
import { Timestamp } from 'firebase-admin/firestore';
import { rebookMessage } from './lib/logic.js';
import { sendToUser, DRY_RUN } from './lib/firebase.js';

export async function runRebookSuggestions(fb, now = new Date()) {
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
      serviceId: c.lastServiceId,
      slug: biz.slug,
    });
    const delivered = await sendToUser(fb, c.linkedUid, msg);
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
