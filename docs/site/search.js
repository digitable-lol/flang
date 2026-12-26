/* Поиск по документации flang — целиком в браузере.
 *
 * Сервера нет: сайт лежит на GitHub Pages. Библиотек тоже нет — ни одной, и это
 * то же решение, что у разбора markdown и у схем: страница обязана работать без
 * сети, кроме себя самой. CDN — это сеть.
 *
 * Указатель (`search-index.js`) подгружается ЛЕНИВО, при первом касании поля:
 * пришедшему читать страницу он не нужен, а весит сотни килобайт. Загруженный
 * один раз, он лежит в кеше браузера и на остальных страницах берётся оттуда.
 *
 * ── Русский язык ────────────────────────────────────────────────────────────
 * Ищут по-русски, и это главный случай, а не запасной. Отсюда два правила
 * приведения: «ё» и «е» — одна буква (в дереве есть и «свёртка», и «свертка», в
 * словаре языка они стоят соседними ячейками одной строки), и слово
 * сравнивается по ОСНОВЕ, а не целиком: набравший «свёртка» обязан найти
 * «свёртке». Основа берётся отсечением одного русского окончания — это не
 * морфология, а её дешёвая тень, и её хватает: список окончаний закрывает
 * падежи существительных и прилагательных, а латинские имена (`mkdtemp`) не
 * трогает вовсе.
 *
 * ── Без JavaScript ──────────────────────────────────────────────────────────
 * Поле поиска размечено `hidden`, открывает его ЭТОТ скрипт. Не загрузился —
 * поля нет, и страница выглядит ровно как до поиска: боковое оглавление на
 * месте, читать можно всё. Мёртвое поле, которое принимает буквы и не отвечает,
 * хуже отсутствующего.
 *
 * ── Проверяемость ───────────────────────────────────────────────────────────
 * Приведение и отбор — чистые функции, выложенные в `window.флангПоиск`. Тот же
 * файл, что читает браузер, читает и проверка в node (`vm.runInContext` без
 * `document`), поэтому поиск проверяется прогоном и без браузера.
 */
