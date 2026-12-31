// Jeu de tests fonctionnels n°2 : authentification, administration, droits, prerequis, ressources,
// paiement, notifications, chatbot, recommandations, pages publiques et en-tetes de securite.
//
// Complete functional-scenarios.mjs (parcours instructeur/etudiant). Appels HTTP uniquement ;
// aucun mot de passe n'est saisi dans l'interface ni affiche.
//
// Usage :
//   node scripts/e2e/functional-scenarios-extra.mjs [--cleanup]
//   EDUPLATFORM_API_URL   defaut https://srv2324033.hstgr.cloud
//   EDUPLATFORM_ACCOUNTS  defaut secrets/test-accounts.txt
//   --cleanup             supprime les cours crees (les comptes jetables "extra-*" restent, suspendus)

import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { randomUUID } from 'node:crypto';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..', '..');
const baseUrl = (process.env.EDUPLATFORM_API_URL ?? 'https://srv2324033.hstgr.cloud').replace(/\/$/, '');
const accountsFile = process.env.EDUPLATFORM_ACCOUNTS ?? resolve(root, 'secrets', 'test-accounts.txt');
const cleanup = process.argv.includes('--cleanup');
const runId = Date.now();
const prefix = '[TEST]';

// ---------------------------------------------------------------- outils
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const report = [];
let currentSection = '';

function loadAccounts() {
  const accounts = {};
  for (const line of readFileSync(accountsFile, 'utf8').split(/\r?\n/)) {
    const p = line.split('|').map((x) => x.trim());
    if (p.length >= 5 && p[0].includes('@') && p[4] && !p[4].startsWith('(')) accounts[p[1].toLowerCase()] = { email: p[0], password: p[4] };
  }
  for (const role of ['admin', 'instructor', 'student']) if (!accounts[role]) throw new Error(`Compte ${role} introuvable.`);
  return accounts;
}

async function http(method, path, { token, body, form, headers = {}, raw, redirect } = {}) {
  for (let attempt = 0; attempt < 6; attempt++) {
    await sleep(350);
    const init = {
      method,
      redirect: redirect ?? 'follow',
      headers: { ...(token ? { Authorization: `Bearer ${token}` } : {}), ...(body !== undefined ? { 'Content-Type': 'application/json' } : {}), ...headers }
    };
    if (body !== undefined) init.body = JSON.stringify(body);
    if (form) init.body = form;
    const res = await fetch(path.startsWith('http') ? path : `${baseUrl}${path}`, init);
    if (res.status === 429 && attempt < 5) {
      const wait = Number(res.headers.get('retry-after')) || 20;
      console.log(`  (limite de debit atteinte, attente de ${wait}s)`);
      await sleep(wait * 1000);
      continue;
    }
    if (raw) return res;
    const text = await res.text();
    let json = null;
    try { json = text ? JSON.parse(text) : null; } catch { /* non JSON */ }
    return { status: res.status, json, text, headers: res.headers };
  }
}

function section(name) { currentSection = name; console.log(`\n=== ${name}`); }
async function step(name, fn) {
  try { await fn(); report.push({ section: currentSection, name, ok: true }); console.log(`  OK    ${name}`); }
  catch (e) { report.push({ section: currentSection, name, ok: false, error: e.message }); console.log(`  ECHEC ${name}\n        -> ${e.message}`); }
}
function assert(c, m) { if (!c) throw new Error(m); }
function expectStatus(res, expected, what) {
  const ok = Array.isArray(expected) ? expected.includes(res.status) : res.status === expected;
  assert(ok, `${what} : statut attendu ${expected}, recu ${res.status} ${res.text?.slice(0, 140) ?? ''}`);
}
const roleName = (r) => (typeof r === 'number' ? ['Student', 'Instructor', 'Admin'][r] : r);
async function login(account) {
  const res = await http('POST', '/api/auth/login', { body: account });
  expectStatus(res, 200, `Connexion ${account.email}`);
  return { token: res.json.token, refreshToken: res.json.refreshToken, userId: res.json.userId, role: roleName(res.json.role) };
}

// PNG 1x1 valide
const PNG = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==', 'base64');

// ---------------------------------------------------------------- scenario
const accounts = loadAccounts();
console.log(`Cible : ${baseUrl}  (run ${runId})`);
let admin, instructor, student;
const created = { courseIds: [] };
const throwaway = { email: `extra-${runId}@eduplatform.com`, password: `Tmp-${randomUUID().slice(0, 12)}-Aa1`, firstName: 'Extra', lastName: 'Testeur' };

section('0. Connexions de base');
await step('Admin, instructeur et etudiant se connectent', async () => {
  admin = await login(accounts.admin); instructor = await login(accounts.instructor); student = await login(accounts.student);
});

