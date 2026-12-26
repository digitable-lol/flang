(() => {
  'use strict';
  const lang = document.documentElement.lang;
  const t = (ru,en)=>lang==='ru'?ru:en;
  const $ = id=>document.getElementById(id);
  const data = JSON.parse($('data').textContent);
  const examples = categoryExamples(t), saved = new Map();
  const root = document.querySelector('main');
  const sections = ['language','category'];
  const first = {language:'index',category:'base'};
  const known = Object.fromEntries(sections.map(key=>
    [key,new Set(data[key].flatMap(group=>group.items.map(row=>row.id)))]));
  let view, current, selected;
  function add(parent,tag,text) {
    const node=document.createElement(tag);
    if(text)node.textContent=text;
    parent.append(node);
    return node;
  }
  function link(parent,href,title) {
    const node=add(parent,'a',title);
    node.href=href;
    return node;
  }
  function note(parent,title,body) {
    const details=add(parent,'details');
    add(details,'summary',title);
    if(body)add(details,'p',body);
    return details;
  }
  function study(parent) {
    const box=add(parent,'div');
    box.className='study';
    return box;
  }
  function paragraph(parent,text,terms) {
    const line=add(parent,'p'), explanation=add(parent,'p');
    explanation.className='term';
    explanation.setAttribute('aria-live','polite');
    explanation.hidden=true;
    let last=0;
    for(const match of text.matchAll(/\{(\w+):([^{}]+)\}/g)) {
      line.append(text.slice(last,match.index));
      const button=add(line,'button',match[2]);
      button.title=terms[match[1]];
      button.onclick=()=>{
        explanation.hidden=!explanation.hidden&&explanation.textContent===button.title;
        explanation.textContent=button.title;
      };
      last=match.index+match[0].length;
    }
    line.append(text.slice(last));
    if(!last)explanation.remove();
  }
  function intro(parent,row) {
    if(!row.terms)return;
    const block=study(parent);
    paragraph(block,row.definition,row.terms);
    const why=note(block,t('Зачем это нужно','Why it matters'));
    paragraph(why,row.why,row.terms);
    paragraph(why,row.how,row.terms);
    paragraph(why,row.usage,row.terms);
    note(block,row.story[0],row.story[1]);
  }
  function exercise(parent,row,big,listing) {
    if(!row.example)return;
    const box=study(parent), ex=examples[row.id];
    const values=readValues(ex,saved.get(row.id))||ex.fields.map(f=>f.values.slice());
    add(box,'h3',row.example);
    add(box,'p',ex.task);
    const controls=add(box,'div');
    controls.className='controls';
    const selects=ex.fields.map((field,i)=>field.values.map((_,j)=>{
      const label=field.name+(field.values.length>1?'('+field.keys[j]+')':'');
      const select=add(add(controls,'label',label+' '),'select');
      for(const value of field.choices)add(select,'option',String(value));
      select.selectedIndex=field.choices.indexOf(values[i][j]);
      select.onchange=()=>{
        values[i][j]=field.choices[select.selectedIndex];
        update();
      };
      return select;
    }));
    const result=add(box,'output');
    result.setAttribute('aria-live','polite');
    const reset=add(box,'button',t('Сбросить','Reset'));
    reset.onclick=()=>{
      ex.fields.forEach((f,i)=>f.values.forEach((v,j)=>{
        values[i][j]=v;selects[i][j].selectedIndex=f.choices.indexOf(v);
      }));
      update();
    };
    const lab=link(box,'',t('Практика ↗','Practice ↗'));
    link(box,row.article,'nLab ↗');
    const code=add(box,'div');
    if(row.reading.length)add(box,'h3',t('Примеры','Worked examples'));
    for(const [name,body] of row.reading)note(box,name,body);
    const update=()=>{
      const rows=ex.check(values);
      const bad=rows.find(([,a,b])=>a!==b);
      result.textContent=bad?bad[0]+' · '+bad[1]+' ≠ '+bad[2]:
        '✓ '+ex.law+' · '+t('совпало ','matched ')+rows.length+'/'+rows.length;
      result.classList.toggle('bad',!!bad);
      const input=indices(ex,values);
      saved.set(row.id,input);
      lab.href='category-map.html#practice/'+row.id+'?v='+input;
      code.replaceChildren(listing({code:lessonProgram(row,values),language:'TypeScript'}));
    };
    update();
  }
  function route(){
    const [scope,...parts]=location.hash.slice(1).split('/');
    const key=sections.includes(scope)?scope:'language';
    const address=parts.join('/');
    const active=known[key].has(address)?address:first[key];
    const path='#'+key+'/'+active;
    if(location.hash!==path)history.replaceState(null,'',path);
    for(const name of sections){
      if(name===key)$(name).setAttribute('aria-current','page');
      else $(name).removeAttribute('aria-current');
    }
    $(key).setAttribute('href',path);
    $('lang').hash=path;
    $('back').href=key==='language'?(active==='index'?'index.html?view=handbook':active+'.html'):'category-map.html#'+
      (active.startsWith('m/')?'graph/'+active.slice(2):'associations/'+active);
    if(current===key){
      if(selected!==active)view.select(active);
      selected=active;
      return;
    }
    if(view)view.destroy();
    current=key;selected=active;
    view=window.DigitableAtlas.mount(root,{lang,groups:data[key],active,
      renderIntro:intro,renderExtra:exercise,
      renderCodeActions(bar,item){
        const emit=add(bar,'button',t('Другие языки','Generated code'));
        emit.className='open';emit.type='button';
        emit.setAttribute('aria-haspopup','dialog');
        emit.onclick=async()=>{
          const base=lang==='en'?'../':'./';
          emit.disabled=true;
          try{
            if(!window.флангСтраница)await import(base+'playground.js');
            window.флангСтраница.showGenerated(item.code,base,item.filename);
          }catch{emit.textContent=t('Повторить загрузку','Retry loading')}
          finally{emit.disabled=false}
        };
      },
      onSelect(id){selected=id;location.hash=key+'/'+id}
    });
  }
  window.addEventListener('hashchange',route);
  route();
})();
