// Jeu de tests EduPlatform : EXERCICES INTERACTIFS (associer, ordonner, texte a trous) du test de cours.
//
// Couvre : creation/validation des exercices par l'instructeur, droits, vue etudiant (melangee, sans
//   solution), correction avec points partiels, reponses mal formees, modification, suppression.
//
// Les appels sont purement HTTP (aucune saisie dans l'interface). Les mots de passe sont lus
// dans le fichier de comptes et ne sont jamais affiches.
//
// Usage :
//   node scripts/e2e/functional-scenarios-exercises.mjs [--cleanup]
//   EDUPLATFORM_API_URL   defaut https://srv2324033.hstgr.cloud
//   EDUPLATFORM_ACCOUNTS  defaut secrets/test-accounts.txt (lignes "email | role | nom | suspendu | mdp")
//   --cleanup             archive puis supprime les cours crees (sinon ils restent visibles sur le
//                         site, prefixes "[TEST]", pour pouvoir les parcourir a l'ecran)

import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { randomUUID } from 'node:crypto';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..', '..');
const apiUrl = (process.env.EDUPLATFORM_API_URL ?? 'https://srv2324033.hstgr.cloud').replace(/\/$/, '');
const accountsFile = process.env.EDUPLATFORM_ACCOUNTS ?? resolve(root, 'secrets', 'test-accounts.txt');
const cleanup = process.argv.includes('--cleanup');
const runId = Date.now();
const prefix = '[TEST]';

// ---------------------------------------------------------------- comptes
function loadAccounts() {
  const accounts = {};
  for (const line of readFileSync(accounts_path(), 'utf8').split(/\r?\n/)) {
    const parts = line.split('|').map((part) => part.trim());
    if (parts.length >= 5 && parts[0].includes('@') && parts[4] && !parts[4].startsWith('(')) {
      accounts[parts[1].toLowerCase()] = { email: parts[0], password: parts[4] };
    }
  }
  for (const role of ['admin', 'instructor', 'student']) {
    if (!accounts[role]) throw new Error(`Compte ${role} introuvable dans ${accountsFile}`);
  }
  return accounts;
}
function accounts_path() { return accountsFile; }

// ---------------------------------------------------------------- HTTP + rapport
const report = [];
let currentSection = '';
const ctx = {};

// Le site limite le debit (120 requetes/minute, 10 connexions/minute) : on espace les appels et on
// reessaie apres un 429 plutot que de contourner la limite.
const sleep = (ms) => new Promise((resolveSleep) => setTimeout(resolveSleep, ms));

async function http(method, path, { token, body, raw } = {}) {
  for (let attempt = 0; attempt < 6; attempt++) {
    await sleep(350);
    const response = await fetch(`${apiUrl}${path}`, {
      method,
      headers: {
        ...(token ? { Authorization: `Bearer ${token}` } : {}),
        ...(body !== undefined ? { 'Content-Type': 'application/json' } : {})
      },
      body: body !== undefined ? JSON.stringify(body) : undefined
    });
    if (response.status === 429 && attempt < 5) {
      const wait = Number(response.headers.get('retry-after')) || 20;
      console.log(`  (limite de debit atteinte, attente de ${wait}s)`);
      await sleep(wait * 1000);
      continue;
    }
    if (raw) return response;
    const text = await response.text();
    let json = null;
    try { json = text ? JSON.parse(text) : null; } catch { /* corps non JSON */ }
    return { status: response.status, json, text };
  }
}

function section(name) {
  currentSection = name;
  console.log(`\n=== ${name}`);
}

async function step(name, fn) {
  try {
    await fn();
    report.push({ section: currentSection, name, ok: true });
    console.log(`  OK    ${name}`);
  } catch (error) {
    report.push({ section: currentSection, name, ok: false, error: error.message });
    console.log(`  ECHEC ${name}\n        -> ${error.message}`);
  }
}

const roleName = (role) => (typeof role === 'number' ? ['Student', 'Instructor', 'Admin'][role] : role);