// ================================================================ A. Pages publiques & securite
section('A. Pages publiques et securite');
for (const path of ['/', '/explore', '/contact', '/terms', '/privacy', '/recommendations', '/chat']) {
  await step(`La page ${path} repond 200`, async () => {
    const res = await http('GET', path);
    expectStatus(res, 200, `GET ${path}`);
    assert(/EduPlatform/.test(res.text), `${path} : contenu EduPlatform absent.`);
  });
}
await step('Une page inexistante renvoie 404 (pas 500)', async () => {
  const res = await http('GET', '/cette-page-n-existe-pas');
  assert(res.status === 404, `Attendu 404, recu ${res.status}`);
});
await step('HTTP est redirige vers HTTPS (301)', async () => {
  const res = await http('GET', baseUrl.replace('https://', 'http://') + '/', { redirect: 'manual', raw: true });
  assert([301, 308].includes(res.status), `Redirection attendue, recu ${res.status}`);
  assert((res.headers.get('location') ?? '').startsWith('https://'), 'La redirection doit viser https://');
});
await step('En-tetes de securite presents sur l accueil', async () => {
  const res = await http('GET', '/');
  const h = res.headers;
  assert(/max-age=\d+/.test(h.get('strict-transport-security') ?? ''), 'HSTS absent.');
  assert((h.get('x-content-type-options') ?? '').toLowerCase() === 'nosniff', 'X-Content-Type-Options absent.');
  assert(/deny|sameorigin/i.test(h.get('x-frame-options') ?? ''), 'X-Frame-Options absent.');
  assert(!!h.get('referrer-policy'), 'Referrer-Policy absent.');
});
await step('Le serveur ne divulgue pas sa version', async () => {
  const res = await http('GET', '/');
  assert(!/\d+\.\d+/.test(res.headers.get('server') ?? ''), `En-tete Server trop bavard : ${res.headers.get('server')}`);
  assert(!res.headers.get('x-powered-by'), 'X-Powered-By ne doit pas etre expose.');
});
await step('CORS : une origine etrangere n est pas autorisee', async () => {
  const res = await http('GET', '/api/courses', { headers: { Origin: 'https://evil.example' } });
  const allow = res.headers.get('access-control-allow-origin');
  assert(!allow || allow === baseUrl, `Origine etrangere autorisee : ${allow}`);
});
for (const path of ['/api/progress/dashboard', '/api/notifications', '/api/recommendations', '/api/auth/me', '/api/chatbot/history/' + randomUUID()]) {
  await step(`Anonyme refuse sur ${path.slice(0, 32)} (401)`, async () => {
    const res = await http('GET', path);
    expectStatus(res, 401, `GET ${path}`);
  });
}
for (const path of ['/swagger', '/swagger/index.html', '/metrics', '/health/details', '/.env', '/appsettings.json']) {
  await step(`${path} non expose (404 ou 401/403)`, async () => {
    const res = await http('GET', path);
    assert([401, 403, 404].includes(res.status), `${path} : statut ${res.status} inattendu`);
  });
}

