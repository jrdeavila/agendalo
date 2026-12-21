// Punto de entrada del cron. Uso: node run.js [reminders|rebook|all]
import { initFirebase } from './lib/firebase.js';
import { isRebookWindow } from './lib/logic.js';
import { runReminders } from './reminders.js';
import { runRebookSuggestions } from './rebook-suggestions.js';

const task = process.argv[2] ?? 'all';
const fb = initFirebase();
const now = new Date();

try {
  if (task === 'reminders' || task === 'all') await runReminders(fb, now);
  if (task === 'rebook' || (task === 'all' && isRebookWindow(now))) await runRebookSuggestions(fb, now);
} catch (err) {
  console.error(err);
  process.exitCode = 1;
}