function assert(condition, message) { if (!condition) throw new Error(message); }
function expectStatus(res, expected, what) {
  const ok = Array.isArray(expected) ? expected.includes(res.status) : res.status === expected;
  assert(ok, `${what} : statut attendu ${expected}, recu ${res.status} ${res.text?.slice(0, 160) ?? ''}`);
}

async function login(account) {
  const res = await http('POST', '/api/auth/login', { body: account });
  expectStatus(res, 200, `Connexion ${account.email}`);
  assert(res.json?.token, 'Jeton absent de la reponse de connexion.');
  return { token: res.json.token, userId: res.json.userId, role: roleName(res.json.role) };
}

// ---------------------------------------------------------------- donnees de test
const MATCH = { pairs: [{ left: 'Dog', right: 'Chien' }, { left: 'Cat', right: 'Chat' }, { left: 'Bird', right: 'Oiseau' }] };
const ORDER = { items: ['Analyser', 'Concevoir', 'Coder', 'Tester'] };
const BLANKS = { text: 'Le {{1}} mange une {{2}}.', answers: ['chat', 'souris'], distractors: ['chien', 'fromage'] };
const QCM = { text: 'Combien font 2 + 2 ?', options: ['3', '4', '5'], correctAnswer: '4', points: 1 };
const sameSet = (a, b) => JSON.stringify([...a].sort()) === JSON.stringify([...b].sort());

const accounts = loadAccounts();
console.log(`Cible : ${apiUrl}  (run ${runId})`);
let instructor, admin, student;
const course = { title: `${prefix} Exercices interactifs ${runId}`, q: {} };

section('0. Connexion');
await step('Connexion instructeur, admin, etudiant', async () => {
  instructor = await login(accounts.instructor);
  admin = await login(accounts.admin);
  student = await login(accounts.student);
});

section('1. L instructeur cree un test avec exercices interactifs');
await step('Creer un cours gratuit avec un module', async () => {
  const res = await http('POST', '/api/courses', {
    token: instructor.token,
    body: { title: course.title, description: 'Cours de test des exercices glisser-deposer.', category: `${prefix} Exercices`, level: 'Debutant', durationMinutes: 20, price: 0 }
  });
  expectStatus(res, [200, 201], 'Creation du cours');
  course.id = res.json.id;
  const mod = await http('POST', `/api/courses/${course.id}/modules`, {
    token: instructor.token, body: { title: 'Module 1', description: 'Contenu.', durationMinutes: 10, order: 1 }
  });
  expectStatus(mod, [200, 201], 'Module');
});
const post = (body, token = instructor.token) => http('POST', `/api/tests/${course.id}/questions`, { token, body });
await step('Question QCM classique toujours acceptee (sans type)', async () => {
  const res = await post(QCM);
  expectStatus(res, [200, 201], 'QCM');
  assert(res.json.type === 'SingleChoice', `Type attendu SingleChoice, recu ${res.json.type}`);
  course.q.qcm = res.json.id;
});
await step('Exercice "associer" (3 paires) accepte', async () => {
  const res = await post({ type: 'Matching', text: 'Associez chaque animal a sa traduction.', points: 3, config: JSON.stringify(MATCH) });
  expectStatus(res, [200, 201], 'Matching');
  assert(res.json.type === 'Matching', 'Type Matching attendu.');
  course.q.match = res.json.id;
});
await step('Exercice "ordonner" (4 etapes) accepte', async () => {
  const res = await post({ type: 'Ordering', text: 'Remettez les etapes du projet dans l ordre.', points: 4, config: JSON.stringify(ORDER) });
  expectStatus(res, [200, 201], 'Ordering');
  course.q.order = res.json.id;
});
await step('Exercice "texte a trous" (2 trous + 2 mots en trop) accepte', async () => {
  const res = await post({ type: 'FillBlanks', text: 'Completez la phrase.', points: 2, config: JSON.stringify(BLANKS) });
  expectStatus(res, [200, 201], 'FillBlanks');
  course.q.blanks = res.json.id;
});

