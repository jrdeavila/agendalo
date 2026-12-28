import { initializeApp, cert, applicationDefault } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';

// En GitHub Actions la service account llega como JSON en FIREBASE_SERVICE_ACCOUNT.
// Contra el emulador basta con FIRESTORE_EMULATOR_HOST + GCLOUD_PROJECT.
export function initFirebase() {
  const raw = process.env.FIREBASE_SERVICE_ACCOUNT;
  const app = raw
    ? initializeApp({ credential: cert(JSON.parse(raw)) })
    : initializeApp({ credential: applicationDefault(), projectId: process.env.GCLOUD_PROJECT });
  return { db: getFirestore(app) };
}