// ================================================================ B. Authentification
section('B. Authentification et compte');
await step('Inscription d un nouvel utilisateur', async () => {
  const res = await http('POST', '/api/auth/register', { body: throwaway });
  expectStatus(res, 200, 'Inscription');
  assert(res.json.token && res.json.refreshToken, 'Jetons absents.');
  assert(roleName(res.json.role) === 'Student', 'Le role par defaut doit etre Student.');
});
await step('Email deja utilise refuse (400)', async () => {
  expectStatus(await http('POST', '/api/auth/register', { body: throwaway }), 400, 'Doublon');
});
await step('Email invalide refuse (400)', async () => {
  expectStatus(await http('POST', '/api/auth/register', { body: { ...throwaway, email: 'pas-un-email' } }), 400, 'Email invalide');
});
await step('Mot de passe trop court refuse (400)', async () => {
  expectStatus(await http('POST', '/api/auth/register', { body: { ...throwaway, email: `court-${runId}@eduplatform.com`, password: '123' } }), 400, 'Mot de passe court');
});
await step('Champs obligatoires manquants refuses (400)', async () => {
  expectStatus(await http('POST', '/api/auth/register', { body: { email: `vide-${runId}@eduplatform.com` } }), 400, 'Champs manquants');
});
let me;
await step('Connexion puis consultation du profil (/me)', async () => {
  me = await login({ email: throwaway.email, password: throwaway.password });
  const res = await http('GET', '/api/auth/me', { token: me.token });
  expectStatus(res, 200, 'GET /me');
  assert(res.json.email?.toLowerCase() === throwaway.email, 'Email du profil incorrect.');
  assert(!('passwordHash' in res.json) && !('PasswordHash' in res.json), 'Le hash du mot de passe ne doit jamais etre renvoye.');
});
await step('Mauvais mot de passe et email inconnu : meme reponse (pas d enumeration)', async () => {
  const wrongPwd = await http('POST', '/api/auth/login', { body: { email: throwaway.email, password: 'Faux-mot-de-passe-1' } });
  const unknown = await http('POST', '/api/auth/login', { body: { email: `inconnu-${runId}@eduplatform.com`, password: 'Faux-mot-de-passe-1' } });
  assert([400, 401].includes(wrongPwd.status) && wrongPwd.status === unknown.status, `Statuts differents : ${wrongPwd.status} / ${unknown.status}`);
  assert(wrongPwd.json?.message === unknown.json?.message, 'Les messages d erreur doivent etre identiques.');
});
await step('Mise a jour du profil', async () => {
  const res = await http('PUT', '/api/auth/profile', { token: me.token, body: { firstName: 'Extra2', lastName: 'Testeur2' } });
  expectStatus(res, [200, 204], 'PUT profil');
  const check = await http('GET', '/api/auth/me', { token: me.token });
  assert(check.json.firstName === 'Extra2', 'Le prenom doit etre mis a jour.');
});
await step('Profil sans prenom refuse (400)', async () => {
  expectStatus(await http('PUT', '/api/auth/profile', { token: me.token, body: { firstName: '', lastName: 'x' } }), 400, 'Profil invalide');
});
await step('Export des donnees personnelles (JSON)', async () => {
  const res = await http('GET', '/api/auth/me/export', { token: me.token });
  expectStatus(res, 200, 'Export');
  assert(res.json && (res.json.profile || res.json.Profile), 'Le profil doit figurer dans l export.');
  assert(!/passwordhash/i.test(res.text), 'Le hash du mot de passe ne doit pas figurer dans l export.');
});
await step('Changement de mot de passe : ancien mot de passe faux refuse', async () => {
  expectStatus(await http('POST', '/api/auth/change-password', { token: me.token, body: { currentPassword: 'faux', newPassword: 'Nouveau-mdp-1' } }), 400, 'Ancien mot de passe faux');
});
await step('Changement de mot de passe : nouveau trop court refuse', async () => {
  expectStatus(await http('POST', '/api/auth/change-password', { token: me.token, body: { currentPassword: throwaway.password, newPassword: '123' } }), 400, 'Nouveau trop court');
});
await step('Changement de mot de passe valide, ancien refuse ensuite', async () => {
  const newPwd = `Nouveau-${randomUUID().slice(0, 8)}-Bb2`;
  expectStatus(await http('POST', '/api/auth/change-password', { token: me.token, body: { currentPassword: throwaway.password, newPassword: newPwd } }), [200, 204], 'Changement');
  const old = await http('POST', '/api/auth/login', { body: { email: throwaway.email, password: throwaway.password } });
  assert([400, 401].includes(old.status), `L ancien mot de passe doit etre refuse, recu ${old.status}`);
  throwaway.password = newPwd;
  me = await login({ email: throwaway.email, password: newPwd });
});
await step('Jeton de rafraichissement : renouvelle puis rotation (ancien refuse)', async () => {
  const first = me.refreshToken;
  const res = await http('POST', '/api/auth/refresh', { body: { refreshToken: first } });
  expectStatus(res, 200, 'Refresh');
  assert(res.json.token && res.json.refreshToken && res.json.refreshToken !== first, 'Un nouveau jeton de rafraichissement est attendu.');
  const reuse = await http('POST', '/api/auth/refresh', { body: { refreshToken: first } });
  assert([400, 401].includes(reuse.status), `Le jeton deja utilise doit etre refuse, recu ${reuse.status}`);
  me.refreshToken = res.json.refreshToken; me.token = res.json.token;
});
await step('Apres deconnexion, le jeton de rafraichissement est revoque', async () => {
  const out = await http('POST', '/api/auth/logout', { token: me.token, body: { refreshToken: me.refreshToken } });
  expectStatus(out, [200, 204], 'Logout');
  const res = await http('POST', '/api/auth/refresh', { body: { refreshToken: me.refreshToken } });
  assert([400, 401].includes(res.status), `Jeton revoque attendu refuse, recu ${res.status}`);
  me = await login({ email: throwaway.email, password: throwaway.password });
});
await step('Un jeton falsifie est refuse (401)', async () => {
  const forged = me.token.slice(0, -4) + 'AAAA';
  expectStatus(await http('GET', '/api/auth/me', { token: forged }), 401, 'Jeton falsifie');
});