section('2. Validation et droits');
const invalid = [
  ['association avec une seule paire', { type: 'Matching', text: 'x', config: JSON.stringify({ pairs: [{ left: 'A', right: '1' }] }) }],
  ['association avec termes en double', { type: 'Matching', text: 'x', config: JSON.stringify({ pairs: [{ left: 'A', right: '1' }, { left: 'a', right: '2' }] }) }],
  ['ordre avec elements en double', { type: 'Ordering', text: 'x', config: JSON.stringify({ items: ['X', 'x', 'Y'] }) }],
  ['texte sans trou', { type: 'FillBlanks', text: 'x', config: JSON.stringify({ text: 'Rien a completer', answers: [], distractors: [] }) }],
  ['trous non numerotes dans l ordre', { type: 'FillBlanks', text: 'x', config: JSON.stringify({ text: '{{2}} puis {{1}}', answers: ['a', 'b'] }) }],
  ['mot en trop identique a une reponse', { type: 'FillBlanks', text: 'x', config: JSON.stringify({ text: '{{1}}', answers: ['a'], distractors: ['A'] }) }],
  ['configuration vide', { type: 'Ordering', text: 'x', config: '' }],
  ['configuration qui n est pas du JSON', { type: 'Matching', text: 'x', config: 'pas du json' }],
  ['type inconnu', { type: 'Puzzle', text: 'x', config: '{}' }],
  ['consigne vide', { type: 'Ordering', text: '  ', config: JSON.stringify(ORDER) }]
];
for (const [name, body] of invalid) {
  await step(`Refuse (400) : ${name}`, async () => {
    const res = await post(body);
    expectStatus(res, 400, name);
  });
}
await step('Un etudiant ne peut pas creer d exercice (403)', async () => {
  const res = await post({ type: 'Ordering', text: 'x', config: JSON.stringify(ORDER) }, student.token);
  expectStatus(res, 403, 'Creation par un etudiant');
});
await step('La liste de gestion expose type et configuration', async () => {
  const res = await http('GET', `/api/tests/${course.id}/manage`, { token: instructor.token });
  expectStatus(res, 200, 'Gestion');
  assert(res.json.length === 4, `4 questions attendues, recu ${res.json.length}`);
  const match = res.json.find((q) => q.id === course.q.match);
  assert(match.type === 'Matching' && JSON.parse(match.config).pairs.length === 3, 'Configuration Matching absente.');
});

section('3. Publication et inscription');
await step('Soumettre, approuver et publier le cours', async () => {
  expectStatus(await http('POST', `/api/courses/${course.id}/submit-for-review`, { token: instructor.token }), 200, 'Soumission');
  expectStatus(await http('POST', `/api/courses/${course.id}/approve`, { token: admin.token }), 200, 'Approbation');
});
await step('L etudiant s inscrit (plan gratuit)', async () => {
  const res = await http('POST', '/api/progress/enroll', { token: student.token, body: { courseId: course.id, sessionId: randomUUID(), plan: 'Free', amountPaid: 0 } });
  expectStatus(res, [200, 201], 'Inscription');
});

section('4. Vue de l etudiant : melangee et sans solution');
let view;
await step('Le test contient les 4 types, sans aucune solution', async () => {
  const res = await http('GET', `/api/tests/${course.id}`, { token: student.token });
  expectStatus(res, 200, 'Test etudiant');
  view = res.json;
  assert(view.length === 4, `4 questions attendues, recu ${view.length}`);
  for (const forbidden of ['"pairs"', '"answers"', '"correctAnswer"']) {
    assert(!res.text.includes(forbidden), `La reponse laisse fuiter ${forbidden}.`);
  }
});
await step('Associer : termes et reponses fournis (reponses melangees)', async () => {
  const q = view.find((item) => item.id === course.q.match);
  assert(sameSet(q.config.lefts, MATCH.pairs.map((p) => p.left)), 'Termes incorrects.');
  assert(sameSet(q.config.rights, MATCH.pairs.map((p) => p.right)), 'Reponses incorrectes.');
});
await step('Ordonner : memes elements, ordre different de la solution', async () => {
  const q = view.find((item) => item.id === course.q.order);
  assert(sameSet(q.config.items, ORDER.items), 'Elements incorrects.');
  assert(JSON.stringify(q.config.items) !== JSON.stringify(ORDER.items), 'Les elements ne sont pas melanges.');
});
await step('Texte a trous : banque de mots = reponses + mots en trop', async () => {
  const q = view.find((item) => item.id === course.q.blanks);
  assert(q.config.blankCount === 2, 'blankCount attendu 2.');
  assert(sameSet(q.config.wordBank, [...BLANKS.answers, ...BLANKS.distractors]), 'Banque de mots incorrecte.');
  assert(q.config.text === BLANKS.text, 'Texte a trous incorrect.');
});
await step('Un non-inscrit n a pas acces au test (403)', async () => {
  const res = await http('GET', `/api/tests/${course.id}`, { token: instructor.token });
  expectStatus(res, 403, 'Acces non-inscrit');
});

