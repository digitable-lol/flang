import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { categoryExamples, changedExample, verifyExamples, readValues, indices, scoreStory, verifyStories } from './category-practice.mjs';

const groups = [
  ['base', 'Категории', 'Categories', 510, 223, 0],
  ['examples', 'Группоиды и моноиды', 'Groupoids and monoids', 121, 218, 0],
  ['functors', 'Функторы', 'Functors', 713, 221, 0],
  ['free', 'Свободные категории', 'Free categories', 928, 85, 0],
  ['nerve', 'Нерв и условия Сегала', 'Nerve and Segal maps', 1121, 68, 0],
  ['internal', 'Внутренние категории', 'Internal categories', 317, 226, 1],
  ['monoidal', 'Моноидальные категории', 'Monoidal categories', 302, 70, 1],
  ['enriched', 'Обогащение', 'Enrichment', 705, 64, 1],
  ['tannaka', 'Реконструкция', 'Reconstruction', 97, 82, 1],
  ['karoubi', 'Оболочка Каруби', 'Karoubi envelope', 937, 231, 1],
  ['two', '2-категории и бикатегории', '2-categories and bicategories', 512, 81, 1],
  ['span', 'Спаны', 'Spans', 503, 528, 1],
  ['limits', 'Пределы и копределы', 'Limits and colimits', 298, 383, 2],
  ['logic', 'Кванторы', 'Quantifiers', 1726, 380, 2],
  ['adjunction', 'Сопряжения', 'Adjunctions', 515, 372, 2],
  ['kan', 'Расширения Кана', 'Kan extensions', 694, 535, 2],
  ['monad', 'Монады', 'Monads', 304, 533, 2],
  ['big', 'Монадичность', 'Monadicity', 698, 381, 2],
  ['factorization', 'Факторизации', 'Factorizations', 93, 371, 2],
  ['grothendieck', 'Конструкция Гротендика', 'Grothendieck construction', 913, 527, 3],
  ['yoneda', 'Йонеда и Исбелл', 'Yoneda and Isbell', 925, 376, 3],
  ['types', 'Функторы в типы', 'Type-valued functors', 1127, 217, 3],
  ['gabriel-ulmer', 'Габриэль — Ульмер', 'Gabriel–Ulmer', 1115, 538, 3],
  ['sheaf', 'Пучки', 'Sheaves', 1117, 376, 3],
  ['topos', 'Топосы', 'Toposes', 1327, 378, 3],
  ['higher', 'Квазикатегории', 'Quasi-categories', 1324, 82, 4],
  ['model', 'Модельные категории', 'Model categories', 108, 522, 4],
  ['localization', 'Локализация', 'Localization', 1322, 225, 4],
  ['profunctor', 'Профункторы', 'Profunctors', 1528, 77, 3],
  ['closed', 'Экспоненты', 'Exponentials', 1530, 224, 2],
  ['coend', 'Коконцы', 'Coends', 1528, 375, 3],
  ['comonad', 'Комонады', 'Comonads', 1530, 526, 2],
  ['derived', 'Производные категории', 'Derived categories', 1326, 525, 4],
];

function group(path) {
  const [dir] = path.split('/');
  if (/^(quantifiers|predicate-)/.test(dir)) return 'logic';
  if (/^open-/.test(dir)) return 'functors';
  if (dir==='endomorphism') return 'examples';
  if (/^sheaf-/.test(dir)) return 'sheaf';
  if (/^horn-/.test(dir)) return 'higher';
  if (/^(closed|comonad|coend|profunctor)(-|$)/.test(dir)) return dir.split('-')[0];
  if (/^(span|localization)(-|$)/.test(dir)) return dir.split('-')[0];
  if (/^(nerve|segal)/.test(dir)) return 'nerve';
  if (/^(bicategory|two-category)$/.test(dir)) return 'two';
  if (/^(simplicial|horn)$/.test(dir)) return 'higher';
  if (/^(sheaf|topology)$/.test(dir)) return 'sheaf';
  if (/^(derived|complex|cohomology|quasi-isomorphism)/.test(dir)) return 'derived';
  if (dir === 'topos' || dir === 'model') return dir;
  if (dir === 'isbell') return 'yoneda';
  if (path.includes('/')) return dir;
  if (/^(grothendieck|internal|enriched|free|karoubi)/.test(dir)) return dir.split('-')[0];
  if (/^(hom-|representable|yoneda|elements)/.test(dir)) return 'yoneda';
  if (/^(groupoid|core$|indiscrete|monoid-object|one-object|thin)/.test(dir)) return 'examples';
  if (/^(functor|natural-|whiskering|full-faithful|equivalence)/.test(dir)) return 'functors';
  if (/^(idempotent|retract-)/.test(dir)) return 'karoubi';
  if (dir === 'quiver-representation') return 'free';
  if (dir === 'types') return 'types';
  return 'base';
}

