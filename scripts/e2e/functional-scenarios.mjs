// Jeu de tests fonctionnels EduPlatform : parcours INSTRUCTEUR puis parcours ETUDIANT.
//
// Instructeur : creation de cours, modules, questions QCM (evaluation), controles de
//   validation, modification, soumission, approbation, publication, statistiques.
// Etudiant    : catalogue, inscription, progression module par module, tableau de bord,
//   "reprendre la ou j'en suis", passage des tests (echec puis reussite), resultats,
//   historique, notifications, certificat, avis.
//
// Les appels sont purement HTTP (aucune saisie dans l'interface). Les mots de passe sont lus
// dans le fichier de comptes et ne sont jamais affiches.
//
// Usage :
//   node scripts/e2e/functional-scenarios.mjs [--cleanup]
//   EDUPLATFORM_API_URL   defaut https://srv2324033.hstgr.cloud
//   EDUPLATFORM_ACCOUNTS  defaut secrets/test-accounts.txt (lignes "email | role | nom | suspendu | mdp")
//   --purge               supprime d abord TOUS les cours "[TEST]" existants (relances propres)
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
const purge = process.argv.includes('--purge');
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
const COURSES = [
  {
    key: 'maths',
    title: `${prefix} Mathematiques : bases du calcul ${runId}`,
    category: `${prefix} Mathematiques`,
    description: 'Cours de test : arithmetique, fractions et pourcentages.',
    modules: [
      ['Les quatre operations', 'Addition, soustraction, multiplication, division.'],
      ['Les fractions', 'Numerateur, denominateur, simplification.'],
      ['Les pourcentages', 'Calculer une remise, une augmentation.']
    ],
    questions: [
      ['Combien font 6 x 7 ?', ['40', '42', '48', '36'], '42'],
      ['Quelle fraction est equivalente a 1/2 ?', ['2/4', '1/3', '3/4', '2/3'], '2/4'],
      ['20 % de 50 vaut :', ['5', '10', '15', '20'], '10'],
      ['Quel est le resultat de 100 / 4 ?', ['20', '25', '40', '50'], '25']
    ]
  },
  {
    key: 'geo',
    title: `${prefix} Geographie : les continents ${runId}`,
    category: `${prefix} Geographie`,
    description: 'Cours de test : continents, oceans et capitales.',
    modules: [
      ['Les continents', 'Afrique, Amerique, Asie, Europe, Oceanie, Antarctique.'],
      ['Les oceans', 'Atlantique, Pacifique, Indien, Arctique, Austral.']
    ],
    questions: [
      ['Quelle est la capitale du Maroc ?', ['Rabat', 'Casablanca', 'Fes', 'Tanger'], 'Rabat'],
      ['Combien y a-t-il d oceans ?', ['3', '4', '5', '7'], '5'],
      ['Quel est le plus grand continent ?', ['Afrique', 'Asie', 'Europe', 'Oceanie'], 'Asie']
    ]
  }
];

// ---------------------------------------------------------------- scenario
const accounts = loadAccounts();
console.log(`Cible : ${apiUrl}  (run ${runId})`);

let instructor, admin, student;

section('0. Disponibilite');
await step('Le site repond (health)', async () => {
  const res = await http('GET', '/health');
  expectStatus(res, 200, 'GET /health');
});
await step('Connexion des trois profils', async () => {
  instructor = await login(accounts.instructor);
  admin = await login(accounts.admin);
  student = await login(accounts.student);
  assert(instructor.role === 'Instructor', `Role instructeur attendu, recu ${instructor.role}`);
  assert(admin.role === 'Admin', `Role admin attendu, recu ${admin.role}`);
  assert(student.role === 'Student', `Role etudiant attendu, recu ${student.role}`);
});
await step('Mauvais mot de passe refuse', async () => {
  const res = await http('POST', '/api/auth/login', { body: { email: accounts.student.email, password: 'Mauvais-mot-de-passe-1' } });
  expectStatus(res, [400, 401], 'Connexion avec un mauvais mot de passe');
});


