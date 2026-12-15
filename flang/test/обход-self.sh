#!/bin/sh
# Проверяем все строки flang/test/self-ledger.txt по одному модулю за раз.
#
# Без ключей — полная проверка. В CI два взаимно дополнительных набора:
#   --hosted      файлы для обычного раннера GitHub;
#   --big-memory  файлы, для которых его памяти недостаточно.
# Оба набора сверяют список файлов с деревом до отбора строк. Полный проход
# также считает покрытие с учётом примеров, ввезённых из других модулей.
#
# Путь и четыре числа в строке: всего, прошло, сорвалось, своих. Без последней
# колонки импорт мог бы скрыть исчезновение всех примеров самого файла.
# Для записей «вне присмотра» сверяется только число объявленных примеров.
# --write обновляет полную ведомость. Перед коммитом проверьте каждую разницу.
#
# --trusted-result ищет успешный проход --big-memory для текущего коммита.
# Правила раннера допускают только dev и main. Для тега подходит результат
# любой из этих веток на том же SHA. Работа с pull_request не подходит.
# --подлог проверяет отказы на испорченном примере и на фиктивных ответах CI.
set -eu
LC_ALL=C.UTF-8
export LC_ALL
root=$(cd "$(dirname "$0")/../.." && pwd)
rezhim=${1:-}

runs_of_branches='.workflow_runs[]
  | select(.repository.id != null and .head_repository.id == .repository.id)
  | select(.event == "push" or .event == "workflow_dispatch")
  | select(.head_branch == "dev" or .head_branch == "main")
  | .id'
passed_on_runner='.jobs[]
  | select(.name == "self-examples-big-memory")
  | select(.labels | index("self-hosted") and index("big-memory"))
  | select(.status == "completed" and .conclusion == "success")
  | .head_sha'

if [ "$rezhim" = "--trusted-result" ]; then
  cd "$root"
  sha=$(git rev-parse HEAD)
  api='repos/{owner}/{repo}/actions'
  runs=$(gh api "$api/workflows/binary.yml/runs?head_sha=$sha&per_page=100" --paginate --jq "$runs_of_branches")
  for run in $runs; do
    tested=$(gh api "$api/runs/$run/jobs?per_page=100" --paginate --jq "$passed_on_runner")
    if [ "$tested" = "$sha" ]; then
      echo "self-examples-big-memory прошла на $sha, запуск $run"
      exit 0
    fi
  done
  echo "Для $sha нет успешной self-examples-big-memory. Запустите binary.yml на dev или main с этим коммитом." >&2
  exit 1
fi

if [ "$rezhim" = "--подлог" ]; then
  runs='{"workflow_runs":[
    {"event":"push","head_branch":"dev","repository":{"id":1},"head_repository":{"id":1},"id":1},
    {"event":"pull_request","head_branch":"main","repository":{"id":1},"head_repository":{"id":1},"id":2},
    {"event":"push","head_branch":"dev","repository":{"id":1},"head_repository":{"id":2},"id":3}]}'
  jobs='{"jobs":[
    {"name":"self-examples-big-memory","labels":["self-hosted","big-memory"],"status":"completed","conclusion":"success","head_sha":"ok"},
    {"name":"self-examples-big-memory","labels":["self-hosted","big-memory"],"status":"completed","conclusion":"failure","head_sha":"bad"},
    {"name":"self-examples-big-memory","labels":["ubuntu-latest"],"status":"completed","conclusion":"success","head_sha":"bad"}]}'
  [ "$(printf '%s\n' "$runs" | jq -r "$runs_of_branches")" = 1 ] || exit 1
  [ "$(printf '%s\n' "$jobs" | jq -r "$passed_on_runner")" = ok ] || exit 1
fi

# Имя выхода сборки — `flang`, именем языка. `flang_cli` принимается тоже: в
# дереве, где сборка была до переименования, он лежит с прежним именем.
tool=${FLANG_BIN:-"$root/bootstrap/flang"}
[ -x "$tool" ] || tool="$root/bootstrap/flang_cli"
ledger="$root/flang/test/self-ledger.txt"

if [ ! -x "$tool" ]; then
  echo "обходчик self: нет двоичного «$tool». Собрать: make -C bootstrap" >&2
  exit 2
fi