export function readCategories(root) {
  const dir = join(root, 'flang/tt/library/category');
  const files = readdirSync(dir, {recursive: true}).filter(f => f.endsWith('.ttsrc')).sort();
  const names = new Map();
  const modules = files.map((file, id) => {
    const path = file.slice(0, -6);
    const lines = readFileSync(join(dir, file), 'utf8').split(/\r?\n/);
    const title = lines.find(s => s.startsWith('модуль '))?.match(/«(.+)»/)?.[1];
    if (!title || names.has(title)) throw Error('Invalid category module ' + file);
    names.set(title, id);
    const links = [], entries = [];
    for (const [i, line] of lines.entries()) {
      const match = /^(теорема|определение|структура|индуктивный тип) «(.+?)»/.exec(line);
      if (match) {
        const excerpt = [];
        for (const row of lines.slice(i)) {
          if (!row.trim()) break;
          if (excerpt.length === 16) { excerpt.push('…'); break; }
          excerpt.push(row);
        }
        entries.push([match[1], match[2], i + 1, excerpt.join('\n')]);
      }
      else if (/^(теорема|определение|структура|индуктивный) /.test(line))
        throw Error('Unknown declaration in ' + file + ' on line ' + (i + 1));
      const link = /^подключить «(.+)»/.exec(line);
      if (link) links.push(link[1]);
    }
    const topic = group(path);
    if (!groups.some(g => g[0] === topic)) throw Error('Unknown category topic ' + topic);
    return {path,title,topic,links,entries};
  });
  for (const m of modules) m.links = m.links.filter(name => names.has(name)).map(name => names.get(name));
  for (const [key] of groups) if (!modules.some(m => m.topic === key)) throw Error('Empty topic ' + key);
  verifyExamples(groups, modules);
  const stories=JSON.parse(asset('category-stories.json'));
  verifyStories(groups,stories);
  for(const [id,{result:[path,title]}] of Object.entries(stories)){
    if(!modules.some(m=>m.path===path && m.topic===id && m.entries.some(([,name])=>name===title)))
      throw Error('Missing library result for '+id);
  }
  const guide=JSON.parse(asset('category-guide.json'));
  verifyGuide(groups,guide);
  return {groups,modules,stories,guide};
}

export function lessonProgram(lesson,values){
  const decl=values.map((row,i)=>{
    const one=row.length===1;
    const type=typeof row[0]+(one?'':'[]');
    return 'const '+lesson.names[i]+': '+type+' = '+JSON.stringify(one?row[0]:row)+';';
  });
  return [...decl,'',lesson.test,'console.log(ok);'].join('\n');
}