section('5. Correction');
const perfect = () => ({
  [course.q.qcm]: '4',
  [course.q.match]: JSON.stringify({ Dog: 'Chien', Cat: 'Chat', Bird: 'Oiseau' }),
  [course.q.order]: JSON.stringify(ORDER.items),
  [course.q.blanks]: JSON.stringify(['chat', 'souris'])
});
const submit = (answers) => http('POST', `/api/tests/${course.id}/submit`, { token: student.token, body: { sessionId: randomUUID(), answers } });
await step('Toutes les reponses justes : 10/10, reussi', async () => {
  const res = await submit(perfect());
  expectStatus(res, 200, 'Soumission');
  assert(res.json.score === 10 && res.json.maxScore === 10, `Score attendu 10/10, recu ${res.json.score}/${res.json.maxScore}`);
  assert(res.json.passed === true && res.json.percentage === 100, 'Test reussi attendu.');
  const detail = res.json.details.find((d) => d.questionId === course.q.order);
  assert(detail.isCorrect === true && detail.earnedPoints === 4, 'Detail ordre incorrect.');
  assert(JSON.stringify(detail.config.items) === JSON.stringify(ORDER.items), 'La correction doit contenir la solution.');
});
await step('Points partiels : 1 paire sur 3, 2 etapes sur 4, 1 trou sur 2', async () => {
  const answers = {
    [course.q.qcm]: '3',
    [course.q.match]: JSON.stringify({ Dog: 'Chien', Cat: 'Oiseau', Bird: 'Chat' }),
    [course.q.order]: JSON.stringify(['Analyser', 'Concevoir', 'Tester', 'Coder']),
    [course.q.blanks]: JSON.stringify(['chien', 'souris'])
  };
  const res = await submit(answers);
  expectStatus(res, 200, 'Soumission partielle');
  // QCM 0 + associer 1 + ordre 2 + trous 1 = 4 / 10
  assert(res.json.score === 4, `Score attendu 4, recu ${res.json.score}`);
  assert(res.json.passed === false, 'Moins de 60 % : test non reussi attendu.');
  const match = res.json.details.find((d) => d.questionId === course.q.match);
  assert(match.isCorrect === false && match.earnedPoints === 1, `Associer : 1 point attendu, recu ${match.earnedPoints}`);
});
await step('Insensible a la casse et aux espaces', async () => {
  const res = await submit({ ...perfect(), [course.q.blanks]: JSON.stringify([' CHAT ', 'Souris']) });
  expectStatus(res, 200, 'Soumission');
  assert(res.json.score === 10, `Score attendu 10, recu ${res.json.score}`);
});
await step('Reponses absentes : 0 point, pas d erreur', async () => {
  const res = await submit({});
  expectStatus(res, 200, 'Soumission vide');
  assert(res.json.score === 0, `Score attendu 0, recu ${res.json.score}`);
});
await step('Reponses mal formees ou hostiles : 0 point, pas d erreur serveur', async () => {
  const res = await submit({
    [course.q.match]: 'pas du json',
    [course.q.order]: JSON.stringify({ a: 1 }),
    [course.q.blanks]: JSON.stringify(['x'.repeat(9000)])
  });
  expectStatus(res, 200, 'Soumission mal formee');
  assert(res.json.score === 0, `Score attendu 0, recu ${res.json.score}`);
});
await step('Un mot de la banque ne compte que s il est au bon trou', async () => {
  const res = await submit({ ...perfect(), [course.q.blanks]: JSON.stringify(['souris', 'chat']) });
  expectStatus(res, 200, 'Soumission');
  assert(res.json.score === 8, `Score attendu 8 (les 2 trous sont faux), recu ${res.json.score}`);
});