if (purge) {
  section('PURGE des anciens cours de test');
  await step('Supprimer tous les cours "[TEST]" existants', async () => {
    const mine = await http('GET', '/api/courses/mine', { token: instructor.token });
    expectStatus(mine, 200, 'Mes cours');
    const old = mine.json.filter((c) => (c.title ?? '').startsWith(prefix));
    for (const course of old) {
      await http('POST', `/api/courses/${course.id}/archive`, { token: admin.token });
      const res = await http('DELETE', `/api/courses/${course.id}?confirm=DELETE`, { token: admin.token });
      expectStatus(res, [200, 204], `Suppression de "${course.title}"`);
    }
    console.log(`        ${old.length} cours supprime(s)`);
  });
}

// ================================================================ INSTRUCTEUR
section('INSTRUCTEUR 1. Creation des cours, modules et QCM');
for (const course of COURSES) {
  await step(`Creer le cours "${course.key}" (brouillon)`, async () => {
    const res = await http('POST', '/api/courses', {
      token: instructor.token,
      body: { title: course.title, description: course.description, category: course.category, level: 'Debutant', durationMinutes: 30, price: 0 }
    });
    expectStatus(res, [200, 201], 'Creation du cours');
    assert(res.json.status === 'Draft', `Statut initial attendu Draft, recu ${res.json.status}`);
    assert(res.json.isPublished === false, 'Un brouillon ne doit pas etre publie.');
    course.id = res.json.id;
  });

  await step(`Ajouter ${course.modules.length} modules a "${course.key}"`, async () => {
    assert(course.id, 'Cours non cree.');
    course.moduleIds = [];
    for (const [index, [title, description]] of course.modules.entries()) {
      const res = await http('POST', `/api/courses/${course.id}/modules`, {
        token: instructor.token,
        body: { title, description, durationMinutes: 10, order: index + 1 }
      });
      expectStatus(res, [200, 201], `Module ${index + 1}`);
    }
  });

  await step(`Ajouter ${course.questions.length} questions QCM a "${course.key}"`, async () => {
    assert(course.id, 'Cours non cree.');
    course.questionIds = [];
    for (const [text, options, correctAnswer] of course.questions) {
      const res = await http('POST', `/api/tests/${course.id}/questions`, {
        token: instructor.token, body: { text, options, correctAnswer, points: 1 }
      });
      expectStatus(res, [200, 201], `Question "${text}"`);
      course.questionIds.push(res.json.id);
    }
  });
}

section('INSTRUCTEUR 2. Controles de validation et droits');
const first = COURSES[0];
await step('Question avec une seule option refusee (400)', async () => {
  const res = await http('POST', `/api/tests/${first.id}/questions`, {
    token: instructor.token, body: { text: 'Question invalide ?', options: ['Seule option'], correctAnswer: 'Seule option', points: 1 }
  });
  expectStatus(res, 400, 'Question a une option');
});
await step('Bonne reponse absente des options refusee (400)', async () => {
  const res = await http('POST', `/api/tests/${first.id}/questions`, {
    token: instructor.token, body: { text: 'Question incoherente ?', options: ['A', 'B'], correctAnswer: 'C', points: 1 }
  });
  expectStatus(res, 400, 'Bonne reponse hors options');
});
await step('Un etudiant ne peut pas creer de cours (403)', async () => {
  const res = await http('POST', '/api/courses', {
    token: student.token, body: { title: `${prefix} interdit`, description: 'x', category: 'x', level: 'Debutant', durationMinutes: 1, price: 0 }
  });
  expectStatus(res, 403, 'Creation de cours par un etudiant');
});
await step('Un etudiant ne peut pas ajouter de question (403)', async () => {
  const res = await http('POST', `/api/tests/${first.id}/questions`, {
    token: student.token, body: { text: 'Triche ?', options: ['A', 'B'], correctAnswer: 'A', points: 1 }
  });
  expectStatus(res, 403, 'Ajout de question par un etudiant');
});
await step('Un anonyme ne peut pas creer de cours (401)', async () => {
  const res = await http('POST', '/api/courses', { body: { title: 'x', description: 'x', category: 'x', level: 'Debutant', durationMinutes: 1, price: 0 } });
  expectStatus(res, 401, 'Creation de cours anonyme');
});
await step('Soumission refusee tant que le cours est vide : verifie sur un cours sans module', async () => {
  const empty = await http('POST', '/api/courses', {
    token: instructor.token,
    body: { title: `${prefix} Cours vide ${runId}`, description: 'vide', category: `${prefix} Vide`, level: 'Debutant', durationMinutes: 5, price: 0 }
  });
  expectStatus(empty, [200, 201], 'Creation du cours vide');
  ctx.emptyCourseId = empty.json.id;
  const res = await http('POST', `/api/courses/${ctx.emptyCourseId}/submit-for-review`, { token: instructor.token });
  expectStatus(res, 400, 'Soumission sans module');
});

