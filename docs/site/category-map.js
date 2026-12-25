(() => {
  'use strict';
  const $ = id => document.getElementById(id);
  const { groups, modules, source, stories, guide } = JSON.parse($('data').textContent);
  const ru = document.documentElement.lang === 'ru';
  const t = (a,b) => ru ? a : b;
  const colors = ['var(--accent)','var(--violet)','var(--amber)','var(--blue)','var(--pink)'];
  const labels = [
    t('Основы','Foundations'), t('Структуры','Structures'),
    t('Универсальные свойства','Universal properties'), t('Представимость','Representability'),
    t('Гомотопии','Homotopy theory')
  ];
  const kinds = new Map([
    ['теорема',t('Теорема','Theorem')], ['определение',t('Определение','Definition')],
    ['структура',t('Структура','Structure')], ['индуктивный тип',t('Индуктивный тип','Inductive type')]
  ]);
  const topics = groups.map(([id, name, en, x, y, color]) => ({
    id, name: t(name,en), aliases: name+' '+en, x, y, color, members: []
  }));
  const byTopic = new Map(topics.map(g=>[g.id,g]));
  const byPath = new Map(modules.map((m,i)=>[m.path,i]));
  const stage = $('stage'), world = $('world'), panel = $('panel'), directory = $('directory'), q = $('q');
  const nodes = $('nodes'), edges = $('edges'), trail = $('trail');
  const make = (tag, cls, text) => {
    const n = document.createElement(tag);
    if (cls) n.className = cls;
    if (text !== undefined) n.textContent = text;
    return n;
  };
  const button = (text, run, cls) => {
    const b = make('button',cls,text);
    b.type = 'button';
    b.onclick = run;
    return b;
  };
  const link = (text,url,cls) => {
    const a=make('a',cls,text);
    a.href=url;
    a.target='_blank';
    a.rel='noopener';
    return a;
  };
  const norm = s => s.toLowerCase().replaceAll('ё','е');
  const clamp = (x,lo,hi) => Math.min(hi,Math.max(lo,x));
  const sourceURL = m => source + m.path + '.ttsrc';
  const colorOf = m => byTopic.get(m.topic).color;
  const near = (a,b) => a.links.includes(b.id) || b.links.includes(a.id);
  const meaning = new Map();
  for (const [i,m] of modules.entries()) {
    m.id=i;
    const topic = byTopic.get(m.topic);
    topic.members.push(m);
    m.reverse=[];
    m.words=norm([topic.aliases,m.path,m.title].join(' '));
  }
  for (const m of modules) for (const id of m.links) modules[id].reverse.push(m.id);
  const weight = (a,b) => {
    const key=[a.id,b.id].sort().join('/');
    if (!meaning.has(key)) meaning.set(key,a.members.reduce((n,m)=>n+b.members.filter(o=>near(m,o)).length,0));
    return meaning.get(key);
  };
  if (location.protocol==='file:') {
    for (const a of document.querySelectorAll('[data-doc]'))
      a.href='https://digitable-lol.github.io/flang/'+t('','en/')+a.getAttribute('href');
    $('language').href='https://digitable-lol.github.io/flang/'+t('en/','')+'category-map.html';
  }
  try { document.documentElement.dataset.theme=localStorage.getItem('flang-tema')||'dark'; } catch {}
  $('theme').onclick=()=>{
    const mode=document.documentElement.dataset.theme==='light'?'dark':'light';
    document.documentElement.dataset.theme=mode;
    try { localStorage.setItem('flang-tema',mode); } catch {}
  };

  let current=null, topic=null, mode='graph', filter='', kind='';
  let width=0, height=0, scale=1, initial=1, x=0, y=0;
  let points=[], wires=[], drag=false;
  const fingers = new Map();
  function transform(){
    world.style.transform='translate('+x+'px,'+y+'px) scale('+scale+')';
    const spacing=clamp(23*scale/initial,14,55);
    stage.style.backgroundSize=spacing+'px '+spacing+'px';
    stage.style.backgroundPosition=x+'px '+y+'px';
    $('fit').textContent=Math.round(100*scale/initial)+'%';
  }
  function fit(readable=false){
    const w=stage.clientWidth, h=stage.clientHeight-45;
    initial=Math.max(.31, Math.min(1.48,(w-8)/width, (h-6)/height));
    scale=readable ? Math.max(initial,Math.min(1,(w-8)/width)) : initial;
    x=(w-width*scale)/2;
    y=Math.max(0,(h-height*scale)/2)+4;
    transform();
  }
  function zoom(factor, cx=stage.clientWidth/2, cy=stage.clientHeight/2){
    const next=clamp(scale*factor,initial*.35,initial*5);
    x=cx-(cx-x)*next/scale;
    y=cy-(cy-y)*next/scale;
    scale=next;
    transform();
  }
  $('in').onclick=()=>zoom(1.26);
  $('out').onclick=()=>zoom(1/1.26);
  $('fit').onclick=()=>fit();
  stage.addEventListener('wheel', e=>{
    e.preventDefault();
    const rect=stage.getBoundingClientRect();
    zoom(Math.exp(-clamp(e.deltaY*(e.deltaMode===1?16:1),-200,200)*.002),e.clientX-rect.left,e.clientY-rect.top);
  },{passive:false});
  const focusPoint=()=>{
    const [a,b]=fingers.values(), box=stage.getBoundingClientRect();
    if(!b)return [a.x-box.left,a.y-box.top,0];
    return [(a.x+b.x)/2-box.left,(a.y+b.y)/2-box.top,Math.hypot(a.x-b.x,a.y-b.y)];
  };
  stage.addEventListener('pointerdown', e=>{
    if(e.button!==0 || e.target.closest('.zoom,#key'))return;
    if(!fingers.size)drag=false;
    fingers.set(e.pointerId,{x:e.clientX,y:e.clientY});
    if (fingers.size>1) drag=true;
  });
  stage.addEventListener('pointermove',e=>{
    if(!fingers.has(e.pointerId))return;
    const [ax,ay,d]=focusPoint();
    if(!drag && Math.hypot(e.clientX-fingers.get(e.pointerId).x,e.clientY-fingers.get(e.pointerId).y)<5)return;
    drag=true;
    stage.classList.add('dragging');
    $('tip').hidden=true;
    if(!stage.hasPointerCapture(e.pointerId))stage.setPointerCapture(e.pointerId);
    fingers.set(e.pointerId,{x:e.clientX,y:e.clientY});
    const [bx,by,r]=focusPoint();
    if(d>0)zoom(r/d,ax,ay);
    x+=bx-ax; y+=by-ay;
    transform();
  });
  function end(e){
    fingers.delete(e.pointerId);
    if (!fingers.size)stage.classList.remove('dragging');
  }
  for(const name of ['pointerup','pointercancel'])window.addEventListener(name,end);
  stage.addEventListener('click',e=>{
    if(drag && e.detail && !e.target.closest('.zoom')){e.stopPropagation();e.preventDefault();}
    drag=false;
  },true);

  function highlight(point) {
    for(const w of wires)w.el.classList.toggle('hot', !!point && (w.a===point||w.b===point));
    for(const p of points)p.el.classList.toggle('dim',!!point && p!==point &&
      !wires.some(w=>w.a===point&&w.b===p||w.b===point&&w.a===p));
  }
  function place(el,px,py,color) {
    el.style.left=px+'px'; el.style.top=py+'px'; el.style.setProperty('--c',colors[color]);
    nodes.append(el);
  }
  function wire(a,b){
    const path=document.createElementNS('http://www.w3.org/2000/svg','path');
    path.setAttribute('d','M'+a.x+' '+a.y+' L'+b.x+' '+b.y);
    path.setAttribute('class','wire');
    edges.append(path);
    wires.push({a,b,el:path});
  }
  function node(data, px, py, isTopic){
    const group=isTopic ? data : byTopic.get(data.topic);
    const color=group.color;
    const name=isTopic ? data.name : data.title;
    const el=button(isTopic?data.members.length:'',()=>open(isTopic?topicPath(data.id):data.path),'node');
    el.setAttribute('aria-label',name);
    if(!isTopic)el.classList.add('mod');
    if(data===current)el.classList.add('chosen');
    if(isTopic && (data.id==='base'||data.id==='functors'))el.classList.add('large');
    const caption=make('span','caption',name);
    el.append(caption);
    place(el,px,py,color);
    const p={el,x:px,y:py,data};
    points.push(p);
    el.onpointerenter=()=>{if(!fingers.size)highlight(p)};
    el.onpointerleave=()=>highlight(null);
    el.onfocus=()=>{if(el.matches(':focus-visible')){
      highlight(p);
      const box=el.getBoundingClientRect(), rect=stage.getBoundingClientRect();
      if(box.left<rect.left+50||box.right>rect.right-50||box.top<rect.top||box.bottom>rect.bottom-35){
        x=stage.clientWidth/2-px*scale;y=stage.clientHeight/2-py*scale;transform();
      }
    }};
    el.onblur=()=>highlight(null);
    return p;
  }
  function satellite(m,px,py){
    const dot=button('',()=>open(m.path),'sat');
    dot.tabIndex=-1;
    dot.setAttribute('aria-label',t('Модуль · ','Module · ')+m.title);
    place(dot,px,py,colorOf(m));
    dot.onpointerenter=()=>{
      if(fingers.size)return;
      const tip=$('tip'),box=dot.getBoundingClientRect(),frame=stage.getBoundingClientRect();
      tip.textContent=m.title;
      tip.hidden=false;
      tip.style.left=clamp(box.x-frame.x+10,5,frame.width-tip.offsetWidth-5)+'px';
      tip.style.top=clamp(box.y-frame.y-tip.offsetHeight-8,5,frame.height-tip.offsetHeight-5)+'px';
    };
    dot.onpointerleave=()=>$('tip').hidden=true;
  }
  function overview(narrow){
    const compact=['examples','base','functors','free','internal','enriched','tannaka','monoidal','karoubi','limits','adjunction','yoneda','factorization','kan','grothendieck','monad','big','types','span','two','nerve','model','sheaf','higher','localization','topos','gabriel-ulmer','derived','comonad','closed','profunctor','coend','logic'];
    const rows=Math.ceil(compact.length/3);
    width=narrow?522:1835;
    height=narrow?rows*159+12:638;
    for(const g of topics){
      const i=compact.indexOf(g.id);
      const row=Math.floor(i/3);
      const padding=row===rows-1?(rows*3-compact.length)*87:0;
      const cx=narrow ? 87+(i%3)*174+padding : g.x;
      const cy=narrow ? 58+row*159 : g.y;
      const p=node(g,cx,cy,true);
      if (narrow) {
        const label=p.el.querySelector('.caption');
        label.style.maxWidth='168px';
        label.style.fontSize='18px';
        label.style.overflowWrap='anywhere';
      }
      const n=g.members.length;
      g.members.forEach((m,k)=>{
        const layer=n>18 && k>=15;
        const count=n>18?(layer?n-15:15):n;
        const r=layer?49:(p.el.classList.contains('large')?39:34);
        const angle=Math.PI*1.5+(k-(layer?15:0)-(count-1)/2)*Math.min(.36,4.14/Math.max(1,count-1));
        satellite(m,cx+Math.cos(angle)*r,cy+Math.sin(angle)*r);
      });
    }
    const selected=new Set();
    for(const a of points){
      const choices=points.filter(b=>b!==a && weight(a.data,b.data)>0)
        .sort((b,c)=>distance(a,b)/Math.log(3+weight(a.data,b.data))-distance(a,c)/Math.log(3+weight(a.data,c.data)));
      for(const b of choices.slice(0,3)){
        const key=[a.data.id,b.data.id].sort().join('/');
        if(!selected.has(key)){selected.add(key);wire(a,b)}
      }
    }
  }
  function distance(a,b){return Math.hypot(a.x-b.x,a.y-b.y)}
  function moduleGraph(){
    const focus=current;
    const peers=focus ? [...new Set([...focus.links,...focus.reverse])].map(id=>modules[id]) : topic.members.slice();
    if(focus)peers.sort((a,b)=>Number(b.topic===focus.topic)-Number(a.topic===focus.topic)||
      Number(focus.links.includes(b.id))-Number(focus.links.includes(a.id)));
    const group=focus ? peers.slice(0,14) : peers;
    const count=group.length+(focus?1:0);
    const cols=clamp(Math.round(Math.sqrt(count*stage.clientWidth/Math.max(1,stage.clientHeight)*.72)),1,Math.min(7,count));
    const rows=Math.ceil(count/cols);
    width=cols*200;height=rows*134+28;
    const center=Math.floor(rows/2)*cols+Math.floor(cols/2);
    const slots=Array.from({length:count},(_,i)=>({
      x:100+(i%cols)*200+(Math.floor(i/cols)===rows-1?(cols*rows-count)*100:0),
      y:42+Math.floor(i/cols)*134
    }));
    if(focus)group.splice(Math.min(center,count-1),0,focus);
    group.forEach((m,k)=>node(m,slots[k].x,slots[k].y,false));
    for(const a of points)for(const b of points){
      if(a.data.id>=b.data.id || !near(a.data,b.data))continue;
      if(focus && a.data!==focus && b.data!==focus)continue;
      wire(a,b);
    }
  }
  const examples=categoryExamples(t);
  const lab=$('lab'), saved=new Map();
  const topicPath=id=>'topic/'+id;
  function play(module,group){
    open('practice/'+(module?.path||examples[group?.id||'base'].path));
  }
  function article(example){
    return link('nLab · '+decodeURIComponent(example.ref).replaceAll('+',' ')+' ↗',
      'https://ncatlab.org/nlab/show/'+example.ref,'article');
  }
  function excerpts(box,m,expanded=false) {
    const list=section(box,m.title,expanded);
    list.className='source';
    list.append(link(m.path+'.ttsrc ↗',sourceURL(m),'article'));
    declarations(list,m,m.entries);
  }

  // Node centres, then directed segments with a separate label position.
  const layouts={
    triangle:[[[88,210],[300,42],[512,210]],[[0,1,181,114],[1,2,419,114],[0,2,300,210]]],
    chain:[[[76,128],[300,128],[524,128]],[[0,1,188,128],[1,2,412,128]]],
    pair:[[[116,128],[484,128]],[[0,1,300,43,-114],[1,0,300,215,-114]]],
    square:[[[112,44],[488,44],[112,214],[488,214]],[[0,1,300,44],[0,2,112,129],[1,3,488,129],[2,3,300,214]]],
    lift:[[[112,44],[488,44],[112,214],[488,214]],[[0,1,300,44],[0,2,112,129],[1,3,488,129],[2,3,300,214],[2,1,300,129]]],
    fork:[[[300,42],[100,211],[500,211]],[[0,1,200,125],[0,2,400,125]]],
    pentagon:[[[78,148],[203,30],[397,30],[522,148],[300,258]],[[0,1,128,80],[1,2,300,30],[2,3,472,80],[0,4,170,205],[4,3,430,205]]]
  };
  function diagram(example, edit) {
    const [shape,names,labels]=example.diagram;
    const [nodes,edges]=layouts[shape];
    const svgTag=(tag,attrs,parent,text)=>{
      const s=document.createElementNS('http://www.w3.org/2000/svg',tag);
      for(const [k,v] of Object.entries(attrs))s.setAttribute(k,v);
      if(text!==undefined)s.textContent=text;
      if(parent)parent.append(s);
      return s;
    };
    const svg=svgTag('svg',{viewBox:'0 0 600 '+(shape==='pentagon'?290:258),class:'diagram'});
    const defs=svgTag('defs',{},svg);
    const marker=svgTag('marker',{id:'head',viewBox:'0 0 10 10',refX:9,refY:5,markerWidth:7,markerHeight:7,orient:'auto'},defs);
    svgTag('path',{d:'M0 0 L10 5 L0 10 Z',fill:'var(--muted)'},marker);
    const rect=(parent,x,y,w,h,cls,text)=>{
      svgTag('rect',{x:x-w/2,y:y-h/2,width:w,height:h,rx:h/2,class:cls},parent);
      return svgTag('text',{x,y:y+6,'text-anchor':'middle'},parent,text);
    };
    const widths=names.map(n=>Math.max(60,24+n.length*11));
    const captions=[];
    edges.forEach(([a,b,x,y,arc],k)=>{
      const [x0,y0]=nodes[a],[x1,y1]=nodes[b];
      const dx=x1-x0,dy=y1-y0;
      const end=(i,direction)=>{
        const d=Math.min((widths[i]*.5+5)/Math.abs(dx),26/Math.abs(dy));
        const [u,v]=nodes[i];
        return (u+direction*dx*d)+' '+(v+direction*dy*d);
      };
      const d=arc?'M'+x0+' '+(y0+Math.sign(y-y0)*25)+' Q300 '+(y+arc*.52*Math.sign(x1-x0))+' '+x1+' '+(y1+Math.sign(y-y1)*27):
        'M'+end(a,1)+' L'+end(b,-1);
      const edge=svgTag('g',{},svg);
      svgTag('title',{},edge,names[a]+' → '+names[b]+' · '+labels[k]);
      svgTag('path',{d,stroke:'var(--muted)','stroke-width':1.7,fill:'none','marker-end':'url(#head)'},edge);
      const i=example.fields.findIndex(f=>f.name===labels[k]);
      const text=rect(edge,x,y,i<0?Math.max(30,14+labels[k].length*12):
        Math.max(54,24+(labels[k].length+example.fields[i].values.join(',').length)*10),33,'edge',labels[k]);
      if(i<0)return;
      edge.setAttribute('class','editable');
      edge.onclick=()=>edit(i);
      captions.push(values=>{text.textContent=labels[k]+' '+values[i].join(',')});
    });
    const objects=nodes.map(([x,y],i)=>rect(svgTag('g',{},svg),x,y,widths[i],43,'object',names[i]));
    return {svg,paint(values){
      captions.forEach(fn=>fn(values));
      names.forEach((name,i)=>{
        const k=example.fields.findIndex(f=>f.name===name&&f.values.length===1);
        if(k>=0)objects[i].textContent=name+'='+values[k][0];
      });
    }};
  }

  function sketch(kind,k){
    const palette=[['#ee9958','#fff0d6','#a5b2c7'],['#eeb94f','#51c7a6','#699fea'],['#c6a5ff','#76b4fa','#f59f78']];
    const svg=document.createElementNS('http://www.w3.org/2000/svg','svg');
    svg.setAttribute('viewBox','0 0 96 76');
    svg.setAttribute('aria-hidden','true');
    function draw(d,fill='none',stroke='#222634',width=2.3){
      const p=document.createElementNS(svg.namespaceURI,'path');
      Object.entries({d,fill,stroke,'stroke-width':width,'stroke-linecap':'round','stroke-linejoin':'round'})
        .forEach(([key,v])=>p.setAttribute(key,v));
      svg.append(p);
    }
    const c=palette[kind][k];
    if(kind===0){
      draw('M18 37 L16 10 Q16 6 20 8 L36 19 Q48 15 60 19 L76 8 Q80 6 80 11 L78 36 C92 78 4 78 18 37Z',c);
      draw('M22 28 L21 15 L31 22 M74 28 L75 15 L65 22','#ef977e','none');
      if(k===1)draw('M20 33 Q40 17 45 38 Q42 55 27 49Z','#d79459','none');
      else draw('M40 20 L42 27 M48 19 V29 M56 20 L54 27','#22263422','#22263466',3);
      draw('M35 37 v4 M61 37 v4','none','#222634',4);
      draw('M44 45 H52 L48 49Z','#ba695a');
      draw('M48 49 Q44 55 40 51 M48 49 Q52 55 56 51 M26 46 L7 43 M25 51 L8 55 M70 46 L89 43 M71 51 L88 55');
    }else if(kind===1){
      draw('M29 43 L26 68 M67 43 L70 68 M34 38 L35 57 M62 38 L61 57','none',c,5);
      draw('M29 40 L26 14 Q26 7 34 7 H62 Q70 7 70 14 L67 40Z',c);
      draw('M35 16 H61 M36 23 H60','none','#ffffff80',4);
      draw('M29 35 H67 L76 44 V48 Q76 51 71 51 H25 Q20 51 20 48 V44Z',c);
      draw('M21 44 H75');
    }else{
      draw('M13 68 V23 L48 6 L83 23 V68Z',c);
      draw('M10 68 H86 M13 57 H83');
      if(k===0){
        draw('M27 48 V36 Q27 31 33 31 H63 Q69 31 69 36 V48 M27 53 V61 M69 53 V61','#ffe3ad');
        draw('M27 45 H69 Q77 36 77 48 V56 H19 V48 Q19 36 27 45Z','#fff2dd');
      }else if(k===1){
        draw('M22 60 V32 M74 46 V60 M22 52 H74 V43 H22Z','#ffedc8');
        draw('M25 42 Q25 31 40 37 L43 42Z','#fff');
      }else{
        draw('M27 58 V34 H69 V58Z','#ffedcf');
        draw('M34 33 L32 23 H51 L49 33Z','#faf6ef');
        draw('M33 24 H54 M33 40 H63 V53 H33Z M38 45 H58');
      }
    }
    return svg;
  }

  // Three sets. An entry in f is a kitten's chair, g locates a chair and h is the prediction.
  function kittenBoard(box,values,change){
    const labels=[
      t(['Ирис','Плюш','Тучка'],['Sunny','Pip','Misty']),
      t(['Жёлтый','Мятный','Синий'],['Yellow','Mint','Blue']),
      t(['Зал','Спальня','Кухня'],['Hall','Bedroom','Kitchen'])
    ];
    let x=1,checked=false;
    const board=make('div','seating'), note=make('p','move');
    const buttons=labels.map((names,i)=>{
      const column=make('div','seats');
      column.append(make('strong','',t(['Котёнок','Стул','Мой ответ'],['Kitten','Chair','My guess'])[i]));
      board.append(column);
      return names.map((name,k)=>{
        const b=button('',()=>{
          if(i===0){x=k;paint();return}
          checked=false;
          values[i===1?0:2][x]=k;
          change();
        },'seat');
        b.append(sketch(i,k),make('span','',name));
        column.append(b);
        return b;
      });
    });
    const paths=document.createElementNS('http://www.w3.org/2000/svg','svg');
    paths.setAttribute('aria-hidden','true');
    board.append(paths);
    function connect(){
      const anchors=buttons.map(column=>column.find(b=>b.getAttribute('aria-pressed')==='true'));
      paths.replaceChildren();
      for(const i of [0,1]){
        const a=anchors[i], b=anchors[i+1];
        const from=a.offsetLeft+a.offsetWidth, to=b.offsetLeft, mid=(from+to)/2;
        const top=a.offsetTop+a.offsetHeight/2, bottom=b.offsetTop+b.offsetHeight/2;
        const p=document.createElementNS(paths.namespaceURI,'path');
        p.setAttribute('d','M'+from+' '+top+' C'+mid+' '+top+' '+mid+' '+bottom+' '+to+' '+bottom);
        p.setAttribute('stroke',i?'var(--violet)':'var(--accent)');
        if(i&&!checked)p.setAttribute('stroke-dasharray','3 3');
        paths.append(p);
      }
    }
    const observer=new ResizeObserver(connect);
    observer.observe(board);
    function paint(){
      const [f,g,h]=values;
      buttons.forEach((column,i)=>column.forEach((b,k)=>{
        b.setAttribute('aria-pressed',String(k===[x,f[x],h[x]][i]));
        if(i===1)b.lastChild.textContent=labels[1][k]+' · '+labels[2][g[k]];
      }));
      const path=labels[0][x]+' → '+labels[1][f[x]]+' → ';
      note.textContent=path+(checked?labels[2][h[x]]+'   ·   g(f('+x+')) = g('+f[x]+') = '+h[x]:'?');
      connect();
    }
    box.append(board,note);
    return {paint,pick(k){x=k;paint()},reveal(){checked=true;paint()},names:labels[0]};
  }

  function resultBox(parent){
    const {result:[path,name],lines}=stories[topic.id];
    const m=modules[byPath.get(path)];
    const [type,,line]=m.entries.find(([,title])=>title===name);
    const box=make('div','reading');
    box.append(make('small','',kinds.get(type)+' · '+path+'.ttsrc'),
      make('p','',lines[5]),link(t(name,'Source · L'+line)+' ↗',sourceURL(m)+'#L'+line,'article'));
    if(m.path!==examples[topic.id].path)box.append(button(t('Открыть модуль на графе','Show module on graph'),()=>open('graph/'+path),'open-module'));
    if(['span','nerve'].includes(topic.id))
      box.append(link('Lean · Segal.lean ↗',source.split('/flang/tt/')[0]+'/flang/proof/lean/Segal.lean','article'));
    const files={
      nerve:'categories/Applications.lean#Diagrams',higher:'categories/Applications.lean#Markings',
      profunctor:'categories/Applications.lean#Relations',coend:'categories/Applications.lean#Relations',
      sheaf:'categories/Applications.lean#Sites',topos:'categories/Applications.lean#Sites',
      derived:'categories/Applications.lean#Cones',model:'quillen/KanQuillen.lean#KanQuillen'
    };
    const references=files[topic.id]?[files[topic.id]]:[];
    if(['higher','model','coend'].includes(topic.id))
      references.push('categories/Comparison.lean#'+t('Сопряжение Жуаяля и Тирни','Joyal–Tierney adjunction'));
    if(['higher','model'].includes(topic.id))
      references.push('categories/StandardModels.lean#'+t('Эквивалентность Квиллена','Quillen equivalence'));
    if(topic.id==='higher')
      references.push('categories/SegalSpaces.lean#'+t('Полные пространства Сегала','Complete Segal spaces'));
    if(topic.id==='coend')
      references.push('categories/ProductRule.lean#'+t('Правило Риди','Reedy pairing'));
    for(const entry of references){
      const [file,part]=entry.split('#');
      box.append(link('Lean · '+part+' ↗',source.split('/flang/tt/')[0]+'/flang/proof/'+file,'article'));
    }
    if(topic.id==='logic')
      box.append(link(t('Решить на flang ↗','Implement in flang ↗'),'learning.html','article'));
    parent.append(box);
  }
  const route=Object.keys(stories);
  const completed=new Set();
  const progressKey='flang-category-stories-1';
  try{
    const done=JSON.parse(localStorage.getItem(progressKey));
    if(Array.isArray(done))for(const id of done)if(route.includes(id))completed.add(id);
  }catch{}
  const snapshots=new Map();
  function storyLink(group,member=null,code=''){
    const path=member?.path||examples[group.id].path;
    open('associations/'+path+(code?'?v='+code:''));
  }
  const glossary=make('dialog','glossary');
  document.body.append(glossary);
  glossary.addEventListener('click',e=>{
    if(e.target===glossary)glossary.close();
  });
  function explain(key,label){
    const term=guide.terms[key], content=make('div');
    const head=make('div','head',label), close=button('×',()=>glossary.close());
    close.setAttribute('aria-label',t('Закрыть определение','Close definition'));
    head.append(close);
    content.append(head,make('p','',term.text));
    if(key==='horn')content.append(link('Charles Rezk · Introduction to quasicategories ↗',
      'https://ncatlab.org/nlab/files/RezkQuasicategories.pdf#page=15','article'));
    if(topic.id!==term.topic)content.append(jump(term.topic));
    else content.append(article(examples[term.topic]));
    glossary.setAttribute('aria-label',label);
    glossary.replaceChildren(content);
    glossary.showModal();
  }
  function jump(id){
    const a=make('a','jump',byTopic.get(id).name+' →');
    a.href='#'+topicPath(id);
    return a;
  }
  function paragraph(line,cls){
    const p=make('p',cls);
    let at=0;
    for(const m of line.matchAll(/\{(\w+):([^{}]+)\}/g)){
      const term=button(m[2],()=>explain(m[1],m[2]),'term');
      term.setAttribute('aria-haspopup','dialog');
      p.append(line.slice(at,m.index),term);
      at=m.index+m[0].length;
    }
    p.append(line.slice(at));
    return p;
  }
  function theory(lesson,index,example){
    const [plain,use,definition,related]=lesson.text;
    const box=make('article','theory');
    const h=text=>make('h3','',text);
    box.append(make('small','chapter',t('Тема ','Topic ')+(index+1)+' / '+route.length),
      make('h2','',topic.name),paragraph(plain,'plain'),
      h(t('Где пригодится','Where it helps')),paragraph(use),
      h(t('Определение','Definition')),paragraph(definition,'definition'),
      h(t('Как это связано','Connections')),paragraph(related),jump(lesson.next),
      article(example));
    if(topic.id==='sheaf')box.append(link('Stacks Project · 009J ↗','https://stacks.math.columbia.edu/tag/009J','article'));
    return box;
  }
  function program(parent,lesson){
    const top=make('div','program-title');
    const code=make('code'), pre=make('pre','typescript'), output=make('output','return');
    const copy=button(t('Скопировать','Copy'),async()=>{
      try{
        await navigator.clipboard.writeText(code.textContent);
        copy.textContent=t('Скопировано','Copied');
      }catch{
        const r=document.createRange(),selection=getSelection();
        r.selectNodeContents(code);
        selection.removeAllRanges();
        selection.addRange(r);
        copy.textContent=t('Выделено','Selected');
      }
    });
    top.append(make('h2','','TypeScript'),copy);
    pre.append(code);
    parent.append(top,paragraph(lesson.text[4]),pre,output);
    return (values,success)=>{
      copy.textContent=t('Скопировать','Copy');
      const source=lessonProgram(lesson,values);
      code.replaceChildren(...source.split(/(\b(?:const|return|number|string|boolean|true|false|\d+)\b|"[^"]*")/g)
        .map((s,i)=>i%2?make('span',/^const$|^return$/.test(s)?'kw':'literal',s):s));
      output.textContent='→ '+success;
      output.classList.toggle('wrong',!success);
    };
  }
  function reading(values,failed){
    if(topic.id==='sheaf'){
      const [f,g]=values;
      if(f[1]!==g[0])return t('Миска № 1. Левая камера видит ','Bowl 1. The left camera reads ')+f[1]+
        t(', правая — ',', the right reads ')+g[0]+t('. Общей сводки нет.','. No report fits both.');
      const merged=[f[0],f[1],g[1]];
      return (failed?t('Камеры согласны. Исправьте h на ','Cameras agree. Set h to '):t('Единственная склейка ','Unique gluing '))+'['+merged.join(', ')+']';
    }
    if(topic.id==='higher'){
      const [x,y,z,u,v]=values.flat();
      if(x>y||y>z)return t('Лифт не едет вниз. Проверьте два первых шага.','The lift cannot go down. Check the first two steps.');
      return x+' → '+y+' → '+z+(failed?t('  ·  проверьте ','  ·  check '):'  ≡  ')+u+' → '+v;
    }
    if(!failed)return t('Условие задачи выполнено.','The problem conditions hold.');
    const [key,a,b]=failed;
    return key+'  ·  '+a+' ≠ '+b;
  }
  function illustration(example,sheet){
    if(topic.id==='base')return ()=>{};
    if(topic.id==='sheaf'){
      const grid=make('div','bowls');
      sheet.append(grid);
      return ([f,g,h])=>{
        grid.replaceChildren();
        const label=(title,data,cls)=>{
          grid.append(make('span','',title));
          data.forEach((v,i)=>grid.append(make('span',v==null?'':cls+(i===1&&f[1]!==g[0]?' mismatch':''),v)));
        };
        label(t('Миска','Bowl'),['№ 0','№ 1','№ 2'],'');
        label('f',[...f,null],'left');
        label('g',[null,...g],'right');
        label('h',h,'glued');
      };
    }
    const {svg,paint}=diagram(example,i=>sheet.querySelectorAll('.story-field')[i]?.querySelector('select')?.focus());
    sheet.append(svg);
    return values=>{
      paint(values);
      if(topic.id!=='higher')return;
      const [x,y,z,u,v]=values.flat();
      const last=svg.querySelectorAll('g')[2],ok=x<=y&&y<=z&&u===x&&v===z;
      last.querySelector('path').setAttribute('stroke-dasharray',ok?'none':'6 5');
      last.querySelector('text').textContent=ok?u+' → '+v:'?';
      last.setAttribute('class',ok?'filled':'missing');
    };
  }

  function runStory(encoded){
    lab.replaceChildren();
    lab.scrollTop=0;
    const id=topic.id, story=stories[id], example=examples[id], index=route.indexOf(id);
    const [title,scene,question,hint,answer]=story.lines;
    const lesson=guide.lessons[id];
    const base=modules[byPath.get(example.path)];
    const values=readValues(example,encoded)||readValues(example,snapshots.get(id))||readValues(example,story.start);
    const canvas=make('div','exercise'), side=make('article','code-pane');
    const bar=make('div','lab-bar'), menu=make('select'), progress=make('small');
    menu.setAttribute('aria-label',t('Выбрать задачу','Choose a problem'));
    const chapters=t(['Первые стрелки','Универсальные свойства','Монады и композиция','Диаграммы и склейка','Логика заказов'],
      ['First arrows','Universal properties','Monads and composition','Diagrams and gluing','Order logic']);
    function refresh(){
      menu.replaceChildren();
      route.forEach((key,i)=>{
        if(i%8===0){
          const group=make('optgroup');
          group.label=chapters[i/8];
          menu.append(group);
        }
        menu.lastChild.append(option((completed.has(key)?'✓ ':'')+(i+1)+'. '+stories[key].lines[0],key));
      });
      menu.value=id;
      if(completed.size===route.length)review.textContent=t('Повторить','Review');
      progress.textContent=t('Решено ','Solved ')+completed.size+' / '+route.length;
    }
    const go=key=>storyLink(byTopic.get(key));
    menu.onchange=()=>go(menu.value);
    const reset=button(t('Сначала','Reset'),()=>{snapshots.delete(id);runStory(story.start)});
    const review=button(t('К нерешённым','Unsolved'),()=>{
      const key=route.find(k=>!completed.has(k))||route[0];
      snapshots.delete(key);
      if(key===id)runStory(stories[key].start);
      else go(key);
    });
    review.title=t('Первая нерешённая задача или начало курса','First unsolved problem or start again');
    bar.append(menu,progress,review);
    refresh();
    const sheet=make('div','sheet');
    sheet.append(make('small','chapter',chapters[Math.floor(index/8)]+'  /  '+(index+1)+' · '+topic.name),
      make('h2','',title),make('p','',scene),make('p','prompt',question));
    const intro=sheet.querySelector('p'), prompt=sheet.querySelector('.prompt');
    const status=make('output','verdict');
    const actions=make('div','actions');
    const next=button(t('Дальше →','Next →'),()=>go(route[(index+1)%route.length]),'primary');
    const submit=button(t('Проверить','Check'),check,'primary');
    const help=button(t('Подсказка','Hint'),()=>{
      clue.hidden=!clue.hidden;
      help.setAttribute('aria-expanded',String(!clue.hidden));
    });
    const clue=make('p','clue',hint);
    clue.hidden=true;
    help.setAttribute('aria-expanded','false');
    const paint=illustration(example,sheet);
    let board;
    if(id==='base'){
      board=kittenBoard(sheet,values,changed);
    }else{
      const data=make('div','values'), captions=story.lines[6].split('|');
      const portraits={examples:[0],factorization:[0],karoubi:[1],closed:[null,0],limits:[0,0],
        'gabriel-ulmer':[0],tannaka:[0],topos:[0,0],model:[null,null,1]};
      let k=0;
      example.fields.forEach((f,i)=>{
        const field=make('div','story-field'), row=make('div','mapping');
        field.append(make('small','',captions[i]),row);
        f.keys.forEach((key,j)=>{
          const label=f.name+(key===''?'':'('+key+')');
          const cell=make('label','cell',label);
          const kind=portraits[id]?.[i];
          if(kind!=null)cell.prepend(sketch(kind,id==='limits'?i:j));
          if(story.edit[k++]==='1'){
            const choice=make('select');
            choice.setAttribute('aria-label',label);
            for(const v of f.choices)choice.append(option(v,String(v)));
            choice.selectedIndex=f.choices.indexOf(values[i][j]);
            choice.onchange=()=>{values[i][j]=f.choices[choice.selectedIndex];changed()};
            cell.append(choice);
          }else cell.append(make('strong','given',values[i][j]));
          row.append(cell);
        });
        data.append(field);
      });
      sheet.append(data);
    }
    actions.append(submit,help,next,reset);
    const bottom=make('div','turns');
    const prev=button(t('← Назад','← Previous'),()=>go(route[index-1]));
    prev.hidden=index===0;
    bottom.append(prev,button(t('Пропустить →','Skip →'),()=>go(route[(index+1)%route.length])));
    sheet.append(make('div','law',example.law),actions,status,clue);
    const worked=section(sheet,t('Разбор исходной задачи','Worked solution for the starting data'),false);
    worked.append(make('p','',answer),button(t('Открыть решение в формулах →','Open solution in Practice →'),
      ()=>open('practice/'+example.path+'?v='+story.solution),'open-module'));
    sheet.append(bottom);
    canvas.append(sheet,bar);
    const print=program(side,lesson);
    const feedback=make('p','observation');
    side.append(feedback);
    if(['karoubi','enriched','span'].includes(id))side.append(make('p','scope',
      t('Код проверяет и закон, и дополнительное условие задачи.','The code checks the law and the extra condition in this problem.')));
    const details=section(side,t('Разбор формулы','Inside the formula'),false);
    details.append(make('p','',example.idea),make('p','',example.task));
    if(example.note)details.append(make('p','',example.note));
    details.append(button(t('Изменить все данные в практике →','Edit all inputs in Practice →'),()=>play(current,topic),'open-module'));
    const library=section(side,t('В библиотеке flang','In the flang library')+(current?' · '+current.title:''),false);
    if(current)excerpts(library,current,true);
    resultBox(library);
    if(current!==base)excerpts(library,base);
    side.append(button(t('Связи модулей на графе →','Module graph →'),()=>open('graph/'+lastGraph),'open-module'));
    lab.append(theory(lesson,index,example),canvas,side);
    function changed(){
      if(board){
        const moved=indices(example,values).slice(0,6)!==story.start.slice(0,6);
        intro.textContent=moved?t('Меняйте рассадку. Один стул могут выбрать несколько котят. Комната каждого стула указана рядом с его цветом.',
          'Seat the kittens as you like. They may share chairs. Each chair lists its room next to its colour.'):scene;
        prompt.textContent=moved?t('Выберите котёнка, затем его стул и комнату. Проверьте ответы для всех троих.',
          'Pick a kitten, then a chair and a room. Check all three answers.'):question;
        board.paint();
      }
      status.textContent='';
      next.hidden=true;
      submit.hidden=false;
      const code=indices(example,values);
      const {failed}=scoreStory(id,example,values,story);
      paint(values);
      print(values,!failed);
      feedback.textContent=reading(values,failed);
      const address=location.hash.slice(1).split('?')[0]||topicPath(id);
      const hash='#'+address+'?v='+code;
      try{history.replaceState(null,'',hash)}catch{}
      $('language').hash=hash;
      saved.set(id,values);
      snapshots.set(id,code);
      if(!scoreStory(id,example,values,story).fixed)
        status.textContent=t('Изменены исходные данные. «Сначала» вернёт условие задачи.',
          'The given values have changed. Reset to restore the original problem.');
    }
    function check(){
      const {failed,fixed}=scoreStory(id,example,values,story);
      status.classList.toggle('wrong',!!failed);
      if(failed){
        if(board){
          const [f,g,h]=values;
          const i=f.findIndex((v,x)=>g[v]!==h[x]);
          board.pick(i);
          status.textContent=board.names[i]+t(' · проверьте комнату этого котёнка.',' · check this kitten’s room.');
        }else{
          const [key,a,b]=failed;
          const fmt=v=>typeof v==='boolean'?(v?t('да','yes'):t('нет','no')):v;
          status.textContent=t('Проверьте ','Check ')+key+'  ·  '+fmt(a)+' ≠ '+fmt(b);
        }
        return;
      }
      if(!fixed){
        status.textContent=t('Условие на этих данных выполнено. Для зачёта верните исходные данные кнопкой «Сначала».',
          'These inputs satisfy the law. Reset to solve the original problem.');
        return;
      }
      board?.reveal();
      completed.add(id);
      try{localStorage.setItem(progressKey,JSON.stringify([...completed]))}catch{}
      refresh();
      submit.hidden=true;
      next.hidden=false;
      status.textContent=completed.size===route.length?t('Все задачи решены.','All problems solved.'):
        board?t('Верно для всех трёх котят.','Correct for all three kittens.'):t('Верно.','Correct.');
      next.focus({preventScroll:true});
    }
    changed();
  }

  function runExample(encoded){
    lab.replaceChildren();
    lab.scrollTop=0;
    const example=examples[topic.id];
    const base=modules[byPath.get(example.path)];
    const {fields}=example;
    const defaults=()=>fields.map(f=>f.values.slice());
    let values=readValues(example,encoded)||saved.get(topic.id)||defaults();
    const canvas=make('div','experiment'), text=make('aside','lesson');
    const bar=make('div','lab-bar'), menu=make('select');
    menu.setAttribute('aria-label',t('Тема опыта','Experiment topic'));
    for(const g of topics)menu.append(option(g.name,g.id));
    menu.value=topic.id;
    menu.onchange=()=>play(null,byTopic.get(menu.value));
    const reset=button(t('Сбросить','Reset'),()=>{values=defaults();update()});
    const change=button(t('Контрпример','Counterexample'),()=>{values=changedExample(example);update()});
    bar.append(menu,change,reset);
    const experiment=make('div','model');
    const inputs=make('div','values');
    const status=make('output','verdict');
    const checks=make('details','checks'), summary=make('summary'), proof=make('div','rows');
    if(topic.id==='logic')checks.open=true;
    checks.append(summary,proof);
    const trace=make('div','trace');
    const cells=fields.map((f,i)=>{
      const row=make('div','mapping');
      inputs.append(row);
      return f.keys.map((key,j)=>{
        const name=f.name+(key===''?'':'('+key+')');
        const cell=make('label','cell',name);
        const choice=make('select');
        choice.setAttribute('aria-label',name);
        f.choices.forEach((v,k)=>choice.append(option(v,String(k))));
        choice.onchange=()=>{
          values[i][j]=f.choices[choice.selectedIndex];
          update();
        };
        cell.append(choice);
        row.append(cell);
        return choice;
      });
    });
    const {svg,paint}=diagram(example,i=>{
      const f=fields[i];
      if(cells[i].length===1){
        values[i][0]=f.choices[(cells[i][0].selectedIndex+1)%f.choices.length];
        update();
      }else cells[i][0].focus();
    });
    const law=make('div','law',example.law);
    experiment.append(svg,law,inputs,trace,status,checks);
    canvas.append(bar,experiment);
    const lesson=guide.lessons[topic.id];
    text.append(make('small','',topic.name),make('h2','',example.name),paragraph(lesson.text[0]),
      button(t('Определение, задача и TypeScript →','Definition, problem and TypeScript →'),
        ()=>storyLink(topic,current,indices(example,values)),'try'),make('p','',example.idea),
      make('p','task',example.task),article(example));
    if(example.note)text.append(make('p','',example.note));
    text.append(make('h3','',t('В библиотеке flang','In the flang library')));
    resultBox(text);
    if(current && current!==base)excerpts(text,current,true);
    excerpts(text,base,!current||base===current);
    lab.append(canvas,text);
    function update(){
      saved.set(topic.id,values);
      const code=indices(example,values);
      fields.forEach((f,i)=>values[i].forEach((v,j)=>{
        const index=f.choices.indexOf(v);
        cells[i][j].selectedIndex=index;
        cells[i][j].classList.toggle('edited',v!==f.values[j]);
      }));
      paint(values);
      const rows=example.check(values);
      trace.replaceChildren();
      if(topic.id==='monoidal'||topic.id==='base'){
        const first=rows.findIndex(([,a,b])=>a!==b);
        const x=first<0?0:first;
        const [a,b,c,d,e]=values;
        const paths=topic.id==='base'?
          [[x,a[x],b[a[x]]],[x,c[x]]]:
          [[x,x^a[0],x^a[0]^b[0],x^a[0]^b[0]^c[0]],[x,x^d[0],x^d[0]^e[0]]];
        for(const path of paths)trace.append(make('code','',path.join(' → ')));
      }
      const bad=rows.filter(([,a,b])=>a!==b);
      const fmt=x=>typeof x==='boolean'?(x?t('да','yes'):t('нет','no')):x;
      const describe=([key,a,b])=>key+'   ·   '+fmt(a)+(a===b?' = ':' ≠ ')+fmt(b);
      status.classList.toggle('wrong',!!bad.length);
      status.textContent=bad.length?t('Расхождение при ','Mismatch at ')+describe(bad[0]):
        t('Условие выполнено на этих данных','Condition holds for these inputs');
      summary.textContent=t('Проверки','Checks')+' · '+(rows.length-bad.length)+' / '+rows.length;
      proof.replaceChildren(...rows.map(row=>make('div',row[1]===row[2]?'':'wrong',describe(row))));
      const hash='#practice/'+(current||base).path+'?v='+code;
      try{history.replaceState(null,'',hash)}catch{}
      $('language').hash=hash;
    }
    update();
  }

  function declarations(parent,m,rows){
    for(const [type,title,no,code] of rows){
      const entry=section(parent,title,false);
      entry.className='entry';
      entry.firstChild.prepend(make('small','',kinds.get(type)+' · '+no));
      entry.ontoggle=()=>{
        if(!entry.open||entry.children.length>1)return;
        entry.append(make('pre','',code),link(t('Исходник','Source')+' · L'+no+' ↗',sourceURL(m)+'#L'+no,'article'));
      };
    }
  }
  function section(parent,title,expanded){
    const details=make('details');
    details.open=expanded;
    details.append(make('summary','',title));
    parent.append(details);
    return details;
  }
  function inspect(){
    panel.replaceChildren();
    panel.hidden=!topic || mode!=='graph';
    if(panel.hidden)return;
    const h=make('div','head',current?topic.name:t('Раздел','Topic'));
    const close=button('×',back);
    close.setAttribute('aria-label',t('Назад','Back'));
    h.append(close);
    panel.append(h,make('h2','',current?current.title:topic.name));
    const example=examples[topic.id];
    panel.append(paragraph(guide.lessons[topic.id].text[0],'brief'),
      button(t('Урок · ','Lesson · ')+stories[topic.id].lines[0]+' →',()=>storyLink(topic,current),'try'),
      button(t('Практика · ','Practice · ')+example.name+' →',()=>play(current,topic),'try'),article(example));
    if(!current){
      for(const m of topic.members){
        const row=button(m.title,()=>open(m.path),'row');
        row.append(make('small','',m.path+'.ttsrc'));
        panel.append(row);
      }
    }else{
      panel.append(link(current.path+'.ttsrc ↗',sourceURL(current)));
      const links=(title,ids)=>{
        if(!ids.length)return;
        const s=section(panel,title+' · '+ids.length,false);
        const box=make('div','links');
        for(const id of ids)box.append(button(modules[id].title,()=>open(modules[id].path)));
        s.append(box);
      };
      const count=current.entries.length;
      const title=t('Объявления','Declarations')+' · '+count;
      if(count)declarations(section(panel,title,true),current,current.entries);
      links(t('Подключает','Imports'),current.links);
      links(t('Используется в','Used by'),current.reverse);
    }
    panel.scrollTop=0;
  }
  function crumbs(){
    trail.replaceChildren(button(t('Все разделы','All topics'),()=>open('')));
    if(topic)trail.append(make('span','','/'),button(topic.name,()=>open(topicPath(topic.id))));
    if(current&&current.title!==topic.name)trail.append(make('span','','/'),button(current.title,()=>open(current.path)));
    if(mode==='list'&&!topic)trail.append(make('span','','/'),make('span','',t('Указатель','Index')));
  }
  function option(text,value){
    const opt=make('option','',text);
    opt.value=value;
    return opt;
  }
  const filters=make('div','filter'), topicsBox=make('select'), kindsBox=make('select');
  const results=make('div'), info=make('small');
  info.setAttribute('role','status');
  topicsBox.setAttribute('aria-label',t('Раздел','Topic'));
  kindsBox.setAttribute('aria-label',t('Тип объявления','Declaration kind'));
  topicsBox.append(option(t('Все разделы','All topics'),''));
  kindsBox.append(option(t('Все объявления','All declarations'),''));
  for(const g of topics)topicsBox.append(option(g.name,g.id));
  for(const [k,v] of kinds)kindsBox.append(option(v,k));
  filters.append(topicsBox,kindsBox,info);
  directory.append(filters,results);
  function showList(){
    const tokens=norm(q.value.trim()).split(/\s+/);
    const matches=[];
    let total=0;
    for(const m of modules){
      if(filter && m.topic!==filter)continue;
      const rows=m.entries.filter(([type,name])=>{
        if(kind && kind!==type)return false;
        const text=m.words+' '+norm(name)+' '+type+' '+norm(kinds.get(type));
        return tokens.every(token=>text.includes(token));
      });
      if(rows.length || !m.entries.length && !kind && tokens.every(token=>m.words.includes(token))){
        total+=rows.length;
        matches.push([m,rows]);
      }
    }
    info.textContent=t('Модулей ','Modules ')+matches.length+' · '+t('Объявлений ','Declarations ')+total;
    results.replaceChildren();
    if(!matches.length)results.append(make('p','',t('Совпадений нет','No matches')));
    for(const [m,rows] of matches){
      const item=section(results,m.title,matches.length<=8||!!q.value.trim()&&rows.length<=4);
      item.firstChild.append(make('small','',m.path+'.ttsrc · '+rows.length));
      const fill=()=>{
        if(item.children.length>1)return;
        item.append(button(t('Урок','Lesson'),()=>open(m.path),'open-module'),
          button(t('Показать на графе','Show on graph'),()=>open('graph/'+m.path),'open-module'),
          button(t('Практика','Practice'),()=>play(m),'open-module'));
        declarations(item,m,rows);
      };
      if(item.open)fill(); else item.ontoggle=()=>{if(item.open)fill()};
    }
    directory.scrollTop=0;
  }
  topicsBox.onchange=()=>{
    filter=topicsBox.value;
    lastGraph=filter?topicPath(filter):'';
    open('list'+(lastGraph?'/'+lastGraph:''));
  };
  kindsBox.onchange=()=>{kind=kindsBox.value; showList()};
  function draw(){
    if(mode!=='graph'||!stage.clientWidth||!stage.clientHeight)return;
    edges.replaceChildren();
    nodes.replaceChildren();
    $('tip').hidden=true;
    points=[];wires=[];
    const narrow=stage.clientWidth/stage.clientHeight<.94;
    if(topic)moduleGraph(); else overview(narrow);
    const key=$('key');
    key.replaceChildren();
    if(!topic){
      labels.forEach((s,i)=>{
        const k=make('span','',s); k.style.setProperty('--c',colors[i]);key.append(k)
      });
    }else{
      key.textContent=current? t('Связанные модули','Related modules') : t('Связи по импортам','Import links');
    }
    fit(narrow && !topic);
  }

  let lastGraph='';
  function show(raw){
    if(glossary.open)glossary.close();
    const [value,params]=raw.split('?');
    const [tab,...parts]=value.split('/');
    const path=parts.join('/');
    mode=['practice','associations','list'].includes(tab)?tab:'graph';
    const selection=mode==='graph'&&tab!=='graph'?value:path;
    current=byPath.has(selection)?modules[byPath.get(selection)]:null;
    const id=selection.startsWith('topic/')?selection.slice(6):selection;
    topic=byTopic.get(current?.topic||id)||null;
    if(mode==='graph'&&topic&&tab!=='graph')mode='associations';
    lab.classList.toggle('studying',mode==='associations');
    if((mode==='practice'||mode==='associations')&&!topic)topic=byTopic.get('base');
    if(mode!=='list'){
      q.value='';
      lastGraph=current?.path||(topic?topicPath(topic.id):'');
    }
    stage.hidden=mode!=='graph';
    directory.hidden=mode!=='list';
    lab.hidden=mode!=='practice'&&mode!=='associations';
    for(const id of ['graph','list','associations','practice'])$(id).setAttribute('aria-pressed',String(mode===id));
    $('language').hash=location.hash;
    $('atlas').hash='category/'+(current?'m/'+current.path:topic?.id||'base');
    crumbs();inspect();
    if(mode==='list'){
      filter=topic?.id||'';
      topicsBox.value=filter;kindsBox.value=kind;showList();
    }else if(mode==='practice')runExample(new URLSearchParams(params).get('v'));
    else if(mode==='associations')runStory(new URLSearchParams(params).get('v'));
    else draw();
  }
  function open(value){
    if(location.hash.slice(1)===value)show(value);
    else location.hash=value;
  }
  function back(){
    if(mode==='practice'||mode==='list'){open(lastGraph);return}
    open(current ? topicPath(topic.id) : '');
  }
  function listing(){
    if(mode==='list')return;
    kind='';
    open('list'+(lastGraph?'/'+lastGraph:''));
  }
  $('graph').onclick=()=>open(lastGraph?'graph/'+lastGraph:'');
  $('list').onclick=listing;
  $('associations').onclick=()=>{
    if(mode==='associations')return;
    const g=topic||byTopic.get(filter)||byTopic.get('base');
    storyLink(g,current,mode==='practice'?indices(examples[g.id],saved.get(g.id)):'');
  };
  $('practice').onclick=()=>play(current,topic||byTopic.get(filter));
  q.form.onsubmit=e=>{e.preventDefault();if(mode!=='list')listing()};
  q.oninput=()=>{
    if(mode==='list')showList();
    else {kind='';open('list')}
  };
  window.addEventListener('keydown',e=>{
    if(e.altKey||e.ctrlKey||e.metaKey)return;
    if(glossary.open)return;
    if(e.key==='Escape'){q.blur();back();return}
    if(e.target.matches('input,select'))return;
    if(e.key==='/'){e.preventDefault();q.focus();return}
    if(mode!=='graph')return;
    if(e.key==='+'||e.key==='=')zoom(1.25);
    if(e.key==='-')zoom(.8);
    if(e.key==='0')fit();
    const dir={ArrowUp:[0,-1],ArrowDown:[0,1],ArrowLeft:[-1,0],ArrowRight:[1,0]}[e.key];
    if(!dir||!stage.contains(e.target))return;
    e.preventDefault();
    const p=points.find(p=>p.el===e.target);
    if(!p){points[0]?.el.focus({preventScroll:true});return}
    let best,score=Infinity;
    for(const other of points){
      const dx=other.x-p.x,dy=other.y-p.y;
      const projection=dx*dir[0]+dy*dir[1];
      if(projection<10)continue;
      const cost=(dx*dx+dy*dy)/projection;
      if(cost<score){score=cost;best=other}
    }
    best?.el.focus({preventScroll:true});
  });
  const fromHash=()=>show(location.hash.slice(1));
  window.addEventListener('hashchange',fromHash);
  new ResizeObserver(draw).observe(stage);
  fromHash();
})();
