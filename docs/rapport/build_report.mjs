// Genere docs/rapport/Rapport_EduPlatform.docx a partir de content.mjs.
//
//   cd docs/rapport && npm install        (une seule fois : installe la bibliotheque "docx")
//   node build_report.mjs
//
// Captures d'ecran : deposer une image PNG ou JPG nommee comme le "slug" de la page dans
// docs/rapport/captures/ (ex. web-accueil.png) puis relancer la commande : l'image remplace
// automatiquement le cadre vide.

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import {
  Document, Packer, Paragraph, TextRun, HeadingLevel, AlignmentType, LevelFormat, Table, TableRow,
  TableCell, WidthType, BorderStyle, ShadingType, ImageRun, Footer, PageNumber, TableOfContents,
  PageBreak, VerticalAlign, TableLayoutType, PageOrientation,
} from 'docx';
import * as C from './content.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const FIG = path.join(here, 'figures');
const CAP = path.join(here, 'captures');
const OUT = path.join(here, 'Rapport_EduPlatform.docx');

// ------------------------------------------------------------------ constantes de mise en page (A4)
const PAGE_W = 11906, PAGE_H = 16838, MARGIN = 1247;
const CONTENT_W = PAGE_W - 2 * MARGIN; // 9412
const FONT = 'Calibri';
const BLUE = '1E3A8A', GREY = '64748B', LIGHT = 'EEF2FF', LINE = 'CBD5E1';

