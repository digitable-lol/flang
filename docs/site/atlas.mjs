import { readFileSync, writeFileSync } from 'node:fs';
import { join, posix } from 'node:path';
import { categoryExamples, indices, readValues } from './category-practice.mjs';
import { lessonProgram } from './category-map.mjs';

const asset = name => readFileSync(new URL(name,import.meta.url),'utf8');
const entities = {amp:'&',lt:'<',gt:'>',quot:'"',apos:"'",'#39':"'",nbsp:' '};
function plain(html) {
  return html.replace(/<[^>]*>/g,'').replace(/&([a-z]+|#39);/g,(s,key)=>entities[key]??s).trim();
}
function local(address) { return address.replace(/^en\//,'') }
function slug(address) { return local(address).replace(/\.html$/,'') }

function handbook(pages, index, lang, translations) {
  const chapters = new Map(), nodes = new Map();
  const names = new Map(index.map(row=>[row[0], row]));
  for (const page of pages) {
    const { адрес:address, html } = page;
    if ((page.язык??'ru')!==lang || local(address)==='category-map.html') continue;
    const [, title, section,, headings] = names.get(address)??[];
    if (!title || !section) continue;
    const group=lang==='en'?(translations.get(section)??section):section;
    const paragraphs = Array.from(html.matchAll(/<p(?: [^>]*)?>([\s\S]*?)<\/p>/g), m=>plain(m[1]))
      .filter(s=>s.length>30 && s.length<650 && !s.includes('↗'));
    const samples = [...html.matchAll(/<pre class="lang-([a-z]+)"([^>]*)><code>([\s\S]*?)<\/code><\/pre>/g)]
      .map(([,language,attrs,text])=>({language,code:plain(text),filename:/data-caption="([^."]+[.]flang)"/u.exec(attrs)?.[1]}))
      .filter(s=>s.code && s.code.length<2500 && !['playground','text','mermaid'].includes(s.language));
    const whole = s=>s.language==='flang' && /^(?:модуль|module|категория|category)\s/m.test(s.code);
    const sample = samples.find(whole)??samples.find(s=>s.language==='flang')??samples[0];
    const play = sample && whole(sample)
      ? 'playground.html#text='+Buffer.from(sample.code).toString('base64url') : undefined;
    const links = Array.from(html.matchAll(/<a [^>]*href="([^"#?]+\.html)(?:[#?][^"]*)?"/g),
      m=>posix.join(posix.dirname(address),m[1]));
    const row = {id:slug(address),title,href:local(address),...sample,play,
      action:lang==='ru'?'Читать главу':'Read chapter',
      summary:paragraphs[0]||headings,body:paragraphs[1],links};
    if (!chapters.has(group)) chapters.set(group,{title:group,items:[]});
    chapters.get(group).items.push(row);
    nodes.set(address,row);
  }
  for(const [address,row] of nodes) {
    row.related = [...new Set(row.links.filter(a=>a!==address && nodes.has(a)).map(slug))];
    delete row.links;
  }
  return [...chapters.values()];
}

// Worked examples adapted from the category handbook in revision 893ae49867.
const readings=JSON.parse(asset('atlas-reading.json'));
function categoryGroups({groups,modules,guide,stories},lang) {
  const t = (ru,en)=>lang==='ru'?ru:en;
  const examples = categoryExamples(t);
  if(readings.some(([key])=>!examples[key]))throw Error('Unknown reading topic');
  const output = groups.map(([id,ru,en])=>{
    const title = t(ru,en), lesson = guide.lessons[id], example = examples[id];
    const [summary,why,definition,how,usage] = lesson[lang];
    const story = stories[id][lang], related = new Set([lesson.next]);
    const terms = {};
    for(const text of lesson[lang]) {
      for(const [,key] of text.matchAll(/\{(\w+):/g)) {
        const term=guide.terms[key];
        terms[key]=term[lang];
        if(term.topic!==id)related.add(term.topic);
      }
    }
    const items = modules.filter(m=>m.topic===id).map(m=>{
      const links=m.links.map(i=>modules[i]);
      const first=m.entries.find(([kind])=>kind==='определение'||kind==='структура')??m.entries[0];
      return {id:'m/'+m.path,title:m.title,href:'category-map.html#graph/'+m.path,
        action:t('Все объявления','All declarations'),language:m.path+'.ttsrc',
        summary:m.entries.slice(0,3).map(([,name])=>name).join(' · '),code:first?.[3],
        related:[id,...links.map(other=>'m/'+other.path)]};
    });
    const reading=readings.filter(([key])=>key===id)
      .map(([,ruTitle,ruBody,enTitle,enBody])=>t([ruTitle,ruBody],[enTitle,enBody]));
    const main = {id,title,reading,summary:summary.replace(/\{\w+:([^{}]+)\}/g,'$1'),terms,why,definition,how,usage,example:example.name,
      names:lesson.names,test:lesson.test,story:story.slice(0,2),
      article:'https://ncatlab.org/nlab/show/'+example.ref,
      href:'category-map.html#associations/'+id,action:t('Разобрать на схеме','Open diagram'),
      related:['m/'+example.path,...related,...items.map(m=>m.id)]};
    return {title,items:[main,...items]};
  });
  return output;
}

export function writeAtlas(output,pages,index,categories,mark,icon,translations) {
  const courses=JSON.parse(asset('atlas-links.json'));
  const unused=new Set(Object.entries(courses).flatMap(([scope,index])=>
    Object.keys(index).map(key=>scope+'/'+key)));
  const ui = asset('atlas.js'), app = asset('atlas-view.js'), style = asset('atlas.css') + '\n' + asset('generated.css');
  for(const lang of ['ru','en']) {
    const ru=lang==='ru', t=(a,b)=>ru?a:b;
    const data={language:handbook(pages,index,lang,translations),category:categoryGroups(categories,lang)};
    for(const [scope,groups] of Object.entries(data)) {
      const items=groups.flatMap(g=>g.items), ids=new Set(items.map(i=>i.id));
      if(!ids.size || ids.size!==items.length) throw Error('Empty or repeated atlas ids');
      for(const {items:rows} of groups)for(const item of rows) {
        unused.delete(scope+'/'+item.id);
        if(scope==='language'&&item.id==='index')item.href='index.html?view=handbook';
        const readings=courses[scope]?.[item.id]??(scope==='category'?courses.category?.[rows[0].id]:null);
        if(readings?.length)item.courses=readings.map(source=>{
          const href=ru?source.href:source.hrefEn||source.href;
          const url=new URL(href);
          if(url.username||url.password||url.origin!=='https://courses.digitable.life'||!source[lang])throw Error('Invalid Courses link for '+item.id);
          return {href:url.href,title:source[lang]};
        });
        if(item.related.some(id=>!ids.has(id))) throw Error('Broken atlas link at '+item.id);
      }
    }
    const json=JSON.stringify(data).replaceAll('<','\\u003c');
    const page = `<!doctype html>
<html lang="${lang}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>${t('Атлас','Atlas')} · flang</title>
<link rel="icon" href="${icon}">
<style>${style}</style>
</head>
<body>
<header>
  <a class="brand" href="#language/index">${mark}flang</a>
  <nav aria-label="${t('Раздел','Section')}">
    <a id="language" href="#language/index">${t('Язык','Language')}</a>
    <a id="category" href="#category/base">${t('Теория категорий','Category theory')}</a>
  </nav>
  <a id="back" href="index.html?view=handbook">${t('Справочник','Handbook')} ↗</a>
  <a id="lang" href="${t('en/','../')}atlas.html">${t('EN','RU')}</a>
</header>
<main><noscript><a href="index.html?view=handbook">${t('Открыть текстовую версию','Read the text edition')}</a></noscript></main>
<script type="application/json" id="data">${json}</script>
<script>${ui}</script>
<script>
${categoryExamples}
${indices}
${readValues}
${lessonProgram}
${app}
</script>
</body>
</html>`;
    writeFileSync(join(output,ru?'':'en','atlas.html'),page);
  }
  if(unused.size)throw Error('Unknown course topics '+[...unused].join(', '));
}