# Число СВОИХ примеров файла — тем же образцом, каким его считает пятый прибор
# сторожа чисел прозы (`scripts/guards/prose-numbers-guard.fscript`, «Measure tail»).
svoih() { grep -ac '^ *пример «' "$1" 2>/dev/null || true; }

# ── Один проход: прогнать под присмотром, собрать ведомость ─────────────────
#
# $1 — файл ведомости, по которому берётся СПИСОК; $2 — куда писать новую.
# Пути читаются ИЗ ВЕДОМОСТИ, а не из каталога: ведомость и есть список того,
# что под присмотром, и второго места правды заводить незачем.
obojti() {
  vedomost=$1; kuda=$2
  : > "$kuda"
  while IFS='	' read -r put hvost; do
    [ -n "$put" ] || continue
    case $hvost in
      'вне присмотра'*)
        printf '%s\t%s %s\n' "$put" 'вне присмотра' "$(svoih "$root/$put")" >> "$kuda" ;;
      *)
        # Ненулевой код здесь ожидаем и не останавливает обход: упавший файл
        # обязан попасть в ведомость своей строкой, иначе разойдётся СПИСОК, а
        # не число, и отказ назовёт не ту беду.
        progon "$put" >> "$kuda" || true ;;
    esac
  done < "$vedomost"
}

# Один файл. Ключ `--ledger` печатает СТРОКУ ВЕДОМОСТИ и глотает разбор: у
# сорвавшегося примера остаётся третье число и ни слова о том, какой это был
# пример. Красный код без имени сломанного — половина сторожа, поэтому при
# ненулевом коде файл гоняется второй раз БЕЗ ключа, ради имени. Второй прогон
# бывает только на красном пути и цены зелёному не прибавляет.
progon() {
  kod=0
  ( cd "$root" && "$tool" test "$1" --ledger ) || kod=$?
  if [ "$kod" -ne 0 ]; then
    ( cd "$root" && "$tool" test "$1" >/dev/null ) || true
  fi
  return "$kod"
}


# ── `--подлог`: обе стороны прогоном ────────────────────────────────────────
if [ "$rezhim" = "--подлог" ]; then
  obrazec=$root/flang/self/mcp.flang
  # Якорь — строка примера, а не номер строки: список примеров растёт, и
  # подлог, прибитый к числу, молча перестал бы собираться.
  yakor='    ожидается "flang"'
  if [ "$(grep -c -x -- "$yakor" "$obrazec" || true)" != "1" ]; then
    echo "ПОДЛОГ НЕ СОБРАЛСЯ: якоря «$yakor» в $obrazec уже нет или он не один — поправить подлог, сторож ни при чём" >&2
    exit 1
  fi
  TMP=$(mktemp -d "${FLANG_TMP:-${TMPDIR:-/tmp}}/self-podlog.XXXXXX")
  trap 'rm -rf "$TMP"' EXIT INT TERM
  cp "$obrazec" "$TMP/mcp.flang"

  echo '── сторона первая: пример испорчен, ждём код 1 ──'
  sed -i 's/^    ожидается "flang"$/    ожидается "flang-podlog"/' "$TMP/mcp.flang"
  if cmp -s "$obrazec" "$TMP/mcp.flang"; then
    echo "ПОДЛОГ НЕ СОБРАЛСЯ: копия не изменилась — поправить подлог, сторож ни при чём" >&2
    exit 1
  fi
  kod=0
  slovo=$( progon "$TMP/mcp.flang" 2>&1 ) || kod=$?
  printf '%s\n' "$slovo"
  if [ "$kod" -eq 0 ]; then
    echo 'СТОРОЖ ЗЕЛЁН НА ПОДЛОГЕ — он не проверяет ничего.' >&2
    exit 1
  fi
  [ "$kod" -eq 1 ] || { printf 'ждали код 1, получили %s\n' "$kod" >&2; exit 1; }
  # Красный код без имени сломанного примера — половина сторожа: по такому
  # отказу нельзя понять, что чинить.
  case $slovo in
    *'пример «Имя службы» функции «Имя службы MCP» не прошёл'*) : ;;
    *) echo 'СТОРОЖ ПОКРАСНЕЛ МОЛЧА — имени сломанного примера в отказе нет.' >&2; exit 1 ;;
  esac
  echo "код $kod, и сломанный пример назван по имени — краснеет, как и должен"

  echo
  echo '── сторона вторая: порча снята, ждём код 0 ──'
  cp "$obrazec" "$TMP/mcp.flang"
  kod=0
  ( cd "$root" && "$tool" test "$TMP/mcp.flang" --ledger ) || kod=$?
  [ "$kod" -eq 0 ] || { printf 'ждали код 0, получили %s\n' "$kod" >&2; exit 1; }
  echo "код $kod — зеленеет, как и должен"

  echo
  echo 'обе стороны показаны прогоном.'
  exit 0
