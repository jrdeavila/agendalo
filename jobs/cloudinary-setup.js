// Configura Cloudinary para Agéndalo (idempotente: se puede correr varias veces).
//   1. Preset sin firma `agendalo_unsigned` para las subidas desde la app.
//   2. Sube las fotos base (cloudinary-base/ → agendalo/base/<nombre>) sin duplicar.
//
// Lee CLOUDINARY_CLOUD_NAME, CLOUDINARY_API_KEY y CLOUDINARY_API_SECRET de ../.env (no se sube al repo).
// Uso: make cloudinary-setup        (o: node cloudinary-setup.js [carpeta-de-imagenes])
import { createHash } from 'node:crypto';
import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { basename, dirname, extname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const envFile = join(here, '..', '.env');
if (existsSync(envFile)) {
  for (const line of readFileSync(envFile, 'utf8').split('\n')) {
    const m = line.match(/^\s*([A-Z0-9_]+)\s*=\s*(.*?)\s*$/);
    if (m && !(m[1] in process.env)) process.env[m[1]] = m[2].replace(/^['"]|['"]$/g, '');
  }
}

const { CLOUDINARY_CLOUD_NAME: cloud, CLOUDINARY_API_KEY: key, CLOUDINARY_API_SECRET: secret } = process.env;
if (!cloud || !key || !secret) {
  console.error('Faltan CLOUDINARY_CLOUD_NAME, CLOUDINARY_API_KEY o CLOUDINARY_API_SECRET en .env');
  process.exit(1);
}

const PRESET = 'agendalo_unsigned';
const BASE_FOLDER = 'agendalo/base';
const imgDir = process.argv[2] ?? join(here, '..', 'cloudinary-base');
const api = `https://api.cloudinary.com/v1_1/${cloud}`;
const basic = 'Basic ' + Buffer.from(`${key}:${secret}`).toString('base64');

async function call(method, path, params) {
  const res = await fetch(api + path, {
    method,
    headers: { Authorization: basic, ...(params ? { 'Content-Type': 'application/x-www-form-urlencoded' } : {}) },
    body: params ? new URLSearchParams(params) : undefined,
  });
  const body = await res.json().catch(() => ({}));
  return { status: res.status, body };
}

// ---------------------------------------------------------------- 1. Preset sin firma
const preset = {
  unsigned: 'true',
  // La app manda `folder` = agendalo/uploads/<bizId>/<tipo>; el preset no fija carpeta para respetarla.
  allowed_formats: 'jpg,png,webp',
  transformation: 'c_limit,w_1600,h_1600', // se guarda ya reducida
  unique_filename: 'true',
  use_filename: 'false',
  overwrite: 'false',
  tags: 'agendalo,upload',
};
const existing = await call('GET', `/upload_presets/${PRESET}`);
const saved = existing.status === 200
  ? await call('PUT', `/upload_presets/${PRESET}`, preset)
  : await call('POST', '/upload_presets', { name: PRESET, ...preset });
if (saved.status >= 300) {
  console.error(`✖ No se pudo guardar el preset (${saved.status}): ${saved.body?.error?.message ?? ''}`);
  console.error(`  Créalo en la consola: Settings → Upload → Upload presets → Add: nombre ${PRESET}, Signing mode "Unsigned",`);
  console.error(`  formatos ${preset.allowed_formats}, transformación entrante ${preset.transformation}, sin carpeta fija.`);
  process.exitCode = 1;
} else {
  console.log(`✔ Preset ${PRESET} ${existing.status === 200 ? 'actualizado' : 'creado'} (sin firma)`);
}

// ---------------------------------------------------------------- 2. Fotos base
const sign = (params) => {
  const toSign = Object.keys(params).sort().map((k) => `${k}=${params[k]}`).join('&');
  return createHash('sha1').update(toSign + secret).digest('hex');
};

const files = readdirSync(imgDir).filter((f) => ['.jpg', '.jpeg', '.png', '.webp'].includes(extname(f).toLowerCase())).sort();
if (!files.length) console.warn(`(sin imágenes en ${imgDir})`);
let created = 0, already = 0, failed = 0;
for (const f of files) {
  const publicId = `${BASE_FOLDER}/${basename(f, extname(f))}`;
  const params = { public_id: publicId, overwrite: 'false', tags: 'agendalo,base', timestamp: String(Math.floor(Date.now() / 1000)) };
  const form = new FormData();
  for (const [k, v] of Object.entries(params)) form.append(k, v);
  form.append('api_key', key);
  form.append('signature', sign(params));
  form.append('file', new Blob([readFileSync(join(imgDir, f))]), f);
  const res = await fetch(`${api}/image/upload`, { method: 'POST', body: form });
  const body = await res.json().catch(() => ({}));
  if (!res.ok) {
    console.error(`✖ ${f}:`, body?.error?.message ?? res.status);
    process.exitCode = 1;
    failed++;
    continue;
  }
  if (body.existing) already++; else created++;
  console.log(`${body.existing ? '·' : '✔'} ${publicId}${body.existing ? ' (ya estaba)' : ''}  ${body.secure_url}`);
}
console.log(`Fotos: ${created} nuevas, ${already} ya existían, ${failed} con error.`);
