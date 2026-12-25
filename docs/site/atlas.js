/* Digitable Atlas. Render the selected topic, its neighbours and a local outline. */
(function (global) {
  'use strict';
  const paths = {
    arrow: 'M9 5l7 7-7 7', open: 'M6 18 18 6M7 6h11v11', plus:'M5 12h14M12 5v14', minus:'M5 12h14',
    menu:'M4 5h16M4 12h16M4 19h16', search:'M18 10a8 8 0 1 1-16 0 8 8 0 1 1 16 0M16 16l6 6',
    reader:'M3 4h18v16H3zM14 4v16', close:'M6 6l12 12M6 18 18 6',
    code:'M7 6l-6 6 6 6M17 6l6 6-6 6M14 3l-4 18', copy:'M8 8h12v13H8zM15 5V3H4v13h1',
    graph:'M9 2h6v6H9zM2 16h6v6H2zM16 16h6v6h-6zM12 8v4M5 16v-4h14v4',
    cards:'M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h7v7h-7z',
    fit:'M4 10V4h6M14 4h6v6M20 14v6h-6M10 20H4v-6', check:'M4 12l5 5L20 6',
    book:'M12 6Q8 3 2 5v14q6-2 10 1 4-3 10-1V5q-6-2-10 1v14'
  };
  const colors = ['#62d7fc','#b29af8','#ffbf70','#70deb6','#f59ab6'];
  const css = `
:host{display:block;width:100%;height:100%;color-scheme:dark;--bg:#0b1220;--rail:#111a2b;--stroke:#28374d;--ink:#eef5ff;--muted:#a1b4ce;--accent:#65e5ce;font:14px/1.48 Inter,ui-sans-serif,-apple-system,BlinkMacSystemFont,"Segoe UI",sans-serif;color:var(--ink);letter-spacing:-.012em}
*{box-sizing:border-box}button,input,a{font:inherit;color:inherit}button,a{cursor:pointer;touch-action:manipulation}button{background:none;border:0;text-align:left;padding:0}a{text-decoration:none}a:hover{text-decoration:underline}button:focus-visible,input:focus-visible,a:focus-visible{outline:2px solid var(--accent);outline-offset:-2px}svg{display:block;flex:none}button:hover{color:white;background:#253349}h2,h3,p{margin:0}button,input,.label{overflow-wrap:anywhere}button:disabled{opacity:.42;cursor:default}
.wrap{isolation:isolate;height:100%;min-height:0;display:grid;grid-template-columns:clamp(222px,20%,304px) minmax(0,1fr) clamp(300px,26%,424px);background:var(--bg);position:relative;overflow:hidden;container-type:inline-size}
.side,.reader{min-width:0;background:var(--rail);display:flex;flex-direction:column;overflow:hidden;z-index:3}
.side{border-right:1px solid var(--stroke)}.reader{border-left:1px solid var(--stroke)}
.bar{min-height:56px;padding:12px 17px;display:flex;align-items:center;gap:9px;border-bottom:1px solid var(--stroke);font-weight:650;font-size:15px}
.badge{color:var(--muted);background:#243148;font-size:12px;border-radius:6px;padding:1px 6px;font-weight:550;letter-spacing:0}
.bar .icon{margin-left:auto}.icon{display:grid;place-items:center;min-width:32px;height:32px;border-radius:6px;color:var(--muted)}
.search{margin:12px;display:flex;gap:8px;align-items:center;border:1px solid #344661;background:#0c1423;border-radius:8px;padding:8px 11px;color:var(--muted)}
input{padding:0;flex:1;background:none;border:0;min-width:0;font-size:13px;color:var(--ink)}
input::placeholder{color:var(--muted)}input:focus-visible{outline:none}.search:focus-within{border-color:var(--accent)}
.scroll{overflow:auto;overscroll-behavior:contain;scrollbar-color:#364964 transparent;scrollbar-width:thin}
.tree{padding:0 10px 24px;flex:1}.tree button,.link{display:flex;width:100%;border-radius:7px;gap:9px;align-items:center;padding:9px 10px;font-size:13px;color:#c1d0e4}
.tree button span:nth-child(2){min-width:0;line-height:1.4}.tree .group{font-weight:650;margin-top:3px}.group b{margin-left:auto;color:var(--muted);font-size:11px;font-weight:500}.group[aria-expanded=true]{color:white}.group[aria-expanded=true] svg{transform:rotate(90deg)}
.twig{border-left:1px solid #31425e;margin-left:10px;padding-left:4px}.tree .leaf{padding:8px 7px;align-items:baseline}.leaf small{white-space:nowrap;flex-shrink:0;font-size:11px;font-weight:650;min-width:24px;color:var(--color);font-variant-numeric:tabular-nums}
.tree .active{color:white;background:#193749;box-shadow:inset 2px 0 var(--accent)}.faint{color:var(--muted);font-size:13px}.tree .faint{padding:12px}
.center{position:relative;overflow:hidden;min-width:0;display:flex;flex-direction:column;background:radial-gradient(ellipse at 53% 47%,#142a43 0%,transparent 66%),radial-gradient(#25344a99 .8px,transparent 1px) 0 0/19px 19px,#091120}
.top{display:flex;align-items:center;justify-content:space-between;padding:15px 12px 6px;gap:6px}
.tabs,.tools{display:flex;align-items:center;gap:3px;padding:4px;border-radius:11px;border:1px solid var(--stroke);background:#111c2ef0}
.tabs button{border-radius:7px;color:var(--muted);font-size:13px;font-weight:550;padding:7px 13px;display:flex;gap:7px;align-items:center}.tabs [aria-pressed=true]{background:#263950;color:white}.tabs [aria-pressed=true] svg{color:var(--accent)}
.crumb{display:flex;gap:8px;font-size:12px;align-items:center;padding:9px 20px;white-space:nowrap;overflow:hidden;color:var(--muted)}
.crumb button{white-space:nowrap;overflow:hidden;text-overflow:ellipsis;border-radius:4px}.crumb span{color:var(--accent);font-weight:550;overflow:hidden;text-overflow:ellipsis}
.board{position:relative;flex:1;min-height:0;overflow:hidden;touch-action:none;cursor:grab}.board:active{cursor:grabbing}.scene{position:absolute;inset:0;transform-origin:center}
.edges{position:absolute;inset:0;pointer-events:none}.node{position:absolute;display:flex;align-items:center;justify-content:center;transform:translate(-50%,-50%);border-radius:100%;width:var(--d);height:var(--d);border:1.4px solid var(--color);font-size:13px;font-weight:700;color:#061620;background:radial-gradient(circle at 34% 21%,white 0%,#ffffff66 5%,transparent 13%),radial-gradient(circle at 43% 39%,color-mix(in srgb,var(--color),white 33%) 1%,var(--color) 32%,color-mix(in srgb,var(--color),#122345 53%) 65%,var(--color) 94%);box-shadow:0 0 22px color-mix(in srgb,var(--color) 32%, transparent),inset 0 0 5px #ceffffa1;transition:box-shadow .16s}
.node:hover,.node:focus-visible{box-shadow:0 0 32px var(--color),inset 0 0 13px white;color:#081328}.node.hub{background-color:#163444;box-shadow:0 0 40px #40dfc858,inset 0 0 7px #d0fffc}
.hub:before,.hub:after{content:"";position:absolute;inset:-9px;border:1px solid #6fffe0aa;border-radius:100%}.hub:after{inset:-13px -28px;transform:rotate(-32deg) scaleY(.66);border-color:#69f6ec99}
.node .label{position:absolute;display:block;width:max-content;max-width:var(--w);text-align:center;line-height:1.25;color:#e5edf9;top:calc(100% + 6px);left:50%;transform:translateX(-50%);font-size:13px;font-weight:600;background:#0c1628e8;padding:3px 6px;border-radius:6px;box-decoration-break:clone;display:-webkit-box;-webkit-box-orient:vertical;-webkit-line-clamp:3;overflow:hidden}
.hub .label{font-size:16px;top:calc(100% + 14px);color:var(--accent)}.node:hover .label{color:var(--color);outline:1px solid currentColor}
.tools{flex-direction:column;position:absolute;right:13px;bottom:48px;box-shadow:0 8px 24px #080f1c40}.tools .icon{width:30px;height:31px}.foot{display:flex;align-items:center;gap:14px;padding:12px 19px;color:var(--muted);font-size:12px;line-height:1.3}.foot i,.dot{display:inline-block;width:8px;height:8px;background:var(--color);border-radius:50%;margin-right:6px}.foot .scale{margin-left:auto}
.read{padding:21px 19px 34px;flex:1}.read h2,.full h2{font-size:23px;line-height:1.18;letter-spacing:-.035em;margin:8px 0 12px;overflow-wrap:anywhere}.kicker{color:var(--accent);font-weight:600;font-size:12px}.read p,.full p{color:#c8d6e8;line-height:1.56;margin-bottom:12px;white-space:pre-line;overflow-wrap:anywhere}
.block{padding-top:17px;border-top:1px solid var(--stroke);margin-top:19px}.block h3{display:flex;align-items:center;gap:8px;font-size:14px;margin-bottom:11px}.block h3 svg{color:var(--muted)}
.open{display:inline-flex;align-items:center;gap:7px;background:var(--accent);color:#082420;font-weight:650;padding:8px 13px;font-size:13px;border-radius:7px}.open:hover{background:#89f1dc;text-decoration:none}
.link{background:#19263a;border:1px solid var(--stroke);margin-top:7px;justify-content:space-between;line-height:1.36;min-height:43px}.link i{flex:none;margin:0}.link span{flex:1}.link:hover{border-color:#527091}
.listing{background:#080f1d;border:1px solid var(--stroke);border-radius:10px;overflow:hidden;margin:12px 0}
.listing header{display:flex;align-items:center;justify-content:space-between;font-size:12px;color:var(--muted);padding:4px 9px 4px 14px;border-bottom:1px solid var(--stroke)}pre{margin:0;white-space:pre-wrap;overflow-wrap:anywhere;font:13px/1.63 ui-monospace,Menlo,Consolas,monospace;padding:14px;color:#dfebfa}pre b{font-weight:500;color:#63d5fc}pre em{font-style:normal;color:#a6e5bc}
.full{margin:8px auto 16px;padding:16px 21px;width:min(760px,100%);flex:1;min-height:0}.full h2{font-size:28px}.full pre{font-size:14px}.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(224px,100%),1fr));gap:13px;align-content:start}.card{padding:16px 17px;text-align:left;color:var(--ink);border-radius:12px;background:#152034;border:1px solid var(--stroke);min-height:125px}.card h3{font-size:16px;margin:6px 0}.card p{display:-webkit-box;-webkit-line-clamp:4;-webkit-box-orient:vertical;overflow:hidden;font-size:13px;margin:0}.card.current{border-color:var(--accent)}
[hidden]{display:none!important}.scrim{display:none}.wrap.left-off{grid-template-columns:0 minmax(0,1fr) clamp(300px,26%,424px)}.wrap.right-off{grid-template-columns:clamp(222px,20%,304px) minmax(0,1fr) 0}.wrap.left-off.right-off{grid-template-columns:0 minmax(0,1fr) 0}.left-off .side,.right-off .reader{visibility:hidden}
@container(max-width:1030px){.side{position:absolute;inset:0 auto 0 0;width:min(310px,92%);box-shadow:12px 0 23px #060d1980}}
@container(max-width:760px){.reader{position:absolute;inset:0 0 0 auto;width:min(380px,94%);box-shadow:-12px 0 23px #060d1980}.foot{padding:10px 12px;gap:9px;font-size:11px}.tools{right:7px;bottom:42px;padding:2px}.tabs button{padding:7px 10px}.tabs svg{display:none}.top{padding:10px 8px 3px}.crumb{padding:9px 12px}.icon{min-width:30px}.node .label{font-size:12px}.hub .label{font-size:14px}.read{padding:16px}.tabs{gap:0}.full{padding:10px 14px}}
.wrap.compact,.wrap.compact.left-off{grid-template-columns:minmax(0,1fr) clamp(300px,29%,348px)}.wrap.compact.right-off,.wrap.phone,.wrap.compact.phone{grid-template-columns:minmax(0,1fr)}.compact .scrim:not([hidden]){display:block;position:absolute;inset:0;background:#03070c80;z-index:2}
@container(max-width:370px){.tabs button{padding:6px}.foot span:nth-child(2){display:none}}
@media(prefers-reduced-motion:reduce){*{transition:none!important}}
.listing header .open{margin-left:auto;margin-right:8px;padding:4px 7px;font-size:12px}
.study{margin:12px 0}
.study .controls{display:flex;flex-wrap:wrap;gap:6px 12px;font:13px monospace}
.study select{background:#1b2b42;color:var(--ink);border:1px solid #495d75;padding:5px;border-radius:4px}
.study output{color:var(--accent);display:block;font:13px/1.5 monospace;padding:10px 0;overflow-wrap:anywhere}
.study output.bad{color:#ffb39e}
.study output+button{margin-right:12px}
.study details{margin-bottom:6px}
.study details p{margin:8px 0}
.study h3{margin-bottom:7px}
.study summary{cursor:pointer;color:var(--accent);line-height:1.55}
.study p{font-size:14px}
.study a{display:inline-block;margin:4px 12px 4px 0;color:var(--accent);text-decoration:underline}
.study button{color:var(--accent);border-bottom:1px dotted currentColor}
.study .term{border-left:2px solid var(--stroke);padding-left:12px}
`;
  function el(tag, cls, text) {
    const n = document.createElement(tag);
    if (cls) n.className = cls;
    if (text != null) n.textContent = text;
    return n;
  }
  function svg(tag, attrs) {
    const n=document.createElementNS('http://www.w3.org/2000/svg',tag);
    for(const [k,v] of Object.entries(attrs))n.setAttribute(k,v);
    return n;
  }
  function icon(key, size=17) {
    const n=svg('svg',{viewBox:'0 0 24 24',width:size,height:size,fill:'none',stroke:'currentColor',
      'stroke-linecap':'round','stroke-linejoin':'round','stroke-width':1.65,'aria-hidden':true});
    n.append(svg('path',{d:paths[key]})); return n;
  }
  function button(label, fn, cls, symbol) {
    const n=el('button',cls);n.type='button';n.title=label;n.setAttribute('aria-label',label);
    if(symbol)n.append(icon(symbol));
    n.addEventListener('click',fn);
    return n;
  }
  function safeLink(title, value) {
    if(!value)return null;
    let u;try{u=new URL(value,document.baseURI)}catch{return null}
    if(!['http:','https:'].includes(u.protocol) && !(location.protocol==='file:'&&u.protocol==='file:'))return null;
    const a=el('a','open',title);a.href=u.href;a.append(icon('open',14));return a;
  }
  function mount(root, options={}) {
    const lang=options.lang==='en'?'en':'ru',t=(ru,en)=>lang==='en'?en:ru;
    const groups=[], all=new Map();
    for(const g of options.groups||[]){
      const group={title:g.title,items:[],i:groups.length};
      for(const row of g.items||[]){
        if(row.id==null||!row.title||all.has(String(row.id)))continue;
        const entry={...row,id:String(row.id),group,index:group.items.length};
        group.items.push(entry);all.set(entry.id,entry);
      }
      if(group.items.length)groups.push(group);
    }
    const host=el('div');host.style.cssText='height:100%;width:100%;min-height:0;min-width:0';
    root.replaceChildren(host);
    const shadow=host.attachShadow({mode:'open'});
    const frame=el('section','wrap');frame.lang=lang;
    frame.setAttribute('aria-label',options.title||t('Атлас','Atlas'));
    shadow.append(el('style',null,css),frame);
    if(!all.size){frame.append(el('p','read',t('Пока нет разделов','No sections yet')));return {select(){},destroy(){host.remove()}}}
    let selected=all.get(String(options.active))||all.values().next().value;
    let mode='graph',query='',phone=false,compact=false,activeDrag,pan={x:0,y:0,k:1},observer;
    const expanded=new Set([selected.group]), side=el('nav','side'), center=el('div','center'), reader=el('aside','reader');
    const tree=el('div','tree scroll'), read=el('div','read scroll'), board=el('div','board'), scene=el('div','scene');
    const scale=el('span','scale','100%'),crumb=el('div','crumb'),full=el('div','full scroll'), tools=el('div','tools');
    const top=el('div','top'), tabs=el('div','tabs'),foot=el('div','foot'),scrim=el('button','scrim');
    frame.append(side,center,reader,scrim);center.append(top,crumb,board,full,tools,foot);board.append(scene);
    const toc=t('Оглавление','Contents'),info=t('О разделе','Details');
    const navButton=button(toc,()=>panel('left'),'icon','menu'),infoButton=button(info,()=>panel('right'),'icon','reader');
    top.append(navButton,tabs,infoButton);
    function closeDrawers(){
      if(compact)frame.classList.add('left-off');
      if(phone)frame.classList.add('right-off');
      sync();
    }
    function sync(){
      const left=!frame.classList.contains('left-off'),right=!frame.classList.contains('right-off');
      scrim.hidden=!(compact&&left||phone&&right);
      navButton.setAttribute('aria-expanded',String(left));infoButton.setAttribute('aria-expanded',String(right));
    }
    function panel(which) {
      const wasHidden=frame.classList.contains(which+'-off');
      closeDrawers();frame.classList.toggle(which+'-off',!wasHidden);sync();
      if(which==='left'&&wasHidden){search.focus();reveal()}
      if(which==='right'&&wasHidden&&phone)read.scrollTop=0;
    }
    scrim.setAttribute('aria-label',t('Закрыть','Close'));scrim.onclick=closeDrawers;
    function header(node,title,which){
      const bar=el('div','bar',title);node.setAttribute('aria-label',title);
      if(which==='left')bar.append(el('span','badge',String(all.size)));
      bar.append(button(t('Скрыть панель','Hide panel'),()=>{panel(which);(which==='left'?navButton:infoButton).focus()},'icon','close'));
      node.append(bar);
    }
    header(side,toc,'left');header(reader,info,'right');
    const input=el('label','search'),search=el('input');search.type='search';search.placeholder=t('Найти тему','Find a topic');
    search.setAttribute('aria-label',search.placeholder);input.append(icon('search',15),search);side.append(input,tree);reader.append(read);
    search.oninput=()=>{query=search.value.toLocaleLowerCase().trim();outline()};
    search.onkeydown=e=>{if(e.key==='Enter')tree.querySelector('.leaf')?.click()};
    const names={graph:t('Граф','Graph'),cards:t('Карточки','Cards'),book:t('Урок','Read')};
    for(const key of Object.keys(names)){
      const b=button(names[key],()=>view(key),'',key);b.dataset.mode=key;b.append(names[key]);tabs.append(b);
    }
    function outline(){
      const f=document.createDocumentFragment();
      for(const group of groups){
        const matches=group.items.filter(e=>!query||[group.title,e.title,e.summary,e.id].join(' ').toLocaleLowerCase().includes(query));
        if(!matches.length)continue;
        const open=query||expanded.has(group);
        const b=button(group.title,()=>{
          if(query){query='';search.value='';expanded.add(group)}
          else if(expanded.has(group))expanded.delete(group);else expanded.add(group);
          outline();tree.querySelector('[data-group="'+group.i+'"]')?.focus({preventScroll:true});
        },'group','arrow');
        b.dataset.group=group.i;b.append(el('span',null,group.title),el('b',null,String(matches.length)));
        b.setAttribute('aria-expanded',String(!!open));f.append(b);
        if(open){
          const twig=el('div','twig');
          for(const row of matches){
            const leaf=button(row.title,()=>select(row.id),'leaf');
            leaf.append(el('small',null,(group.i+1)+'.'+(row.index+1)),el('span',null,row.title));
            leaf.style.setProperty('--color',colors[group.i%colors.length]);
            if(row===selected){leaf.classList.add('active');leaf.setAttribute('aria-current','page')}
            twig.append(leaf);
          }
          f.append(twig);
        }
      }
      if(!f.childNodes.length)f.append(el('p','faint',t('Нет совпадений','No matching topics')));
      tree.replaceChildren(f);
    }
    function reveal(){
      const n=tree.querySelector('.active');if(!n)return;
      const r=n.getBoundingClientRect(),b=tree.getBoundingClientRect();
      if(r.top<b.top||r.bottom>b.bottom)tree.scrollTop+=r.top-b.top-b.height*.37;
    }
    function related(){
      return Array.from(new Set((selected.related||[]).map(id=>all.get(String(id))).filter(x=>x&&x!==selected)));
    }
    function nearby(n){
      const rel=related(),same=selected.group.items.filter(x=>x!==selected&&!rel.includes(x));
      same.sort((a,b)=>Math.abs(a.index-selected.index)-Math.abs(b.index-selected.index));
      return [...rel,...same].slice(0,n);
    }
    function listing(item){
      const box=el('div','listing'),bar=el('header','',item.language||'flang'),code=String(item.code);
      const copy=button(t('Копировать код','Copy code'),async()=>{
        try{await navigator.clipboard.writeText(code);copy.replaceChildren(icon('check'));setTimeout(()=>copy.replaceChildren(icon('copy')),1350)}
        catch{const range=document.createRange();range.selectNodeContents(pre);const s=document.getSelection();s.removeAllRanges();s.addRange(range);
          copy.title=t('Нажмите Ctrl+C или ⌘C','Press Ctrl+C or ⌘C')}
      },'icon','copy');
      const run=safeLink(t('В песочницу','Playground'),item.play);
      if(run)bar.append(run);
      const pre=el('pre');bar.append(copy);box.append(bar,pre);
      for(const word of code.split(/("[^"\n]*"|«[^»]+»|\b(?:const|let|function|return|module|returns|if|else|true|false)\b|(?:модуль|функция|тотальная|возвращает|принимает|обеспечивает|строк[уаие]?|список|утверждаем|теорема|следовательно|дано|ожидается|пример)(?=\s|$))/g)){
        if(!word)continue;
        if(word.startsWith('"'))pre.append(el('em',null,word));
        else if(/^(?:«|const$|let$|function$|return|module$|if$|else$|true$|false$|модуль$|функция$|тотальная$|возвращает$|принимает$|обеспечивает$|строк[уаие]?$|список$|утверждаем$|теорема$|следовательно$|дано$|ожидается$|пример$)/.test(word))pre.append(el('b',null,word));
        else pre.append(word);
      }
      return box;
    }
    function links(parent,items,label){
      if(!items.length)return;
      const block=el('div','block'),title=el('h3',null,label);title.prepend(icon('graph',16));block.append(title);
      for(const other of items){
        const b=button(other.title,()=>select(other.id),'link'),dot=el('i','dot');
        dot.style.setProperty('--color',colors[other.group.i%colors.length]);b.append(dot,el('span',null,other.title),icon('arrow',14));block.append(b)
      }
      parent.append(block);
    }
    function detail(parent,big){
      const entry=selected;parent.replaceChildren();parent.scrollTop=0;
      parent.append(el('div','kicker',entry.group.title),el('h2',null,entry.title));
      if(entry.summary)parent.append(el('p',null,entry.summary));
      if(options.renderIntro)options.renderIntro(parent,entry,big);
      if(entry.code)parent.append(listing(entry));
      if(entry.body&&entry.body!==entry.summary)parent.append(el('p',null,entry.body));
      const link=safeLink(entry.action||t('Открыть материал','Open resource'),entry.href);if(link)parent.append(link);
      if(typeof options.renderExtra==='function')options.renderExtra(parent,entry,big,listing);
      const rel=related();
      links(parent,rel.slice(0,big?40:8),t('Связи','Related'));
      if(rel.length<3)links(parent,nearby(5).filter(e=>!rel.includes(e)&&e.group===entry.group),t('В этом разделе','In this section'));
    }
    function select(id,notify=true){
      if(notify&&selected?.id===String(id)&&!query){closeDrawers();return}
      const item=all.get(String(id));if(!item)return;
      selected=item;query='';search.value='';expanded.add(item.group);
      closeDrawers();outline();reveal();detail(read,false);reset();view(mode);
      if(notify&&options.onSelect)options.onSelect(item.id);
    }
    function view(key){
      mode=key;
      for(const b of tabs.children)b.setAttribute('aria-pressed',String(b.dataset.mode===key));
      const section=button(selected.group.title,()=>view('cards'));
      section.textContent=selected.group.title===selected.title?t('Все карточки','All cards'):selected.group.title;
      crumb.replaceChildren(section,icon('arrow',12),el('span',null,selected.title));
      board.hidden=tools.hidden=foot.hidden=key!=='graph';full.hidden=key==='graph';
      full.classList.toggle('grid',key==='cards');full.scrollTop=0;
      if(key==='book')detail(full,true);
      if(key==='cards'){
        full.replaceChildren();
        for(const row of selected.group.items){
          const b=button(row.title,()=>{select(row.id);view('book')},'card'+(row===selected?' current':''));
          b.append(el('span','kicker',(row.group.i+1)+'.'+(row.index+1)),el('h3',null,row.title));
          if(row.summary)b.append(el('p',null,row.summary));full.append(b)
        }
      }
      if(key==='graph')draw();
    }
    function transform(){
      scene.style.transform='translate('+pan.x+'px,'+pan.y+'px) scale('+pan.k+')';
      scale.textContent=Math.round(100*pan.k)+'%';
    }
    function zoom(factor){pan.k=Math.max(.56,Math.min(2.7,pan.k*factor));transform()}
    function reset(){pan={x:0,y:0,k:1};transform()}
    tools.append(button(t('Увеличить','Zoom in'),()=>zoom(1.2),'icon','plus'),
      button(t('Уменьшить','Zoom out'),()=>zoom(1/1.2),'icon','minus'),
      button(t('По центру','Recenter'),reset,'icon','fit'));
    for(const [text,color] of [[t('Выбрано','Selected'),'#68e6cf'],[t('Связи','Related'),colors[0]],[t('Рядом','Nearby'),colors[1]]]){
      const n=el('span',null,text),dot=el('i');dot.style.setProperty('--color',color);n.prepend(dot);foot.append(n)
    }
    foot.append(scale);
    board.addEventListener('wheel',e=>{if(e.ctrlKey||e.metaKey)return;e.preventDefault();zoom(e.deltaY<0?1.1:1/1.1)},{passive:false});
    board.onpointerdown=e=>{
      if(e.button!==0||e.target.closest('button'))return;
      activeDrag={x:e.clientX-pan.x,y:e.clientY-pan.y};board.setPointerCapture(e.pointerId)
    };
    board.onpointermove=e=>{if(!activeDrag)return;pan.x=e.clientX-activeDrag.x;pan.y=e.clientY-activeDrag.y;transform()};
    board.onpointerup=board.onpointercancel=board.onlostpointercapture=()=>{activeDrag=null};
    board.ondblclick=e=>{if(!e.target.closest('button'))reset()};
    function draw(){
      if(mode!=='graph')return;
      const w=board.clientWidth,h=board.clientHeight;if(!w||!h)return;
      const dense=w<535||h<450, small=w<380||h<360;
      const rel=new Set(related()),nodes=nearby(small?4:dense?6:8);
      const cx=w*.485,cy=h*.473,rx=w*(dense?.292:.331),ry=h*(small?.329:.344);
      const line=svg('svg',{width:w,height:h,class:'edges','aria-hidden':true});
      scene.replaceChildren(line);
      for(const k of [-21,22,0]){
        line.append(svg('ellipse',{cx,cy,rx:rx*1.28,ry:ry*(k?.59:1.04),fill:'none',
          stroke:'#37516a',opacity:'.35','stroke-dasharray':k?'2 6':'1 5',transform:'rotate('+k+' '+cx+' '+cy+')'}));
      }
      const make=(item,x,y,hub,color)=>{
        const b=button(item.title,()=>{if(hub){if(phone)panel('right');else view('book')}else select(item.id)},hub?'node hub':'node');
        b.style.cssText='left:'+x+'px;top:'+y+'px;--color:'+color+';--d:'+(hub?(dense?60:76):(dense?42:53))+'px;--w:'+Math.max(82,Math.min(hub?208:168,w*(hub?.37:dense?.294:.224)))+'px';
        b.append(hub?icon('graph',dense?24:29):document.createTextNode((item.group.i+1)+'.'+(item.index+1)),el('span','label',item.title));
        scene.append(b);
      };
      nodes.forEach((item,i)=>{
        const a=-Math.PI*.5+2*Math.PI*i/nodes.length;
        const x=cx+rx*Math.cos(a),y=cy+ry*Math.sin(a)-((Math.sin(a)>.8)?10:0);
        const stroke=rel.has(item)?colors[0]:colors[1];
        const bend= i%2?1:-1,qx=(cx+x)*.5+(cy-y)*.114*bend,qy=(cy+y)*.5+(x-cx)*.114*bend;
        const edge=svg('path',{d:'M'+cx+' '+cy+' Q'+qx+' '+qy+' '+x+' '+y,fill:'none',stroke,
          opacity:rel.has(item)?.66:.41,'stroke-width':rel.has(item)?1.8:1.25});
        if(!rel.has(item))edge.setAttribute('stroke-dasharray','4 5');
        line.append(edge,svg('circle',{cx:cx*.25+qx*.5+x*.25,cy:cy*.25+qy*.5+y*.25,r:2.2,fill:stroke}));
        make(item,x,y,false,stroke);
      });
      make(selected,cx,cy,true,'#63dec6');transform();
    }
    frame.onkeydown=e=>{if(e.key==='Escape'){closeDrawers();reset()}};
    function size(){
      const w=frame.clientWidth;
      if(w<=1030&&!compact)frame.classList.add('left-off');
      if(w<=760&&!phone)frame.classList.add('right-off');
      if(w>1030&&compact)frame.classList.remove('left-off');
      if(w>760&&phone)frame.classList.remove('right-off');
      compact=w<=1030;phone=w<=760;
      frame.classList.toggle('compact',compact);frame.classList.toggle('phone',phone);
      sync();draw()
    }
    size();select(selected.id,false);
    observer=new ResizeObserver(()=>size());observer.observe(frame);observer.observe(board);
    return {select(id){select(id,false)},destroy(){observer.disconnect();host.remove()}};
  }
  global.DigitableAtlas={mount};
})(window);
