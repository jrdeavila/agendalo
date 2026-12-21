import { initializeApp, cert, applicationDefault } from 'firebase-admin/app';
import { getFirestore, FieldValue } from 'firebase-admin/firestore';
import { getMessaging } from 'firebase-admin/messaging';
import { DEAD_TOKEN_CODES } from './logic.js';

// En GitHub Actions la service account llega como JSON en FIREBASE_SERVICE_ACCOUNT.
// Contra el emulador basta con FIRESTORE_EMULATOR_HOST + GCLOUD_PROJECT.
export function initFirebase() {
  const raw = process.env.FIREBASE_SERVICE_ACCOUNT;
  const app = raw
    ? initializeApp({ credential: cert(JSON.parse(raw)) })
    : initializeApp({ credential: applicationDefault(), projectId: process.env.GCLOUD_PROJECT });
  return { db: getFirestore(app), messaging: getMessaging(app) };
}

export const DRY_RUN = process.env.DRY_RUN === '1';

/** Envía un push web a todos los tokens de un usuario y limpia los tokens muertos. */
export async function sendToUser({ db, messaging }, userId, { title, body, link }) {
  if (!userId) return 0;
  const userRef = db.doc(`users/${userId}`);
  const snap = await userRef.get();
  const tokens = snap.exists ? (snap.get('fcmTokens') ?? []) : [];
  if (tokens.length === 0) return 0;
  if (DRY_RUN) {
    console.log(`[dry-run] push → ${userId} (${tokens.length} tokens): ${title} | ${body}`);
    return tokens.length;
  }

  const res = await messaging.sendEachForMulticast({
    tokens,
    notification: { title, body },
    webpush: {
      fcmOptions: { link },
      notification: { icon: '/icons/Icon-192.png', badge: '/icons/badge-72.png' },
    },
    data: { link },
  });

  const dead = res.responses
    .map((r, i) => (!r.success && DEAD_TOKEN_CODES.has(r.error?.code) ? tokens[i] : null))
    .filter(Boolean);
  if (dead.length) await userRef.update({ fcmTokens: FieldValue.arrayRemove(...dead) });
  return res.successCount;
}