fi

if [ ! -f "$ledger" ]; then
  echo "обходчик self: нет ведомости «$ledger»" >&2
  exit 2
fi

# ── СПИСОК ФАЙЛОВ ДЕРЕВА ПРОТИВ СПИСКА ВЕДОМОСТИ ────────────────────────────
#
# Новый файл в `flang/self/`, которого нет в ведомости, — это примеры, за
# которыми не смотрит никто, и молчать о них нельзя: ровно так каталог и
# оказался неохраняемым. Пропавший — тоже красно: ведомость стала неправдой.
derevo=$(mktemp); vved=$(mktemp); nov=$(mktemp)
trap 'rm -f "$derevo" "$vved" "$nov"' EXIT INT TERM

( cd "$root" && find flang/self -name '*.flang' | sort ) > "$derevo"
cut -f1 "$ledger" | sort > "$vved"

if [ "$rezhim" = "--write" ]; then
  # ПРИ ПЕРЕСЪЁМКЕ НОВЫЙ ФАЙЛ ПОПАДАЕТ ПОД ПРИСМОТР, А НЕ МИМО НЕГО. Умолчание
  # выбрано в ту сторону нарочно: каталог оказался неохраняемым ровно потому,
  # что попасть мимо сторожа можно было молча. Теперь молча можно только ПОД
  # него, а вынести файл из-под присмотра — отдельная правка руками, и она
  # видна диффом.
  spisok=$(mktemp)
  awk -F'\t' 'NR == FNR { est[$1] = $2; next }
       { print $1 "\t" (($1 in est) ? est[$1] : "0 0 0 0") }' "$ledger" "$derevo" > "$spisok"
  novyh=$(comm -13 "$vved" "$derevo" | wc -l | tr -d ' ')
  proshlyh=$(comm -23 "$vved" "$derevo" | wc -l | tr -d ' ')
  [ "$novyh" = "0" ] || { echo "обходчик self: НОВЫХ ФАЙЛОВ $novyh, взяты ПОД ПРИСМОТР:"; comm -13 "$vved" "$derevo" | sed 's|^|  · |'; }
  [ "$proshlyh" = "0" ] || { echo "обходчик self: ПРОПАЛО ИЗ ДЕРЕВА $proshlyh, строки убраны:"; comm -23 "$vved" "$derevo" | sed 's|^|  · |'; }
  obojti "$spisok" "$nov"
  rm -f "$spisok"
  sort -o "$nov" "$nov"
  cp "$nov" "$ledger"
  echo "обходчик self: ведомость записана"
  exit 0
fi

if ! propalo=$(diff "$vved" "$derevo"); then
  echo "$propalo"
  echo "обходчик self: СПИСОК ФАЙЛОВ РАЗОШЁЛСЯ — «<» пропал из дерева, «>» появился и ни в ведомости, ни под присмотром. Переснять: sh flang/test/обход-self.sh --write" >&2
  exit 1
fi

case "$rezhim" in
  --big-memory|--hosted)
    heavy='^flang/self/(proofterm)\.flang[[:space:]]'
    if [ "$rezhim" = "--big-memory" ]; then
      grep -E "$heavy" "$ledger" > "$vved"
      if [ "$(wc -l < "$vved")" -ne 1 ]; then
        echo 'Список тяжёлых файлов не совпал с ведомостью.' >&2
        exit 1
      fi
      if grep -q 'вне присмотра' "$vved"; then
        echo 'Тяжёлые модули должны проверяться по примерам.' >&2
        exit 1
      fi
    else
      grep -Ev "$heavy" "$ledger" > "$vved"
    fi
    obojti "$vved" "$nov"
    sort -o "$nov" "$nov"
    sort -o "$vved" "$vved"
    diff -u "$vved" "$nov"
    echo "обходчик self $rezhim: строки сверены, файлов $(wc -l < "$vved")"
    exit 0 ;;