section('INSTRUCTEUR 3. Gestion des questions et modification du cours');
await step('L instructeur voit les bonnes reponses (vue gestion)', async () => {
  const res = await http('GET', `/api/tests/${first.id}/manage`, { token: instructor.token });
  expectStatus(res, 200, 'Vue gestion du QCM');
  assert(res.json.length === first.questions.length, `${first.questions.length} questions attendues, recu ${res.json.length}`);
  assert(res.json.every((q) => q.correctAnswer), 'La bonne reponse doit etre visible pour l instructeur.');
});
await step('Un etudiant ne voit pas la vue gestion (403)', async () => {
  const res = await http('GET', `/api/tests/${first.id}/manage`, { token: student.token });
  expectStatus(res, 403, 'Vue gestion par un etudiant');
});
await step('Modifier une question (points)', async () => {
  const [text, options, correctAnswer] = first.questions[3];
  const res = await http('PUT', `/api/tests/${first.id}/questions/${first.questionIds[3]}`, {
    token: instructor.token, body: { text, options, correctAnswer, points: 1 }
  });
  expectStatus(res, [200, 204], 'Modification de question');
});
await step('Modifier la description du cours', async () => {
  const details = await http('GET', `/api/courses/${first.id}`, { token: instructor.token });
  expectStatus(details, 200, 'Lecture du cours');
  const c = details.json;
  const res = await http('PUT', `/api/courses/${first.id}`, {
    token: instructor.token,
    body: { title: c.title, description: `${c.description} (modifie)`, category: c.category, level: c.level, durationMinutes: c.durationMinutes, thumbnailUrl: c.thumbnailUrl ?? '', price: c.price }
  });
  expectStatus(res, [200, 204], 'Modification du cours');
});

section('INSTRUCTEUR 4. Validation et publication');
for (const course of COURSES) {
  await step(`Soumettre "${course.key}" a la validation`, async () => {
    const res = await http('POST', `/api/courses/${course.id}/submit-for-review`, { token: instructor.token });
    expectStatus(res, 200, 'Soumission');
    assert(res.json.status === 'PendingReview', `Statut attendu PendingReview, recu ${res.json.status}`);
  });
}
await step('Un instructeur ne peut pas approuver son cours (403)', async () => {
  const res = await http('POST', `/api/courses/${first.id}/approve`, { token: instructor.token });
  expectStatus(res, 403, 'Approbation par un instructeur');
});
await step('Les cours sont dans la file de validation admin', async () => {
  const res = await http('GET', '/api/courses/pending', { token: admin.token });
  expectStatus(res, 200, 'File de validation');
  for (const course of COURSES) assert(res.json.some((item) => item.id === course.id), `Cours "${course.key}" absent de la file.`);
});
await step('Cours "geo" rejete avec motif puis resoumis', async () => {
  const geo = COURSES[1];
  const rejected = await http('POST', `/api/courses/${geo.id}/reject`, { token: admin.token, body: { reason: 'Test : ajouter une introduction.' } });
  expectStatus(rejected, 200, 'Rejet');
  assert(rejected.json.status === 'Rejected', 'Statut attendu Rejected.');
  const again = await http('POST', `/api/courses/${geo.id}/submit-for-review`, { token: instructor.token });
  expectStatus(again, 200, 'Resoumission');
});
for (const course of COURSES) {
  await step(`L admin approuve "${course.key}" (publication)`, async () => {
    const res = await http('POST', `/api/courses/${course.id}/approve`, { token: admin.token });
    expectStatus(res, 200, 'Approbation');
    assert(res.json.status === 'Approved' && res.json.isPublished === true, 'Le cours approuve doit etre publie.');
  });
}
await step('Les cours apparaissent dans le catalogue public', async () => {
  const res = await http('GET', '/api/courses');
  expectStatus(res, 200, 'Catalogue public');
  for (const course of COURSES) assert(res.json.some((item) => item.id === course.id), `Cours "${course.key}" absent du catalogue.`);
});
await step('"Mes cours" de l instructeur contient les cours crees', async () => {
  const res = await http('GET', '/api/courses/mine', { token: instructor.token });
  expectStatus(res, 200, 'Mes cours');
  for (const course of COURSES) assert(res.json.some((item) => item.id === course.id), `Cours "${course.key}" absent de "mes cours".`);
});

