# Из чего состоит flang

Компилятор flang написан на самом flang. Чтобы собрать его на машине, где flang ещё нет, в репозитории хранят [готовый перевод на C](https://github.com/digitable-lol/flang/tree/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/bootstrap). Для первой сборки достаточно компилятора C99 и `make`. Полученная программа уже умеет читать собственные исходники.

## Что происходит с программой

Для функции, которая должна возвращать единицу, можно задать требование `обеспечивает «ответ» результат равен 1`. Дальше всё зависит от команды.

| Команда | Что делает flang | Где посмотреть |
| --- | --- | --- |
| `flang check` | Разбирает файл, проверяет типы и анализирует завершение функций. | [Разбор](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/self/parser.flang), [типы](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/self/types.flang), [завершение](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/self/totality.flang) |
| `flang check --proof` | Показывает, удалось ли [доказать требование](proofs.html) для всех допустимых входов. | [Условия](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/self/obligations.flang), [запись доказательства](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/self/proof-record.flang) |
| `flang run` | Интерпретатор вычисляет результат по исходной программе. | [Интерпретатор](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/self/interpret.flang) |
| `flang emit --target c` | Создаёт исходники C, в том числе код работы со значениями flang. Их можно собрать в библиотеку и вызвать из приложения. | [Генератор C](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/self/emit-c.flang), [библиотека выполнения](https://github.com/digitable-lol/flang/tree/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/src/emit/c) |

Генераторы написаны на flang. Общие операции для каждой платформы зависят от её возможностей. Например, в C для списков нужны представление в памяти и управление временем жизни значений. В JavaScript для доступа к файлам важно, запущена программа в [браузере](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/src/emit/js/flang_host_browser.js) или в [Node.js](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/src/emit/js/flang_host_node.js).

## Кто проверяет доказательства

С ключами `--proof --independent` отдельная [программа на C](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/proof/checker/checker.c) повторяет шаги по записи доказательства. Её можно собрать отдельно от компилятора. Такая проверка относится к исходной программе. Для переноса результата на сгенерированный C нужно ещё установить, что перевод сохранил смысл функции.

В [Lean](https://github.com/digitable-lol/flang/tree/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/proof/lean) разработчики формулируют правила и доказывают свойства моделей. Для обычного запуска flang устанавливать Lean не требуется. У математической библиотеки flang есть [собственное ядро теории типов](https://github.com/digitable-lol/flang/tree/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/tt/kernel). Оно проверяет выражения и доказательства из файлов `.ttsrc`. В этом формате написаны [274 модуля теории категорий](https://github.com/digitable-lol/flang/tree/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/tt/library/category).

## Исходники версии 0.9.8

| Часть проекта | Файлы | Строки |
| --- | ---: | ---: |
| Все программы `.flang`, включая примеры и тесты | 2 421 | 427 258 |
| Из них [компилятор](https://github.com/digitable-lol/flang/tree/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/self) | 71 | 158 355 |
| Из них [стандартная библиотека](https://github.com/digitable-lol/flang/tree/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/flang/stdlib) | 66 | 65 609 |
| Сценарии сборки и проверок `.fscript` | 352 | 186 168 |
| Библиотеки и тесты теории типов `.ttsrc` | 521 | 64 325 |
| Модели и доказательства `.lean` | 182 | 62 612 |
| Перевод компилятора в `compiler_flang.c` и `compiler_flang.h` | 2 | 1 373 936 |

[Подсчёт для выпуска](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/scripts/site/release-body.fscript#L232-L269) включает комментарии и пустые строки. Два файла C содержат сгенерированную версию того же компилятора. Поэтому объём C в репозитории гораздо больше объёма исходного кода компилятора.

[Как измерить время проверки и запуска](performance.html)