section('6. Modification et suppression');
await step('Modifier l exercice "ordonner" (nouvel ordre, 3 elements)', async () => {
  const res = await http('PUT', `/api/tests/${course.id}/questions/${course.q.order}`, {
    token: instructor.token,
    body: { type: 'Ordering', text: 'Ordre modifie.', points: 3, config: JSON.stringify({ items: ['A', 'B', 'C'] }) }
  });
  expectStatus(res, 200, 'Modification');
  const view2 = await http('GET', `/api/tests/${course.id}`, { token: student.token });
  const q = view2.json.find((item) => item.id === course.q.order);
  assert(sameSet(q.config.items, ['A', 'B', 'C']), 'La modification n est pas prise en compte.');
});
await step('Transformer un exercice en QCM (changement de type)', async () => {
  const res = await http('PUT', `/api/tests/${course.id}/questions/${course.q.order}`, {
    token: instructor.token, body: { type: 'SingleChoice', text: 'Devenu QCM', options: ['oui', 'non'], correctAnswer: 'oui', points: 1 }
  });
  expectStatus(res, 200, 'Changement de type');
  assert(res.json.type === 'SingleChoice' && res.json.config === '', 'La configuration doit etre videe.');
});
await step('Un etudiant ne peut pas modifier ni supprimer (403)', async () => {
  const put = await http('PUT', `/api/tests/${course.id}/questions/${course.q.match}`, { token: student.token, body: { type: 'Matching', text: 'x', config: JSON.stringify(MATCH) } });
  expectStatus(put, 403, 'Modification par un etudiant');
  const del = await http('DELETE', `/api/tests/${course.id}/questions/${course.q.match}`, { token: student.token });
  expectStatus(del, 403, 'Suppression par un etudiant');
});
await step('Supprimer un exercice', async () => {
  const res = await http('DELETE', `/api/tests/${course.id}/questions/${course.q.blanks}`, { token: instructor.token });
  expectStatus(res, [200, 204], 'Suppression');
  const list = await http('GET', `/api/tests/${course.id}/manage`, { token: instructor.token });
  assert(!list.json.some((q) => q.id === course.q.blanks), 'L exercice supprime est toujours present.');
});

// ---------------------------------------------------------------- nettoyage
if (cleanup) {
  section('NETTOYAGE');
  await step('Archiver puis supprimer le cours', async () => {
    await http('POST', `/api/courses/${course.id}/archive`, { token: admin.token });
    const res = await http('DELETE', `/api/courses/${course.id}?confirm=DELETE`, { token: admin.token });
    expectStatus(res, [200, 204], 'Suppression');
  });
} else {
  console.log(`\nLe cours "${course.title}" a ete conserve pour le parcourir a l'ecran (--cleanup pour le supprimer).`);
}

// ---------------------------------------------------------------- bilan
const failed = report.filter((item) => !item.ok);
console.log(`\n==== Bilan : ${report.length - failed.length}/${report.length} etapes reussies`);
for (const item of failed) console.log(` - [${item.section}] ${item.name}\n     ${item.error}`);

const outDir = resolve(root, 'TestResults');
mkdirSync(outDir, { recursive: true });
writeFileSync(
  resolve(outDir, `functional-scenarios-${runId}.json`),
  JSON.stringify({ apiUrl, runId, total: report.length, failed: failed.length, steps: report }, null, 2)
);
process.exit(failed.length ? 1 : 0);