esac

obojti "$ledger" "$nov"
sort -o "$nov" "$nov"
sort -o "$ledger.sorted" "$ledger" 2>/dev/null || cp "$ledger" "$ledger.sorted"
if ! diff -u "$ledger.sorted" "$nov"; then
  rm -f "$ledger.sorted"
  echo "обходчик self: ВЕДОМОСТЬ РАЗОШЛАСЬ — выше видно, какой файл потерял примеры или уронил их" >&2
  exit 1
fi
rm -f "$ledger.sorted"

# ── Итог: и то, что под присмотром, и долг ──────────────────────────────────
#
# Долг печатается ВСЕГДА и числом. Сторож, молчащий о своих границах, врёт
# самим фактом зелёного вывода.
#
# Долг меньше числа строк «вне присмотра», и это не поблажка: ПОЛНЫЙ ВВОЗ
# («использует «М»» и ничего после ёлочки) тянет за собой ВСЕ примеры
# зависимости, поэтому файл без своей строки всё же прогоняется, если его
# ввозит целиком кто-то поднадзорный. Проверено прогоном: `emit-elixir.flang`
# при своих 88 примерах отдаёт 224, потому что ввозит целиком `defunc.flang`
# со ста тридцатью четырьмя. Ввоз «только» так не считается: он берёт
# названные имена, а не файл, и примеры остальных функций не едут.
pod=$(awk -F'\t' '$2 !~ /^вне присмотра/' "$nov" | wc -l | tr -d ' ')
primerov=$(awk -F'\t' '$2 !~ /^вне присмотра/{split($2,p," "); s+=p[1]} END{print s+0}' "$nov")
proshlo=$(awk -F'\t' '$2 !~ /^вне присмотра/{split($2,p," "); s+=p[2]} END{print s+0}' "$nov")
svoih_pod=$(awk -F'\t' '$2 !~ /^вне присмотра/{split($2,p," "); s+=p[4]} END{print s+0}' "$nov")

# Карта «модуль → файл» и рёбра полного ввоза. Имя модуля стоит первой строкой
# файла — так требует язык, гадать не приходится.
graf=$(mktemp)
( cd "$root" && for f in $(find flang/self -name '*.flang' | sort); do
    m=$(sed -n '1s/^модуль «\(.*\)».*$/\1/p' "$f")
    [ -n "$m" ] && printf 'M\t%s\t%s\n' "$m" "$f"
    sed -n 's/^  использует «\([^»]*\)»[[:space:]]*$/\1/p' "$f" \
      | while IFS= read -r im; do printf 'E\t%s\t%s\n' "$f" "$im"; done
  done ) > "$graf"

itog=$(awk -F'\t' '
  FILENAME == ARGV[1] {
    if ($1 == "M") fajl[$2] = $3
    else if ($1 == "E") rebro[$2] = rebro[$2] "\t" $3
    next
  }
  {
    vse[$1] = 1
    split($2, p, " ")
    if ($2 ~ /^вне присмотра/) { svoih[$1] = p[3] }
    else { svoih[$1] = p[4]; pokryto[$1] = 1; ochered[++hvost] = $1 }
  }
  END {
    for (i = 1; i <= hvost; i++) {
      n = split(rebro[ochered[i]], im, "\t")
      for (j = 1; j <= n; j++) {
        t = fajl[im[j]]
        if (t != "" && !(t in pokryto)) { pokryto[t] = 1; ochered[++hvost] = t }
      }
    }
    for (f in vse) if (!(f in pokryto)) { nepokr++; dolg += svoih[f]; imena = imena " " f }
    printf "%d\t%d\t%s", nepokr + 0, dolg + 0, imena
  }' "$graf" "$nov")
rm -f "$graf"
nepokryto=$(printf '%s' "$itog" | cut -f1)
dolg=$(printf '%s' "$itog" | cut -f2)
kto=$(printf '%s' "$itog" | cut -f3)

echo "обходчик self: сошлось с ведомостью — под присмотром файлов $pod, прогнано примеров $primerov (своих $svoih_pod), прошло $proshlo"
echo "обходчик self: НЕ ПРОГОНЯЕТСЯ НИГДЕ — файлов $nepokryto, своих примеров в них $dolg:"
printf '%s\n' "$kto" | awk '{for (i = 1; i <= NF; i++) print "  · " $i}'