// ================================================================ ETUDIANT
section('ETUDIANT 1. Decouverte du catalogue');
await step('Recherche d un cours par mot-cle', async () => {
  const res = await http('GET', `/api/courses/paged?search=${encodeURIComponent('Mathematiques : bases')}&pageSize=20`);
  expectStatus(res, 200, 'Recherche paginee');
  assert(res.json.items.some((item) => item.id === first.id), 'Le cours de maths doit etre retrouve par la recherche.');
});
await step('Le detail du cours affiche ses modules', async () => {
  const res = await http('GET', `/api/courses/${first.id}`, { token: student.token });
  expectStatus(res, 200, 'Detail du cours');
  const modules = res.json.modules ?? [];
  assert(modules.length === first.modules.length, `${first.modules.length} modules attendus, recu ${modules.length}`);
  first.moduleIds = modules.sort((a, b) => a.order - b.order).map((m) => m.id);
});
await step('Le QCM est interdit tant que l etudiant n est pas inscrit (403)', async () => {
  const res = await http('GET', `/api/tests/${first.id}`, { token: student.token });
  expectStatus(res, 403, 'Lecture du QCM avant inscription');
});

section('ETUDIANT 2. Inscription');
const sessionId = randomUUID();
await step('S inscrire gratuitement au cours de maths', async () => {
  const res = await http('POST', '/api/progress/enroll', { token: student.token, body: { courseId: first.id, sessionId, plan: 'Free', amountPaid: 0 } });
  expectStatus(res, 200, 'Inscription');
});
await step('Le statut d inscription est vrai', async () => {
  const res = await http('GET', `/api/courses/${first.id}/enrollment-status`, { token: student.token });
  expectStatus(res, 200, 'Statut d inscription');
  assert(res.json === true, 'Le statut doit etre true apres inscription.');
});
await step('Une seconde inscription ne provoque pas d erreur serveur', async () => {
  const res = await http('POST', '/api/progress/enroll', { token: student.token, body: { courseId: first.id, sessionId, plan: 'Free', amountPaid: 0 } });
  assert(res.status < 500, `Erreur serveur ${res.status} sur double inscription.`);
});
await step('S inscrire aussi au cours de geographie', async () => {
  const res = await http('POST', '/api/progress/enroll', { token: student.token, body: { courseId: COURSES[1].id, sessionId, plan: 'Free', amountPaid: 0 } });
  expectStatus(res, 200, 'Inscription geographie');
});

await step('Le QCM de l etudiant inscrit n expose pas les bonnes reponses', async () => {
  const res = await http('GET', `/api/tests/${first.id}`, { token: student.token });
  expectStatus(res, 200, 'Lecture du QCM');
  assert(res.json.length === first.questions.length, `${first.questions.length} questions attendues, recu ${res.json.length}`);
  assert(res.json.every((q) => !('correctAnswer' in q)), 'La bonne reponse ne doit pas etre exposee.');
});

