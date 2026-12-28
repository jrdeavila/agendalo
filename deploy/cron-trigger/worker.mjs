// Dispara el cron de recordatorios: el `schedule` de GitHub Actions se retrasa o no corre.
// El envío sigue ocurriendo en .github/workflows/cron.yml; este Worker solo lo lanza.
export default {
  async scheduled(_event, env) {
    if (!env.GITHUB_TOKEN) throw new Error('Falta el secreto GITHUB_TOKEN');
    const res = await fetch(`https://api.github.com/repos/${env.GITHUB_REPO}/actions/workflows/cron.yml/dispatches`, {
      method: 'POST',
      headers: {
        authorization: `Bearer ${env.GITHUB_TOKEN}`,
        accept: 'application/vnd.github+json',
        'user-agent': 'agendalo-cron',
        'x-github-api-version': '2022-11-28',
      },
      body: JSON.stringify({ ref: 'main' }),
    });
    // Lanzar el error deja la ejecución como fallida en el panel de Cloudflare.
    if (!res.ok) throw new Error(`GitHub respondió ${res.status}: ${await res.text()}`);
  },
};