(function () {
  'use strict';

  /* ── Приведение ──────────────────────────────────────────────────────────
     Регистр не мешает; «ё» приравнена к «е»; всё, что не буква и не цифра,
     становится пробелом — так `flang check`, `flang-check` и `flang.check`
     ищутся одинаково. `ПоЗнакам` не склеивает пробелы и не обрезает края:
     длина сохраняется, и место совпадения годится для куска исходного текста. */
  function привестиПоЗнакам(текст) {
    return String(текст).toLowerCase().replace(/ё/g, 'е').replace(/[^\p{L}\p{N}_]/gu, ' ');
  }

  function привести(текст) {
    return привестиПоЗнакам(текст).replace(/\s+/g, ' ').trim();
  }

  /* Окончания отсекаются по одному, от длинных к коротким, и только если
     остаток не короче четырёх знаков: иначе «поле» стало бы «пол», а это другое
     слово. Латиницы в списке нет намеренно — `mkdtemp` и `check` сравниваются
     как есть. */
  var ОКОНЧАНИЯ = [
    'иями', 'ями', 'ами', 'иях', 'ого', 'его', 'ому', 'ему', 'ыми', 'ими',
    'ях', 'ах', 'ой', 'ей', 'ый', 'ий', 'ая', 'яя', 'ое', 'ее', 'ую', 'юю',
    'ам', 'ям', 'ов', 'ев', 'ью', 'ье', 'ья', 'ии', 'ие', 'ия', 'ые', 'ых',
    'а', 'я', 'о', 'е', 'ы', 'и', 'у', 'ю', 'й', 'ь'
  ];

  function основа(слово) {
    for (var i = 0; i < ОКОНЧАНИЯ.length; i++) {
      var к = ОКОНЧАНИЯ[i];
      if (слово.length - к.length >= 4 && слово.slice(слово.length - к.length) === к) {
        return слово.slice(0, слово.length - к.length);
      }
    }
    return слово;
  }

  /** Строка → массив основ. Пустая строка даёт пустой массив. */
  function основыСтроки(текст) {
    var приведённая = привести(текст);
    if (!приведённая) return [];
    var слова = приведённая.split(' ');
    var из = [];
    for (var i = 0; i < слова.length; i++) if (слова[i]) из.push(основа(слова[i]));
    return из;
  }

  /* ── Совпадение ──────────────────────────────────────────────────────────
     Слово поля совпало, если его основа НАЧИНАЕТСЯ с основы запроса. Начало, а
     не равенство: ответ показывается по мере набора, и «свёр» обязан находить
     свёртку раньше, чем слово дописано.

     Обратное начало — тоже совпадение, но только от четырёх знаков. Причина
     измерена: «тотальность» и «тотальная» — разные части речи, отсечение даёт
     «тотальност» и «тотальн», и одностороннее правило не находило страницу
     «Что даёт признак „тотальная“» по слову «тотальность» вовсе. Порог в
     четыре знака держит правило от превращения в «совпадает всё»: основа
     короче четырёх — это предлог или обрубок, начатый с клавиатуры.

     ОБРАТНОЕ НАЧАЛО НЕ РАБОТАЕТ НА КОДАХ ОТКАЗА, и это не осторожность, а
     починка измеренной беды. Подчёркивание слово не разрывает (`_` оставлен в
     приведении нарочно: `FLANG_TYPE` — одно имя, а не два слова), поэтому
     запрос `FLANG_PROOF_INDUCTION_DESCENT` приходит сюда одной основой. По
     обратному правилу с ней совпадало поле «flang» — то есть КАЖДАЯ страница
     сайта, где вообще есть слово «flang». Замерено: по этому запросу первыми
     четырьмя ответами шли «Как встроить flang в чужую программу», её
     английская пара и главная (вес 28, 25, 24, 21), а страница, где этот код
     разобран, стояла пятой (18) — и то потому, что код стоит в её
     подзаголовке. Обратное правило заведено ради русской морфологии, а в имени
     с подчёркиванием морфологии нет: там либо совпало имя целиком, либо не
     совпало ничего. */
  function встречается(основыПоля, искомая) {
    var состав = искомая.indexOf('_') >= 0;
    for (var i = 0; i < основыПоля.length; i++) {
      var поле = основыПоля[i];
      if (поле.length >= искомая.length) {
        if (поле.slice(0, искомая.length) === искомая) return true;
      } else if (!состав && поле.length >= 4 && искомая.slice(0, поле.length) === поле) {
        return true;
      }
    }
    return false;
  }

  /* Вес поля. Имя страницы весит вдесятеро против текста: если слово стоит в
     имени, страница про него, а не упоминает его по дороге. */
  var ВЕС_ИМЕНИ = 10;
  var ВЕС_ЗАГОЛОВКОВ = 4;
  var ВЕС_РАЗДЕЛА = 2;
  var ВЕС_ТЕКСТА = 1;
  var ВЕС_СВОЕГО_ЯЗЫКА = 3;
  /* Страница раздела выше заметки базы знаний при равном совпадении. Не вкус, а
     счёт: заметок 189 против 55 страниц разделов, и без этой добавки любое
     общее слово («пакеты», «типы») отдаёт четыре заметки и ни одного
     справочника. Заметки не прячутся — они идут следом.

     Добавка равна весу имени, и это не запас на всякий случай. Слово, вынесенное
     в ЗАГОЛОВОК заметки, весит 10; раздел, где то же слово стоит подзаголовком,
     весил 4 + 4 — и проигрывал. На запросе «свёртка» ответ начинался четырьмя
     лабораторными записями подряд, а справочник конструкций стоял шестым. Для
     читателя, который пришёл за формой языка, это неверный порядок: записи о
     том, чего не вышло, полезны тому, кто язык делает, и лежат за его дверью.
     Теперь заголовок заметки и подзаголовок раздела весят поровну, а порядок
     между ними решает то, что читателю нужнее. */
  var ВЕС_СПРАВОЧНИКА = 10;

  /** Указатель → разобранные основы полей. Считается один раз на страницу. */
  function разобратьУказатель(указатель) {
    var из = [];
    var страницы = (указатель && указатель.страницы) || [];
    for (var i = 0; i < страницы.length; i++) {
      var з = страницы[i];
      из.push({
        адрес: з[0], имя: з[1], раздел: з[2], язык: з[3], заголовки: з[4], текст: з[5], заметка: !!з[6],
        основыИмени: основыСтроки(з[1]),
        основыЗаголовков: основыСтроки(з[4]),
        основыРаздела: основыСтроки(з[2]),
        основыТекста: основыСтроки(з[5])
      });
    }
    /* Английская страница модуля библиотеки (`en/lib/…`) лежит в указателе без
       подзаголовков: имена функций у неё те же, что у русской пары (`lib/…`), и
       второй раз они не записаны. Здесь они берутся у пары, поэтому функция
       находится по имени на обоих языках. */
    var поАдресу = {};
    for (var j = 0; j < из.length; j++) поАдресу[из[j].адрес] = из[j];
    for (var k = 0; k < из.length; k++) {
      var с = из[k];
      if (с.адрес.indexOf('en/lib/') === 0 && !с.заголовки && поАдресу[с.адрес.slice(3)]) {
        с.основыЗаголовков = поАдресу[с.адрес.slice(3)].основыЗаголовков;
      }
    }
    return из;
  }

  /**
   * Отбор. Страница попадает в ответ, только если найдено КАЖДОЕ слово запроса
   * (иначе «свёртка списка» вернула бы всё, где есть список); порядок — по
   * сумме весов полей, в которых слова нашлись.
   */
  function искать(разобранный, запрос, настройки) {
    var основы = основыСтроки(запрос);
    if (!основы.length) return [];
    var язык = (настройки && настройки.язык) || 'ru';
    var сколько = (настройки && настройки.сколько) || 12;
    var ответ = [];
    for (var i = 0; i < разобранный.length; i++) {
      var с = разобранный[i];
      var вес = 0;
      var всеНашлись = true;
      for (var j = 0; j < основы.length; j++) {
        var о = основы[j];
        var своё = 0;
        if (встречается(с.основыИмени, о)) своё += ВЕС_ИМЕНИ;
        if (встречается(с.основыЗаголовков, о)) своё += ВЕС_ЗАГОЛОВКОВ;
        if (встречается(с.основыРаздела, о)) своё += ВЕС_РАЗДЕЛА;
        if (встречается(с.основыТекста, о)) своё += ВЕС_ТЕКСТА;
        if (!своё) { всеНашлись = false; break; }
        вес += своё;
      }
      if (!всеНашлись) continue;
      // Страница того же языка, что открытая, — выше: читающий по-русски ищет
      // по-русски, а английская половина ему второй ответ, не первый.
      if (с.язык === язык) вес += ВЕС_СВОЕГО_ЯЗЫКА;
      if (!с.заметка) вес += ВЕС_СПРАВОЧНИКА;
      ответ.push({ страница: с, вес: вес });
    }
    // Сортировка устойчива (ES2019): при равном весе порядок остаётся тем, что
    // в указателе, а там страницы разделов стоят раньше заметок базы знаний.
    ответ.sort(function (а, б) { return б.вес - а.вес; });
    var из = [];
    for (var k = 0; k < ответ.length && k < сколько; k++) {
      var с2 = ответ[k].страница;
      из.push({
        адрес: с2.адрес, имя: с2.имя, раздел: с2.раздел, язык: с2.язык,
        вес: ответ[k].вес, кусок: кусокВокруг(с2.текст, основы)
      });
    }
    return из;
  }

  /** Кусок текста вокруг первого совпадения — чтобы видеть, за что нашлось. */
  function кусокВокруг(текст, основы) {
    if (!текст) return '';
    var приведённый = привестиПоЗнакам(текст);
    var место = -1;
    for (var i = 0; i < основы.length && место < 0; i++) место = приведённый.indexOf(основы[i]);
    if (место < 0) место = 0;
    var от = Math.max(0, место - 45);
    var до = Math.min(текст.length, место + 105);
    return (от > 0 ? '…' : '') + текст.slice(от, до).trim() + (до < текст.length ? '…' : '');
  }

  var флангПоиск = {
    привести: привести,
    основа: основа,
    основыСтроки: основыСтроки,
    разобратьУказатель: разобратьУказатель,
    искать: искать
  };
  if (typeof window !== 'undefined') window.флангПоиск = флангПоиск;
  else if (typeof globalThis !== 'undefined') globalThis.флангПоиск = флангПоиск;

  /* ── Ниже — только связь с окном. В node этой части нет. ────────────────── */
  if (typeof document === 'undefined') return;

  function завестиПесочницу() {
    var корень = (document.querySelector('.poisk') || { getAttribute: function () { return ''; } }).getAttribute('data-koren') || '';
    var английский = document.documentElement.lang === 'en';
    var С = английский
      ? { запустить: 'run in the playground' }
      : { запустить: 'запустить в песочнице' };
    var адресПесочницы = корень + (английский ? 'en/playground.html' : 'playground.html');
    function вОснование64(байты) {
      var строка = '';
      for (var i = 0; i < байты.length; i++) строка += String.fromCharCode(байты[i]);
      return btoa(строка).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
    }
    function вАдрес(текст) {
      var байты = new TextEncoder().encode(текст);
      var простой = 'text=' + вОснование64(байты);
      if (typeof CompressionStream === 'undefined' || typeof Response === 'undefined') return Promise.resolve(простой);
      return new Response(new Blob([байты]).stream().pipeThrough(new CompressionStream('deflate-raw'))).arrayBuffer()
        .then(function (сжатое) { return 'code=' + вОснование64(new Uint8Array(сжатое)); })
        .catch(function () { return простой; });
    }
    if (typeof document.querySelectorAll !== 'function') return;
    var место = document.querySelector('main pre.lang-playground');
    var блоки = document.querySelectorAll('main pre');
    function целаяПрограмма(текст) {
      var строки = текст.split('\n');
      for (var i = 0; i < строки.length; i++) {
        var строка = строки[i].trim();
        if (строка === '' || строка.indexOf('//') === 0) continue;
        return /^(модуль|module|категория|category)\s/.test(строка);
      }
      return false;
    }
    function годитсяВПесочницу(блок) {
      if (блок === место) return false;
      return блок.classList.contains('lang-flang') && целаяПрограмма(блок.textContent);
    }
    function имяФайла(блок) {
      var перед = блок.previousElementSibling;
      if (!перед || перед.tagName !== 'P') return '';
      var коды = перед.querySelectorAll('code');
      for (var i = коды.length - 1; i >= 0; i--) {
        if (/^[^\s\/]+\.flang$/.test(коды[i].textContent)) return коды[i].textContent;
      }
      return '';
    }
    function командаПосле(блок) {
      var имя = имяФайла(блок);
      for (var сосед = блок.nextElementSibling; сосед; сосед = сосед.nextElementSibling) {
        if (сосед.tagName === 'PRE' && сосед.classList.contains('lang-flang')) return '';
        if (имя === '' && /^H[1-6]$/.test(сосед.tagName)) return '';
        if (сосед.tagName !== 'PRE' || !(сосед.classList.contains('lang-bash') || сосед.classList.contains('lang-sh'))) continue;
        var м = /^\$?\s*flang\s+(check|test|run|emit)\s+(\S+\.flang)(.*)$/m.exec(сосед.textContent);
        if (!м) { if (имя === '') return ''; continue; }
        if (имя !== '' && м[2] !== имя) continue;
        var хвост = м[3];
        if (м[1] === 'run' && !хвост.includes('--function')) {
          const short = /^\s*(?:"([^"]+)"|'([^']+)'|([^-\s]\S*))/.exec(хвост);
          if (short) return '&do=run&fn=' + encodeURIComponent(short[1] || short[2] || short[3]);
        }
        var поля = '&do=' + м[1];
        var функция = /--function\s+(?:«([^»]+)»|"([^"]+)"|'([^']+)'|(\S+))/.exec(хвост);
        var доводы = /--args\s+'([^']*)'/.exec(хвост);
        var цель = /--target\s+(\S+)/.exec(хвост);
        if (функция) поля += '&fn=' + encodeURIComponent(функция[1] || функция[2] || функция[3] || функция[4]);
        if (доводы) поля += '&args=' + encodeURIComponent(доводы[1]);
        if (цель) поля += '&target=' + encodeURIComponent(цель[1]);
        return поля;
      }
      return '';
    }
    if (место || !блоки.length) return;
    const say = (ru, en) => английский ? en : ru;
    for (const table of document.querySelectorAll('main .tw table')) {
      const headers = table.querySelectorAll('thead th');
      if (headers.length < 2 || table.querySelector('[rowspan], [colspan]')) continue;
      table.classList.add('pairs');
      if (headers.length === 2 || table.querySelector('thead a')) continue;
      table.classList.add('many');
      for (const row of table.querySelectorAll('tbody tr')) {
        Array.from(row.cells).forEach((cell, i) => {
          if (headers[i]) cell.dataset.label = headers[i].textContent;
        });
      }
    }
    const notes = new Map();
    function explain(keys, ru, en) {
      for (const key of keys.split(' ')) notes.set(key, say(ru, en));
    }
    explain('модуль module', 'Имя файла и имя модуля могут различаться.',
      'The module name may differ from the file name.');
    explain('функция function', 'Имя функции пишут в «ёлочках». Последнее выражение тела даёт ответ.',
      'Put the function name in «quotes». Its last expression gives the result.');
    explain('тотальная total', 'Компилятор проверит, что вычисление завершается на каждом допустимом входе.',
      'The compiler checks termination for every permitted input.');
    explain('принимает accepts', 'Имена параметров и типы. При запуске можно писать имя=значение.',
      'Parameters and their types. On the command line you can supply name=value.');
    explain('возвращает returns', 'Тип результата функции. Последнее выражение должно дать значение этого типа.',
      'The last expression must have this result type.');
    explain('неотрицательное nat', 'Целое от нуля и выше. Например, количество товаров.',
      'A whole number starting at zero, such as a quantity.');
    explain('требует requires', 'Предусловие ограничивает входы, на которых можно вызывать функцию.',
      'A precondition restricts the allowed inputs.');
    explain('обеспечивает ensures', 'Свойство ответа для каждого допустимого входа. Проверьте с --proof.',
      'A postcondition specifies a property for every valid input. Check it with --proof.');
    explain('результат result', 'Значение, которое вернула функция.', 'The value returned by the function.');
    explain('пример example', 'Тест с именем. Команда flang test сравнит ответ с ожидаемым.',
      'A named test. Run flang test to compare the actual value with the expected one.');
    explain('дано given', 'Значение одного из параметров в этом примере.', 'A parameter value for this example.');
    explain('ожидается expected', 'Ответ, с которым тест сравнивает результат.', 'The expected value in this test.');
    explain('если if', 'Условие выбирает одно из двух выражений. Вычисляется только выбранное.',
      'The condition selects one expression. Only that expression is evaluated.');
    explain('то then', 'Эта ветвь даёт ответ, когда условие выполнено.', 'The value when the condition is true.');
    explain('иначе else', 'Эта ветвь даёт ответ, когда условие ложно.', 'The value when the condition is false.');
    explain('пусть let', 'Даёт имя значению до конца текущего блока. Его нельзя переназначить.',
      'Names a value for the rest of the block. The binding is immutable.');
    explain('от of', 'В вызове после имени функции идут аргументы в порядке объявления.',
      'In a call, arguments follow the function name in declaration order.');
    explain('и and', 'В вызове разделяет аргументы. Между условиями требует выполнения обоих.',
      'Separates arguments in calls. Between conditions it requires both to be true.');
    explain('список list', 'Упорядоченная последовательность элементов одного типа.',
      'An ordered sequence of values of one type.');
    explain('голова head', 'Первый элемент непустого списка.', 'The first item in a nonempty list.');
    explain('хвост tail', 'Все элементы после первого. Для [1, 2, 3] это [2, 3].',
      'Everything after the first item. The tail of [1, 2, 3] is [2, 3].');
    explain('свёртка fold', 'Обновляет один накопленный результат для каждого элемента по порядку.',
      'Updates the running result once for each item in order.');
    explain('отобразить map', 'Применяет функцию к каждому элементу и собирает новый список.',
      'Applies a function to each item to build a new list.');
    explain('отфильтровать filter', 'Оставляет элементы, для которых условие истинно.',
      'Keeps items that meet the condition.');
    explain('разбор match', 'Выбирает ветвь по форме значения.', 'Selects a branch by the shape of the value.');
    explain('тип type', 'Объявляет новый тип. Варианты перечисляют возможные формы значения.',
      'Defines a type. Variants describe the possible shapes of a value.');
    explain('объект object', 'Запись объединяет несколько именованных полей.',
      'A record groups named fields into one value.');

    const tip = document.createElement('div');
    tip.id = 'code-help';
    tip.className = 'code-help';
    tip.setAttribute('role', 'tooltip');
    tip.hidden = true;
    document.body.appendChild(tip);
    let active;
    function hideTip() {
      if (active) active.removeAttribute('aria-describedby');
      active = null;
      tip.hidden = true;
    }
    function showTip(token) {
      hideTip();
      active = token;
      token.setAttribute('aria-describedby', tip.id);
      tip.textContent = notes.get(token.textContent);
      tip.hidden = false;
      const r = token.getBoundingClientRect();
      tip.style.left = Math.max(8, Math.min(r.left, window.innerWidth - tip.offsetWidth - 10)) + 'px';
      const above = r.top - tip.offsetHeight - 8;
      tip.style.top = (above > 5 ? above : r.bottom + 8) + 'px';
    }
    function addTips(code) {
      for (const span of code.querySelectorAll('.tok-slovo')) {
        if (!notes.has(span.textContent)) continue;
        span.classList.add('code-term');
        span.tabIndex = 0;
        span.setAttribute('role', 'button');
        span.addEventListener('focus', () => showTip(span));
        span.addEventListener('blur', hideTip);
        span.addEventListener('click', () => showTip(span));
        span.addEventListener('pointerenter', e => { if (e.pointerType === 'mouse') showTip(span); });
        span.addEventListener('pointerleave', e => { if (e.pointerType === 'mouse') hideTip(); });
        span.addEventListener('keydown', e => {
          if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); showTip(span); }
        });
      }
    }
    document.addEventListener('pointerdown', e => { if (active && e.target !== active) hideTip(); });
    document.addEventListener('keydown', e => { if (e.key === 'Escape') hideTip(); });
    window.addEventListener('resize', hideTip);
    window.addEventListener('scroll', hideTip, true);

    function part(parent, tag, cls, text) {
      const node = document.createElement(tag);
      node.className = cls;
      node.textContent = text;
      parent.appendChild(node);
      return node;
    }
    function copyButton(bar, code) {
      const label = say('Копировать', 'Copy');
      const copy = part(bar, 'button', 'code-copy', label);
      copy.type = 'button';
      copy.setAttribute('aria-live', 'polite');
      let reset;
      copy.addEventListener('click', async () => {
        clearTimeout(reset);
        try {
          await navigator.clipboard.writeText(code.textContent);
          copy.textContent = say('Скопировано', 'Copied');
        } catch {
          const selected = window.getSelection();
          const range = document.createRange();
          range.selectNodeContents(code);
          selected.removeAllRanges();
          selected.addRange(range);
          copy.textContent = say('Выделено · Ctrl/Cmd+C', 'Selected · Ctrl/Cmd+C');
        }
        reset = setTimeout(() => { copy.textContent = label; }, 2400);
      });
    }
    function decorate(pre) {
      const code = pre.querySelector('code');
      if (!code || pre.closest('.code-sample, .pg-editor, .playground')) return;
      const lang = pre.className.replace(/^lang-/, '');
      const run = годитсяВПесочницу(pre);
      const args = run ? командаПосле(pre) : '';
      const name = run ? имяФайла(pre) : '';
      const title = pre.dataset.caption || name || (lang === 'text' ? say('Вывод', 'Output') : lang);
      const figure = document.createElement('figure');
      figure.className = 'code-sample';
      const bar = part(figure, 'figcaption', 'code-bar', '');
      part(bar, 'span', 'code-caption', title || say('Пример', 'Example'));
      if (run) {
        const a = part(bar, 'a', 'run-in-playground', say('В песочницу', 'Run in playground'));
        a.setAttribute('aria-label', С.запустить);
        const base = адресПесочницы + '#';
        a.href = base + 'text=' + вОснование64(new TextEncoder().encode(code.textContent)) + args;
        вАдрес(code.textContent).then(hash => { a.href = base + hash + args; });
        const emit = part(bar, 'button', 'code-emit', say('Код на других языках', 'Generated code'));
        emit.type = 'button';
        emit.setAttribute('aria-haspopup', 'dialog');
        emit.onclick = async () => {
          emit.disabled = true;
          try {
            if (!window.флангСтраница) await import('./playground.js');
            window.флангСтраница.showGenerated(code.textContent, корень, name);
          } catch {
            emit.textContent = say('Повторить загрузку', 'Retry loading');
          } finally { emit.disabled = false; }
        };
      }
      copyButton(bar, code);
      pre.replaceWith(figure);
      figure.appendChild(pre);
      if (lang === 'flang') addTips(code);
    }
    for (const pre of блоки) decorate(pre);
    for (const log of document.querySelectorAll('figure.code-sample > pre.lang-text')) {
      const raw = log.querySelector('code').textContent;
      const lines = raw.split('\n');
      if (!/^\$ (?:.* )?flang (?:check|run|test|emit) /.test(lines[0]) || lines.length < 3) continue;
      const excerpt = lines.filter(x => !/^\$ |^модуль «|^module «|FLANG_DEPRECATED|^предупреждений/.test(x));
      const issue = excerpt.find(x => /FLANG_[A-Z_]+/.test(x));
      const heading = issue ? issue.match(/FLANG_[A-Z_]+/)[0] : say('Полный вывод', 'Full output');
      if (!issue && lines.length < 5) continue;
      const figure = log.parentElement;
      const container = document.createElement('details');
      container.className = 'sample-log';
      part(container, 'summary', '', lines[0].replace(/^\$ /, '') + ' · ' + heading);
      figure.replaceWith(container);
      container.appendChild(figure);
    }
  }
  завестиПесочницу();