section('ETUDIANT 3. Progression module par module');
await step('Aucun module commence au depart', async () => {
  const res = await http('GET', `/api/progress/course/${first.id}/modules`, { token: student.token });
  expectStatus(res, 200, 'Progression des modules');
  assert(res.json.every((m) => !m.isCompleted), 'Aucun module ne doit etre termine avant de commencer.');
});
await step('Module 1 : lecture partielle puis validation', async () => {
  const partial = await http('POST', '/api/progress/module', { token: student.token, body: { moduleId: first.moduleIds[0], positionSeconds: 120, watchedRatio: 0.4 } });
  expectStatus(partial, 200, 'Lecture partielle');
  const done = await http('POST', '/api/progress/module', { token: student.token, body: { moduleId: first.moduleIds[0], positionSeconds: 300, watchedRatio: 0.95, markCompleted: true } });
  expectStatus(done, 200, 'Validation du module 1');
});
await step('Module 2 : commence mais non termine', async () => {
  const res = await http('POST', '/api/progress/module', { token: student.token, body: { moduleId: first.moduleIds[1], positionSeconds: 60, watchedRatio: 0.3 } });
  expectStatus(res, 200, 'Lecture du module 2');
});
await step('La progression reflete 1 termine, 1 en cours, 1 non commence', async () => {
  const res = await http('GET', `/api/progress/course/${first.id}/modules`, { token: student.token });
  expectStatus(res, 200, 'Progression des modules');
  const byId = Object.fromEntries(res.json.map((m) => [m.moduleId, m]));
  assert(byId[first.moduleIds[0]]?.isCompleted === true, 'Le module 1 doit etre termine.');
  assert(byId[first.moduleIds[1]] && byId[first.moduleIds[1]].isCompleted === false, 'Le module 2 doit etre en cours.');
  assert(!byId[first.moduleIds[2]], 'Le module 3 ne doit pas encore avoir de progression.');
  assert(byId[first.moduleIds[1]].lastPositionSeconds === 60, 'La position de reprise du module 2 doit etre 60 s.');
});
await step('La completion est irreversible (retour au debut)', async () => {
  const res = await http('POST', '/api/progress/module', { token: student.token, body: { moduleId: first.moduleIds[0], positionSeconds: 0, watchedRatio: 0.0 } });
  expectStatus(res, 200, 'Retour au debut');
  const after = await http('GET', `/api/progress/course/${first.id}/modules`, { token: student.token });
  const m1 = after.json.find((m) => m.moduleId === first.moduleIds[0]);
  assert(m1.isCompleted === true, 'Un module termine ne doit pas redevenir non termine.');
});
await step('Journaliser le temps passe sur le cours (activite)', async () => {
  for (const [actionType, durationSec] of [['video_watch', 420], ['module_completed', 0]]) {
    const res = await http('POST', '/api/progress/log', {
      token: student.token,
      body: { sessionId, courseId: first.id, actionType, durationSec, pageUrl: `/learn/${first.id}`, deviceType: 'desktop' }
    });
    expectStatus(res, 200, `Journal ${actionType}`);
  }
});

section('ETUDIANT 4. Parcours : ou en est l etudiant');
await step('"Mes inscriptions" liste les deux cours avec un pourcentage', async () => {
  const res = await http('GET', '/api/progress/enrollments', { token: student.token });
  expectStatus(res, 200, 'Inscriptions');
  for (const course of COURSES) {
    const row = res.json.find((item) => item.courseId === course.id);
    assert(row, `Le cours "${course.key}" doit figurer dans les inscriptions.`);
    assert(typeof row.progressPercent === 'number' && row.progressPercent >= 0 && row.progressPercent <= 100, 'Pourcentage de progression invalide.');
  }
  ctx.mathsProgress = res.json.find((item) => item.courseId === first.id).progressPercent;
});
await step('Le pourcentage du cours = modules termines / modules (1 sur 3 = 33 %)', async () => {
  assert(ctx.mathsProgress === 33, `Pourcentage attendu 33 (1 module termine sur 3), recu ${ctx.mathsProgress}`);
});
await step('"Reprendre" propose les cours commences', async () => {
  const res = await http('GET', '/api/progress/continue?limit=5', { token: student.token });
  expectStatus(res, 200, 'Reprendre');
  assert(res.json.some((item) => item.courseId === first.id), 'Le cours de maths doit etre propose pour reprendre.');
});
await step('Le tableau de bord donne XP, niveau et badges', async () => {
  const res = await http('GET', '/api/progress/dashboard', { token: student.token });
  expectStatus(res, 200, 'Tableau de bord');
  assert(typeof res.json.xp === 'number' && res.json.xp > 0, `XP attendu > 0, recu ${res.json.xp}`);
  assert(res.json.level >= 1, 'Niveau invalide.');
  const badge = res.json.badges.find((b) => b.code === 'first-course');
  assert(badge?.earned === true, 'Le badge "Premier cours" doit etre obtenu.');
});

