import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  classifyReminder, isRebookWindow, rebookMessage, reminderMessage, formatDayLabel,
} from '../lib/logic.js';

const H = 3600_000;
// 2026-12-21 10:00 en Bogotá (UTC-5) = 15:00 UTC
const now = new Date('2026-12-21T15:00:00Z');

test('cita a 20h: manda el de 24h', () => {
  const r = classifyReminder({ start: new Date(now.getTime() + 20 * H) }, now);
  assert.equal(r.send, '24h');
  assert.deepEqual(r.markFields, { reminder24hSent: true });
});

test('cita a 30h: todavía nada', () => {
  assert.equal(classifyReminder({ start: new Date(now.getTime() + 30 * H) }, now).send, null);
});

test('cita a 1.5h sin ningún aviso: solo el de 2h y marca ambos', () => {
  const r = classifyReminder({ start: new Date(now.getTime() + 1.5 * H) }, now);
  assert.equal(r.send, '2h');
  assert.deepEqual(r.markFields, { reminder24hSent: true, reminder2hSent: true });
});

test('cita a 1.5h con el de 2h ya enviado: nada', () => {
  const r = classifyReminder(
    { start: new Date(now.getTime() + 1.5 * H), reminder24hSent: true, reminder2hSent: true }, now);
  assert.equal(r.send, null);
});

test('cita a 10h con el de 24h ya enviado: espera al de 2h', () => {
  const r = classifyReminder({ start: new Date(now.getTime() + 10 * H), reminder24hSent: true }, now);
  assert.equal(r.send, null);
  assert.deepEqual(r.markFields, {});
});

test('cita pasada: no notifica pero marca', () => {
  const r = classifyReminder({ start: new Date(now.getTime() - H) }, now);
  assert.equal(r.send, null);
  assert.equal(r.markFields.reminder2hSent, true);
});

test('ventana de sugerencias en hora de Colombia', () => {
  assert.equal(isRebookWindow(new Date('2026-12-21T14:05:00Z')), true);  // 9:05 COT
  assert.equal(isRebookWindow(new Date('2026-12-21T16:59:00Z')), true);  // 11:59 COT
  assert.equal(isRebookWindow(new Date('2026-12-21T17:00:00Z')), false); // 12:00 COT
  assert.equal(isRebookWindow(new Date('2026-12-21T09:00:00Z')), false); // 4:00 COT
});

test('etiquetas hoy/mañana según Bogotá, no UTC', () => {
  // 23:30 COT del 21 = 04:30 UTC del 22: sigue siendo "hoy" en Colombia
  const late = new Date('2026-12-22T04:30:00Z');
  assert.equal(formatDayLabel(late, now), 'hoy');
  assert.equal(formatDayLabel(new Date(now.getTime() + 24 * H), now), 'mañana');
});

test('mensaje de recordatorio', () => {
  const m = reminderMessage('24h', {
    businessName: 'Barbería El Mono', serviceName: 'Corte clásico',
    start: new Date(now.getTime() + 24 * H), now, slug: 'el-mono',
  });
  assert.match(m.body, /Corte clásico en Barbería El Mono, mañana a las 10:00/);
  assert.doesNotMatch(m.body, /\.\.$/);
  assert.equal(m.link, '/n/el-mono/mis-citas');
  assert.match(m.title, /^Barbería El Mono · /);
});

test('mensaje de sugerencia lleva a reservar en ese negocio', () => {
  const m = rebookMessage({
    businessName: 'Spa Luna', clientName: 'María José Pérez', serviceName: 'Manicure', slug: 'spa-luna', serviceId: 'svc 1',
  });
  assert.equal(m.title, 'Spa Luna · María, ¿agendamos tu próxima cita? ✂️');
  assert.equal(m.link, '/n/spa-luna/reservar');
});