// ================================================================ C. Administration
section('C. Administration');
let throwawayId;
await step('Vue d ensemble admin', async () => {
  const res = await http('GET', '/api/admin/overview', { token: admin.token });
  expectStatus(res, 200, 'Overview');
  assert(JSON.stringify(res.json).length > 20, 'Reponse vide.');
});
await step('Liste des utilisateurs contient le compte jetable', async () => {
  const res = await http('GET', '/api/admin/users', { token: admin.token });
  expectStatus(res, 200, 'Utilisateurs');
  const list = Array.isArray(res.json) ? res.json : (res.json.items ?? []);
  const row = list.find((u) => (u.email ?? '').toLowerCase() === throwaway.email);
  assert(row, 'Le compte jetable doit apparaitre.');
  assert(!('passwordHash' in row) && !('PasswordHash' in row), 'Le hash ne doit pas etre liste.');
  throwawayId = row.id;
});
await step('Un instructeur n accede pas a la liste des utilisateurs (403)', async () => {
  expectStatus(await http('GET', '/api/admin/users', { token: instructor.token }), 403, 'Instructeur sur /admin/users');
});
await step('Role invalide refuse (400)', async () => {
  expectStatus(await http('PUT', `/api/admin/users/${throwawayId}/role`, { token: admin.token, body: { role: 'SuperRoot' } }), 400, 'Role invalide');
});
await step('Changer le role en Instructor puis revenir a Student', async () => {
  expectStatus(await http('PUT', `/api/admin/users/${throwawayId}/role`, { token: admin.token, body: { role: 'Instructor' } }), 200, 'Role Instructor');
  const relog = await login({ email: throwaway.email, password: throwaway.password });
  assert(relog.role === 'Instructor', `Role attendu Instructor, recu ${relog.role}`);
  expectStatus(await http('PUT', `/api/admin/users/${throwawayId}/role`, { token: admin.token, body: { role: 'Student' } }), 200, 'Role Student');
});
await step('Suspension : connexion refusee, puis reactivation', async () => {
  expectStatus(await http('PUT', `/api/admin/users/${throwawayId}/suspend`, { token: admin.token }), 200, 'Suspension');
  const blocked = await http('POST', '/api/auth/login', { body: { email: throwaway.email, password: throwaway.password } });
  assert([400, 401, 403].includes(blocked.status), `Connexion d un compte suspendu attendue refusee, recu ${blocked.status}`);
  expectStatus(await http('PUT', `/api/admin/users/${throwawayId}/reactivate`, { token: admin.token }), 200, 'Reactivation');
  me = await login({ email: throwaway.email, password: throwaway.password });
});
await step('Un compte suspendu perd l acces avec son jeton existant', async () => {
  expectStatus(await http('PUT', `/api/admin/users/${throwawayId}/suspend`, { token: admin.token }), 200, 'Suspension');
  const res = await http('GET', '/api/progress/dashboard', { token: me.token });
  const blocked = [401, 403].includes(res.status);
  expectStatus(await http('PUT', `/api/admin/users/${throwawayId}/reactivate`, { token: admin.token }), 200, 'Reactivation');
  assert(blocked, `Le jeton d un compte suspendu fonctionne encore (statut ${res.status}) jusqu a son expiration.`);
});
// Les protections "auto-suspension" et "auto-retrogradation" sont testees avec un administrateur
// JETABLE : si le garde manque, seul ce compte est touche (jamais le vrai administrateur).
await step('Un admin ne peut ni se suspendre ni se retrograder lui-meme', async () => {
  expectStatus(await http('PUT', `/api/admin/users/${throwawayId}/role`, { token: admin.token, body: { role: 'Admin' } }), 200, 'Promotion admin jetable');
  const tmpAdmin = await login({ email: throwaway.email, password: throwaway.password });
  assert(tmpAdmin.role === 'Admin', 'L admin jetable doit avoir le role Admin.');
  const suspend = await http('PUT', `/api/admin/users/${throwawayId}/suspend`, { token: tmpAdmin.token });
  const demote = await http('PUT', `/api/admin/users/${throwawayId}/role`, { token: tmpAdmin.token, body: { role: 'Student' } });
  // Remise en etat par le vrai administrateur, quoi qu il arrive.
  await http('PUT', `/api/admin/users/${throwawayId}/reactivate`, { token: admin.token });
  await http('PUT', `/api/admin/users/${throwawayId}/role`, { token: admin.token, body: { role: 'Student' } });
  const refused = (r) => [400, 403, 409].includes(r.status);
  assert(refused(suspend), `Auto-suspension acceptee (statut ${suspend.status}) : un admin peut se verrouiller dehors.`);
  assert(refused(demote), `Auto-retrogradation acceptee (statut ${demote.status}) : le dernier admin peut disparaitre.`);
  me = await login({ email: throwaway.email, password: throwaway.password });
});
let categoryId;
await step('Creer une categorie, la basculer, la retrouver', async () => {
  const name = `${prefix} Categorie ${runId}`;
  const created = await http('POST', '/api/admin/categories', { token: admin.token, body: { name } });
  expectStatus(created, [200, 201], 'Creation de categorie');
  const list = await http('GET', '/api/admin/categories', { token: admin.token });
  const row = list.json.find((c) => c.name === name);
  assert(row, 'La categorie doit etre listee.');
  categoryId = row.id;
  const toggled = await http('PUT', `/api/admin/categories/${categoryId}/toggle`, { token: admin.token });
  expectStatus(toggled, 200, 'Bascule');
});
await step('Categorie sans nom refusee (400)', async () => {
  expectStatus(await http('POST', '/api/admin/categories', { token: admin.token, body: { name: '  ' } }), 400, 'Categorie vide');
});
await step('Journal d audit : contient des actions recentes', async () => {
  const res = await http('GET', '/api/admin/audit-logs', { token: admin.token });
  expectStatus(res, 200, 'Audit');
  const items = res.json.items ?? res.json;
  assert(items.length > 0, 'Le journal d audit est vide.');
});
await step('Le changement de role et la suspension sont audites', async () => {
  const res = await http('GET', '/api/admin/audit-logs', { token: admin.token });
  const text = JSON.stringify(res.json).toLowerCase();
  assert(/role|suspend|user/.test(text), 'Aucune trace du changement de role / de la suspension dans le journal d audit.');
});
await step('Export CSV des cours', async () => {
  const res = await http('GET', '/api/admin/reports/courses.csv', { token: admin.token, raw: true });
  assert(res.status === 200, `CSV : statut ${res.status}`);
  assert((res.headers.get('content-type') ?? '').includes('csv'), `Type attendu csv, recu ${res.headers.get('content-type')}`);
  const text = await res.text();
  assert(text.split('\n').length > 5, 'Le CSV doit contenir des lignes.');
});

