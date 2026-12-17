// Shipped verbatim in the offline map. A row is [input, left side, right side].
// Values are indices in a finite set. Every check enumerates its stated domain.
export function categoryExamples(t) {
  const range = n => Array.from({length:n}, (_,i)=>i);
  const two = range(2), three = range(3);
  const field = (name,values,n=3,keys=range(values.length)) =>
    ({name,values,choices:range(n),keys});
  const bit = (name,value=0) => field(name,[value],2,['']);
  const pairs = (xs,ys,fn) => xs.flatMap(x=>ys.map(y=>fn(x,y)));
  const triangle = (a,b,c,f,g,h) => ['triangle',[a,b,c],[f,g,h]];
  const square = (a,b,c,d,f,g,h,k) => ['square',[a,b,c,d],[f,g,h,k]];
  const fork = (a,b,c,f,g) => ['fork',[a,b,c],[f,g]];
  const chain = (a,b,c,f,g) => ['chain',[a,b,c],[f,g]];
  const pair = (a,b,f,g) => ['pair',[a,b],[f,g]];
  const permutations = [1,2,0];
  const sorted = a => a[0]<=a[1] && a[1]<=a[2];
  return {
    base:{
      path:'basic', ref:'category', name:t('Композиция функций','Function composition'),
      idea:t('В категории множеств стрелки — функции. Если f ведёт из A в B, а g из B в C, их композиция отправляет x в g(f(x)). Треугольник коммутирует, когда прямая стрелка h даёт тот же ответ для каждого x.',
        'Arrows in the category of sets are functions. Follow f from A to B, then g from B to C. The triangle commutes when the direct arrow h gives the same answer for every input x.'),
      task:t('Измени f(1). Какой элемент таблицы h нужно исправить?','Change f(1). Which entry of h needs to change?'),
      diagram:triangle('A','B','C','f','g','h'),
      fields:[field('f',permutations),field('g',[2,1,0]),field('h',[1,0,2])],
      law:'g(f(x)) = h(x)',
      check:([f,g,h])=>three.map(x=>['x = '+x,g[f[x]],h[x]])
    },
    span:{
      path:'span-equivalence',ref:'category',name:t('Умножение спана','Multiplication of a span'),
      idea:t('У категории с одним объектом все стрелки можно составлять друг с другом. У спана над точкой обе ноги единственны, а его композиция с собой состоит из пар стрелок. Задайте их произведения в таблице m. Число 0 обозначает единичную стрелку.',
        'In a category with one object every pair of arrows is composable. A span over a point has unique legs, and its composite with itself consists of pairs of arrows. The table m gives their products. Arrow 0 is the identity.'),
      task:t('Поменяйте m(1,1). Получится ли группа при обоих значениях?','Change m(1,1). Do both values give a group?'),
      diagram:chain('S × S','S','•','m','!'),
      fields:[field('m',[0,1,1,0],2,['0,0','0,1','1,0','1,1'])],
      law:'m(0,x) = x = m(x,0) · m(m(x,y),z) = m(x,m(y,z))',
      check:([m])=>{
        const mul=(x,y)=>m[2*x+y];
        return [...two.map(x=>['0 · '+x,mul(0,x),x]),...two.map(x=>[x+' · 0',mul(x,0),x]),
          ...two.flatMap(x=>pairs(two,two,(y,z)=>[[x,y,z].join(', '),mul(mul(x,y),z),mul(x,mul(y,z))]))];
      }
    },
    nerve:{
      path:'nerve-segal',ref:'Segal%2Bcondition',name:t('Диагонали симплекса','Diagonals of a simplex'),
      idea:t('Три последовательные стрелки определяют 3-симплекс нерва. В категории с одним объектом и сложением по модулю 3 длинное ребро равно сумме коротких. Квадрат показывает два пути из вершины 0 в вершину 3.',
        'Three consecutive arrows determine a 3-simplex in the nerve. For a one-object category with addition modulo 3, a long edge is the sum of its parts. The square shows two paths from vertex 0 to vertex 3.'),
      task:t('Измените ребро 12. Восстановите 02, 13 и 03 по четырём треугольникам.','Change edge 12. Recover 02, 13 and 03 using the four triangles.'),
      diagram:square('0','1','2','3','01','02','13','23'),
      fields:['01','12','23','02','13','03'].map((name,i)=>field(name,[[1,2,2,0,1,2][i]],3,[''])),
      law:'eᵢⱼ + eⱼₖ ≡ eᵢₖ (mod 3)',
      check:([[a],[b],[c],[d],[e],[f]])=>[['012',(a+b)%3,d],['123',(b+c)%3,e],['023',(d+c)%3,f],['013',(a+e)%3,f]]
    },
    two:{
      path:'bicategory',ref:'bicategory',name:t('Закон обмена','Interchange'),
      idea:t('Возьмите 2-категорию с одним объектом и одной 1-стрелкой. Её 2-клетки — биты, обе композиции заданы сложением по модулю 2. Сравните результат сборки четырёх клеток по строкам и по столбцам. Метки a, b задают верхний ряд, c, d — нижний.',
        'Take a 2-category with one object and one 1-arrow. Its 2-cells are bits, with addition modulo 2 in both directions. Compose the top row a, b and the bottom row c, d. Compare with composing columns first.'),
      task:t('Измените одну клетку и пересчитайте обе суммы r и s.','Change one cell and recompute both totals r and s.'),
      diagram:square('a','b','c','d','+','+','+','+'),
      fields:[bit('a',1),bit('b'),bit('c',1),bit('d',1),bit('r',1),bit('s',1)],
      law:'r = (a + b) + (c + d) · s = (a + c) + (b + d)',
      check:([[a],[b],[c],[d],[r],[s]])=>[['r',(a^b)^(c^d),r],['s',(a^c)^(b^d),s],['r = s',r,s]]
    },
    higher:{
      path:'horn',ref:'quasi-category',name:t('Заполнение внутреннего рога','Filling an inner horn'),
      idea:t('Рог Λ²₁ оставляет две стороны треугольника. В нерве порядка 0 ≤ 1 ≤ 2 стрелка существует ровно при x ≤ y. Выберите вершины x, y, z и концы u, v недостающей стрелки. В этом нерве заполнение единственно. В квазикатегории в общем случае требуется только существование.',
        'The horn Λ²₁ contains two sides of a triangle. In the nerve of 0 ≤ 1 ≤ 2 there is an arrow precisely when x ≤ y. Choose vertices x, y, z and endpoints u, v for the missing arrow. This nerve has a unique filler. A quasi-category only requires existence.'),
      task:t('Сделайте ребро x → y тождественным. Какая диагональ остаётся?','Make x → y an identity. Which diagonal remains?'),
      diagram:triangle('x','y','z','≤','≤','u → v'),
      fields:['x','y','z','u','v'].map((name,i)=>field(name,[[0,1,2,0,2][i]],3,[''])),
      law:'x ≤ y ≤ z · u = x · v = z',
      check:([[x],[y],[z],[u],[v]])=>[['x ≤ y',x<=y,true],['y ≤ z',y<=z,true],['u',u,x],['v',v,z],['u ≤ v',u<=v,true]]
    },
    sheaf:{
      path:'sheaf',ref:'sheaf',name:t('Склейка на пересечении','Gluing on an overlap'),
      idea:t('Рассмотрим функции со значениями 0 или 1 на трёх точках. Локальная функция f определена на {0, 1}, g — на {1, 2}. Единственная глобальная функция h существует, когда оба сечения совпадают в точке 1.',
        'Consider functions on three points with values 0 or 1. The local function f is defined on {0, 1}, and g on {1, 2}. A unique global function h exists when the two sections agree at point 1.'),
      task:t('Поменяйте g(1). Можно ли восстановить склейку, меняя только h?','Change g(1). Can you restore gluing by changing h alone?'),
      diagram:fork('U ∪ V','U','V','h|U','h|V'),
      fields:[field('f',[0,1],2),field('g',[1,0],2,[1,2]),field('h',[0,1,0],2)],
      law:'f(1) = g(1) · h|U = f · h|V = g',
      check:([f,g,h])=>[['U ∩ V',f[1],g[0]],...two.map(x=>['U · '+x,h[x],f[x]]),...two.map(x=>['V · '+(x+1),h[x+1],g[x]])]
    },
    topos:{
      path:'topos',ref:'subobject%2Bclassifier',name:t('Характеристическая функция','Characteristic function'),
      idea:t('В топосе множеств подобъект выбирается характеристической функцией χ со значениями в {0, 1}. Верхний левый угол квадрата — множество точек, попавших в 1. В строке A отметьте, какие точки принадлежат подмножеству.',
        'In the topos of sets a subobject is classified by a function χ with values in {0, 1}. The upper left corner is the set of points mapping to 1. Use row A to mark which points belong to the subset.'),
      task:t('Задайте пустое подмножество. Как выглядит χ для всего X?','Choose the empty subset. What is χ for all of X?'),
      diagram:square('A','1','X','Ω','!','i','true','χ'),
      fields:[field('A',[1,0,1],2),field('χ',[1,0,1],2)],
      law:'A = χ⁻¹({1})',
      check:([a,p])=>three.map(x=>['x = '+x,a[x],p[x]])
    },
    model:{
      path:'model',ref:'model%2Bcategory',name:t('Диагональный подъём','A diagonal lift'),
      idea:t('Пусть i включает точку в {0, 1} как 0, а p отправляет 0 и 1 в 0, точку 2 в 1. Подъём d должен продолжать u и проектироваться в v. Это один квадрат для проверки свойства подъёма.',
        'Let i include one point as 0 in {0, 1}. The map p sends 0 and 1 to 0 and sends 2 to 1. A lift d must extend u and project to v. This is one square testing the lifting property.'),
      task:t('Положите v(1) = 0. Сколько теперь подъёмов?','Set v(1) = 0. How many lifts are there now?'),
      diagram:['lift',['1','X','B','Y'],['u','i','p','v','d']],
      fields:[field('u',[1],3,['•']),field('v',[0,1],2),field('d',[1,2])],
      law:'p ∘ u = v ∘ i · d ∘ i = u · p ∘ d = v',
      check:([[u],v,d])=>{
        const p=[0,0,1];
        return [['p ∘ u',p[u],v[0]],['d ∘ i',d[0],u],...two.map(x=>['p ∘ d · '+x,p[d[x]],v[x]])];
      }
    },
    localization:{
      path:'localization-functor',ref:'localization%2Bof%2Ba%2Bcategory',name:t('Обращение стрелки','Inverting an arrow'),
      idea:t('Локализация добавляет обратные к выбранным стрелкам. Чтобы функтор в множества продолжался на локализацию, образ каждой такой стрелки должен иметь обратную функцию. Проверьте два сокращения в зигзагах.',
        'Localization formally inverts chosen arrows. For a set-valued functor to extend, each chosen arrow must map to a function with an inverse. Check both cancellations in zigzags.'),
      task:t('Поменяйте два значения w местами. Восстановите обратную функцию r.','Swap two outputs of w. Recover its inverse r.'),
      diagram:pair('F(A)','F(B)','w','r'),
      fields:[field('w',[2,0,1]),field('r',[1,2,0])],
      law:'r ∘ w = id · w ∘ r = id',
      check:([w,r])=>[...three.map(x=>['A · '+x,r[w[x]],x]),...three.map(x=>['B · '+x,w[r[x]],x])]
    },
    derived:{
      path:'derived',ref:'derived%2Bcategory',name:t('Квазиизоморфизм','Quasi-isomorphism'),
      idea:t('Над полем из двух элементов возьмите комплекс из двух членов с дифференциалом d(x,y) = (x,0) между степенями 0 и 1. Цепное отображение задано f(x,y) = (ax,by) и g(x,y) = (cx + ey,hy). На ядре действует b, на коядре h. Оба должны быть обратимы.',
        'Over the two-element field take a two-term complex with differential d(x,y) = (x,0) in degrees 0 and 1. Use f(x,y) = (ax,by) and g(x,y) = (cx + ey,hy). The map on the kernel is b and the map on the cokernel is h. Both must be invertible.'),
      task:t('Положите a = c = 0. Почему отображение остаётся квазиизоморфизмом?','Set a = c = 0. Why is the map still a quasi-isomorphism?'),
      diagram:square('C⁰','C¹','C⁰','C¹','d','f','g','d'),
      fields:[bit('a',1),bit('b',1),bit('c',1),bit('e'),bit('h',1)],
      law:'d ∘ f = g ∘ d · H⁰(f) = H¹(g) = 1',
      check:([[a],[b],[c],[e],[h]])=>{
        const d=([x])=>[x,0], f=([x,y])=>[a*x,b*y], g=([x,y])=>[(c*x)^(e*y),h*y];
        return [...pairs(two,two,(x,y)=>['('+x+','+y+')',d(f([x,y])).join(','),g(d([x,y])).join(',')]),
          ['H⁰',f([0,1])[1],1],['H¹',g([0,1])[1],1]];
      }
    },
    closed:{
      path:'closed',ref:'cartesian%2Bclosed%2Bcategory',name:t('Каррирование','Currying'),
      idea:t('У функции f на парах (z, x) можно зафиксировать z. Получится функция от x, то есть элемент Yˣ. Для двух битов строка 10 означает, что при x = 0 ответ равен 1, а при x = 1 равен 0.',
        'Fix z in a function f on pairs (z, x). This gives a function of x, an element of Yˣ. In the two-bit row 10, input 0 gives 1 and input 1 gives 0.'),
      task:t('Измените f(01). Какую строку надо поменять в g?','Change f(01). Which row of g needs to change?'),
      diagram:triangle('Z × X','Yˣ × X','Y','g × id','ev','f'),
      fields:[field('f',[0,1,1,0],2,['00','01','10','11']),{name:'g',keys:[0,1],values:['01','10'],choices:['00','01','10','11']}],
      law:'g(z)(x) = f(z, x)',
      check:([f,g])=>pairs(two,two,(z,x)=>['('+z+', '+x+')',Number(g[z][x]),f[2*z+x]])
    },
    comonad:{
      path:'comonad',ref:'comonad',name:t('Оператор внутренности','Interior operator'),
      idea:t('В категории порядка у комонады W есть стрелки W(x) → x и W(x) → W(W(x)). Монотонность и первая стрелка дают обратное неравенство для второй. На цепи получаем W(W(x)) = W(x).',
        'On a poset a comonad W has arrows W(x) → x and W(x) → W(W(x)). Monotonicity and the first arrow give the reverse inequality for the second. Hence W(W(x)) = W(x).'),
      task:t('Попробуйте W = [0, 0, 1]. Что будет при втором применении?','Try W = [0, 0, 1]. What changes on a second pass?'),
      diagram:chain('W²x','Wx','x','ε','ε'),
      fields:[field('W',[0,1,1])],
      law:'Wx ≤ x · WWx = Wx · W0 ≤ W1 ≤ W2',
      check:([w])=>[['W0 ≤ W1 ≤ W2',sorted(w),true],...three.flatMap(x=>[['W('+x+') ≤ '+x,w[x]<=x,true],['WW('+x+')',w[w[x]],w[x]]])]
    },
    profunctor:{
      path:'profunctor',ref:'profunctor',name:t('Два направления','Two directions'),
      idea:t('Профунктор из C в D задаёт функтор Cᵒᵖ × D → Set. Возьмём две цепи 0 ≤ 1 и только пустое и одноэлементное множества. Отмеченная пара (x, y) остаётся отмеченной, если уменьшить x или увеличить y.',
        'A profunctor from C to D is a functor Cᵒᵖ × D → Set. Use the chain 0 ≤ 1 twice and let each value be empty or a singleton. A marked pair (x, y) stays marked if x decreases or y increases.'),
      task:t('Отметьте пару 10. Какие ещё пары придётся отметить?','Mark 10. Which other pairs must be marked?'),
      diagram:square('10','11','00','01','+y','−x','−x','+y'),
      fields:[field('P',[0,1,0,1],2,['00','01','10','11'])],
      law:'P(1,y) ≤ P(0,y) · P(x,0) ≤ P(x,1)',
      check:([p])=>[[2,0],[3,1],[0,1],[2,3]].map(([i,j])=>[('0'+i.toString(2)).slice(-2)+' → '+('0'+j.toString(2)).slice(-2),p[i]<=p[j],true])
    },
    coend:{
      path:'coend-yoneda',ref:'co-Yoneda%2Blemma',name:t('Лемма ко-Йонеды','The co-Yoneda lemma'),
      idea:t('Пусть в категории есть одна нетождественная стрелка u из A в B. В коконце для F(B) пара (u, x) отождествляется с (id_B, F(u)(x)). Поэтому метка p(x) для первой пары должна совпасть с меткой q(F(u)(x)) для второй.',
        'Suppose u from A to B is the only nonidentity arrow. The coend for F(B) identifies (u, x) with (id_B, F(u)(x)). A label p(x) on the first pair must agree with the label q(F(u)(x)) on the second.'),
      task:t('Отправьте два входа в одно значение F(u). Могут ли их метки p различаться?','Send two inputs to the same output under F(u). Can their p labels differ?'),
      diagram:triangle('F(A)','F(B)','Y','F(u)','q','p'),
      fields:[field('F(u)',[1,0,1],2),field('q',[0,1],2),field('p',[1,0,1],2)],
      law:'p(x) = q(F(u)(x))',
      check:([u,q,p])=>three.map(x=>['x = '+x,p[x],q[u[x]]])
    },
    examples:{
      path:'groupoid',ref:'groupoid',name:t('Обратная стрелка','Inverse arrows'),
      idea:t('В группоиде у каждой стрелки есть обратная. У биекций трёхэлементного множества обе композиции с обратной возвращают исходную точку. Проверить нужно оба порядка.',
        'In a groupoid every arrow has an inverse. For a bijection of a three-element set, composing with its inverse returns the input. Check both orders.'),
      task:t('Отправь две точки в одну. Можно ли теперь подобрать g?','Send two inputs to the same point. Can any choice of g undo this?'),
      diagram:pair('A','B','f','g'),
      fields:[field('f',permutations),field('g',[2,0,1])],
      law:'g ∘ f = id_A,   f ∘ g = id_B',
      check:([f,g])=>three.flatMap(x=>[['g(f('+x+'))',g[f[x]],x],['f(g('+x+'))',f[g[x]],x]])
    },
    functors:{
      path:'functor',ref:'functor',name:t('Функтор между порядками','Functors between orders'),
      idea:t('Рассмотрим цепь 0 ≤ 1 ≤ 2 как категорию. Из x в y есть единственная стрелка, если x ≤ y, иначе стрелок нет. Функтор в такую же цепь обязан сохранить каждое сравнение.',
        'View 0 ≤ 1 ≤ 2 as a category. There is one arrow from x to y when x ≤ y and none otherwise. A functor to the same chain must preserve every comparison.'),
      task:t('Склей две соседние точки, затем переставь крайние. Когда пропадает нужная стрелка?','Merge two adjacent points, then swap the endpoints. When is a required arrow missing?'),
      diagram:chain('0','1','2','≤','≤'),
      fields:[field('F',[0,1,2])],law:'x ≤ y  ⇒  F(x) ≤ F(y)',
      check:([f])=>three.flatMap(x=>three.slice(x).map(y=>[x+' ≤ '+y+' → '+f[x]+' ≤ '+f[y],f[x]<=f[y],true]))
    },
    free:{
      path:'free',ref:'free%20category',name:t('Слова из стрелок','Words of arrows'),
      idea:t('Пусть у графа одна вершина и две петли a и b. В свободной категории стрелки — слова из этих букв. Можно склеивать пути, пустое слово служит единицей. Равенство путей означает посимвольное совпадение.',
        'Take a graph with one vertex and two loops a and b. Its free category has words as arrows. Composition concatenates words, with the empty word as identity. Paths agree exactly when their letters agree in order.'),
      task:t('Сравни ab и ba. Замени одну из петель пустым путём ε.','Compare ab and ba. Replace either loop with the empty path ε.'),
      diagram:triangle('•','•','•','p','q','r'),
      fields:['p','q','r'].map((name,i)=>({name,values:[['a','b','ab'][i]],choices:['ε','a','b','ab','ba','aa','bb'],keys:['']})),
      law:'p · q = r',
      check:([[p],[q],[r]])=>[['p · q', (p+q).replaceAll('ε','')||'ε',r]]
    },
    internal:{
      path:'internal',ref:'internal%2Bcategory',name:t('Какие стрелки можно соединить?','Which arrows compose?'),
      idea:t('Внутренняя категория задаёт объекты и стрелки внутри другой категории. В Set возьмём два объекта и по одной стрелке между каждой парой. Пары для композиции образуют расслоенное произведение по цели и источнику.',
        'An internal category describes its objects and arrows inside an ambient category. In Set take two objects and one arrow for every ordered pair. Composable pairs form a pullback over target and source.'),
      task:t('Задай концы двух стрелок. Если середина совпала, какой должна быть третья стрелка?','Set the endpoints of two arrows. When the middle endpoints match, which third arrow completes the triangle?'),
      diagram:triangle('x','y','z','f','g','h'),
      fields:[field('f',[0,1],2,['s','t']),field('g',[1,0],2,['s','t']),field('h',[0,0],2,['s','t'])],
      law:'t(f) = s(g),   h = (s(f), t(g))',
      check:([f,g,h])=>f[1]!==g[0]?[['t(f) = s(g)',f[1],g[0]]]:[['s(h) = s(f)',h[0],f[0]],['t(h) = t(g)',h[1],g[1]]]
    },
    monoidal:{
      path:'monoidal/coherence-reduction',ref:'monoidal%2Bcategory',name:t('Пятиугольник Маклейна','Mac Lane’s pentagon'),
      idea:t('У четырёх множителей пять расстановок скобок. Ассоциатор меняет (AB)C на A(BC). Аксиома пятиугольника требует, чтобы два пути от ((AB)C)D до A(B(CD)) давали одну стрелку.',
        'Four factors have five bracketings. The associator changes (AB)C into A(BC). The pentagon axiom requires the two paths from ((AB)C)D to A(B(CD)) to give the same arrow.'),
      task:t('В каждой вершине два значения. На ребре 0 оставляет бит на месте, 1 меняет его. Переключи одно ребро и восстанови равенство на другом. Это проверка одной диаграммы.',
        'Each vertex holds a bit. An edge marked 0 keeps it and 1 flips it. Change one edge and restore equality using another. This tests a single diagram.'),
      note:t('В модуле о сведении когерентности обе стрелки продолжают до нормальной формы. Главная лемма отождествляет продолжения, после чего общую обратимую стрелку можно сократить.',
        'The coherence reduction module extends both arrows to normal form. Its main lemma identifies the extensions, so the common invertible arrow can be cancelled.'),
      diagram:['pentagon',['((AB)C)D','(A(BC))D','A((BC)D)','A(B(CD))','(AB)(CD)'],['a','b','c','d','e']],
      fields:['a','b','c','d','e'].map(k=>bit(k)),law:'c ∘ b ∘ a = e ∘ d',
      check:([[a],[b],[c],[d],[e]])=>two.map(x=>['x = '+x,x^a^b^c,x^d^e])
    },
    enriched:{
      path:'enriched',ref:'enriched%20category',name:t('Расстояние как объект стрелок','Distance as a hom-object'),
      idea:t('При обогащении над неотрицательными расстояниями с обратным порядком тензор — сложение. Композиция даёт неравенство треугольника. Здесь расстояния симметричны, а расстояние до себя равно нулю.',
        'Enrich over nonnegative distances with the order reversed and addition as tensor. Composition gives the triangle inequality. Here distances are symmetric and every self-distance is zero.'),
      task:t('Увеличь AC до 5. Как придётся изменить обход через B?','Increase AC to 5. How must the detour through B change?'),
      diagram:triangle('A','B','C','AB','BC','AC'),
      fields:['AB','BC','AC'].map((k,i)=>field(k,[[2,1,3][i]],6,[''])),
      law:'d(x,z) ≤ d(x,y) + d(y,z)',
      check:([[a],[b],[c]])=>[a,b,c].map((x,i)=>[['AB','BC','AC'][i]+' · '+x+' ≤ '+(a+b+c-x),x<=a+b+c-x,true])
    },
    tannaka:{
      path:'tannaka/reconstruction',ref:'Tannaka%2Bduality',name:t('Восстановление сдвига','Recover a translation'),
      idea:t('Группа ℤ/3 действует на себе сложением. Отображение u, которое коммутирует со всеми правыми сдвигами, определяется одним числом u(0). В библиотеке этот шаг используется при восстановлении моноида по его действиям.',
        'The group ℤ/3 acts on itself by addition. A map u commuting with every right translation is determined by u(0). The library uses this step in reconstructing a monoid from its actions.'),
      task:t('Выбери другое u(0). Восстанови два остальных значения по сложению по модулю 3.','Choose a different u(0). Recover the other two values by addition modulo 3.'),
      diagram:square('x','x + k','u(x)','u(x + k)','+ k','u','u','+ k'),
      fields:[field('u',permutations)],law:'u(x + k) = u(x) + k   (mod 3)',
      check:([u])=>pairs(three,three,(x,k)=>['x = '+x+', k = '+k,u[(x+k)%3],(u[x]+k)%3])
    },
    karoubi:{
      path:'karoubi',ref:'Karoubi%20envelope',name:t('Идемпотент','Idempotents'),
      idea:t('Стрелка e из X в X называется идемпотентом, если повторное применение ничего не меняет. В Set она оставляет каждую точку своего образа на месте. В оболочке Каруби пара (X, e) становится объектом с единицей e.',
        'An endomorphism e of X is idempotent when repeating it changes nothing. In Set it fixes every point in its image. In the Karoubi envelope the pair (X, e) becomes an object with identity e.'),
      task:t('Сделай 2 неподвижной точкой. Сколько теперь точек в образе?','Make 2 a fixed point. How many points are now in the image?'),
      diagram:triangle('X','X','X','e','e','e'),
      fields:[field('e',[0,1,1])],law:'e(e(x)) = e(x)',
      check:([e])=>three.map(x=>['x = '+x,e[e[x]],e[x]])
    },
    limits:{
      path:'limits/binary-product',ref:'limit',name:t('Произведение в цепи','A product in a chain'),
      idea:t('Произведение двух объектов — предел диаграммы из двух объектов без стрелок между ними. В цепи 0 ≤ 1 ≤ 2 кандидат p должен лежать ниже a и b. Из любой другой нижней грани в p должна вести стрелка.',
        'A product is the limit of a diagram of two objects with no arrows between them. In 0 ≤ 1 ≤ 2 a candidate p must lie below both a and b. Every other lower bound must have an arrow to p.'),
      task:t('Опусти p с 1 до 0. Проекции остались. Из какой нижней грани нет стрелки в p?','Lower p from 1 to 0. The projections survive. Which lower bound has no arrow to p?'),
      diagram:fork('p','a','b','π₁','π₂'),
      fields:['a','b','p'].map((k,i)=>field(k,[[1,2,1][i]],3,[''])),
      law:'x ≤ p  ⇔  x ≤ a ∧ x ≤ b',
      check:([[a],[b],[p]])=>three.map(x=>['x = '+x,x<=p,x<=a && x<=b])
    },
    logic:{
      path:'quantifiers',ref:'hyperdoctrine',name:t('Условие отправки','Shipping rule'),
      idea:t('f задаёт номер заказа для каждой позиции. P равно 1 для готовой позиции. Для заказа y проверьте отдельно, есть ли позиции и все ли готовы. Задайте решение S для каждого заказа.',
        'Each line belongs to order f(x). P(x) is 1 when the line is ready. Test separately whether order y has any lines and whether all of them are ready. Set the decision S for each order.'),
      task:t('Перенесите позицию 1 в заказ 2. Как изменится S? Затем задержите позицию 0.','Move line 1 to order 2. How does S change? Then delay line 0.'),
      diagram:['fork',[t('Позиции','Lines'),t('Заказы','Orders'),'{0,1}'],['f','P']],
      fields:[field('f',[0,0,1]),field('P',[1,1,0],2),field('S',[1,0,0],2)],
      law:'S(y) = (∃ x. f(x) = y) ∧ (∀ x. f(x) = y ⇒ P(x))',
      check:([f,p,s])=>three.map(y=>{
        const lines=three.filter(x=>f[x]===y);
        const any=Number(lines.length>0),all=Number(lines.every(x=>p[x]));
        return ['S('+y+')  ·  ∃ '+any+'  ∀ '+all,s[y],any*all];
      })
    },
    adjunction:{
      path:'adjunction/basic',ref:'adjoint%20functor',name:t('Сопряжённые монотонные функции','Adjoint monotone maps'),
      idea:t('Для двух цепей сопряжение L ⊣ R означает, что стрелка из L(x) в y существует ровно тогда, когда есть стрелка из x в R(y). Для каждого y правое сопряжённое выбирает наибольший x с L(x) ≤ y.',
        'On chains an adjunction L ⊣ R says that an arrow from L(x) to y exists exactly when one exists from x to R(y). For each y the right adjoint picks the greatest x with L(x) ≤ y.'),
      task:t('Положи L(1) = 1 и подбери R. Почему нельзя оставить R(0) = 1?','Set L(1) = 1 and find R. Why can R(0) no longer be 1?'),
      diagram:pair('X','Y','L','R'),
      fields:[field('L',[0,0,2]),field('R',[1,1,2])],
      law:'L(x) ≤ y  ⇔  x ≤ R(y)',
      check:([l,r])=>pairs(three,three,(x,y)=>['x = '+x+', y = '+y,l[x]<=y,x<=r[y]])
    },
    kan:{
      path:'kan/left-extension',ref:'Kan%2Bextension',name:t('Пропущенная точка','The missing point'),
      idea:t('Вложим подцепь {0, 2} в цепь {0, 1, 2}. Левое расширение Кана монотонной F в ту же цепь в точке y берёт максимум значений F на точках не выше y. Получается наименьшее продолжение.',
        'Include the subchain {0, 2} in {0, 1, 2}. At y the left Kan extension of a monotone F into the same chain takes the maximum of F over points at or below y. This is the least extension.'),
      task:t('Замени H(1) на 1. Функция монотонна, но является ли она наименьшей?','Change H(1) to 1. The map is still monotone. Is it least?'),
      diagram:triangle('{0, 2}','{0, 1, 2}','{0, 1, 2}','i','H','F'),
      fields:[field('F',[0,2],3,[0,2]),field('H',[0,0,2])],law:'H(y) = max { F(x) | i(x) ≤ y }',
      check:([f,h])=>f[0]>f[1]?[['F(0) ≤ F(2)',false,true]]:three.map(y=>['y = '+y,h[y],f[y===2?1:0]])
    },
    monad:{
      path:'monad/basic',ref:'monad',name:t('Замыкание на цепи','Closure on a chain'),
      idea:t('Монада на частично упорядоченном множестве — оператор замыкания. Он монотонен, для каждого x есть стрелка x → T(x), а повторное замыкание даёт тот же результат.',
        'A monad on a poset is a closure operator. It is monotone, each x has an arrow to T(x), and closing a second time gives the same result.'),
      task:t('Попробуй T = [1, 2, 2]. Какой закон нарушен при x = 0?','Try T = [1, 2, 2]. Which law fails for x = 0?'),
      diagram:triangle('x','Tx','TTx','η','η','η ∘ η'),
      fields:[field('T',[1,1,2])],law:'x ≤ Tx,   TTx = Tx,   T0 ≤ T1 ≤ T2',
      check:([f])=>[['T0 ≤ T1 ≤ T2',sorted(f),true],...three.flatMap(x=>[[x+' ≤ T'+x,x<=f[x],true],['TT'+x+' = T'+x,f[f[x]],f[x]]])]
    },
    big:{
      path:'big/monadicity-theorem',ref:'monadicity%20theorem',name:t('Какие объекты являются алгебрами?','Which objects are algebras?'),
      idea:t('Монадичность означает, что функтор сравнения даёт эквивалентность с категорией алгебр. Для замыкания T = [1, 1, 2] на цепи 0 ≤ 1 ≤ 2 алгебре нужна стрелка Tx → x. Она существует ровно у неподвижных точек.',
        'Monadicity means the comparison functor is an equivalence with the category of algebras. For the closure T = [1, 1, 2] on 0 ≤ 1 ≤ 2 an algebra requires an arrow Tx → x. Only fixed points have one.'),
      task:t('Выбери объекты полной подкатегории. Бит 1 включает объект. Сравни набор с алгебрами этой монады.','Select a full subcategory. Set a bit to 1 to include that object. Compare the selection with the algebras of T.'),
      diagram:pair('x','Tx','η','α'),
      fields:[field('S',[0,1,1],2)],law:'x ∈ S  ⇔  T(x) ≤ x',
      check:([s])=>three.map(x=>['x = '+x,!!s[x],[1,1,2][x]<=x])
    },
    factorization:{
      path:'factorization/basic',ref:'factorization%2Bsystem',name:t('Через образ','Through the image'),
      idea:t('Функцию h = [0, 2, 0] можно разложить на сюръекцию p на два элемента и инъекцию i в три элемента. Цель p нумерует точки образа. Нумерацию можно менять.',
        'Factor h = [0, 2, 0] as a surjection p onto two points and an injection i into three points. The target of p numbers the points of the image. This numbering is a choice.'),
      task:t('Поменяй значения i местами. Перенумеруй p так, чтобы восстановить h.','Swap the values of i. Renumber p to recover h.'),
      diagram:triangle('X','I','Y','p','i','h'),
      fields:[field('p',[0,1,0],2),field('i',[0,2])],law:'i ∘ p = h,   im(p) = I,   i(0) ≠ i(1)',
      check:([p,i])=>[['|im(p)|',new Set(p).size,2],['i(0) ≠ i(1)',i[0]!==i[1],true],...three.map(x=>['x = '+x,i[p[x]],[0,2,0][x]])]
    },
    grothendieck:{
      path:'grothendieck-lift',ref:'Grothendieck%2Bconstruction',name:t('Подъём из слоя','Lifting from a fibre'),
      idea:t('Над каждым из двух объектов A и B лежит дискретная категория с тремя точками. Стрелке u соответствует функция F(u) между слоями. В конструкции Гротендика из (A, x) над u ведёт единственная стрелка, в (B, F(u)(x)).',
        'Each base object A and B carries a discrete category of three points. An arrow u acts by a function F(u) between fibres. In the Grothendieck construction the unique arrow over u from (A, x) ends at (B, F(u)(x)).'),
      task:t('Перенеси точку 2 в другую точку слоя B и выбери для неё новую цель y.','Move point 2 to another point of the fibre at B and choose its new target y.'),
      diagram:square('(A, x)','(B, y)','A','B','ũ','π','π','u'),
      fields:[field('F(u)',permutations),field('y',permutations)],law:'y(x) = F(u)(x)',
      check:([u,y])=>three.map(x=>['x = '+x,y[x],u[x]])
    },
    yoneda:{
      path:'yoneda',ref:'Yoneda%20lemma',name:t('Значение на единице','Value at the identity'),
      idea:t('Для F из C в Set естественное преобразование из Hom(A, −) в F определяется элементом a = α(id_A). В категории с одной нетождественной стрелкой u из A в B осталось вычислить α(u).',
        'For F from C to Set a natural transformation from Hom(A, −) to F is determined by a = α(id_A). When u from A to B is the only nonidentity arrow, it remains to find α(u).'),
      task:t('Измени a. Подбери b = α(u) по таблице F(u), чтобы квадрат коммутировал.','Change a. Use the table of F(u) to find b = α(u) that makes the square commute.'),
      diagram:square('{id_A}','{u}','F(A)','F(B)','u ∘ −','α_A','α_B','F(u)'),
      fields:[field('F(u)',permutations),field('a',[1],3,['']),field('b',[2],3,[''])],
      law:'F(u)(a) = b',
      check:([f,[a],[b]])=>[['a = '+a,f[a],b]]
    },
    types:{
      path:'types/pointwise-product',ref:'functor%2Bcategory',name:t('Произведение функторов','A product of functors'),
      idea:t('Произведение функторов в множества вычисляется поточечно. На стрелке u каждая координата движется по своей функции. Здесь F(u) меняет бит, G(u) его сохраняет.',
        'Products of set-valued functors are computed pointwise. Along an arrow u each coordinate follows its own map. Here F(u) flips a bit and G(u) keeps it.'),
      task:t('Задай образ каждой пары. Проверь, что обе проекции коммутируют с действием u.','Set the image of each pair. Check that both projections commute with the action of u.'),
      diagram:square('F×G','F×G','F','F','P(u)','π₁','π₁','F(u)'),
      fields:[{name:'P',keys:['00','01','10','11'],values:['10','11','00','01'],choices:['00','01','10','11']}],
      law:'P(u)(x,y) = (F(u)(x), G(u)(y))',
      check:([p])=>pairs(two,two,(x,y)=>['('+x+', '+y+')',p[2*x+y],String(1-x)+y])
    },
    'gabriel-ulmer':{
      path:'gabriel-ulmer/evaluate-filtered',ref:'Gabriel%E2%80%93Ulmer%2Bduality',
      name:t('На каком шаге видна функция?','When does a map appear?'),
      idea:t('Объект K конечно представим, когда Hom(K, −) сохраняет фильтрованные копределы. Для конечного множества K и растущей цепи множеств образ функции в объединение уже содержится на одном шаге.',
        'An object K is finitely presentable if Hom(K, −) preserves filtered colimits. For a finite set K and an increasing chain of sets, the image of a map into the union already lies in a single stage.'),
      task:t('На шаге n доступны числа от 0 до n. Задай f на трёх точках и найди самый ранний шаг, через который проходит вся функция.','At stage n the numbers 0 to n are available. Choose f on three points and find the earliest stage through which the whole map factors.'),
      diagram:triangle('K','Xₙ','⋃ Xᵢ','fₙ','ιₙ','f'),
      fields:[field('f',[0,1,2],5),field('n',[2],5,[''])],law:'n = max { f(x) | x ∈ K }',
      check:([f,[n]])=>[...three.map(x=>['f('+x+') ≤ n',f[x]<=n,true]),['n = max f',n,Math.max(...f)]]
    }
  };
}