function verifyGuide(groups,{lessons,terms}){
  const examples=categoryExamples(a=>a);
  const known=id=>groups.some(([key])=>key===id);
  if(Object.keys(lessons).length!==groups.length)throw Error('Lesson count');
  for(const [id] of groups){
    const l=lessons[id], fields=examples[id].fields;
    if(!l||!known(l.next)||l.next===id||l.names.length!==fields.length||
       new Set(l.names).size!==fields.length||!l.test.includes('const ok: boolean'))
      throw Error('Invalid lesson for '+id);
    for(const lang of ['ru','en']){
      if(l[lang]?.length!==5||!l[lang].every(s=>s.trim()))throw Error('Missing lesson text for '+id);
      for(const line of l[lang]){
        const rest=line.replace(/\{(\w+):([^{}]+)\}/g,(_,key)=>{
          if(!terms[key]?.[lang]?.trim()||!known(terms[key].topic))throw Error('Unknown term '+key);
          return '';
        });
        if(/[{}]/.test(rest))throw Error('Invalid term in '+id+': '+rest);
      }
    }
  }
}

const asset = file => readFileSync(new URL(file, import.meta.url), 'utf8');

export function categoryPage(data, {language, commit, mark, icon, fallback}) {
  const ru = language === 'ru';
  const t = (a,b) => ru ? a : b;
  const title = t('Теория категорий', 'Category theory');
  const source = 'https://github.com/digitable-lol/flang/blob/' + (commit || 'main') + '/flang/tt/library/category/';
  const stories=Object.fromEntries(Object.entries(data.stories).map(([id,{start,solution,edit,result,ru,en}])=>
    [id,{start,solution,edit,result,lines:t(ru,en)}]));
  const localize=rows=>Object.fromEntries(Object.entries(rows).map(([id,{ru,en,...rest}])=>
    [id,{...rest,text:t(ru,en)}]));
  const guide={lessons:localize(data.guide.lessons),terms:localize(data.guide.terms)};
  const json = JSON.stringify({...data,guide,source,stories}).replaceAll('<','\\u003c');
  return `<!doctype html>
<html lang="${language}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${title} · flang</title>
<link rel="icon" href="${icon}">
<style>${asset('category-map.css')}</style>
</head>
<body>
<header>
  <a class="brand" data-doc href="index.html">${mark}flang</a>
  <h1>${title}</h1>
  <form role="search">
    <label for="q" aria-hidden="true">⌕</label>
    <input id="q" autocomplete="off" type="search" spellcheck="false"
      aria-label="${t('Поиск по библиотеке', 'Search library')}"
      placeholder="${t('Найти модуль или теорему', 'Find a module or theorem')}">
    <kbd>/</kbd>
  </form>
  <a id="atlas" data-doc href="atlas.html#category/base">${t('Атлас','Atlas')}</a>
  <a data-doc href="categories.html">${t('Справочник','Guide')}</a>
  <a id="language" hreflang="${t('en','ru')}" href="${t('en/', '../')}category-map.html">${t('EN','RU')}</a>
  <button id="theme" aria-label="${t('Сменить тему','Switch theme')}">◐</button>
</header>
<nav>
  <div id="trail"></div>
  <div class="tabs">
    <button id="graph" aria-pressed="true">${t('Граф','Graph')}</button>
    <button id="list" aria-pressed="false">${t('Список','List')}</button>
    <button id="associations" aria-pressed="false">${t('Урок','Lesson')}</button>
    <button id="practice" aria-pressed="false">${t('Практика','Practice')}</button>
  </div>
</nav>
<main>
  <div id="stage" tabindex="0" role="region" aria-label="${title}">
    <div id="world"><svg id="edges" aria-hidden="true"></svg><div id="nodes"></div></div>
    <div class="zoom">
      <button id="out" aria-label="${t('Отдалить','Zoom out')}">−</button>
      <button id="fit" title="${t('Вписать граф','Fit graph')}">100%</button>
      <button id="in" aria-label="${t('Приблизить','Zoom in')}">+</button>
    </div>
    <div id="key"></div>
    <div id="tip" hidden></div>
  </div>
  <aside id="panel" hidden></aside>
  <section id="lab" hidden></section>
  <section id="directory" hidden></section>
  <noscript>${fallback}</noscript>
</main>
<script type="application/json" id="data">${json}</script>
<script>(() => {\n${lessonProgram}\n${categoryExamples}\n${changedExample}\n${readValues}\n${indices}\n${scoreStory}\n${asset('category-map.js')}\n})();</script>
</body></html>`;
}