// ================================================================ D. Cours : prerequis, ressources, cycle de vie
section('D. Prerequis, ressources, miniature, cycle de vie');
async function makeCourse(key, price = 0) {
  const c = await http('POST', '/api/courses', { token: instructor.token, body: { title: `${prefix} Extra ${key} ${runId}`, description: `Cours de test ${key}`, category: `${prefix} Extra`, level: 'Debutant', durationMinutes: 20, price } });
  expectStatus(c, [200, 201], `Creation ${key}`);
  const id = c.json.id; created.courseIds.push(id);
  const mods = [];
  for (let i = 1; i <= 2; i++) {
    expectStatus(await http('POST', `/api/courses/${id}/modules`, { token: instructor.token, body: { title: `Module ${i}`, description: `Contenu ${i}`, durationMinutes: 10, order: i } }), [200, 201], 'Module');
  }
  expectStatus(await http('POST', `/api/tests/${id}/questions`, { token: instructor.token, body: { text: 'Question ?', options: ['Oui', 'Non'], correctAnswer: 'Oui', points: 1 } }), [200, 201], 'Question');
  expectStatus(await http('POST', `/api/courses/${id}/submit-for-review`, { token: instructor.token }), 200, 'Soumission');
  expectStatus(await http('POST', `/api/courses/${id}/approve`, { token: admin.token }), 200, 'Approbation');
  return id;
}
let courseA, courseB, courseP;
await step('Creer et publier deux cours (A puis B qui exigera A)', async () => {
  courseA = await makeCourse('A'); courseB = await makeCourse('B');
});
await step('Le journal d audit garde la trace de l approbation et de la publication des cours', async () => {
  const res = await http('GET', '/api/admin/audit-logs?pageSize=100', { token: admin.token });
  expectStatus(res, 200, 'Audit');
  const items = res.json.items ?? res.json;
  const mine = items.filter((l) => String(l.entityId ?? l.EntityId) === courseA);
  assert(mine.some((l) => (l.action ?? l.Action) === 'course.approved'), 'Aucune trace de course.approved pour le cours A.');
});
await step('Miniature : un fichier non image est refuse (400)', async () => {
  const form = new FormData(); form.append('thumbnail', new Blob(['pas une image'], { type: 'text/plain' }), 'x.txt');
  const res = await http('POST', `/api/courses/${courseA}/thumbnail`, { token: instructor.token, form });
  assert(res.status === 400 || res.status === 415, `Attendu 400/415, recu ${res.status}`);
});
await step('Miniature : une vraie image PNG est acceptee puis servie publiquement', async () => {
  const form = new FormData(); form.append('thumbnail', new Blob([PNG], { type: 'image/png' }), 'mini.png');
  const res = await http('POST', `/api/courses/${courseA}/thumbnail`, { token: instructor.token, form });
  expectStatus(res, 200, 'Upload miniature');
  const url = res.json.thumbnailUrl ?? res.json.url;
  assert(url, 'URL de miniature absente.');
  const img = await http('GET', url.startsWith('http') ? url : url, { raw: true });
  assert(img.status === 200, `La miniature doit etre servie (statut ${img.status}).`);
  assert((img.headers.get('content-type') ?? '').startsWith('image/'), `Type image attendu, recu ${img.headers.get('content-type')}`);
});
await step('Miniature : un etudiant ne peut pas televerser (403)', async () => {
  const form = new FormData(); form.append('thumbnail', new Blob([PNG], { type: 'image/png' }), 'mini.png');
  expectStatus(await http('POST', `/api/courses/${courseA}/thumbnail`, { token: student.token, form }), 403, 'Upload par etudiant');
});
await step('Ressource : un executable est refuse (400)', async () => {
  const form = new FormData(); form.append('resource', new Blob(['MZ'], { type: 'application/octet-stream' }), 'virus.exe');
  expectStatus(await http('POST', `/api/courses/${courseA}/resources`, { token: instructor.token, form }), 400, 'Upload .exe');
});
let resourceId;
await step('Ressource : un fichier texte est accepte et listee', async () => {
  const form = new FormData(); form.append('resource', new Blob(['Support de cours de test\n'], { type: 'text/plain' }), 'support.txt');
  expectStatus(await http('POST', `/api/courses/${courseA}/resources`, { token: instructor.token, form }), [200, 201], 'Upload .txt');
  const list = await http('GET', `/api/courses/${courseA}/resources`, { token: instructor.token });
  expectStatus(list, 200, 'Liste');
  assert(list.json.length === 1 && list.json[0].fileName === 'support.txt', 'La ressource doit etre listee.');
  resourceId = list.json[0].id;
});
await step('Ressource : un utilisateur non inscrit ne peut pas la lire (403)', async () => {
  expectStatus(await http('GET', `/api/courses/${courseA}/resources`, { token: me.token }), 403, 'Liste sans inscription');
  const dl = await http('GET', `/api/courses/${courseA}/resources/${resourceId}/download`, { token: me.token, raw: true });
  assert([401, 403, 404].includes(dl.status), `Telechargement sans inscription : statut ${dl.status}`);
});
await step('Ressource : un etudiant inscrit la telecharge', async () => {
  expectStatus(await http('POST', '/api/progress/enroll', { token: student.token, body: { courseId: courseA, sessionId: randomUUID(), plan: 'Free', amountPaid: 0 } }), 200, 'Inscription');
  const dl = await http('GET', `/api/courses/${courseA}/resources/${resourceId}/download`, { token: student.token, raw: true });
  assert(dl.status === 200, `Telechargement : statut ${dl.status}`);
  assert((await dl.text()).includes('Support de cours de test'), 'Contenu telecharge incorrect.');
});
await step('Prerequis : ajouter A comme prerequis de B', async () => {
  expectStatus(await http('POST', `/api/courses/${courseB}/prerequisites/${courseA}`, { token: instructor.token }), [200, 201, 204], 'Ajout du prerequis');
  const list = await http('GET', `/api/courses/${courseB}/prerequisites`);
  assert(list.json.some((p) => p.prerequisiteCourseId === courseA), 'Le prerequis doit etre liste.');
});
await step('Prerequis : un cours ne peut pas etre son propre prerequis (400)', async () => {
  expectStatus(await http('POST', `/api/courses/${courseB}/prerequisites/${courseB}`, { token: instructor.token }), 400, 'Auto-prerequis');
});
await step('Prerequis : inscription a B refusee tant que A n est pas termine (409)', async () => {
  const res = await http('POST', `/api/courses/${courseB}/enroll`, { token: me.token });
  expectStatus(res, 409, 'Inscription avec prerequis non rempli');
  assert(/prérequis|prerequis/i.test(res.text), 'Le message doit citer le cours prerequis.');
});
await step('Prerequis : A termine (tous les modules) puis inscription a B acceptee', async () => {
  expectStatus(await http('POST', `/api/courses/${courseA}/enroll`, { token: me.token }), [200, 201], 'Inscription a A');
  const detail = await http('GET', `/api/courses/${courseA}`, { token: me.token });
  const modules = detail.json.modules;
  expectStatus(await http('POST', '/api/progress/module', { token: me.token, body: { moduleId: modules[0].id, positionSeconds: 10, watchedRatio: 1, markCompleted: true } }), 200, 'Module 1');
  const partial = await http('POST', `/api/courses/${courseB}/enroll`, { token: me.token });
  expectStatus(partial, 409, 'Un seul module sur deux ne suffit pas');
  expectStatus(await http('POST', '/api/progress/module', { token: me.token, body: { moduleId: modules[1].id, positionSeconds: 10, watchedRatio: 1, markCompleted: true } }), 200, 'Module 2');
  expectStatus(await http('POST', `/api/courses/${courseB}/enroll`, { token: me.token }), [200, 201], 'Inscription a B');
});
await step('Cycle de vie : depublier puis republier un cours', async () => {
  expectStatus(await http('POST', `/api/courses/${courseA}/unpublish`, { token: admin.token }), 200, 'Depublication');
  const hidden = await http('GET', '/api/courses');
  assert(!hidden.json.some((c) => c.id === courseA), 'Un cours depublie ne doit plus etre au catalogue.');
  expectStatus(await http('POST', `/api/courses/${courseA}/publish`, { token: admin.token }), 200, 'Republication');
  const back = await http('GET', '/api/courses');
  assert(back.json.some((c) => c.id === courseA), 'Le cours republie doit revenir au catalogue.');
});
await step('Cycle de vie : archiver puis restaurer un cours', async () => {
  expectStatus(await http('POST', `/api/courses/${courseB}/archive`, { token: admin.token }), 200, 'Archivage');
  const hidden = await http('GET', '/api/courses');
  assert(!hidden.json.some((c) => c.id === courseB), 'Un cours archive ne doit plus etre au catalogue.');
  expectStatus(await http('POST', `/api/courses/${courseB}/restore`, { token: admin.token }), 200, 'Restauration');
});
await step('Suppression : refusee sans confirmation, refusee tant que publie', async () => {
  const noConfirm = await http('DELETE', `/api/courses/${courseB}`, { token: admin.token });
  assert([400, 409].includes(noConfirm.status), `Sans confirmation attendu 400/409, recu ${noConfirm.status}`);
  const published = await http('DELETE', `/api/courses/${courseB}?confirm=DELETE`, { token: admin.token });
  assert([400, 404, 409].includes(published.status), `Un cours non archive ne doit pas etre supprime, recu ${published.status}`);
});

