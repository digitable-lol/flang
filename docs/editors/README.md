# Поддержка flang в редакторах / Editor support

| Редактор / Editor | Установка / Setup | Клиент LSP / LSP client |
| --- | --- | --- |
| Vim 8/9 | [Плагин Vim](vim/README.md) | vim-lsp |
| Neovim | [Плагин Neovim](vim/README.md) | `vim.lsp` |
| VS Code | [Расширение VS Code](vscode/README.md) | Входит в расширение / Bundled with the extension |

Языковой сервер входит в компилятор. Чтобы редактор мог запустить
`flang lsp --stdio`, добавьте каталог с `flang` в `PATH`. Подсветка синтаксиса
работает и без сервера. См. [настройку и проверку редактора](../site/editor.ru.md).

The compiler includes the language server. Add the directory containing
`flang` to `PATH` so the editor can start `flang lsp --stdio`. Syntax highlighting
also works without the server. See [editor setup and troubleshooting](../site/editor.md).
