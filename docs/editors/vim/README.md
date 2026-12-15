# flang в Vim и Neovim

Плагин задаёт тип файла и отступы, подсвечивает код и подключает редактор
к языковому серверу. Для подсветки достаточно плагина. Для диагностики,
подсказок и перехода к объявлению установите также `flang` и добавьте его
в `PATH`. В Neovim клиент LSP встроен, для Vim нужен `vim-lsp`.

## Установка

| Менеджер | Строка |
| --- | --- |
| **lazy.nvim** | пример конфигурации ниже |
| **vim-plug** | `Plug 'digitable-lol/flang', { 'rtp': 'docs/editors/vim' }` |
| **packer.nvim** | `use { 'digitable-lol/flang', rtp = 'docs/editors/vim' }` |
| **руками** | `git clone https://github.com/digitable-lol/flang` и `set runtimepath^=/путь/к/flang/docs/editors/vim` |

Плагин находится в подкаталоге `docs/editors/vim` репозитория flang.
В конфигурации lazy.nvim добавьте его в `runtimepath` и загрузите
правила `ftdetect` до открытия первого файла.

```lua
{
  "digitable-lol/flang",
  config = function(plugin)
    vim.opt.runtimepath:prepend(plugin.dir .. "/docs/editors/vim")
    vim.cmd("runtime! ftdetect/*.vim")
    require("flang").setup()
  end,
}
```

### Выбор языкового сервера

Плагин ищет сервер в следующем порядке.

1. `flang-lsp` в `PATH` — отдельный сервер, если он поставлен;
2. `node_modules/.bin/flang-lsp` — он же в этом проекте;
3. `flang-lsp` рядом с самим редактором — сборка «всё в одном каталоге»;
4. `flang lsp` из `PATH` — двоичный flang 0.7.25 и новее.

Если сервер не найден, редактор перечисляет проверенные пути. Убедитесь,
что `flang --version` возвращает версию 0.7.25 или новее. В более ранних
версиях `flang lsp` мог ожидать заполнения буфера или закрытия стандартного
ввода, поэтому редактор не получал ответа на запрос инициализации.

По умолчанию плагин проверяет версию перед запуском `flang lsp --stdio`.
Переменная `g:flang_binary_lsp` позволяет изменить это поведение.

| Настройка | Эффект |
| --- | --- |
| `let g:flang_binary_lsp = 0` | Исключить `flang lsp` из поиска |
| `let g:flang_binary_lsp = 1` | Разрешить `flang lsp` любой версии |

Если переменная не задана, поддерживается прежнее имя
`g:flang_dvoichnyy_lsp`.

### Клиент LSP для Vim 8/9

Для [vim-lsp](https://github.com/prabirshrestha/vim-lsp) нужен также
`async.vim`. Пример конфигурации для vim-plug

```vim
Plug 'prabirshrestha/async.vim'
Plug 'prabirshrestha/vim-lsp'
Plug 'digitable-lol/flang', { 'rtp': 'docs/editors/vim' }
```

В Vim плагин регистрирует сервер автоматически. В Neovim используется
встроенный клиент. Для дополнения кода нажмите `<C-x><C-o>`,
для справки о символе — `K`, для перехода к объявлению — `gd`.

## Подсветка

Файл `syntax/flang.vim` генерируется по таблице ключевых слов
`flang/self/lexer.flang`. Чтобы обновить его после изменения лексера,
выполните из корня репозитория

```bash
flang io scripts/editors/vim-highlighting.fscript
```

| Файл | Что делает |
| --- | --- |
| `scripts/editors/language-words.flang` | таблица языка → список фраз |
| `scripts/editors/vim-rules.flang` | список фраз → текст файла правил (чистые функции) |
| `scripts/editors/vim-highlighting.fscript` | план: записать этот текст в дерево |
| `scripts/editors/vim-highlight-check.fscript` | план: сверить дерево с этим текстом и спросить редакторы |

При расхождении файла в репозитории с результатом генерации проверка
подсветки возвращает код 1.

### Язык файла и группы подсветки

Подсветка распознаёт ключевые слова на русском, английском, эсперанто
и китайском. В отличие от редактора, компилятор выбирает один язык
на файл. Например, заголовок `// surface: en` выбирает английский.
Слово другого языка может подсвечиваться как ключевое даже там, где
компилятор считает его именем. См. [правила выбора языка](../../site/language.ru.md).

| Вид | Что это | К чему привязан |
| --- | --- | --- |
| `flangKeyword` | ключевое слово любой поверхности | `Keyword` |
| `flangName` | имя в ёлочках `«…»`; сами ёлочки — группа `flangYolochki`, `Delimiter` | `Identifier` |
| `flangString` | строка в кавычках | `String` |
| `flangNumber` | число | `Number` |
| `flangComment` | `//` и `/* */` | `Comment` |

Внутри `«…»` ключевое слово считается именем. Для имён без кавычек,
стрелок, скобок и отступов отдельных групп подсветки нет.

## Проверки

Оба сценария запускают редакторы в фоновом режиме.

```bash
flang io scripts/editors/vim-highlight-check.fscript     # подсветка
flang io scripts/editors/lsp-check.fscript     # языковой сервер
```

`vim-highlight-check.fscript` проверяет в Vim и Neovim все фразы из
таблицы ключевых слов. Для многословных фраз проверяется выделение
целиком. Дополнительно сценарий экспортирует файлы через `:TOhtml`
и подсчитывает токены по группам.

В правилах используется `syn match`. Команда `syn keyword` трактует
английское слово `contains` как параметр и может пропустить слова,
которые следуют за ним.

`lsp-check.fscript` проверяет ответ сервера при открытом стандартном
вводе, вывод диагностики, переход к объявлению и справку о символе в
Neovim. Для проверки Vim 8/9 установите `vim-lsp` и `async.vim` и передайте
путь к их общему каталогу в `FLANG_VIM_LSP`.

```bash
git clone --depth 1 https://github.com/prabirshrestha/vim-lsp.git   ~/vimlsp/vim-lsp
git clone --depth 1 https://github.com/prabirshrestha/async.vim.git ~/vimlsp/async.vim
FLANG_VIM_LSP=~/vimlsp flang io scripts/editors/lsp-check.fscript
```

Без `FLANG_VIM_LSP` сценарий отмечает проверку Vim 8/9 как пропущенную.