// ================================================================ E. Paiement
section('E. Paiement (un cours payant ne doit pas etre obtenu gratuitement)');
await step('Creer et publier un cours payant (1500 DA)', async () => { courseP = await makeCourse('PAYANT', 1500); });
let checkout;
await step('Plan Free refuse sur un cours payant', async () => {
  const res = await http('POST', '/api/progress/enroll', { token: me.token, body: { courseId: courseP, sessionId: randomUUID(), plan: 'Free', amountPaid: 0 } });
  assert([400, 402, 409].includes(res.status), `Plan Free sur cours payant : attendu refus, recu ${res.status} ${res.text.slice(0, 100)}`);
});
await step('Montant manipule refuse (plan Standard a 1 DA)', async () => {
  const res = await http('POST', '/api/progress/enroll', { token: me.token, body: { courseId: courseP, sessionId: randomUUID(), plan: 'Standard', amountPaid: 1 } });
  assert([400, 402, 409].includes(res.status), `Montant manipule : attendu refus, recu ${res.status}`);
});
await step('Inscription payante : paiement requis (ou indisponible), acces jamais ouvert', async () => {
  const res = await http('POST', '/api/progress/enroll', { token: me.token, body: { courseId: courseP, sessionId: randomUUID(), plan: 'Standard', amountPaid: 1500 } });
  // 200 = passerelle reelle (Stripe) ou demo en developpement ; 503 = paiement indisponible (production sans Stripe).
  assert([200, 503].includes(res.status), `Attendu 200 ou 503, recu ${res.status} ${res.text.slice(0, 120)}`);
  if (res.status === 200) { assert(res.json.paymentRequired === true, 'paymentRequired attendu.'); checkout = res.json; }
  const status = await http('GET', `/api/courses/${courseP}/enrollment-status`, { token: me.token });
  assert(status.json === false, 'L acces ne doit pas etre ouvert avant paiement.');
});
await step('SECURITE : confirmer sans avoir paye est refuse, l acces reste ferme', async () => {
  const res = await http('POST', '/api/progress/confirm-payment', { token: me.token, body: { courseId: courseP, paymentId: checkout?.paymentId ?? 'demo_inexistant' } });
  const status = await http('GET', `/api/courses/${courseP}/enrollment-status`, { token: me.token });
  assert(!(res.status === 200 && status.json === true), 'FAILLE : un etudiant obtient un cours payant sans payer (passerelle de demonstration active en production).');
  assert(status.json === false, 'L acces au cours payant ne doit pas etre ouvert.');
});
await step('SECURITE : confirmer avec un identifiant de paiement invente est refuse', async () => {
  const res = await http('POST', '/api/progress/confirm-payment', { token: student.token, body: { courseId: courseP, paymentId: 'demo_inventé' } });
  assert([400, 404, 409].includes(res.status), `Identifiant invente : attendu refus, recu ${res.status}`);
});