// ------------------------------------------------------------------ utilitaires texte
// Mini-balisage : **gras** et `code`
function runs(text, base = {}) {
  const out = [];
  const re = /(\*\*[^*]+\*\*|`[^`]+`)/g;
  let last = 0, m;
  while ((m = re.exec(text)) !== null) {
    if (m.index > last) out.push(new TextRun({ text: text.slice(last, m.index), ...base }));
    const tok = m[0];
    if (tok.startsWith('**')) out.push(new TextRun({ text: tok.slice(2, -2), bold: true, ...base }));
    else out.push(new TextRun({ text: tok.slice(1, -1), font: 'Consolas', size: (base.size ?? 22) - 2, ...base }));
    last = m.index + tok.length;
  }
  if (last < text.length) out.push(new TextRun({ text: text.slice(last), ...base }));
  return out;
}

const p = (text, o = {}) => new Paragraph({
  spacing: { after: 120, line: 288 }, alignment: AlignmentType.JUSTIFIED, ...o,
  children: runs(text, o.run ?? {}),
});
const bullet = (text, keepNext = false) => new Paragraph({
  numbering: { reference: 'bullets', level: 0 }, spacing: { after: 60, line: 276 }, keepNext, children: runs(text),
});
const numbered = (text) => new Paragraph({
  numbering: { reference: 'steps', level: 0 }, spacing: { after: 60, line: 276 }, children: runs(text),
});
const h1 = (text) => new Paragraph({ heading: HeadingLevel.HEADING_1, pageBreakBefore: true, children: [new TextRun(text)] });
const h2 = (text) => new Paragraph({ heading: HeadingLevel.HEADING_2, children: [new TextRun(text)] });
const h3 = (text) => new Paragraph({ heading: HeadingLevel.HEADING_3, children: [new TextRun(text)] });
const caption_ = (text) => new Paragraph({
  alignment: AlignmentType.CENTER, spacing: { before: 60, after: 240 },
  children: [new TextRun({ text, italics: true, size: 20, color: GREY })],
});
const spacer = (after = 120) => new Paragraph({ spacing: { after }, children: [] });

// ------------------------------------------------------------------ tableaux
const border = { style: BorderStyle.SINGLE, size: 4, color: LINE };
const borders = { top: border, bottom: border, left: border, right: border };

function cell(text, width, o = {}) {
  const children = (Array.isArray(text) ? text : [text]).map((t) =>
    new Paragraph({ spacing: { after: 40, line: 264 }, alignment: o.align ?? AlignmentType.LEFT,
      children: runs(t, { size: o.size ?? 20, bold: o.bold, color: o.color }) }));
  return new TableCell({
    width: { size: width, type: WidthType.DXA }, borders, verticalAlign: VerticalAlign.TOP,
    margins: { top: 70, bottom: 70, left: 110, right: 110 },
    shading: o.fill ? { fill: o.fill, type: ShadingType.CLEAR, color: 'auto' } : undefined,
    children,
  });
}

function table(widths, header, rows) {
  const total = widths.reduce((a, b) => a + b, 0);
  return new Table({
    width: { size: total, type: WidthType.DXA }, columnWidths: widths, layout: TableLayoutType.FIXED,
    rows: [
      new TableRow({ tableHeader: true, cantSplit: true,
        children: header.map((h, i) => cell(h, widths[i], { bold: true, fill: BLUE, color: 'FFFFFF' })) }),
      ...rows.map((r, ri) => new TableRow({ cantSplit: true,
        children: r.map((t, i) => cell(t, widths[i], { fill: ri % 2 ? 'F8FAFC' : undefined, bold: i === 0 })) })),
    ],
  });
}

// ------------------------------------------------------------------ images
function pngSize(buf) { return { w: buf.readUInt32BE(16), h: buf.readUInt32BE(20) }; }
function jpgSize(buf) {
  let i = 2;
  while (i < buf.length) {
    if (buf[i] !== 0xff) { i++; continue; }
    const marker = buf[i + 1];
    if (marker >= 0xc0 && marker <= 0xc3) return { h: buf.readUInt16BE(i + 5), w: buf.readUInt16BE(i + 7) };
    i += 2 + buf.readUInt16BE(i + 2);
  }
  return { w: 4, h: 3 };
}
function figure(file, maxWidthPx = 600) {
  const buf = fs.readFileSync(file);
  const isPng = file.toLowerCase().endsWith('.png');
  const { w, h } = isPng ? pngSize(buf) : jpgSize(buf);
  const width = maxWidthPx;
  return new Paragraph({
    alignment: AlignmentType.CENTER, keepNext: true, spacing: { before: 120, after: 60 },
    children: [new ImageRun({ type: isPng ? 'png' : 'jpg', data: buf, transformation: { width, height: Math.round((width * h) / w) },
      altText: { title: path.basename(file), description: path.basename(file), name: path.basename(file) } })],
  });
}

function findCapture(slug) {
  for (const ext of ['png', 'jpg', 'jpeg']) {
    const f = path.join(CAP, `${slug}.${ext}`);
    if (fs.existsSync(f)) return f;
  }
  return null;
}

let figNo = 0;
let capturesFound = 0, capturesTotal = 0;

function capturePlaceholder(page) {
  capturesTotal++;
  const file = findCapture(page.slug);
  const out = [];
  if (file) {
    capturesFound++;
    out.push(figure(file, page.slug.startsWith('mobile') ? 230 : 600));
  } else {
    const dash = { style: BorderStyle.DASHED, size: 8, color: '94A3B8' };
    const b = { top: dash, bottom: dash, left: dash, right: dash };
    const lines = [
      new Paragraph({ alignment: AlignmentType.CENTER, spacing: { before: 700, after: 80 },
        children: [new TextRun({ text: "CAPTURE D'ÉCRAN À INSÉRER", bold: true, size: 24, color: '475569' })] }),
      new Paragraph({ alignment: AlignmentType.CENTER, spacing: { after: 60 },
        children: [new TextRun({ text: `Page : ${page.name}   ·   Adresse : ${page.route}`, size: 20, color: '475569' })] }),
      new Paragraph({ alignment: AlignmentType.CENTER, spacing: { after: 700 },
        children: [new TextRun({ text: `Fichier attendu : docs/rapport/captures/${page.slug}.png`, size: 18, color: '94A3B8', font: 'Consolas' })] }),
    ];
    out.push(new Table({
      width: { size: CONTENT_W, type: WidthType.DXA }, columnWidths: [CONTENT_W], layout: TableLayoutType.FIXED,
      rows: [new TableRow({ cantSplit: true, children: [new TableCell({
        width: { size: CONTENT_W, type: WidthType.DXA }, borders: b, children: lines,
        shading: { fill: 'F8FAFC', type: ShadingType.CLEAR, color: 'auto' } })] })],
    }));
  }
  figNo++;
  out.push(caption_(`Figure ${figNo} — ${page.name}`));
  return out;
}

// ------------------------------------------------------------------ construction du contenu
// Le contenu est decoupe en sections : portrait par defaut, paysage pour les grands schemas.
const segs = [];
let cur = [];
segs.push({ orient: 'portrait', children: cur });
const body = { push: (...x) => cur.push(...x) };
function landscapeFigure(file, caption, intro) {
  figNo++;
  segs.push({ orient: 'landscape', children: [
    new Paragraph({ spacing: { after: 80 }, children: [new TextRun({ text: intro, size: 20, color: GREY, italics: true })] }),
    figure(file, 930),
    caption_(`Figure ${figNo} — ${caption}`),
  ] });
  cur = [];
  segs.push({ orient: 'portrait', children: cur });
}

// ---- Remerciements
body.push(new Paragraph({ heading: HeadingLevel.HEADING_1, pageBreakBefore: false, children: [new TextRun('Remerciements')] }));
C.thanks.forEach((t) => body.push(p(t)));

// ---- Sommaire
body.push(new Paragraph({ pageBreakBefore: true, spacing: { after: 200 },
  children: [new TextRun({ text: 'Table des matières', bold: true, size: 36, color: BLUE, font: FONT })] }));
body.push(new TableOfContents('Table des matières', { hyperlink: true, headingStyleRange: '1-2' }));
body.push(p('Dans Word : clic droit sur le sommaire puis « Mettre à jour les champs » pour afficher les numéros de page.',
  { run: { italics: true, size: 18, color: GREY }, alignment: AlignmentType.LEFT, spacing: { before: 200 } }));

// ---- 1 Introduction
body.push(h1('1. Introduction générale'));
C.intro.forEach((t) => body.push(p(t)));

// ---- 2 Contexte
body.push(h1('2. Contexte, problématique et objectifs'));
body.push(h2('2.1. Contexte et problème identifié'));
C.context.paras.forEach((t) => body.push(p(t)));
body.push(h2('2.2. Besoins et objectifs'));
body.push(p('Le projet répond aux besoins suivants :'));
C.context.needs.forEach((t) => body.push(bullet(t)));

// ---- 3 Présentation fonctionnelle
body.push(h1('3. Présentation fonctionnelle'));
body.push(h2('3.1. Les trois profils'));
body.push(table([2000, CONTENT_W - 2000], ['Profil', 'Rôle dans la plateforme'], C.roles));
body.push(spacer(160));
body.push(h2('3.2. Fonctionnalités principales'));
body.push(table([2600, CONTENT_W - 2600], ['Fonctionnalité', 'Description'], C.features));

// ---- 4 Architecture
body.push(h1("4. Architecture de la solution"));
body.push(h2('4.1. Vue d\'ensemble'));
C.archIntro.forEach((t) => body.push(p(t)));
landscapeFigure(path.join(FIG, 'architecture-logique.png'), "Architecture logique d'EduPlatform",
  "Les clients passent par Nginx ; le site et l'API s'appuient sur des bibliothèques communes et sur plusieurs bases spécialisées.");
body.push(h2('4.2. Organisation du code'));
body.push(table([2700, CONTENT_W - 2700], ['Projet ou dossier', 'Rôle'], C.projects));
body.push(spacer(160));
body.push(h2('4.3. Choix de stockage des données'));
body.push(p("Plutôt qu'une seule base pour tout, chaque type de donnée est placé dans le système le mieux adapté (persistance polyglotte)."));
body.push(table([1900, 3300, CONTENT_W - 5200], ['Système', 'Données stockées', 'Pourquoi'], C.dataChoices));
body.push(spacer(160));
body.push(h2('4.4. Exemple de flux : le passage d\'un test'));
C.flowSteps.forEach((t) => body.push(numbered(t)));
body.push(h2('4.5. Déploiement en production'));
C.deployParas.forEach((t) => body.push(p(t)));
landscapeFigure(path.join(FIG, 'architecture-deploiement.png'), 'Architecture de déploiement',
  'Tous les services tournent en conteneurs sur un seul serveur ; seul Nginx est joignable depuis Internet.');

// ---- 5 Outils
body.push(h1('5. Langages, technologies et outils utilisés'));
body.push(p("Cette partie recense l'ensemble des langages, plateformes, bibliothèques et outils employés dans le projet, avec leur rôle dans EduPlatform et une courte description."));
const W5 = [2300, 2700, CONTENT_W - 5000];
C.toolGroups.forEach((g) => {
  body.push(h2(g.title));
  if (g.intro) body.push(p(g.intro));
  body.push(table(W5, ['Nom', 'Utilisation dans le projet', 'Description'], g.rows.map((r) => [r[0], r[1], r[2]])));
  body.push(spacer(160));
});

// ---- 6 Méthodes
body.push(h1('6. Méthodes et démarche de travail'));
body.push(p("Le projet a été conduit avec les méthodes suivantes. Chacune est décrite puis rattachée à ce qui a été fait dans EduPlatform."));
body.push(table([2800, CONTENT_W - 2800], ['Méthode', 'Description et application au projet'], C.methods));

// ---- 7 Recette
body.push(h1('7. Tests et recette finale'));
body.push(h2('7.1. Ce qui a été testé'));
body.push(table([2800, CONTENT_W - 2800], ['Niveau de test', 'Contenu et résultat'], C.testSummary));
body.push(spacer(160));
body.push(h2('7.2. Défauts trouvés et corrigés'));
body.push(p("Les tests automatiques et les parcours en interface ont fait apparaître les défauts suivants, tous corrigés, redéployés puis revérifiés avant la soutenance."));
body.push(table([1500, 3900, CONTENT_W - 5400], ['Type', 'Défaut constaté', 'Correction'], C.defects));

// ---- 8 Pages
body.push(h1("8. Pages de l'application"));
body.push(p("Chaque page est présentée avec son adresse, le profil qui y accède et son rôle. Les captures ont été prises sur le site en production (https://srv2324033.hstgr.cloud). Lorsqu'une capture n'est pas disponible, un cadre vide indique le fichier à déposer dans docs/rapport/captures/ avant de régénérer le rapport."));
C.pageGroups.forEach((g) => {
  body.push(h2(g.title));
  g.pages.forEach((pg, idx) => {
    body.push(h3(pg.name));
    body.push(p(`**Adresse :** \`${pg.route}\`   ·   **Profil :** ${pg.role}`, { alignment: AlignmentType.LEFT, spacing: { after: 60 }, keepNext: true }));
    body.push(p(pg.desc, { spacing: { after: 60 }, keepNext: true }));
    pg.items.forEach((it) => body.push(bullet(it, true)));
    body.push(new Paragraph({ spacing: { after: 60 }, keepNext: true, children: [] }));
    capturePlaceholder(pg).forEach((x) => body.push(x));
  });
});