section('ETUDIANT 5. Tests (QCM) et resultats');
async function passTest(course, answersFn) {
  const questions = await http('GET', `/api/tests/${course.id}`, { token: student.token });
  expectStatus(questions, 200, 'Lecture du QCM');
  const answers = {};
  questions.json.forEach((q, index) => {
    const original = course.questions.find(([text]) => text === q.text);
    answers[q.id] = answersFn(original, q, index);
  });
  const res = await http('POST', `/api/tests/${course.id}/submit`, { token: student.token, body: { sessionId: randomUUID(), answers } });
  expectStatus(res, 200, 'Soumission du QCM');
  return res.json;
}
const wrongOption = ([, options, correct]) => options.find((o) => o !== correct);
await step('Tentative 1 : toutes les reponses fausses -> echec 0 %', async () => {
  const result = await passTest(first, (original) => wrongOption(original));
  assert(result.passed === false, 'Le test doit etre echoue.');
  assert(result.percentage === 0 && result.score === 0, `Score attendu 0, recu ${result.score} (${result.percentage} %)`);
  assert(result.maxScore === first.questions.length, `Score maximum attendu ${first.questions.length}, recu ${result.maxScore}`);
});
await step('Tentative 2 : 2 bonnes reponses sur 4 -> echec 50 %', async () => {
  const result = await passTest(first, (original, q, index) => (index < 2 ? original[2] : wrongOption(original)));
  assert(result.passed === false, '50 % est sous le seuil de reussite (60 %).');
  assert(result.percentage === 50 && result.score === 2, `Score attendu 2/4, recu ${result.score}/${result.maxScore}`);
});
await step('Tentative 3 : toutes les reponses justes -> reussite 100 %', async () => {
  const result = await passTest(first, (original) => original[2]);
  assert(result.passed === true, 'Le test doit etre reussi.');
  assert(result.percentage === 100 && result.score === first.questions.length, `Score attendu 4/4, recu ${result.score}/${result.maxScore}`);
  assert(Array.isArray(result.details) && result.details.length === first.questions.length, 'Le detail correction doit lister chaque question.');
  assert(result.details.every((d) => d.isCorrect === true || d.correct === true || d.isCorrect === undefined), 'Toutes les reponses doivent etre marquees correctes.');
});
await step('Geographie : 2 bonnes sur 3 (67 %) -> reussite au seuil de 60 %', async () => {
  const geo = COURSES[1];
  const result = await passTest(geo, (original, q, index) => (index < 2 ? original[2] : wrongOption(original)));
  assert(result.passed === true, `67 % doit reussir (seuil 60 %), recu passed=${result.passed} (${result.percentage} %)`);
});
await step('Test d un cours non inscrit refuse', async () => {
  const res = await http('GET', `/api/tests/${ctx.emptyCourseId}`, { token: student.token });
  assert(res.status === 403 || res.status === 404, `Acces interdit attendu (403/404), recu ${res.status}`);
});

section('ETUDIANT 6. Historique, notifications et certificat');
await step('L historique contient les tentatives de QCM (Cassandra)', async () => {
  await new Promise((r) => setTimeout(r, 2000));
  const res = await http('GET', '/api/progress/history', { token: student.token });
  expectStatus(res, 200, 'Historique');
  const attempts = res.json.filter((a) => (a.actionType ?? a.ActionType) === 'quiz_attempt');
  assert(attempts.length >= 4, `Au moins 4 tentatives attendues, recu ${attempts.length}`);
});
await step('Les notifications contiennent les resultats de tests', async () => {
  const res = await http('GET', '/api/notifications', { token: student.token });
  expectStatus(res, 200, 'Notifications');
  const items = Array.isArray(res.json) ? res.json : (res.json.items ?? []);
  assert(items.some((n) => /Test réussi|Test termin/.test(n.title ?? '')), 'Une notification de resultat de test est attendue.');
});
await step('Le certificat est delivre apres reussite', async () => {
  const res = await http('GET', `/api/certificates/${first.id}`, { token: student.token });
  expectStatus(res, 200, 'Certificat');
  assert(res.json.courseTitle === first.title, 'Le certificat doit porter le titre du cours.');
  ctx.certificateId = res.json.certificateId ?? res.json.id ?? res.json.verificationCode;
});
await step('Le certificat PDF se telecharge', async () => {
  const res = await http('GET', `/api/certificates/${first.id}/pdf`, { token: student.token, raw: true });
  assert(res.status === 200, `PDF : statut ${res.status}`);
  assert((res.headers.get('content-type') ?? '').includes('pdf'), `Type attendu pdf, recu ${res.headers.get('content-type')}`);
  const bytes = Buffer.from(await res.arrayBuffer());
  assert(bytes.subarray(0, 4).toString() === '%PDF', 'Le contenu doit commencer par %PDF.');
});
await step('Le certificat est verifiable publiquement', async () => {
  assert(ctx.certificateId, 'Identifiant de certificat absent.');
  const res = await http('GET', `/api/certificates/verify/${ctx.certificateId}`);
  expectStatus(res, 200, 'Verification publique');
});
await step('Pas de certificat pour un cours non reussi (geographie sans test valide ne compte pas)', async () => {
  const res = await http('GET', `/api/certificates/${ctx.emptyCourseId}`, { token: student.token });
  assert(res.status !== 200, `Aucun certificat attendu pour un cours non suivi, recu ${res.status}`);
});