// ================================================================ F. Etudiant : notifications, recommandations, chatbot
section('F. Notifications, recommandations, chatbot, certificats');
await step('Notifications : lister puis marquer comme lue', async () => {
  const res = await http('GET', '/api/notifications', { token: student.token });
  expectStatus(res, 200, 'Liste');
  const list = Array.isArray(res.json) ? res.json : res.json.items;
  assert(list.length > 0, 'Au moins une notification attendue.');
  const unread = list.find((n) => !n.isRead) ?? list[0];
  expectStatus(await http('POST', `/api/notifications/${unread.id}/read`, { token: student.token }), [200, 204], 'Marquer lu');
});
await step('Notifications : marquer la notification d un autre utilisateur refuse', async () => {
  const mine = await http('GET', '/api/notifications', { token: student.token });
  const list = Array.isArray(mine.json) ? mine.json : mine.json.items;
  const res = await http('POST', `/api/notifications/${list[0].id}/read`, { token: me.token });
  assert([403, 404].includes(res.status), `Attendu 403/404, recu ${res.status}`);
});
await step('Notifications : preferences desactivees puis reactivees', async () => {
  expectStatus(await http('PUT', '/api/notifications/preferences', { token: me.token, body: { notificationsEnabled: false } }), [200, 204], 'Desactiver');
  const off = await http('GET', '/api/notifications/preferences', { token: me.token });
  assert(off.json.notificationsEnabled === false, 'Preference desactivee attendue.');
  expectStatus(await http('PUT', '/api/notifications/preferences', { token: me.token, body: { notificationsEnabled: true } }), [200, 204], 'Reactiver');
});
await step('Notifications : un etudiant ne peut pas en envoyer (403)', async () => {
  expectStatus(await http('POST', '/api/notifications/send', { token: student.token, body: { userId: me.userId, title: 'x', message: 'y' } }), 403, 'Envoi par etudiant');
});
await step('Recommandations : repondent pour un etudiant', async () => {
  const res = await http('GET', '/api/recommendations', { token: student.token });
  expectStatus(res, 200, 'Recommandations');
});
await step('Recommandations : l entrainement du modele est reserve a l admin (403)', async () => {
  expectStatus(await http('POST', '/api/recommendations/train', { token: student.token }), 403, 'Train par etudiant');
});
await step('Chatbot : un message vide est refuse (400)', async () => {
  const res = await http('POST', '/api/chatbot/message', { token: student.token, body: { sessionId: randomUUID(), message: '' } });
  assert([400, 422].includes(res.status), `Attendu 400, recu ${res.status}`);
});
await step('Chatbot : une question ne provoque pas d erreur serveur', async () => {
  const res = await http('POST', '/api/chatbot/message', { token: student.token, body: { sessionId: randomUUID(), message: 'Bonjour, peux-tu m aider ?' } });
  assert(res.status < 500, `Erreur serveur ${res.status} : ${res.text.slice(0, 160)}`);
});
await step('Certificat : identifiant inconnu -> 404', async () => {
  const res = await http('GET', `/api/certificates/verify/EDU-${randomUUID().replace(/-/g, '')}-${randomUUID().replace(/-/g, '')}`);
  assert([400, 404].includes(res.status), `Attendu 404, recu ${res.status}`);
});
await step('Certificat : pas de certificat pour un cours non reussi', async () => {
  const res = await http('GET', `/api/certificates/${courseP}`, { token: me.token });
  assert(res.status !== 200, `Aucun certificat attendu, recu ${res.status}`);
});