// A one-cell edit gives a reproducible counterexample, including in the offline copy.
export function changedExample(example) {
  const values = example.fields.map(f=>f.values.slice());
  for(const [i,f] of example.fields.entries()){
    for(const [j,value] of f.values.entries()){
      for(const next of f.choices){
        values[i][j]=next;
        if(example.check(values).some(([,a,b])=>a!==b))return values;
      }
      values[i][j]=value;
    }
  }
  throw Error('Missing counterexample for '+example.path);
}

export function verifyExamples(groups, modules) {
  for(const language of ['ru','en']){
    const examples=categoryExamples((a,b)=>language==='ru'?a:b);
    for(const [id] of groups){
      const example=examples[id];
      if(!example || !modules.some(m=>m.path===example.path && m.topic===id))
        throw Error('Missing practice module for '+id);
      for(const f of example.fields){
        if(f.keys.length!==f.values.length||f.values.some(v=>!f.choices.includes(v)))
          throw Error('Invalid inputs for '+id);
      }
      const rows=example.check(example.fields.map(f=>f.values));
      if(!rows.length || rows.some(([,a,b])=>a===undefined || a!==b))
        throw Error('Invalid example for '+id);
      changedExample(example);
    }
  }
}

// URL digits are option indices. Some examples use words or pairs as values.
export function readValues(example,code){
  if(!code || !/^\d+$/.test(code))return null;
  let k=0;
  const input=example.fields.map(f=>f.values.map(()=>f.choices[Number(code[k++])]));
  return k===code.length && !input.flat().includes(undefined) ? input : null;
}

