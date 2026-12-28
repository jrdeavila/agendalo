// Envío Web Push (VAPID) a las suscripciones que un cliente hizo en un negocio.
import webpush from 'web-push';

export const DRY_RUN = process.env.DRY_RUN === '1';

function webPushSender(subscription, payload, options) {
  const { VAPID_PUBLIC_KEY, VAPID_PRIVATE_KEY, VAPID_SUBJECT } = process.env;
  if (!VAPID_PUBLIC_KEY || !VAPID_PRIVATE_KEY) throw new Error('Faltan VAPID_PUBLIC_KEY / VAPID_PRIVATE_KEY');
  return webpush.sendNotification(subscription, payload, {
    ...options,
    vapidDetails: {
      subject: VAPID_SUBJECT || 'https://agendalo-670.pages.dev',
      publicKey: VAPID_PUBLIC_KEY,
      privateKey: VAPID_PRIVATE_KEY,
    },
  });
}

/**
 * Devuelve a cuántos dispositivos se entregó. Borra las suscripciones que ya no existen.
 * @param {object} message {title, body, link, icon, tag}
 */
export async function sendToClient(bizRef, uid, message, { ttl = 3600, urgency = 'normal', send = webPushSender } = {}) {
  if (!uid) return 0;
  const subs = await bizRef.collection('pushSubs').where('uid', '==', uid).get();
  if (subs.empty) return 0;
  if (DRY_RUN) {
    console.log(`[dry-run] push → ${uid} (${subs.size}): ${message.title} | ${message.body}`);
    return subs.size;
  }
  let delivered = 0;
  for (const doc of subs.docs) {
    const { endpoint, p256dh, auth } = doc.data();
    try {
      await send({ endpoint, keys: { p256dh, auth } }, JSON.stringify(message), { TTL: ttl, urgency });
      delivered++;
    } catch (err) {
      if (err.statusCode === 404 || err.statusCode === 410) await doc.ref.delete();
      else console.error(`push falló (${err.statusCode ?? '?'}): ${err.message}`);
    }
  }
  return delivered;
}