// ---- 9 Limites
body.push(h1('9. Limites actuelles et perspectives'));
body.push(h2('9.1. Limites actuelles'));
body.push(table([2400, CONTENT_W - 2400], ['Sujet', 'Situation'], C.limits));
body.push(spacer(160));
body.push(h2('9.2. Perspectives'));
C.perspectives.forEach((t) => body.push(bullet(t)));

// ---- 10 Conclusion
body.push(h1('10. Conclusion'));
C.conclusion.forEach((t) => body.push(p(t)));

// ---- Annexes
body.push(h1('Annexes'));
body.push(h2('A. Informations de référence'));
body.push(table([2600, CONTENT_W - 2600], ['Élément', 'Valeur'], [
  ['Site en production', C.meta.url],
  ['Dépôt du code', C.meta.repo],
  ['Application mobile', 'APK Android construit avec l\'adresse du serveur de production'],
]));
body.push(spacer(160));
body.push(h2('B. Commandes utiles'));
body.push(table([3300, CONTENT_W - 3300], ['Action', 'Commande'], C.commands.map(([a, c]) => [a, '`' + c + '`'])));
body.push(spacer(160));
body.push(h2('C. Glossaire'));
body.push(table([2200, CONTENT_W - 2200], ['Terme', 'Définition'], C.glossary));