section('ETUDIANT 7. Avis');
await step('Deposer un avis note 5 etoiles', async () => {
  const res = await http('POST', `/api/reviews/course/${first.id}`, { token: student.token, body: { rating: 5, comment: `${prefix} Excellent cours de test ${runId}` } });
  expectStatus(res, [200, 201], 'Avis');
});
await step('La moyenne du cours est mise a jour', async () => {
  const res = await http('GET', `/api/reviews/course/${first.id}`);
  expectStatus(res, 200, 'Avis du cours');
  assert(res.json.totalReviews === 1 && res.json.averageRating === 5, `1 avis a 5 attendu, recu ${res.json.totalReviews} / ${res.json.averageRating}`);
});

// ================================================================ RETOUR INSTRUCTEUR
section('INSTRUCTEUR 5. Statistiques apres les tests de l etudiant');
await step('Analytics du QCM : 3 tentatives, 1 reussie', async () => {
  const res = await http('GET', `/api/tests/${first.id}/analytics`, { token: instructor.token });
  expectStatus(res, 200, 'Analytics du QCM');
  const s = res.json.summary ?? res.json;
  assert(s.totalAttempts === 3, `3 tentatives attendues, recu ${s.totalAttempts}`);
  assert(Math.round(s.passRate) === 33, `Taux de reussite attendu 33 %, recu ${s.passRate}`);
});
await step('La liste des etudiants inscrits contient l etudiant', async () => {
  const res = await http('GET', `/api/courses/${first.id}/students`, { token: instructor.token });
  expectStatus(res, 200, 'Etudiants inscrits');
  const list = Array.isArray(res.json) ? res.json : (res.json.items ?? []);
  assert(list.some((s) => (s.email ?? '').toLowerCase() === accounts.student.email.toLowerCase() || s.userId === student.userId), 'L etudiant doit etre dans la liste.');
  const row = list.find((s) => s.userId === student.userId);
  assert(row && row.progressPercent === 33, `Progression de l etudiant attendue 33 % (1 module sur 3), recue ${row?.progressPercent}`);
});
await step('Un autre instructeur/etudiant ne voit pas ces statistiques (403)', async () => {
  const res = await http('GET', `/api/tests/${first.id}/analytics`, { token: student.token });
  expectStatus(res, 403, 'Analytics par un etudiant');
});

// ---------------------------------------------------------------- nettoyage
if (cleanup) {
  section('NETTOYAGE');
  for (const id of [...COURSES.map((c) => c.id), ctx.emptyCourseId].filter(Boolean)) {
    await step(`Archiver puis supprimer le cours ${id.slice(0, 8)}`, async () => {
      await http('POST', `/api/courses/${id}/archive`, { token: admin.token });
      const res = await http('DELETE', `/api/courses/${id}?confirm=DELETE`, { token: admin.token });
      expectStatus(res, [200, 204], 'Suppression');
    });
  }
} else {
  console.log(`\nLes cours "${prefix}" ont ete conserves sur le site pour les parcourir (relancer avec --cleanup pour les supprimer).`);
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