(function () {
  if (typeof document === 'undefined' || !document.querySelectorAll) return;
  const en = /^en/i.test(document.documentElement.lang);
  const t = (ru, english) => en ? english : ru;
  function add(parent, tag, sub, text) {
    const node = document.createElement(tag);
    if (sub) node.className = 'cost-' + sub;
    if (text !== undefined) node.textContent = text;
    parent.appendChild(node);
    return node;
  }
  function svg(parent, tag, attrs) {
    const el = document.createElementNS('http://www.w3.org/2000/svg', tag);
    Object.keys(attrs).forEach(key => el.setAttribute(key, attrs[key]));
    parent.appendChild(el);
    return el;
  }
  function graph(parent, min, max, fn) {
    const plot = svg(parent, 'svg', { viewBox: '0 0 250 64', 'aria-hidden': 'true', class: 'cost-chart' });
    const xs = Array.from({ length: max - min + 1 }, (_, i) => min + i);
    const top = Math.max(1, ...xs.map(fn));
    const x = n => 29 + 208 * (n - min) / (max - min);
    const y = n => 45 - 38 * fn(n) / top;
    svg(plot, 'path', { d: 'M29 7V45H237 M29 7H237 M29 26H237', class: 'cost-axis' });
    svg(plot, 'polyline', { points: xs.map(n => x(n) + ',' + y(n)).join(' '), class: 'cost-line' });
    svg(plot, 'text', { x: 26, y: 60 }).textContent = min;
    svg(plot, 'text', { x: 241, y: 60, 'text-anchor': 'end' }).textContent = max;
    svg(plot, 'text', { x: 22, y: 11, 'text-anchor': 'end' }).textContent = top;
    const mark = svg(plot, 'circle', { r: 4 });
    return n => {
      mark.setAttribute('cx', x(n));
      mark.setAttribute('cy', y(n));
    };
  }
  function model(box, note) {
    const info = add(box, 'details', 'info');
    add(info, 'summary', '', t('Как читать оценки Ω, O и Θ', 'Reading Ω, O and Θ'));
    add(info, 'div', '', note);
    add(info, 'div', '', t(
      'Ω — нижняя граница роста, O — верхняя, Θ — совпадение порядка обеих границ. ' +
      'Считаем указанные действия и места для данных при фиксированном размере числа. ' +
      'Входные данные не включены. Инструкции процессора и RSS процесса здесь не измеряются.',
      'Ω is a lower growth bound, O an upper bound and Θ a matching pair of bounds. ' +
      'Counts use the stated operations and storage units with fixed-size numbers. ' +
      'Input storage is excluded. CPU instructions and process RSS are not measured.'
    ));
  }
  function control(box, label, min, max, value) {
    const line = add(box, 'label', 'slider');
    add(line, 'span', '', label);
    const slider = add(line, 'input');
    slider.type = 'range';
    slider.min = min;
    slider.max = max;
    slider.value = value;
    const out = add(line, 'span', 'value');
    function show() { out.textContent = slider.value; }
    slider.addEventListener('input', show);
    show();
    return slider;
  }
  function cost(box, key) {
    const prices = [100, 250, 50, 300];
    const frames = t('кадры вызовов', 'stack frames');
    const slots = t('числа', 'numbers');
    const size = t('Длина списка', 'List length');
    const chars = t('знаки результата', 'output characters');
    const one = () => 1;
    const n = x => x;
    const plus = x => x + 1;
    const cuts = x => Math.floor(Math.log2(x)) + 1;
    const label = {
      cart: t('Цены в корзине', 'Cart prices'),
      loops: t('Средняя цена', 'Average price'),
      branch: t('Максимум списка', 'List maximum'),
      countdown: t('Сумма от 1 до n', 'Sum from 1 to n'),
      functions: t('К оплате с доставкой', 'Total with shipping'),
      refund: t('Возврат', 'Refund'),
      item: t('Стоимость позиции', 'Line total'),
      hello: t('Сборка приветствия', 'Joining the greeting'),
      text: t('Разбиение по пробелу', 'Splitting on spaces'),
      genetic: t('Четыре кандидата', 'Four candidates'),
      'binary-search': t('Двоичный поиск', 'Binary search')
    };
    if (!label[key]) return;
    add(box, 'strong', 'title', label[key]);
    const options = add(box, 'div', 'options');
    const summary = add(box, 'div', 'result');
    const region = add(box, 'div', 'metrics');
    const about = add(box, 'div');
    let controlLabel = size, low = 0, high = 32, start = 3;
    let ops = n, memory = one, opOrder = 'n', memoryOrder = '1';
    let metric, capacity = slots, note, describe;
    const items = (k, list) => Array.from({ length: k }, (_, i) => list[i % list.length]);
    const sum = a => a.reduce((acc, x) => acc + x, 0);
    const arithmetic = t('Арифметические действия', 'Arithmetic operations');
    const comparisons = t('Сравнения', 'Comparisons');
    const single = t('Одно место для результата.', 'One slot for the result.');
    const repeated = t('При увеличении списка цены повторяются. ', 'The price pattern repeats as the list grows. ');
    const memoryNote = t('Без оптимизации рекурсии.', 'Assumes no recursion optimization.');
    let select;
    if (key === 'cart') {
      select = add(options, 'select', 'select');
      select.setAttribute('aria-label', label.cart);
      [t('Свёртка', 'Fold'), t('Отображение', 'Map'), t('Фильтр', 'Filter')].forEach(
        name => add(select, 'option', '', name)
      );
      start = 4;
    } else if (key === 'loops') {
      metric = arithmetic;
      ops = k => 2 * k + Number(k > 0);
      memory = () => 2;
      describe = k => t('Средняя', 'Average') + ' = ' + (k ? +(sum(items(k, [100,250,100])) / k).toFixed(2) : 0);
      note = repeated + t('Два сложения на цену. Для непустого списка ещё одно деление. Храним сумму и счётчик.',
        'Two additions per price and one division for a nonempty list. Store the sum and count.');
    } else if (key === 'branch' || key === 'countdown') {
      const max = key === 'branch';
      if (!max) controlLabel = 'n';
      metric = max ? comparisons : t('Сложения', 'Additions');
      capacity = frames;
      memory = plus;
      memoryOrder = 'n';
      describe = k => max ? 'max = ' + Math.max(0, ...items(k, prices)) : 'Σ = ' + k * (k + 1) / 2;
      note = (max ? repeated + t('По одному сравнению цен на элемент. Учитываем кадр для пустого списка. ',
        'One price comparison per item. Count the empty list frame too. ') :
        t('По одному сложению при возврате. Учитываем вызов для нуля. ',
          'One addition on return. Include the call for zero. ')) + memoryNote;
    } else if (key === 'binary-search') {
      low = 1;
      start = 9;
      high = 64;
      metric = t('Чтения в худшем случае', 'Worst-case probes');
      capacity = frames;
      ops = cuts;
      memory = k => cuts(k) + 1;
      opOrder = memoryOrder = 'log n';
      describe = k => '⌊log₂ ' + k + '⌋ + 1 = ' + cuts(k);
      note = t('Цели нет в списке, каждый раз остаётся большая половина. ' +
        'Лимит шагов достаточен. Последний вызов завершает поиск. Лучший случай — одно чтение. ',
        'For a miss, follow the larger half each time with a sufficient step limit. ' +
        'A final call stops the search. A hit at the midpoint takes one read. ') + memoryNote;
    } else if (key === 'text' || key === 'hello') {
      const greet = key === 'hello';
      const text = 'зелёный чай листовой';
      const extra = en ? 8 : 9;
      low = greet ? 1 : 0;
      start = greet ? 3 : text.length;
      high = greet ? 32 : text.length;
      controlLabel = greet ? t('Знаков в имени', 'Name length') : t('Знаков с начала', 'Prefix length');
      metric = greet ? t('Запись знаков', 'Characters written') : t('Проверки знаков', 'Characters checked');
      ops = memory = k => greet ? k + extra : k;
      memoryOrder = 'n';
      capacity = chars;
      if (!greet) memory = k => k - text.slice(0, k).split(' ').length + 1;
      describe = k => greet ? k + ' + ' + extra + ' = ' + (k + extra) : JSON.stringify(text.slice(0, k).split(' '));
      note = greet ? t('Непустое имя. Считаем копирование знаков в готовую строку, включая «Привет, » и «!».',
        'For nonempty names, count characters written into the result, including “Hello, ” and “!”.') :
        t('Один проход по знакам. В памяти считаем знаки частей без разделителей и служебных полей.',
          'Scan once. Count the characters in the pieces, excluding separators and metadata.');
    } else if (key === 'genetic') {
      controlLabel = t('Поколения', 'Generations');
      high = 12;
      metric = t('Вычисления отклонения', 'Fitness evaluations');
      capacity = t('места для кандидатов', 'candidate slots');
      ops = k => 4 * k;
      memory = k => k ? 8 : 4;
      describe = k => {
        let group = [26, 65, 66, 51];
        const score = z => Math.abs(7 * Math.floor(z / 10) + 4 * (z % 10) - 51);
        const best = (a, b) => score(a) <= score(b) ? a : b;
        for (let i = 0; i < k; i++) {
          const left = best(group[0], group[1]), right = best(group[2], group[3]);
          const a = left % 10, b = right % 10;
          group = [left, left - a + b, right, right - b + (a + i % 3 + 1) % 10];
        }
        return JSON.stringify(group);
      };
      note = t('Сдвиги 1, 2, 3 повторяются. В каждом поколении две пары и четыре оценки. ' +
        'Места нужны для текущей и следующей группы.',
        'Repeat shifts 1, 2, 3. Two pairs need four evaluations per generation. ' +
        'Keep the current and next groups.');
    } else {
      opOrder = '1';
      metric = arithmetic;
      ops = one;
      note = single;
      if (key === 'item') {
        high = 20;
        controlLabel = t('Количество', 'Quantity');
        describe = k => '120 × ' + k + ' = ' + 120 * k;
        note = t('Одно умножение. ', 'One multiplication. ') + single;
      } else if (key === 'refund') {
        high = 200;
        start = 150;
        controlLabel = t('Запрошено', 'Requested');
        metric = comparisons;
        describe = k => 'min(' + k + ', 120) = ' + Math.min(k, 120);
        note = t('Оплачено 120. Одно сравнение. ', 'Paid amount 120. One comparison. ') + single;
      } else {
        controlLabel = t('Скидка, %', 'Discount, %');
        start = 10;
        high = 100;
        ops = () => 4;
        describe = k => '200 − ' + 2 * k + ' + 50 = ' + (250 - 2 * k);
        note = t('Умножение, деление, вычитание и сложение. ', 'Multiply, divide, subtract, add. ') + single;
      }
    }
    const slider = control(options, controlLabel, low, high, start);
    function show() {
      if (select) {
        const mode = select.selectedIndex;
        const kept = k => items(k, prices).filter(x => x > 100);
        metric = [t('Сложения', 'Additions'), arithmetic, comparisons][mode];
        ops = [n, k => 3 * k, n][mode];
        memory = [one, n, k => kept(k).length][mode];
        memoryOrder = mode ? 'n' : '1';
        describe = k => {
          const a = items(k, prices);
          const result = mode === 1 ? a.map(x => x * 0.9) : kept(k);
          if (!mode) return 'Σ = ' + sum(a);
          return result.length > 6 ? '[' + result.slice(0, 5).join(', ') + ', …]' : JSON.stringify(result);
        };
        note = repeated + [
          t('Одно сложение на цену, один накопитель.', 'One addition per price, one accumulator.'),
          t('Три действия на скидку 10 %. Сохраняем все цены.', 'Three operations per 10% discount. Store all prices.'),
          t('Одно сравнение на цену. Храним цены выше 100. Рост памяти дан для этой корзины.',
            'One comparison per price. Keep prices over 100. Space growth assumes this cart.')
        ][mode];
      }
      region.replaceChildren();
      about.replaceChildren();
      const units = [[metric, ops, opOrder], [t('Память · ', 'Space · ') + capacity, memory, memoryOrder]];
      const meters = units.map(([name, count, order]) => {
        const card = add(region, 'div', 'metric');
        add(card, 'span', '', name);
        const value = add(card, 'strong');
        const move = opOrder === '1' ? null : graph(card, low, high, count);
        return k => {
          value.textContent = count(k) + ' · Θ(' + order + ')';
          if (move) move(k);
        };
      });
      model(about, note + (opOrder === '1' ? '' : t(
        ' По горизонтали показан размер входа n, по вертикали — число действий или мест в памяти.',
        ' The horizontal axis gives input size n and the vertical axis counts operations or storage units.'
      )));
      function update() {
        const k = Number(slider.value);
        summary.textContent = describe(k);
        meters.forEach(draw => draw(k));
      }
      slider.oninput = update;
      update();
    }
    if (select) select.addEventListener('change', show);
    show();
  }
  function quiz(box) {
    add(box, 'strong', 'title', t('Сколько слов длиннее трёх букв?', 'How many words have more than three letters?'));
    add(box, 'div', 'result', 'чай зелёный и мёд липовый');
    const choices = add(box, 'div', 'answers');
    const feedback = add(box, 'div', 'feedback');
    feedback.setAttribute('role', 'status');
    [1, 2, 4, 5].forEach(value => {
      const button = add(choices, 'button', '', value);
      button.type = 'button';
      button.setAttribute('aria-pressed', 'false');
      button.addEventListener('click', () => {
        for (const other of choices.children) other.setAttribute('aria-pressed', String(other === button));
        feedback.textContent = [
          '', t('Проверьте оба прилагательных.', 'Check both adjectives.'),
          t('Верно. В словах «зелёный» и «липовый» по семь букв.',
            'Correct. «зелёный» and «липовый» each have seven letters.'), '',
          t('В словах «чай» и «мёд» ровно три буквы. Равенство не подходит.',
            '«чай» and «мёд» have exactly three letters. A tie does not count.'),
          t('Пять слов всего. У «и» одна буква.', 'Five is the total word count. «и» is a single letter.')
        ][value];
      });
    });
    function link() {
      const links = document.querySelectorAll('figure.code-sample a.run-in-playground');
      const run = Array.from(links).find(a => box.compareDocumentPosition(a) & 4);
      if (!run) return false;
      const go = add(box, 'button', 'launch', t('Открыть упражнение в песочнице', 'Open the playground exercise'));
      go.type = 'button';
      go.addEventListener('click', () => run.click());
      return true;
    }
    if (!link()) setTimeout(link, 0);
  }
  function wheel(box) {
    const row = add(box, 'div', 'wheel');
    const ring = add(row, 'div', 'ring');
    const dot = add(ring, 'span', 'dot');
    const data = add(row, 'div', 'color');
    add(data, 'strong', 'title', t('Цвет при S = V = 100 %', 'Color at S = V = 100%'));
    const angle = control(data, t('Угол, °', 'Angle, °'), 0, 359, 30);
    const value = add(data, 'div', 'rgb');
    const chip = add(value, 'span', 'chip');
    const code = add(value, 'span');
    const channel = h => {
      const d = Math.min(h, 360 - h);
      return Math.round(255 * Math.max(0, Math.min(60, 120 - d)) / 60);
    };
    function paint() {
      const h = Number(angle.value);
      const rgb = [h, (h + 240) % 360, (h + 120) % 360].map(channel);
      code.textContent = 'RGB ' + JSON.stringify(rgb);
      chip.style.backgroundColor = 'rgb(' + rgb.join(',') + ')';
      dot.style.transform = 'rotate(' + h + 'deg)';
    }
    function choose(event) {
      const b = ring.getBoundingClientRect();
      const dx = event.clientX - b.left - b.width / 2;
      const dy = event.clientY - b.top - b.height / 2;
      if (Math.hypot(dx, dy) < b.width * 0.26) return;
      angle.value = Math.round(Math.atan2(dy, dx) * 180 / Math.PI + 360) % 360;
      angle.dispatchEvent(new Event('input'));
    }
    ring.addEventListener('pointerdown', e => {
      ring.setPointerCapture(e.pointerId);
      choose(e);
    });
    ring.addEventListener('pointermove', e => {
      if (ring.hasPointerCapture(e.pointerId)) choose(e);
    });
    angle.addEventListener('input', paint);
    paint();
    model(box, t('На один угол приходится три вычисления каналов и три числа RGB. Время и память Θ(1).',
      'Each angle takes three channel evaluations and three RGB numbers. Time and space are Θ(1).'));
  }
  function spectrum(box) {
    add(box, 'strong', 'title', t('Спектр восьми отсчётов', 'Eight-sample spectrum'));
    const freq = control(box, t('Частота, ×100 Гц', 'Frequency, ×100 Hz'), 0, 4, 2);
    const result = add(box, 'div', 'result');
    const bars = add(box, 'div', 'spectrum');
    const columns = Array.from({ length: 5 }, (_, i) => {
      const item = add(bars, 'div', 'bin');
      const value = add(item, 'strong');
      const bar = add(item, 'div', 'bar');
      add(item, 'span', '', i * 100 + t(' Гц', ' Hz'));
      return { bar, value };
    });
    function update() {
      const k = Number(freq.value);
      const x = Array.from({ length: 8 }, (_, j) => Math.cos(Math.PI * j * k / 4));
      result.textContent = '[' + x.map(v => +v.toFixed(3)).join(', ') + ']';
      columns.forEach(({ bar, value }, i) => {
        const power = i === k ? (i === 0 || i === 4 ? 64 : 32) : 0;
        value.textContent = power;
        bar.style.height = 2 + power + 'px';
      });
    }
    freq.oninput = update;
    update();
    model(box, t('Для косинуса единичной амплитуды на частоте сетки вся энергия попадает в один столбец. ' +
      'Показаны квадраты модулей с учётом пар. На окно приходятся два преобразования длины 4 и пять чисел ' +
      'результата. Время и память на фиксированное окно Θ(1). Вход округлён только для показа.',
      'A unit cosine at a bin frequency concentrates all power in one bin. Paired bins are combined. ' +
      'Each fixed window takes two four-point transforms and stores five numbers, Θ(1) time and space. ' +
      'Samples are rounded for display only.'));
  }
  function image(box) {
    add(box, 'strong', 'title', t('Сравнение двух кадров', 'Comparing two frames'));
    const gray = control(box, t('Серый справа внизу', 'Bottom right gray'), 0, 255, 0);
    const row = add(box, 'div', 'images');
    const grid = name => {
      const frame = add(row, 'div', 'frame');
      add(frame, 'span', '', name);
      const pixels = add(frame, 'div', 'pixels');
      return Array.from({ length: 4 }, () => add(pixels, 'span'));
    };
    const source = grid(t('Кадр 2', 'Frame 2'));
    const first = grid(t('Биты 1', 'Bits 1'));
    const second = grid(t('Биты 2', 'Bits 2'));
    const result = add(box, 'div', 'result');
    const bits = g => [76245, 149685, 29070, 1000 * g].map(x => Number(4 * x > 255000 + g * 1000));
    const a = bits(255);
    function update() {
      const g = Number(gray.value), b = bits(g);
      ['red', 'lime', 'blue', 'rgb(' + [g,g,g].join(',') + ')'].forEach((color, i) => {
        source[i].style.backgroundColor = color;
        first[i].textContent = a[i];
        second[i].textContent = b[i];
        second[i].classList.toggle('cost-diff', a[i] !== b[i]);
      });
      const d = b.filter((v, i) => v !== a[i]).length;
      result.textContent = t('Расстояние', 'Distance') + ' = ' + d + ' × 256 = ' + d * 256;
    }
    gray.oninput = update;
    update();
    model(box, t('В первом кадре последний пиксель белый. Каждая клетка заменяет 16 × 16 битов. ' +
      'При n исходных пикселях двух корректных кадров проверяем n троек RGB, получаем 2 × 1024 тона ' +
      'и сравниваем 1024 позиции. Время Θ(n), место для обеих строк фиксировано, 2048 знаков, Θ(1).',
      'The first frame ends in white. Each cell represents 16 × 16 bits. For n pixels across two valid frames ' +
      'check n RGB triples, sample 2 × 1024 gray levels and compare 1024 positions. Time is Θ(n). ' +
      'The two strings use 2048 characters, Θ(1) space.'));
  }
  function squares(box) {
    const values = [0, 1, 4, 9, 16];
    const slider = control(box, 'x', 0, values.length - 1, 2);
    const point = graph(box, 0, values.length - 1, n => values[n]);
    const output = add(box, 'output');
    slider.oninput = () => {
      const n = Number(slider.value);
      point(n);
      output.value = 'f(' + n + ') = ' + values[n];
    };
    slider.oninput();
    model(box, t('Для n точек выполняется n умножений. В результате n чисел. Время и память Θ(n).',
      'For n points we perform n multiplications and store n numbers. Both time and space are Θ(n).'));
  }
  function boot() {
    document.querySelectorAll('.cost-plot[data-cost]').forEach(box => {
      if (box.children.length) return;
      const key = box.dataset.cost;
      if (key === 'quiz-words') quiz(box);
      else if (key === 'squares') squares(box);
      else if (key === 'wheel') wheel(box);
      else if (key === 'fft') spectrum(box);
      else if (key === 'image') image(box);
      else cost(box, key);
    });
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', boot);
  else boot();
}());

  var короб = document.querySelector('.poisk');
  var поле = короб && короб.querySelector('input');
  if (!короб || !поле) return;

  var вывод = document.createElement('div');
  вывод.className = 'poisk-vyvod';
  вывод.id = 'poisk-vyvod';
  вывод.setAttribute('role', 'listbox');
  вывод.hidden = true;
  короб.appendChild(вывод);
  поле.setAttribute('aria-controls', 'poisk-vyvod');
  поле.setAttribute('aria-expanded', 'false');

  var язык = document.documentElement.lang === 'en' ? 'en' : 'ru';
  var СЛОВА = язык === 'en'
    ? { грузим: 'loading the index…', нет: 'nothing found', беда: 'the index did not load' }
    : { грузим: 'указатель грузится…', нет: 'ничего не нашлось', беда: 'указатель не загрузился' };

  var корень = короб.getAttribute('data-koren') || '';
  var разобранный = null;
  var грузится = false;
  var найдено = [];
  var выбран = -1;

  // Поле открывается только теперь: до этой строки его в разметке не видно.
  короб.hidden = false;

  function грузить(потом, сказатьЧтоГрузится) {
    if (разобранный) { потом(); return; }
    if (сказатьЧтоГрузится) показать('<div class="poisk-pusto">' + СЛОВА.грузим + '</div>');
    if (грузится) return;
    грузится = true;
    var тег = document.createElement('script');
    тег.src = корень + 'search-index.js';
    тег.onload = function () {
      разобранный = флангПоиск.разобратьУказатель(window.ФЛАНГ_УКАЗАТЕЛЬ);
      грузится = false;
      потом();
    };
    тег.onerror = function () {
      грузится = false;
      показать('<div class="poisk-pusto">' + СЛОВА.беда + '</div>');
    };
    document.head.appendChild(тег);
  }

  function экранировать(текст) {
    return String(текст).replace(/[&<>"]/g, function (з) {
      return з === '&' ? '&amp;' : з === '<' ? '&lt;' : з === '>' ? '&gt;' : '&quot;';
    });
  }

  function показать(html) {
    вывод.innerHTML = html;
    вывод.hidden = false;
    поле.setAttribute('aria-expanded', 'true');
  }

  function спрятать() {
    вывод.hidden = true;
    поле.setAttribute('aria-expanded', 'false');
    поле.removeAttribute('aria-activedescendant');
    выбран = -1;
  }

  function перерисовать() {
    if (!найдено.length) {
      показать('<div class="poisk-pusto">' + СЛОВА.нет + '</div>');
      return;
    }
    var части = [];
    for (var i = 0; i < найдено.length; i++) {
      var н = найдено[i];
      части.push(
        '<a class="poisk-otvet' + (i === выбран ? ' vybran' : '') + '" role="option" id="poisk-o' + i +
        '" aria-selected="' + (i === выбран ? 'true' : 'false') +
        '" href="' + экранировать(корень + н.адрес) + '">' +
        '<span class="poisk-imya">' + экранировать(н.имя) + '</span>' +
        '<span class="poisk-razdel">' + экранировать(н.раздел) + '</span>' +
        (н.кусок ? '<span class="poisk-kusok">' + экранировать(н.кусок) + '</span>' : '') +
        '</a>'
      );
    }
    показать(части.join(''));
    if (выбран >= 0) поле.setAttribute('aria-activedescendant', 'poisk-o' + выбран);
  }

  function искатьСейчас() {
    if (!привести(поле.value)) { спрятать(); return; }
    грузить(function () {
      найдено = флангПоиск.искать(разобранный, поле.value, { язык: язык, сколько: 12 });
      выбран = найдено.length ? 0 : -1;
      перерисовать();
    }, true);
  }

  поле.addEventListener('input', искатьСейчас);
  // Касание поля — повод достать указатель заранее, но не повод что-то
  // показывать: пустому запросу отвечать нечем.
  поле.addEventListener('focus', function () { грузить(function () { искатьСейчас(); }, false); });

  поле.addEventListener('keydown', function (е) {
    if (е.key === 'Escape') { спрятать(); поле.blur(); return; }
    if (вывод.hidden || !найдено.length) return;
    if (е.key === 'ArrowDown') { е.preventDefault(); выбран = (выбран + 1) % найдено.length; перерисовать(); }
    else if (е.key === 'ArrowUp') { е.preventDefault(); выбран = (выбран - 1 + найдено.length) % найдено.length; перерисовать(); }
    else if (е.key === 'Enter') {
      е.preventDefault();
      var н = найдено[выбран >= 0 ? выбран : 0];
      if (н) window.location.href = корень + н.адрес;
    }
  });

  // Отправлять форму некуда — сервера нет. Enter разобран выше; здесь только
  // запрет перезагрузки страницы.
  if (короб.tagName === 'FORM') короб.addEventListener('submit', function (е) { е.preventDefault(); });

  document.addEventListener('click', function (е) { if (!короб.contains(е.target)) спрятать(); });

  // «/» ставит курсор в поле. Привычка из читалок кода; печатающему в поле не
  // мешает — там клавиша остаётся знаком.
  document.addEventListener('keydown', function (е) {
    if (е.key !== '/' || е.ctrlKey || е.metaKey || е.altKey) return;
    var где = document.activeElement;
    if (где && (где.tagName === 'INPUT' || где.tagName === 'TEXTAREA' || где.isContentEditable)) return;
    е.preventDefault();
    поле.focus();
    поле.select();
  });
})();