// ------------------------------------------------------------------ page de titre
const titlePage = [
  new Paragraph({ spacing: { before: 2600, after: 0 }, alignment: AlignmentType.CENTER, children: [] }),
  new Paragraph({ alignment: AlignmentType.CENTER, spacing: { after: 120 },
    children: [new TextRun({ text: C.meta.kind.toUpperCase(), size: 26, color: GREY, bold: true, characterSpacing: 60 })] }),
  new Paragraph({ alignment: AlignmentType.CENTER, spacing: { before: 200, after: 120 },
    border: { bottom: { style: BorderStyle.SINGLE, size: 12, color: BLUE, space: 12 } },
    children: [new TextRun({ text: C.meta.title, size: 96, bold: true, color: BLUE })] }),
  new Paragraph({ alignment: AlignmentType.CENTER, spacing: { before: 240, after: 1800 },
    children: [new TextRun({ text: C.meta.subtitle, size: 32, color: '334155' })] }),
  ...C.meta.fields.map(([k, v]) => new Paragraph({ alignment: AlignmentType.CENTER, spacing: { after: 140 }, children: [
    new TextRun({ text: `${k} : `, bold: true, size: 24, color: '334155' }),
    new TextRun({ text: v, size: 24, highlight: v.startsWith('[') ? 'yellow' : undefined }),
  ] })),
  new Paragraph({ alignment: AlignmentType.CENTER, spacing: { before: 1400 },
    children: [new TextRun({ text: C.meta.url, size: 22, color: GREY })] }),
];

