// Cloudflare Pages Function para /n/<slug>/…: cada negocio se instala como su propia app.
//   /n/<slug>/manifest.webmanifest → manifest con su nombre e ícono
//   el resto                       → el index.html de la app, con ese manifest y su nombre
const FIRESTORE = 'https://firestore.googleapis.com/v1/projects/agendalo-vdup/databases/(default)/documents';
const CLOUD = 'https://res.cloudinary.com/yfyo77ma/image/upload/';
const BG = '#FAF6EE';

export const validSlug = (s) => /^[a-z0-9-]{3,40}$/.test(s);

/** Ruta de Cloudinary del logo (igual que cloudinaryPath en la app); null si no es nuestra. */
export function cloudinaryPath(src) {
  if (!src) return null;
  if (src.startsWith('assets/img/')) return `agendalo/base/${src.split('/').pop().replace(/\.[a-z]+$/, '')}`;
  if (src.startsWith('http')) return src.startsWith(CLOUD) ? src.slice(CLOUD.length) : null;
  return src;
}

export function icons(logo) {
  const path = cloudinaryPath(logo);
  return [192, 512].flatMap((size) => {
    const sizes = `${size}x${size}`;
    const bg = `c_pad,b_rgb:${BG.slice(1)},w_${size},h_${size},f_png`;
    const inner = Math.round(size * 0.7); // zona segura de los íconos "maskable"
    return [
      { src: path ? `${CLOUD}${bg}/${path}` : `/icons/Icon-${size}.png`, sizes, type: 'image/png' },
      {
        src: path ? `${CLOUD}c_fit,w_${inner},h_${inner}/${bg}/${path}` : `/icons/Icon-maskable-${size}.png`,
        sizes, type: 'image/png', purpose: 'maskable',
      },
    ];
  });
}

export function manifest(slug, { name, logo }) {
  const scope = `/n/${slug}/`;
  return {
    id: scope,
    scope,
    start_url: `${scope}reservar`,
    name,
    short_name: name.length > 14 ? name.split(' ').slice(-2).join(' ') : name,
    description: `Reserva y consulta tus citas en ${name}.`,
    lang: 'es-CO',
    display: 'standalone',
    orientation: 'portrait-primary',
    background_color: BG,
    theme_color: '#C9A050',
    prefer_related_applications: false,
    icons: icons(logo),
  };
}

async function findBusiness(base, slug) {
  const get = async (path) => {
    const res = await fetch(`${base}/${path}`, { cf: { cacheTtl: 300, cacheEverything: true } });
    return res.ok ? (await res.json()).fields ?? null : null;
  };
  const bizId = (await get(`slugs/${slug}`))?.bizId?.stringValue;
  const biz = bizId && (await get(`businesses/${bizId}`));
  return biz ? { name: biz.name?.stringValue ?? slug, logo: biz.logo?.stringValue } : null;
}

export async function onRequest({ request, env, params }) {
  const slug = params.slug;
  const path = [params.path ?? []].flat().join('/');
  const biz = validSlug(slug) ? await findBusiness(env.FIRESTORE_BASE ?? FIRESTORE, slug).catch(() => null) : null;

  if (path === 'manifest.webmanifest') {
    if (!biz) return new Response('No encontrado', { status: 404 });
    return new Response(JSON.stringify(manifest(slug, biz)), {
      headers: { 'content-type': 'application/manifest+json; charset=utf-8', 'cache-control': 'public, max-age=300' },
    });
  }

  const page = await env.ASSETS.fetch(new URL('/', request.url));
  if (!biz) return page;

  const attr = (name, value) => ({ element: (e) => e.setAttribute(name, value) });
  const text = (value) => ({ element: (e) => e.setInnerContent(value) });
  return new HTMLRewriter()
    .on('link[rel="manifest"]', attr('href', `/n/${slug}/manifest.webmanifest`))
    .on('link[rel="apple-touch-icon"]', attr('href', icons(biz.logo)[0].src))
    .on('meta[name="apple-mobile-web-app-title"]', attr('content', biz.name))
    .on('title', text(biz.name))
    .on('#splash .logo', text(biz.name))
    .on('#splash .eyebrow', text('Reserva en línea'))
    .transform(page);
}