// ================================================================ G. Protection du contenu
section('G. Le contenu des modules est reserve aux inscrits');
const contentOf = (json) => (json?.modules ?? []).map((m) => (m.description ?? '').length + (m.videoUrl ?? '').length);
await step('Anonyme : titres visibles, contenu des modules masque', async () => {
  const res = await http('GET', `/api/courses/${courseP}`);
  expectStatus(res, 200, 'Detail anonyme');
  assert(res.json.modules.length === 2 && res.json.modules.every((m) => m.title), 'Le programme (titres) doit rester visible.');
  assert(contentOf(res.json).every((n) => n === 0), 'FUITE : le contenu des modules est lisible sans inscription.');
});
await step('Etudiant non inscrit : contenu masque', async () => {
  const res = await http('GET', `/api/courses/${courseP}`, { token: student.token });
  assert(contentOf(res.json).every((n) => n === 0), 'FUITE : le contenu est lisible sans inscription.');
});
await step('Etudiant inscrit : contenu visible', async () => {
  const res = await http('GET', `/api/courses/${courseA}`, { token: student.token });
  assert(contentOf(res.json).every((n) => n > 0), 'Un etudiant inscrit doit voir le contenu.');
});
await step('Instructeur auteur : contenu visible', async () => {
  const res = await http('GET', `/api/courses/${courseP}`, { token: instructor.token });
  assert(contentOf(res.json).every((n) => n > 0), 'L auteur doit voir le contenu.');
});
await step('Admin : contenu visible', async () => {
  const res = await http('GET', `/api/courses/${courseP}`, { token: admin.token });
  assert(contentOf(res.json).every((n) => n > 0), 'L admin doit voir le contenu.');
});

// ---------------------------------------------------------------- nettoyage
if (cleanup) {
  section('NETTOYAGE');
  for (const id of created.courseIds) {
    await step(`Archiver puis supprimer le cours ${id.slice(0, 8)}`, async () => {
      await http('POST', `/api/courses/${id}/archive`, { token: admin.token });
      expectStatus(await http('DELETE', `/api/courses/${id}?confirm=DELETE`, { token: admin.token }), [200, 204], 'Suppression');
    });
  }
}
if (throwawayId) {
  // Le compte jetable ne peut pas etre supprime par l API : on le suspend pour qu il reste inactif.
  await http('PUT', `/api/admin/users/${throwawayId}/suspend`, { token: admin.token });
}
if (categoryId) {
  const cats = await http('GET', '/api/admin/categories', { token: admin.token });
  const row = cats.json?.find((c) => c.id === categoryId);
  if (row && row.isActive !== false && row.active !== false) await http('PUT', `/api/admin/categories/${categoryId}/toggle`, { token: admin.token });
}

const failed = report.filter((r) => !r.ok);
console.log(`\n==== Bilan : ${report.length - failed.length}/${report.length} etapes reussies`);
for (const f of failed) console.log(` - [${f.section}] ${f.name}\n     ${f.error}`);
const outDir = resolve(root, 'TestResults');
mkdirSync(outDir, { recursive: true });
writeFileSync(resolve(outDir, `functional-scenarios-extra-${runId}.json`), JSON.stringify({ baseUrl, runId, total: report.length, failed: failed.length, steps: report }, null, 2));
process.exit(failed.length ? 1 : 0);