// ------------------------------------------------------------------ document
const heading = (size, color, before, after) => ({
  run: { font: FONT, size, bold: true, color },
  paragraph: { spacing: { before, after }, keepNext: true, keepLines: true },
});

const makeFooter = () => new Footer({ children: [new Paragraph({ alignment: AlignmentType.CENTER, children: [
  new TextRun({ text: `${C.meta.title} — ${C.meta.kind}   ·   Page `, size: 18, color: GREY }),
  new TextRun({ children: [PageNumber.CURRENT], size: 18, color: GREY }) ] })] });

const doc = new Document({
  creator: 'EduPlatform', title: `${C.meta.title} — ${C.meta.kind}`,
  description: C.meta.subtitle,
  features: { updateFields: true },
  styles: {
    default: { document: { run: { font: FONT, size: 22 } } },
    paragraphStyles: [
      { id: 'TOC1', name: 'toc 1', basedOn: 'Normal', next: 'Normal', run: { size: 21, bold: true },
        paragraph: { spacing: { before: 60, after: 20 } } },
      { id: 'TOC2', name: 'toc 2', basedOn: 'Normal', next: 'Normal', run: { size: 19 },
        paragraph: { spacing: { before: 0, after: 10 }, indent: { left: 280 } } },
      { id: 'Heading1', name: 'Heading 1', basedOn: 'Normal', next: 'Normal', quickFormat: true, run: heading(36, BLUE).run,
        paragraph: { ...heading(36, BLUE, 0, 240).paragraph, outlineLevel: 0,
          border: { bottom: { style: BorderStyle.SINGLE, size: 8, color: BLUE, space: 4 } } } },
      { id: 'Heading2', name: 'Heading 2', basedOn: 'Normal', next: 'Normal', quickFormat: true, run: heading(28, '1D4ED8').run,
        paragraph: { ...heading(28, '1D4ED8', 280, 120).paragraph, outlineLevel: 1 } },
      { id: 'Heading3', name: 'Heading 3', basedOn: 'Normal', next: 'Normal', quickFormat: true, run: heading(24, '334155').run,
        paragraph: { ...heading(24, '334155', 240, 80).paragraph, outlineLevel: 2 } },
    ],
  },
  numbering: { config: [
    { reference: 'bullets', levels: [{ level: 0, format: LevelFormat.BULLET, text: '•', alignment: AlignmentType.LEFT,
      style: { paragraph: { indent: { left: 640, hanging: 320 } } } }] },
    { reference: 'steps', levels: [{ level: 0, format: LevelFormat.DECIMAL, text: '%1.', alignment: AlignmentType.LEFT,
      style: { paragraph: { indent: { left: 640, hanging: 360 } } } }] },
  ] },
  sections: [
    { properties: { page: { size: { width: PAGE_W, height: PAGE_H }, margin: { top: MARGIN, bottom: MARGIN, left: MARGIN, right: MARGIN } } },
      children: titlePage },
    ...segs.map((seg, i) => {
      const land = seg.orient === 'landscape';
      return {
        properties: { page: {
          size: land ? { width: PAGE_W, height: PAGE_H, orientation: PageOrientation.LANDSCAPE } : { width: PAGE_W, height: PAGE_H },
          margin: land ? { top: 800, bottom: 900, left: 1000, right: 1000 } : { top: MARGIN, bottom: MARGIN + 200, left: MARGIN, right: MARGIN },
          ...(i === 0 ? { pageNumbers: { start: 1 } } : {}),
        } },
        footers: { default: makeFooter() },
        children: seg.children,
      };
    }),
  ],
});

const buf = await Packer.toBuffer(doc);
fs.writeFileSync(OUT, buf);
console.log(`Rapport ecrit : ${OUT} (${Math.round(buf.length / 1024)} Ko)`);
console.log(`Captures d'ecran trouvees : ${capturesFound} sur ${capturesTotal}`);
