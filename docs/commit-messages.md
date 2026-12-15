# Сообщения коммитов

Проект использует Conventional Commits. Пишите по-английски.
Заголовок попадает в журнал изменений целиком, поэтому опишите
в нём результат изменения в настоящем времени.

## Формат

```text
type(scope): subject

body

footer
```

Обязательны тип и краткое описание. Область изменения, тело и
заключительные строки можно опустить.

| Часть | Правило |
|---|---|
| `type` | одно из: `feat` `fix` `docs` `refactor` `test` `chore` `ci` `build` `perf` `revert` `style` |
| `scope` | Непустое слово в скобках, например `cli` в `fix(cli): …` |
| `!` | Перед двоеточием обозначает несовместимое изменение, например `feat(api)!: …` |
| `subject` | начинается со строчной буквы или цифры, без точки в конце |
| заголовок | не длиннее 72 знаков |
| вторая строка | пустая, если есть тело |
| язык | Английский. Допустимы только символы ASCII |

Автоматические сообщения Git для коммитов слияния (`Merge …`)
принимаются без изменения. Строку `Co-Authored-By` не добавляйте.
Это требование проверяется при рецензировании.

## Примеры

```text
fix(cli): the step limit applies before the command runs
feat(repl): each response includes an optional token
docs(tasks): four open issues have matching task descriptions
refactor(probes)!: plans replace shell runners
```

Следующие заголовки не проходят проверку.

```text
Update stuff                          нет типа
fix: Read the key.                    заглавная буква и точка в конце
fix: ключ читается до команды         не по-английски
```

## Проверка

Для локальной проверки при создании коммита соберите компилятор
и подключите обработчики Git.

```sh
make -C bootstrap
git config core.hooksPath .githooks
```

Обработчик `commit-msg` проверяет сообщение перед созданием коммита.
В CI задание `commit-messages` проверяет коммиты запроса на слияние.
Проверить текст из файла или все коммиты ветки можно вручную.

```sh
bootstrap/flang io .githooks/commit-msg.fscript --plan "Commit message" -- путь/к/сообщению
bootstrap/flang io .githooks/commit-msg.fscript --plan "Commit range" -- origin/dev..HEAD
```

Код 0 означает, что проверка пройдена. При нарушении правила команда
возвращает 1 и сообщает причину.