export function indices(example,values){
  return example.fields.map((f,i)=>values[i].map(v=>f.choices.indexOf(v)).join('')).join('');
}

export function scoreStory(id,example,values,story){
  const code=indices(example,values);
  const fixed=[...code].every((v,k)=>story.edit[k]==='1'||v===story.start[k]);
  const rows=example.check(values);
  if(id==='karoubi')rows.push(['|im(e)|',new Set(values[0]).size,2]);
  if(id==='span')rows.push(['m(1,1)',values[0][3],0]);
  if(id==='enriched')rows.push(['AB + BC = AC',values[0][0]+values[1][0],values[2][0]]);
  return {fixed,failed:rows.find(([,a,b])=>a!==b)};
}

export function verifyStories(groups,stories){
  if(Object.keys(stories).length!==groups.length)throw Error('Story count does not match topics');
  const examples=categoryExamples(a=>a);
  for(const [id] of groups){
    const story=stories[id], example=examples[id];
    if(!story || ![story.ru,story.en].every(lines=>lines?.length===7 && lines[6].split('|').length===example.fields.length && lines.every(s=>typeof s==='string'&&s.trim())))
      throw Error('Missing story text for '+id);
    const {start,solution,edit}=story;
    const before=readValues(example,start),after=readValues(example,solution);
    if(!before || !after || !/^[01]+$/.test(edit) || start.length!==edit.length ||
        indices(example,before)!==start || indices(example,after)!==solution)
      throw Error('Invalid story input for '+id);
    const result=scoreStory(id,example,after,story);
    if(result.failed || !result.fixed || !scoreStory(id,example,before,story).failed)
      throw Error('Invalid story goal for '+id);
  }
}
