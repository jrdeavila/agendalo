// Lógica pura de recordatorios: sin dependencias de Firebase para poder testearla.

export const TZ = 'America/Bogota';
const HOUR = 60 * 60 * 1000;
const DAY = 24 * HOUR;

/**
 * Decide qué recordatorio enviar para una cita confirmada.
 * Si la cita ya está a ≤2h, solo se manda el de 2h (y se marca también el de 24h),
 * para no enviar dos push seguidos a quien reservó con poca antelación.
 * @returns {{send: '24h'|'2h'|null, markFields: object}}
 */
export function classifyReminder(appt, now) {
  const start = appt.start.getTime();
  const diff = start - now.getTime();
  if (diff <= 0) {
    // Ya pasó: no notificar, solo marcar para que no vuelva a salir en la consulta.
    return { send: null, markFields: { reminder24hSent: true, reminder2hSent: true } };
  }
  if (diff <= 2 * HOUR && !appt.reminder2hSent) {
    return { send: '2h', markFields: { reminder24hSent: true, reminder2hSent: true } };
  }
  if (diff <= DAY && !appt.reminder24hSent) {
    return { send: '24h', markFields: { reminder24hSent: true } };
  }
  return { send: null, markFields: {} };
}

/** La sugerencia de volver se envía entre las 9:00 y las 11:59 hora de Colombia.
 * La ventana es amplia porque el cron de GitHub Actions puede retrasarse; el flag
 * `rebookReminderSent` evita duplicados. */
export function isRebookWindow(now) {
  const hour = Number(
    new Intl.DateTimeFormat('en-US', { timeZone: TZ, hour: 'numeric', hourCycle: 'h23' }).format(now),
  );
  return hour >= 9 && hour < 12;
}

export function formatTime(date) {
  return new Intl.DateTimeFormat('es-CO', {
    timeZone: TZ, hour: 'numeric', minute: '2-digit', hour12: true,
  }).format(date);
}

export function formatDayLabel(date, now) {
  const fmt = (d) => new Intl.DateTimeFormat('en-CA', { timeZone: TZ }).format(d); // yyyy-MM-dd
  if (fmt(date) === fmt(now)) return 'hoy';
  if (fmt(date) === fmt(new Date(now.getTime() + DAY))) return 'mañana';
  return new Intl.DateTimeFormat('es-CO', { timeZone: TZ, weekday: 'long', day: 'numeric', month: 'long' })
    .format(date);
}

// El nombre del negocio va en el título: quien reserva en dos sitios los distingue de un vistazo.
export function reminderMessage(kind, { businessName, serviceName, start, now, slug, apptId }) {
  const when = `${formatDayLabel(start, now)} a las ${formatTime(start)}`;
  const title = `${businessName} · ${kind === '2h' ? 'tu cita es en un rato ⏰' : 'recordatorio de tu cita 📅'}`;
  // La hora en es-CO ya termina en punto ("p. m.").
  const body = `${serviceName ?? 'Tu cita'} en ${businessName}, ${when}`.replace(/\.?$/, '.');
  return { title, body, link: `/n/${slug}/mis-citas`, tag: `cita-${apptId}` };
}

export function rebookMessage({ businessName, clientName, serviceName, slug }) {
  const first = (clientName ?? '').trim().split(/\s+/)[0];
  const title = `${businessName} · ${first ? first + ', ' : ''}¿agendamos tu próxima cita? ✂️`;
  const body = serviceName
    ? `Ya es momento de tu ${serviceName.toLowerCase()} en ${businessName}. Reserva en segundos.`
    : `Ya es momento de volver a ${businessName}. Reserva en segundos.`;
  return { title, body, link: `/n/${slug}/reservar`, tag: `volver-${slug}` };
}

/** Ícono del aviso: el logo del negocio si es de nuestro Cloudinary. */
export function notificationIcon(logo) {
  const cloud = 'https://res.cloudinary.com/yfyo77ma/image/upload/';
  return logo?.startsWith(cloud)
    ? `${cloud}c_pad,b_rgb:FAF6EE,w_192,h_192,f_png/${logo.slice(cloud.length)}`
    : '/icons/Icon-192.png';
}
