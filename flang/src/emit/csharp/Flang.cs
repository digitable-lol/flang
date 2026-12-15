// SPDX-FileCopyrightText: 2026 Digitable (Marat Zimnurov)
// SPDX-License-Identifier: BSD-2-Clause

// Операции языка flang для бэкенда C#: арифметика, доступ к полям, разбор,
// встроенные формы, батут и глубокий стек.
//
// Это «rt.» напечатанного кода: всё, что не сводится к одному оператору C# без
// потери совпадения с интерпретатором, живёт здесь. Правило простое — если
// операция способна дать диагностику flang, она обязана быть здесь, потому что
// текст диагностики сверяется с интерпретатором дословно, а собрать его на
// месте вызова значило бы размножить один текст по всей программе.
//
// ── Что C# даёт даром ──────────────────────────────────────────────────────
// Деление double на ноль возвращает ±Infinity, ноль на ноль — NaN, а `%` для
// double — это оператор ECMAScript дословно (знак от делимого, нулевой делитель
// даёт NaN). Арифметика совпадает с ядром сама по себе — в отличие от Python,
// где деление пришлось оборачивать в try, и от decimal, который не годится
// вовсе (см. Value.cs).
//
// ── Что C# даром не даёт ───────────────────────────────────────────────────
// Строка. string — это UTF-16, а «длина» в flang считается в кодовых точках
// (SPEC, раздел 5). Для кириллицы разницы нет, для эмодзи — вдвое, и молчаливое
// расхождение на эмодзи хуже громкого: оно всплывает у пользователя, а не в
// тесте. Поэтому «длина», «символ» и «подстрока» ходят по кодовым точкам явно.
//
// Стек. Предел глубины flang — 10⁴ вызовов, и стека потока .NET по умолчанию
// (мегабайт) под это не хватает. StackOverflowException в .NET не ловится и
// убивает процесс, поэтому вычисление считается в потоке с явно заданным
// стеком (WithDeepStack).
#nullable enable

using System;
using System.Collections.Generic;
using System.Globalization;
using System.Text;
using System.Threading;
using BigInteger = System.Numerics.BigInteger;

/// <summary>Операции языка flang.</summary>
public static class Flang
{
    private static readonly int ParThreads = ParCount();

    private static readonly object ParBusy = new();

    private static int ParCount()
    {
        string? told = Environment.GetEnvironmentVariable("FLANG_THREADS");
        if (int.TryParse(told, NumberStyles.None, CultureInfo.InvariantCulture, out int threads) && threads > 0)
        {
            return Math.Min(threads, 256);
        }
        return Math.Min(Environment.ProcessorCount, 64);
    }

    private static bool ParOffer(int index, int count, System.Diagnostics.Stopwatch clock, ref int next)
    {
        if (index != next)
        {
            return false;
        }
        next *= 2;
        double spent = clock.Elapsed.TotalMilliseconds * 1000000.0;
        if (spent < 20000.0)
        {
            return false;
        }
        next = -1;
        return spent / index * (count - index) >= 100000.0;
    }

    private static (int Chunks, int Size) ParChunks(int count)
    {
        int chunks = Math.Min(ParThreads * 4, count);
        int size = (count + chunks - 1) / chunks;
        return ((count + size - 1) / size, size);
    }

    private static bool ParRun(Ctx ctx, int count, Action<Ctx, int, int, int> work, out long steps)
    {
        steps = 0;
        if (!Monitor.TryEnter(ParBusy))
        {
            return false;
        }
        try
        {
            long budget = 0;
            if (ctx.MaxSteps > 0)
            {
                budget = ctx.MaxSteps - ctx.Steps;
                if (budget <= 0)
                {
                    return false;
                }
            }
            var (chunks, size) = ParChunks(count);
            var lanes = new Ctx[chunks];
            int failed = 0;
            var options = new System.Threading.Tasks.ParallelOptions { MaxDegreeOfParallelism = ParThreads };
            System.Threading.Tasks.Parallel.For(0, chunks, options, chunk =>
            {
                var lane = new Ctx
                {
                    IndexBase = ctx.IndexBase,
                    MaxDepth = ctx.MaxDepth,
                    MaxSteps = budget,
                    Depth = ctx.Depth,
                    Lane = chunk + 1,
                };
                lanes[chunk] = lane;
                if (Volatile.Read(ref failed) != 0)
                {
                    return;
                }
                try
                {
                    work(lane, chunk, chunk * size, Math.Min(chunk * size + size, count));
                }
                catch (Exception)
                {
                    Interlocked.Exchange(ref failed, 1);
                }
            });
            if (failed != 0)
            {
                return false;
            }
            foreach (Ctx lane in lanes)
            {
                steps += lane.Steps;
            }
            return budget == 0 || steps <= budget;
        }
        finally
        {
            Monitor.Exit(ParBusy);
        }
    }

    public static Value[] ParMap(Ctx ctx, Value[] items, Func<Ctx, Value, Value> body)
    {
        var output = new Value[items.Length];
        bool may = ctx.Lane == 0 && items.Length > 2 && ParThreads > 1;
        var clock = System.Diagnostics.Stopwatch.StartNew();
        int next = may ? 1 : -1;
        for (int index = 0; index < items.Length; index++)
        {
            if (ParOffer(index, items.Length, clock, ref next))
            {
                int from = index;
                var got = new Value[items.Length - from];
                if (ParRun(ctx, got.Length, (lane, chunk, start, stop) =>
                {
                    for (int at = start; at < stop; at++)
                    {
                        got[at] = body(lane, items[from + at]);
                    }
                }, out long steps))
                {
                    ctx.Steps += steps;
                    Array.Copy(got, 0, output, from, got.Length);
                    return output;
                }
            }
            output[index] = body(ctx, items[index]);
        }
        return output;
    }

    public static Value ParFold(Ctx ctx, Value[] items, Value start, Func<Ctx, Value, Value, Value> step)
    {
        Value acc = start;
        bool may = ctx.Lane == 0 && items.Length > 2 && ParThreads > 1;
        var clock = System.Diagnostics.Stopwatch.StartNew();
        int next = may ? 1 : -1;
        for (int index = 0; index < items.Length; index++)
        {
            if (ParOffer(index, items.Length, clock, ref next))
            {
                int from = index;
                int count = items.Length - from;
                var parts = new Value[ParChunks(count).Chunks];
                long before = ctx.Steps;
                if (ParRun(ctx, count, (lane, chunk, first, stop) =>
                {
                    Value part = items[from + first];
                    for (int at = first + 1; at < stop; at++)
                    {
                        part = step(lane, part, items[from + at]);
                    }
                    parts[chunk] = part;
                }, out long steps))
                {
                    ctx.Steps += steps;
                    try
                    {
                        Value total = acc;
                        foreach (Value part in parts)
                        {
                            total = step(ctx, total, part);
                        }
                        return total;
                    }
                    catch (FlangError)
                    {
                        ctx.Steps = before;
                    }
                }
            }
            acc = step(ctx, acc, items[index]);
        }
        return acc;
    }

    /* ───────────────────────────── диагностика ───────────────────────────── */

    /// <summary>Собирает диагностику. Возвращает исключение — бросает вызывающий.</summary>
    public static FlangError Fail(string code, string message) => new(code, message);

    /* ───────────────────────────── глубокий стек ─────────────────────────── */

    /// <summary>
    /// Стек потока, в котором считается вычисление.
    ///
    /// Предел глубины flang по умолчанию 10⁴, кадр напечатанной функции несёт
    /// контекст, параметры и временные, и мегабайта стека по умолчанию на это не
    /// хватает. Требовать настройки от пользователя нельзя: напечатанная
    /// программа обязана работать так, как её запустили.
    /// </summary>
    public const int DeepStackBytes = 512 * 1024 * 1024;

    /// <summary>
    /// Исполняет работу в потоке с большим стеком и возвращает её результат.
    /// Исключение переносится вызывающему как есть: FlangError обязана доехать
    /// до прогонщика неотличимой от той, что возникла бы в главном потоке.
    /// </summary>
    public static T WithDeepStack<T>(Func<T> work)
    {
        T result = default!;
        Exception? failure = null;
        var worker = new Thread(
            () =>
            {
                try
                {
                    result = work();
                }
                catch (Exception error)
                {
                    failure = error;
                }
            },
            DeepStackBytes);
        worker.Start();
        worker.Join();
        if (failure is not null)
        {
            throw failure;
        }
        return result;
    }

    /* ───────────────────────────── батут ───────────────────────────── */

    /// <summary>
    /// Отскок: следующий шаг компоненты и его аргументы.
    ///
    /// Взаимная хвостовая рекурсия («Чётное»/«Нечётное») у интерпретатора идёт в
    /// постоянной глубине — он переиспользует кадр возврата. Обычный вызов C#
    /// рос бы по стеку: хвостовых вызовов среда не обещает (инструкция IL tail.
    /// существует, но компилятор C# её не порождает), и программа упёрлась бы в
    /// предел там, где интерпретатор считает штатно.
    /// </summary>
    public sealed class Bounce
    {
        /// <summary>Шаг, к которому нужно отскочить, либо null, если получено значение.</summary>
        public Step? Next;

        /// <summary>Аргументы отскока.</summary>
        public Value[] Args = [];
    }

    /// <summary>Шаг батута: считает своё тело либо заполняет отскок.</summary>
    public delegate Value? Step(Ctx ctx, Value[] args, Bounce bounce);

    /// <summary>Крутит отскоки в цикле, пока шаг не вернёт значение.</summary>
    public static Value Trampoline(Ctx ctx, Step step, Value[] args, string function)
    {
        var bounce = new Bounce();
        Step current = step;
        Value[] currentArgs = args;
        for (; ; )
        {
            bounce.Next = null;
            Value? value = current(ctx, currentArgs, bounce);
            if (bounce.Next is null)
            {
                /* Шаг, не заполнивший отскок, обязан был вернуть значение;
                   null здесь означал бы ошибку печати, а не ход вычисления. */
                return value ?? Value.Nothing();
            }
            ctx.Step(function);
            current = bounce.Next;
            currentArgs = bounce.Args;
        }
    }

    /* ───────────────────────────── операции языка ───────────────────────── */

    /// <summary>Доступ к полю записи.</summary>
    public static Value FieldGet(Ctx ctx, Value target, string name)
    {
        _ = ctx;
        if (target.Tag == Value.TagVariant)
        {
            // Поле СУММЫ ИЗ ОДНОГО ВАРИАНТА. Что вариант ровно один, проверила проверка типов, поэтому сюда приезжает значение, у которого поле есть. Отказ ниже остаётся прежним: он про сумму из двух и более.
            Value? inVariant = Value.Lookup(target.Fields, name);
            if (inVariant is not null)
            {
                return inVariant;
            }
            throw Fail(
                FlangError.CodeType,
                "поле «" + name + "» нельзя взять у варианта «" + target.Str + "» — нужен разбор");
        }
        if (target.Tag != Value.TagRecord)
        {
            throw Fail(
                FlangError.CodeType,
                "поле «" + name + "» можно взять только у записи, получено " + Value.TypeName(target));
        }
        return Value.Lookup(target.Fields, name)
            ?? throw Fail(FlangError.CodeUnknownName, "запись не содержит поле «" + name + "»");
    }

    /// <summary>
    /// Поле варианта при сопоставлении с образцом. Отсутствующее поле — ошибка
    /// прямо здесь, а не «случай не подошёл»: так же ведёт себя matchPattern
    /// интерпретатора.
    /// </summary>
    public static Value VariantField(Ctx ctx, Value target, string name)
    {
        _ = ctx;
        return Value.Lookup(target.Fields, name)
            ?? throw Fail(
                FlangError.CodeUnknownName,
                "вариант «" + target.Str + "» не содержит поле «" + name + "»");
    }

    /// <summary>Условие «если»: обязано быть признаком.</summary>
    public static bool Cond(Ctx ctx, Value value)
    {
        _ = ctx;
        if (value.Tag != Value.TagFlag)
        {
            throw Fail(
                FlangError.CodeType,
                "условие «если» должно быть признаком, получено " + Value.TypeName(value));
        }
        return value.Bit;
    }

    /// <summary>Условие «отфильтровать»: обязано быть признаком.</summary>
    public static bool Keep(Ctx ctx, Value value)
    {
        _ = ctx;
        if (value.Tag != Value.TagFlag)
        {
            throw Fail(
                FlangError.CodeType,
                "условие «отфильтровать» должно быть признаком, получено " + Value.TypeName(value));
        }
        return value.Bit;
    }

    /// <summary>Значение постусловия: обязано быть признаком.</summary>
    public static bool Post(Ctx ctx, Value value, string property, string function)
    {
        _ = ctx;
        if (value.Tag != Value.TagFlag)
        {
            throw Fail(
                FlangError.CodeType,
                "постусловие «" + property + "» функции «" + function
                    + "» должно давать признак, получено " + Value.TypeName(value));
        }
        return value.Bit;
    }

    /// <summary>Значение предусловия: обязано быть признаком.</summary>
    /// <remarks>
    /// Отдельно от <see cref="Post"/>, а не тот же помощник со вторым текстом:
    /// слова отказа дословно те же, что у интерпретатора (checkPreconditions в
    /// flang/src/interpret.mjs), и одно сообщение на две разные вещи разошлось
    /// бы молча. Зовёт это ТОЛЬКО дверь программы — вызов по имени (Call):
    /// внутри программы предусловие снял вызывающий на проверке.
    /// </remarks>
    public static bool Pre(Ctx ctx, Value value, string property, string function)
    {
        _ = ctx;
        if (value.Tag != Value.TagFlag)
        {
            throw Fail(
                FlangError.CodeType,
                "предусловие «" + property + "» функции «" + function
                    + "» должно давать признак, получено " + Value.TypeName(value));
        }
        return value.Bit;
    }

    /// <summary>Разбор не покрыл значение.</summary>
    public static FlangError MatchFail(Ctx ctx, Value value) =>
        Fail(FlangError.CodeMatch, "разбор не покрывает значение " + Value.Describe(value));

    /// <summary>
    /// То же самое, но в позиции значения.
    ///
    /// Тип возврата здесь — Value, хотя метод не возвращает ничего никогда. Это
    /// не небрежность, а требование C#: разбор без единого случая стоит в
    /// позиции выражения, и напечатать на его месте `throw` нельзя — следующий
    /// оператор стал бы недостижимым, а недостижимый код под /warnaserror это
    /// отказ сборки (CS0162). С методом же оператор завершается нормально с
    /// точки зрения компилятора, а во время выполнения даёт ту же диагностику.
    /// </summary>
    public static Value NoMatch(Ctx ctx, Value value) => throw MatchFail(ctx, value);

    /// <summary>
    /// «свёртка», «отобразить» и «отфильтровать» работают только со списком.
    ///
    /// Отдаётся массив ровно нужной длины (Value.Elements), а не общий массив
    /// списка: за концом списка в общем массиве могут лежать чужие ячейки, а
    /// обход печатается как `foreach (Value item in …)` и прошёл бы по ним
    /// тоже.
    /// </summary>
    public static Value[] RequireList(Ctx ctx, Value value, string label)
    {
        _ = ctx;
        if (value.Tag != Value.TagList)
        {
            throw Fail(
                FlangError.CodeType,
                "«" + label + "» работает только со списком, получено " + Value.TypeName(value));
        }
        return Value.Elements(value);
    }

    /* ───────────────────────────── арифметика ───────────────────────────── */

    private static void Arithmetic(string op, Value left, Value right)
    {
        if (left.Tag != Value.TagNumber || right.Tag != Value.TagNumber)
        {
            throw Fail(
                FlangError.CodeType,
                "операция «" + op + "» допустима только для чисел, получено "
                    + Value.TypeName(left) + " и " + Value.TypeName(right));
        }
    }

    private static void Ordered(Value left, Value right)
    {
        /* Сообщение дословно как в ядре FTS (src/utility.ts, compare). */
        if (left.Tag != Value.TagNumber || right.Tag != Value.TagNumber)
        {
            throw Fail(FlangError.CodeType, "сравнения порядка допустимы только для чисел");
        }
    }

    /// <summary>Основание разряда точного целого: 2²².</summary>
    public const double ExactBase = 4194304.0;

    /// <summary>«Разряды ли знач»: список, и каждый элемент — число.</summary>
    private static bool ExactDigits(Value value)
    {
        if (value.Tag != Value.TagList)
        {
            return false;
        }
        foreach (Value item in Value.Elements(value))
        {
            if (item.Tag != Value.TagNumber)
            {
                return false;
            }
        }
        return true;
    }

    /// <summary>«Срезать старшие нули»: старший разряд стоит в конце.</summary>
    private static double[] ExactTrim(double[] digits, int count)
    {
        int kept = count;
        while (kept > 0 && digits[kept - 1] == 0.0)
        {
            kept--;
        }
        double[] cut = new double[kept];
        System.Array.Copy(digits, cut, kept);
        return cut;
    }

    /// <summary>«Разряды малого точного»: значение → до трёх разрядов.</summary>
    private static double[] ExactSmallDigits(double value)
    {
        double low = value % ExactBase;
        double high = (value - low) / ExactBase;
        double middle = high % ExactBase;
        return ExactTrim([low, middle, (high - middle) / ExactBase], 3);
    }

    /// <summary>«Уложить разряды»: перенос по столбцам, затем перенос сверху.</summary>
    private static double[] ExactSettle(double[] columns)
    {
        double[] settled = new double[columns.Length + 3];
        double carry = 0.0;
        for (int index = 0; index < columns.Length; index++)
        {
            double total = columns[index] + carry;
            double low = total % ExactBase;
            carry = (total - low) / ExactBase;
            settled[index] = low;
        }
        double[] above = ExactSmallDigits(carry);
        for (int index = 0; index < above.Length; index++)
        {
            settled[columns.Length + index] = above[index];
        }
        return ExactTrim(settled, columns.Length + above.Length);
    }

    private static double[] ExactPlaces(Value value)
    {
        Value[] items = Value.Elements(value);
        double[] digits = new double[items.Length];
        for (int index = 0; index < items.Length; index++)
        {
            digits[index] = items[index].Num;
        }
        return digits;
    }

    private static readonly BigInteger ExactBaseBig = new(4194304);

    private static BigInteger ExactCanon(Value value)
    {
        double[] digits = ExactSettle(ExactPlaces(value));
        BigInteger whole = BigInteger.Zero;
        for (int index = digits.Length - 1; index >= 0; index--)
        {
            whole = whole * ExactBaseBig + new BigInteger((long)digits[index]);
        }
        return whole;
    }

    private static List<long> ExactDigitsOf(BigInteger whole)
    {
        List<long> digits = [];
        BigInteger rest = whole;
        while (rest.Sign > 0)
        {
            digits.Add((long)(rest % ExactBaseBig));
            rest /= ExactBaseBig;
        }
        return digits;
    }

    private static Value ExactValue(BigInteger whole)
    {
        List<long> digits = ExactDigitsOf(whole);
        Value[] items = new Value[digits.Count];
        for (int index = 0; index < digits.Count; index++)
        {
            items[index] = Value.Number(digits[index]);
        }
        return Value.List(items);
    }

    private static string ExactText(BigInteger whole)
    {
        List<long> digits = ExactDigitsOf(whole);
        StringBuilder text = new("[");
        for (int index = 0; index < digits.Count; index++)
        {
            text.Append(index == 0 ? "" : ", ").Append(digits[index].ToString(CultureInfo.InvariantCulture));
        }
        return text.Append(']').ToString();
    }

    private static bool ExactFraction(Value value)
    {
        if (value.Tag != Value.TagList)
        {
            return false;
        }
        Value[] halves = Value.Elements(value);
        return halves.Length == 2 && ExactDigits(halves[0]) && ExactDigits(halves[1]);
    }

    private static BigInteger[] FractionParts(Value value)
    {
        Value[] halves = Value.Elements(value);
        return [ExactCanon(halves[0]), ExactCanon(halves[1])];
    }

    private static Value FractionValue(BigInteger top, BigInteger bottom)
    {
        if (top.IsZero)
        {
            return Value.List([ExactValue(top), ExactValue(BigInteger.One)]);
        }
        BigInteger common = BigInteger.GreatestCommonDivisor(top, bottom);
        return Value.List([ExactValue(top / common), ExactValue(bottom / common)]);
    }

    private static string FractionText(BigInteger[] parts) => ExactText(parts[0]) + " над " + ExactText(parts[1]);

    private static int? ExactOrder(Value left, Value right)
    {
        if (ExactFraction(left) && ExactFraction(right))
        {
            BigInteger[] l = FractionParts(left);
            BigInteger[] r = FractionParts(right);
            return (l[0] * r[1]).CompareTo(r[0] * l[1]);
        }
        if (ExactDigits(left) && ExactDigits(right))
        {
            return ExactCanon(left).CompareTo(ExactCanon(right));
        }
        return null;
    }

    public static Value Add(Ctx ctx, Value left, Value right)
    {
        _ = ctx;
        if (left.Tag == Value.TagWord || right.Tag == Value.TagWord)
        {
            return WordArith("add", left, right);
        }
        if (ExactFraction(left) && ExactFraction(right))
        {
            BigInteger[] l = FractionParts(left);
            BigInteger[] r = FractionParts(right);
            return FractionValue(l[0] * r[1] + r[0] * l[1], l[1] * r[1]);
        }
        if (ExactDigits(left) && ExactDigits(right))
        {
            return ExactValue(ExactCanon(left) + ExactCanon(right));
        }
        Arithmetic("add", left, right);
        return Value.Number(left.Num + right.Num);
    }

    public static Value Sub(Ctx ctx, Value left, Value right)
    {
        _ = ctx;
        if (left.Tag == Value.TagWord || right.Tag == Value.TagWord)
        {
            return WordArith("sub", left, right);
        }
        if (ExactFraction(left) && ExactFraction(right))
        {
            BigInteger[] l = FractionParts(left);
            BigInteger[] r = FractionParts(right);
            BigInteger ad = l[0] * r[1];
            BigInteger cb = r[0] * l[1];
            if (ad < cb)
            {
                throw Fail(
                    FlangError.CodeProperty,
                    "точное дробное ниже нуля значений не имеет: "
                        + FractionText(l) + " минус " + FractionText(r) + "; молчаливый ноль запрещён");
            }
            return FractionValue(ad - cb, l[1] * r[1]);
        }
        if (ExactDigits(left) && ExactDigits(right))
        {
            BigInteger a = ExactCanon(left);
            BigInteger b = ExactCanon(right);
            if (a < b)
            {
                throw Fail(
                    FlangError.CodeProperty,
                    "точное целое ниже нуля значений не имеет: "
                        + ExactText(a) + " минус " + ExactText(b) + "; молчаливый ноль запрещён");
            }
            return ExactValue(a - b);
        }
        Arithmetic("sub", left, right);
        return Value.Number(left.Num - right.Num);
    }

    public static Value Mul(Ctx ctx, Value left, Value right)
    {
        _ = ctx;
        if (left.Tag == Value.TagWord || right.Tag == Value.TagWord)
        {
            return WordArith("mul", left, right);
        }
        if (ExactFraction(left) && ExactFraction(right))
        {
            BigInteger[] l = FractionParts(left);
            BigInteger[] r = FractionParts(right);
            return FractionValue(l[0] * r[0], l[1] * r[1]);
        }
        if (ExactDigits(left) && ExactDigits(right))
        {
            return ExactValue(ExactCanon(left) * ExactCanon(right));
        }
        Arithmetic("mul", left, right);
        return Value.Number(UnsignedZero(left.Num * right.Num));
    }

    public static Value Div(Ctx ctx, Value left, Value right)
    {
        _ = ctx;
        if (left.Tag == Value.TagWord || right.Tag == Value.TagWord)
        {
            return WordArith("div", left, right);
        }
        if (ExactFraction(left) && ExactFraction(right))
        {
            BigInteger[] l = FractionParts(left);
            BigInteger[] r = FractionParts(right);
            if (r[0].IsZero)
            {
                throw Fail(
                    FlangError.CodeProperty,
                    "деление на нулевую дробь не определено: " + FractionText(l) + " делить на " + FractionText(r));
            }
            return FractionValue(l[0] * r[1], l[1] * r[0]);
        }
        Arithmetic("div", left, right);
        return Value.Number(UnsignedZero(left.Num / right.Num));
    }

    public static Value Mod(Ctx ctx, Value left, Value right)
    {
        _ = ctx;
        if (left.Tag == Value.TagWord || right.Tag == Value.TagWord)
        {
            return WordArith("mod", left, right);
        }
        if (ExactDigits(left) && ExactDigits(right))
        {
            BigInteger a = ExactCanon(left);
            BigInteger b = ExactCanon(right);
            if (b.IsZero)
            {
                throw Fail(
                    FlangError.CodeProperty,
                    "остаток от нулевого точного целого не определён: " + ExactText(a) + " остаток от 0");
            }
            return ExactValue(a % b);
        }
        Arithmetic("mod", left, right);
        return Value.Number(UnsignedZero(left.Num % right.Num));
    }

    public static Value BIntegerPart(Ctx ctx, Value value)
    {
        _ = ctx;
        if (!ExactFraction(value))
        {
            throw Fail(
                FlangError.CodeBuiltinArgs,
                "«целая часть»: аргумент должен быть точным дробным, получено " + Value.TypeName(value));
        }
        BigInteger[] parts = FractionParts(value);
        return ExactValue(parts[1].IsZero ? BigInteger.Zero : parts[0] / parts[1]);
    }

    /// <summary>
    /// «процентов от». Порядок операций ядра: (процент / 100) * значение.
    /// Переписать в значение * процент / 100 нельзя — меняется последний бит
    /// мантиссы.
    /// </summary>
    public static Value Percent(Ctx ctx, Value left, Value right)
    {
        _ = ctx;
        Arithmetic("percent", left, right);
        return Value.Number(UnsignedZero((left.Num / 100) * right.Num));
    }

    /// <summary>«больше».</summary>
    public static Value Gt(Ctx ctx, Value left, Value right)
    {
        _ = ctx;
        if (left.Tag == Value.TagWord || right.Tag == Value.TagWord)
        {
            Value[] pair = WordPair(left, right);
            return Value.Flag(Value.WordInt(pair[0]).CompareTo(Value.WordInt(pair[1])) > 0);
        }
        int? order = ExactOrder(left, right);
        if (order.HasValue)
        {
            return Value.Flag(order.Value > 0);
        }
        Ordered(left, right);
        return Value.Flag(left.Num > right.Num);
    }

    /// <summary>«меньше».</summary>
    public static Value Lt(Ctx ctx, Value left, Value right)
    {
        _ = ctx;
        if (left.Tag == Value.TagWord || right.Tag == Value.TagWord)
        {
            Value[] pair = WordPair(left, right);
            return Value.Flag(Value.WordInt(pair[0]).CompareTo(Value.WordInt(pair[1])) < 0);
        }
        int? order = ExactOrder(left, right);
        if (order.HasValue)
        {
            return Value.Flag(order.Value < 0);
        }
        Ordered(left, right);
        return Value.Flag(left.Num < right.Num);
    }

    /// <summary>«не меньше».</summary>
    public static Value Gte(Ctx ctx, Value left, Value right)
    {
        _ = ctx;
        if (left.Tag == Value.TagWord || right.Tag == Value.TagWord)
        {
            Value[] pair = WordPair(left, right);
            return Value.Flag(Value.WordInt(pair[0]).CompareTo(Value.WordInt(pair[1])) >= 0);
        }
        int? order = ExactOrder(left, right);
        if (order.HasValue)
        {
            return Value.Flag(order.Value >= 0);
        }
        Ordered(left, right);
        return Value.Flag(left.Num >= right.Num);
    }

    /// <summary>«не больше».</summary>
    public static Value Lte(Ctx ctx, Value left, Value right)
    {
        _ = ctx;
        if (left.Tag == Value.TagWord || right.Tag == Value.TagWord)
        {
            Value[] pair = WordPair(left, right);
            return Value.Flag(Value.WordInt(pair[0]).CompareTo(Value.WordInt(pair[1])) <= 0);
        }
        int? order = ExactOrder(left, right);
        if (order.HasValue)
        {
            return Value.Flag(order.Value <= 0);
        }
        Ordered(left, right);
        return Value.Flag(left.Num <= right.Num);
    }

    /// <summary>
    /// Сойдутся ли на стыке двух строк высокая и низкая половины суррогатной
    /// пары. В UTF-16 они слились бы в ОДИН знак: два знака на входе, один на
    /// выходе, — и всякое утверждение о длине склейки стало бы ложным.
    /// </summary>
    private static bool PairSplits(string left, string right)
    {
        if (left.Length == 0 || right.Length == 0)
        {
            return false;
        }
        return char.IsHighSurrogate(left[^1]) && char.IsLowSurrogate(right[0]);
    }

    /// <summary>
    /// Отказ на стыке, где склейка слила бы два знака в один. Отказ, а не тихая
    /// порча: показать разницу это представление не может. У целей, где строка —
    /// UTF-8 или последовательность кодовых точек, такого стыка не бывает вовсе.
    /// </summary>
    private static void GlueCheck(string left, string right)
    {
        if (PairSplits(left, right))
        {
            throw Fail(
                FlangError.CodeBuiltinArgs,
                "«соединить»: на стыке сошлись половины суррогатной пары — два знака слились бы в один");
        }
    }

    /// <summary>
    /// Разорван ли край подстроки: начинается низкой половиной суррогатной пары
    /// или кончается высокой. Вхождение способно разрезать знак пополам ТОЛЬКО у
    /// такой подстроки — значит у всякой другой обычный поиск по единицам UTF-16
    /// уже считает знаки, и обходить строку незачем.
    /// </summary>
    private static bool IsTorn(string part)
    {
        if (part.Length == 0)
        {
            return false;
        }
        return char.IsLowSurrogate(part[0]) || char.IsHighSurrogate(part[^1]);
    }

    /// <summary>Стоит ли позиция на границе знака, а не в середине пары.</summary>
    private static bool IsBoundary(string text, int at)
    {
        if (at <= 0 || at >= text.Length)
        {
            return true;
        }
        return !char.IsLowSurrogate(text[at]) || !char.IsHighSurrogate(text[at - 1]);
    }

    /// <summary>Первое вхождение, не разрезающее знак ни началом, ни концом.</summary>
    private static int FindAligned(string text, string part, int from)
    {
        for (int at = text.IndexOf(part, from, StringComparison.Ordinal);
             at >= 0;
             at = text.IndexOf(part, at + 1, StringComparison.Ordinal))
        {
            if (IsBoundary(text, at) && IsBoundary(text, at + part.Length))
            {
                return at;
            }
        }
        return -1;
    }

    /// <summary>«соединить» как двуместная операция над строками.</summary>
    public static Value Concat(Ctx ctx, Value left, Value right)
    {
        _ = ctx;
        if (left.Tag != Value.TagString || right.Tag != Value.TagString)
        {
            throw Fail(
                FlangError.CodeType,
                "«соединить» допустимо только для строк, получено "
                    + Value.TypeName(left) + " и " + Value.TypeName(right));
        }
        GlueCheck(left.Str, right.Str);
        return Value.Text(left.Str + right.Str);
    }

    /// <summary>Равенство значений как выражение языка.</summary>
    public static Value Eq(Value left, Value right) =>
        Value.IsSigned(left) || Value.IsSigned(right)
            ? SignedCompare("eq", left, right)
            : Value.Flag(Value.Equal(left, right));

    /// <summary>Неравенство значений как выражение языка.</summary>
    public static Value Neq(Value left, Value right) =>
        Value.IsSigned(left) || Value.IsSigned(right)
            ? SignedCompare("neq", left, right)
            : Value.Flag(!Value.Equal(left, right));

    /* ───────────────────────── проверки аргументов ───────────────────────── */

    private static string ExpectString(string name, Value value, string role)
    {
        if (value.Tag != Value.TagString)
        {
            throw Fail(
                FlangError.CodeBuiltinArgs,
                "«" + name + "»: " + role + " должна быть строкой, получено " + Value.TypeName(value));
        }
        return value.Str;
    }

    private static double ExpectNumber(string name, Value value, string role)
    {
        if (value.Tag != Value.TagNumber)
        {
            throw Fail(
                FlangError.CodeBuiltinArgs,
                "«" + name + "»: " + role + " должно быть числом, получено " + Value.TypeName(value));
        }
        return value.Num;
    }

    private static double ExpectInteger(string name, Value value, string role)
    {
        double result = ExpectNumber(name, value, role);
        /* Number.isInteger: ни NaN, ни бесконечность целыми не считаются. */
        if (double.IsNaN(result) || double.IsInfinity(result) || result != Math.Truncate(result))
        {
            throw Fail(
                FlangError.CodeBuiltinArgs,
                "«" + name + "»: " + role + " должно быть целым числом, получено "
                    + Value.NumberText(result));
        }
        return result;
    }

    /// <summary>
    /// Проверка «это список» для встроенных форм.
    ///
    /// Возвращается само значение, а не его массив: у списка есть длина,
    /// отдельная от длины общего массива (см. Value.Count), и встроенные формы
    /// обязаны считать по ней. Копии здесь нет — «элемент N в …» стоит того же,
    /// что «голова», как и обещано в SPEC.
    /// </summary>
    private static Value ExpectList(string name, Value value, string role)
    {
        if (value.Tag != Value.TagList)
        {
            throw Fail(
                FlangError.CodeBuiltinArgs,
                "«" + name + "»: " + role + " должен быть списком, получено " + Value.TypeName(value));
        }
        return value;
    }

    /* ───────────────────────── строки в кодовых точках ───────────────────── */

    /// <summary>
    /// Длина строки в кодовых точках.
    ///
    /// Это и есть та поправка, ради которой в SPEC (раздел 5) записано «длина в
    /// кодовых точках, а не в единицах UTF-16». Для кириллицы результат тот же,
    /// что у Length, для эмодзи — вдвое меньше, и именно эмодзи ловит ошибку.
    /// StringInfo здесь не годится: он считает графемные кластеры, а не кодовые
    /// точки, и «е» с комбинирующим ударением дал бы единицу вместо двух.
    ///
    /// Пару делает ПАРОЙ соседство, а не одна половина. Считать «всё, что не
    /// низкая половина» — значит терять ОДИНОКУЮ низкую половину: она кодовая
    /// точка не хуже прочих, а счёт отдавал её за ноль. Ровно на этом «длина» и
    /// «разложить … на символы» расходились внутри одной цели: «длина "\uDE00"»
    /// давала 0, а список символов — один элемент. Мера у всех форм над строкой
    /// одна, и держит её здесь PointWidth: две единицы — только когда высокая
    /// половина стоит перед низкой.
    /// </summary>
    public static int CodePointLength(string value)
    {
        int count = 0;
        for (int index = 0; index < value.Length; index += PointWidth(value, index))
        {
            count += 1;
        }
        return count;
    }

    /// <summary>
    /// Ширина кодовой точки в единицах UTF-16, начиная с позиции index. Две —
    /// только у настоящей суррогатной пары: высокая половина, за которой стоит
    /// низкая. Одинокая половина — точка шириной в одну единицу.
    /// </summary>
    public static int PointWidth(string value, int index) =>
        char.IsHighSurrogate(value[index]) && index + 1 < value.Length
            && char.IsLowSurrogate(value[index + 1])
            ? 2
            : 1;

    /// <summary>Смещение в единицах UTF-16 по номеру кодовой точки.</summary>
    private static int OffsetOf(string value, int codePoints)
    {
        int offset = 0;
        for (int seen = 0; seen < codePoints; seen += 1)
        {
            offset += PointWidth(value, offset);
        }
        return offset;
    }

    /* ───────────────────────── встроенные формы ───────────────────────── */

    private static readonly System.Numerics.BigInteger WordCeiling = new(9007199254740991L);

    private const string CodeOverflow = "FLANG_OVERFLOW";

    private static bool WordFits(System.Numerics.BigInteger whole, string name)
    {
        if (name == Value.SignedName)
        {
            return true;
        }
        int width = Value.WordWidth(name);
        if (name[0] == 'i')
        {
            var half = System.Numerics.BigInteger.One << (width - 1);
            return whole >= -half && whole < half;
        }
        return whole.Sign >= 0 && whole < (System.Numerics.BigInteger.One << width);
    }

    private static Value WordOf(string name, System.Numerics.BigInteger whole)
    {
        var modulus = System.Numerics.BigInteger.One << 64;
        var bits = ((whole % modulus) + modulus) % modulus;
        return Value.Word(name, (ulong)bits);
    }

    private static Value WordFromNumber(string name, double number)
    {
        string shown = Value.NumberText(number);
        if (double.IsNaN(number) || double.IsInfinity(number) || number != Math.Floor(number))
        {
            throw Fail(CodeOverflow, shown + " не целое и в " + name + " не переводится");
        }
        var whole = new System.Numerics.BigInteger(number);
        if (!WordFits(whole, name))
        {
            throw Fail(CodeOverflow, shown + " не помещается в " + name);
        }
        return WordOf(name, whole);
    }

    private static Value WordFromDigits(string name, Value value)
    {
        string digits = value.Str;
        string body = digits.StartsWith('-') ? digits.Substring(1) : digits;
        bool decimalDigits = body.Length > 0;
        foreach (char symbol in body)
        {
            decimalDigits = decimalDigits && symbol >= '0' && symbol <= '9';
        }
        if (!decimalDigits)
        {
            throw Fail(
                FlangError.CodeBuiltinArgs,
                "«" + name + "»: строка " + Value.Describe(value) + " — не десятичное целое");
        }
        var whole = System.Numerics.BigInteger.Parse(digits, CultureInfo.InvariantCulture);
        if (!WordFits(whole, name))
        {
            throw Fail(CodeOverflow, digits + " не помещается в " + name);
        }
        return WordOf(name, whole);
    }

    private static Value WordConvert(string name, Value value)
    {
        if (name == Value.SignedName)
        {
            return SignedConvert(value);
        }
        switch (value.Tag)
        {
            case Value.TagNumber:
                return WordFromNumber(name, value.Num);
            case Value.TagString:
                return WordFromDigits(name, value);
            case Value.TagWord:
                if (!WordFits(Value.WordInt(value), name))
                {
                    throw Fail(CodeOverflow, Value.Describe(value) + " не помещается в " + name);
                }
                return WordOf(name, Value.WordInt(value));
            default:
                throw Fail(
                    FlangError.CodeBuiltinArgs,
                    "«" + name + "»: переводится число или слово, получено " + Value.TypeName(value));
        }
    }

    private static Value[] WordPair(Value left, Value right)
    {
        if (Value.IsSigned(left) || Value.IsSigned(right))
        {
            return [SignedSide(left), SignedSide(right)];
        }
        bool first = left.Tag == Value.TagWord;
        Value pattern = first ? left : right;
        Value other = first ? right : left;
        if (other.Tag == Value.TagNumber)
        {
            other = WordFromNumber(pattern.Str, other.Num);
        }
        else if (other.Tag != Value.TagWord)
        {
            throw Fail(FlangError.CodeType, pattern.Str + " и " + Value.TypeName(other) + " не смешиваются");
        }
        else if (other.Str != pattern.Str)
        {
            throw Fail(FlangError.CodeType, pattern.Str + " и " + other.Str + " не смешиваются");
        }
        return first ? [pattern, other] : [other, pattern];
    }

    private static Value WordChecked(string op, Value left, Value right, System.Numerics.BigInteger whole)
    {
        if (!WordFits(whole, left.Str))
        {
            throw Fail(
                CodeOverflow,
                Value.Describe(left) + " «" + op + "» " + Value.Describe(right) + " не помещается в " + left.Str);
        }
        return WordOf(left.Str, whole);
    }

    private static Value WordDivide(string op, Value left, Value right)
    {
        var a = Value.WordInt(left);
        var b = Value.WordInt(right);
        if (b.IsZero)
        {
            throw Fail(CodeOverflow, a.ToString(CultureInfo.InvariantCulture) + " «" + op + "» 0: деление на ноль");
        }
        return WordChecked(op, left, right, op == "mod" ? System.Numerics.BigInteger.Remainder(a, b) : a / b);
    }

    private static Value WordHalves(Value left, Value right)
    {
        var product = new System.Numerics.BigInteger(left.Bits) * new System.Numerics.BigInteger(right.Bits);
        int width = Value.WordWidth(left.Str);
        return Value.Record(
        [
            new Field("старшая", WordOf(left.Str, product >> width)),
            new Field("младшая", WordOf(left.Str, product)),
        ]);
    }

    private static Value WordArith(string op, Value left, Value right)
    {
        Value[] pair = WordPair(left, right);
        Value a = pair[0];
        Value b = pair[1];
        if (Value.IsSigned(a))
        {
            return SignedArith(op, a.Big, b.Big);
        }
        return op switch
        {
            "add" => WordChecked(op, a, b, Value.WordInt(a) + Value.WordInt(b)),
            "sub" => WordChecked(op, a, b, Value.WordInt(a) - Value.WordInt(b)),
            "mul" => WordChecked(op, a, b, Value.WordInt(a) * Value.WordInt(b)),
            "div" or "mod" => WordDivide(op, a, b),
            "addWrap" => Value.Word(a.Str, unchecked(a.Bits + b.Bits)),
            "subWrap" => Value.Word(a.Str, unchecked(a.Bits - b.Bits)),
            "mulWrap" => Value.Word(a.Str, unchecked(a.Bits * b.Bits)),
            "mulWide" => WordHalves(a, b),
            "bitAnd" => Value.Word(a.Str, a.Bits & b.Bits),
            "bitOr" => Value.Word(a.Str, a.Bits | b.Bits),
            "bitXor" => Value.Word(a.Str, a.Bits ^ b.Bits),
            _ => throw Fail(FlangError.CodeType, "над " + a.Str + " «" + op + "» не определено"),
        };
    }

    private static int WordShiftCount(string op, Value left, Value right)
    {
        if (Value.IsSigned(left))
        {
            throw SignedUndefined(op);
        }
        if (left.Tag != Value.TagWord)
        {
            throw Fail(
                FlangError.CodeBuiltinArgs,
                "«" + op + "»: сдвиг на " + Value.Describe(right) + " не меньше ширины " + Value.TypeName(left));
        }
        double count = -1.0;
        if (right.Tag == Value.TagNumber)
        {
            count = right.Num;
        }
        if (right.Tag == Value.TagWord)
        {
            var whole = Value.WordInt(right);
            count = System.Numerics.BigInteger.Abs(whole) <= WordCeiling ? (double)whole : 9007199254740991.0;
        }
        if (double.IsNaN(count) || double.IsInfinity(count) || count < 0 || count != Math.Floor(count))
        {
            throw Fail(
                FlangError.CodeBuiltinArgs,
                "«" + op + "»: величина сдвига — целое не меньше нуля, получено " + Value.Describe(right));
        }
        int width = Value.WordWidth(left.Str);
        if (op.StartsWith("shift", StringComparison.Ordinal) && count >= width)
        {
            throw Fail(
                FlangError.CodeBuiltinArgs,
                "«" + op + "»: сдвиг на " + Value.NumberText(count) + " не меньше ширины " + left.Str);
        }
        return (int)(count % width);
    }

    private static Value WordShift(string op, Value left, Value right)
    {
        int step = WordShiftCount(op, left, right);
        int width = Value.WordWidth(left.Str);
        ulong bits = left.Bits;
        if (op == "shiftLeft")
        {
            return Value.Word(left.Str, bits << step);
        }
        if (op == "shiftRight")
        {
            return WordOf(left.Str, Value.WordInt(left) >> step);
        }
        int turn = op == "rotateRight" ? (width - step) % width : step;
        if (turn == 0)
        {
            return left;
        }
        return Value.Word(left.Str, (bits << turn) | (bits >> (width - turn)));
    }

    private static Value WordToNumber(Value value)
    {
        var whole = Value.WordInt(value);
        if (System.Numerics.BigInteger.Abs(whole) > WordCeiling)
        {
            throw Fail(CodeOverflow, whole.ToString(CultureInfo.InvariantCulture) + " за потолком точных чисел 9007199254740991");
        }
        return Value.Number((double)whole);
    }

    public static Value AddWrap(Ctx ctx, Value left, Value right) => WordArith("addWrap", left, right);

    public static Value SubWrap(Ctx ctx, Value left, Value right) => WordArith("subWrap", left, right);

    public static Value MulWrap(Ctx ctx, Value left, Value right) => WordArith("mulWrap", left, right);

    public static Value MulWide(Ctx ctx, Value left, Value right) => WordArith("mulWide", left, right);

    public static Value BitAnd(Ctx ctx, Value left, Value right) => WordArith("bitAnd", left, right);

    public static Value BitOr(Ctx ctx, Value left, Value right) => WordArith("bitOr", left, right);

    public static Value BitXor(Ctx ctx, Value left, Value right) => WordArith("bitXor", left, right);

    public static Value ShiftLeft(Ctx ctx, Value left, Value right) => WordShift("shiftLeft", left, right);

    public static Value ShiftRight(Ctx ctx, Value left, Value right) => WordShift("shiftRight", left, right);

    public static Value RotateLeft(Ctx ctx, Value left, Value right) => WordShift("rotateLeft", left, right);

    public static Value RotateRight(Ctx ctx, Value left, Value right) => WordShift("rotateRight", left, right);

    public static Value BBitNot(Ctx ctx, Value value)
    {
        _ = ctx;
        if (value.Tag != Value.TagWord)
        {
            throw Fail(
                FlangError.CodeBuiltinArgs,
                "«bitNot»: аргумент должен быть словом, получено " + Value.TypeName(value));
        }
        if (Value.IsSigned(value))
        {
            throw SignedUndefined("bitNot");
        }
        return Value.Word(value.Str, ~value.Bits);
    }

    public static Value BU8(Ctx ctx, Value value) => WordConvert("u8", value);

    public static Value BU16(Ctx ctx, Value value) => WordConvert("u16", value);

    public static Value BU32(Ctx ctx, Value value) => WordConvert("u32", value);

    public static Value BU64(Ctx ctx, Value value) => WordConvert("u64", value);

    public static Value BI8(Ctx ctx, Value value) => WordConvert("i8", value);

    public static Value BI16(Ctx ctx, Value value) => WordConvert("i16", value);

    public static Value BI32(Ctx ctx, Value value) => WordConvert("i32", value);

    public static Value BI64(Ctx ctx, Value value) => WordConvert("i64", value);

    public static Value BSigned(Ctx ctx, Value value) => WordConvert(Value.SignedName, value);

    /* ───────────────────── точное целое со знаком ───────────────────── */
    // Слово без ширины: тот же вид значения (TagWord), что у u8 … i64, и те же
    // пути — WordPair, WordArith, WordConvert, — но значение держит
    // BigInteger и не переполняется. Деление и остаток идут ВНИЗ, как // и % в
    // Python: остаток берёт знак делителя. Тексты отказов — дословно
    // интерпретатора («Счёт целых со знаком», «Целое из числа», «Целое из текста»).

    private static Value SignedFromNumber(double number)
    {
        if (double.IsNaN(number) || double.IsInfinity(number) || number != Math.Floor(number))
        {
            throw Fail(CodeOverflow, Value.NumberText(number) + " не целое и в " + Value.SignedName + " не переводится");
        }
        return Value.Signed(new System.Numerics.BigInteger(number));
    }

    private static Value SignedFromDigits(Value value)
    {
        string digits = value.Str;
        string body = digits.StartsWith('-') ? digits.Substring(1) : digits;
        bool decimalDigits = body.Length > 0;
        foreach (char symbol in body)
        {
            decimalDigits = decimalDigits && symbol >= '0' && symbol <= '9';
        }
        if (!decimalDigits)
        {
            throw Fail(
                FlangError.CodeBuiltinArgs,
                "«" + Value.SignedName + "»: строка " + Value.Describe(value) + " — не десятичное целое");
        }
        return Value.Signed(System.Numerics.BigInteger.Parse(digits, NumberStyles.AllowLeadingSign, CultureInfo.InvariantCulture));
    }

    private static Value SignedConvert(Value value)
    {
        switch (value.Tag)
        {
            case Value.TagNumber:
                return SignedFromNumber(value.Num);
            case Value.TagString:
                return SignedFromDigits(value);
            case Value.TagWord:
                return Value.IsSigned(value) ? value : Value.Signed(Value.WordInt(value));
            default:
                throw Fail(
                    FlangError.CodeBuiltinArgs,
                    "«" + Value.SignedName + "»: переводится число или слово, получено " + Value.TypeName(value));
        }
    }

    /// <summary>Сторона двучлена с точным целым: целое как есть, число переводится.</summary>
    private static Value SignedSide(Value value)
    {
        if (Value.IsSigned(value))
        {
            return value;
        }
        if (value.Tag == Value.TagNumber)
        {
            return SignedFromNumber(value.Num);
        }
        throw Fail(FlangError.CodeType, Value.SignedName + " и " + Value.TypeName(value) + " не смешиваются");
    }

    private static FlangError SignedUndefined(string op) =>
        Fail(FlangError.CodeType, "над " + Value.SignedName + " «" + op + "» не определено");

    private static Value SignedArith(string op, System.Numerics.BigInteger a, System.Numerics.BigInteger b)
    {
        switch (op)
        {
            case "add":
                return Value.Signed(a + b);
            case "sub":
                return Value.Signed(a - b);
            case "mul":
                return Value.Signed(a * b);
            case "div":
            case "mod":
                if (b.IsZero)
                {
                    throw Fail(FlangError.CodeProperty, Value.SignedName + ": «" + op + "» на ноль не определено");
                }
                /* BigInteger.DivRem режет к нулю; поправка уводит частное вниз,
                   когда остаток ненулевой и знаком расходится с делителем. */
                var quotient = System.Numerics.BigInteger.DivRem(a, b, out System.Numerics.BigInteger remainder);
                if (!remainder.IsZero && remainder.Sign != b.Sign)
                {
                    quotient -= 1;
                    remainder += b;
                }
                return Value.Signed(op == "div" ? quotient : remainder);
            default:
                throw SignedUndefined(op);
        }
    }

    private static Value SignedCompare(string op, Value left, Value right)
    {
        Value[] pair = WordPair(left, right);
        int order = pair[0].Big.CompareTo(pair[1].Big);
        return Value.Flag(op == "eq" ? order == 0 : order != 0);
    }


    /// <summary>«длина»: строка в кодовых точках, список в элементах.</summary>
    public static Value BLength(Ctx ctx, Value value)
    {
        _ = ctx;
        if (value.Tag == Value.TagString)
        {
            return Value.Number(CodePointLength(value.Str));
        }
        if (value.Tag == Value.TagList)
        {
            return Value.Number(Value.Size(value));
        }
        throw Fail(
            FlangError.CodeBuiltinArgs,
            "«длина»: ожидается строка или список, получено " + Value.TypeName(value));
    }

    /// <summary>«символ … в …». Индексация с 1 и включительно (SPEC, раздел 5).</summary>
    public static Value BChar(Ctx ctx, Value index, Value source)
    {
        double position = ExpectInteger("символ", index, "индекс");
        string value = ExpectString("символ", source, "строка");
        int length = CodePointLength(value);
        double at = position - ctx.IndexBase;
        if (at < 0 || at >= length)
        {
            throw Fail(
                FlangError.CodeBuiltinArgs,
                "«символ»: индекс " + Value.NumberText(position) + " вне строки длиной "
                    + length.ToString(CultureInfo.InvariantCulture));
        }
        int begin = OffsetOf(value, (int)at);
        return Value.Text(value.Substring(begin, PointWidth(value, begin)));
    }

    /// <summary>«подстрока … с … по …»: оба конца включительно при базе 1.</summary>
    public static Value BSubstring(Ctx ctx, Value source, Value fromValue, Value toValue)
    {
        string value = ExpectString("подстрока", source, "строка");
        double start = ExpectInteger("подстрока", fromValue, "начало");
        double end = ExpectInteger("подстрока", toValue, "конец");
        int length = CodePointLength(value);
        double begin = start - ctx.IndexBase;
        if (begin < 0 || begin > length)
        {
            throw Fail(
                FlangError.CodeBuiltinArgs,
                "«подстрока»: начало " + Value.NumberText(start) + " вне строки длиной "
                    + length.ToString(CultureInfo.InvariantCulture));
        }
        if (end < begin || end > length)
        {
            throw Fail(
                FlangError.CodeBuiltinArgs,
                "«подстрока»: конец " + Value.NumberText(end) + " вне диапазона ["
                    + Value.NumberText(start) + ", "
                    + length.ToString(CultureInfo.InvariantCulture) + "]");
        }
        int from = OffsetOf(value, (int)begin);
        int to = OffsetOf(value, (int)end);
        return Value.Text(value[from..to]);
    }

    /// <summary>
    /// «соединить». Две формы: строка со строкой и список с разделителем.
    /// Различаются по типу первого аргумента, как в builtins.mjs.
    /// </summary>
    public static Value BJoin(Ctx ctx, Value left, Value right)
    {
        _ = ctx;
        if (left.Tag == Value.TagList)
        {
            string separator = ExpectString("соединить", right, "разделитель");
            var output = new StringBuilder();
            string tail = string.Empty;
            for (int index = 0; index < Value.Size(left); index++)
            {
                Value item = Value.At(left, index);
                if (item.Tag != Value.TagString)
                {
                    throw Fail(
                        FlangError.CodeBuiltinArgs,
                        "«соединить»: элемент "
                            + (index + 1).ToString(CultureInfo.InvariantCulture)
                            + " списка должен быть строкой, получено " + Value.TypeName(item));
                }
                if (index > 0)
                {
                    GlueCheck(tail, separator);
                    if (separator.Length != 0)
                    {
                        tail = separator;
                    }
                    output.Append(separator);
                }
                GlueCheck(tail, item.Str);
                if (item.Str.Length != 0)
                {
                    tail = item.Str;
                }
                output.Append(item.Str);
            }
            return Value.Text(output.ToString());
        }
        string first = ExpectString("соединить", left, "первая строка");
        string second = ExpectString("соединить", right, "вторая строка");
        GlueCheck(first, second);
        return Value.Text(first + second);
    }

    /// <summary>
    /// «разделить … по …».
    ///
    /// Поиск идёт по единицам UTF-16 и строго ordinal, пока у разделителя целые
    /// края: у такого совпадение в UTF-16 и совпадение по кодовым точкам — одно
    /// и то же. Разорванный половиной суррогатной пары край требует поиска,
    /// пропускающего вхождения, которые разрезали бы знак. Ordinal обязателен:
    /// культурное сравнение в .NET умеет считать пустой строкой то, что ею не
    /// является, и находить «совпадения» там, где их нет.
    /// </summary>
    /// <summary>
    /// «символы»: разложение строки в список односимвольных строк.
    ///
    /// Идём по кодовым точкам, а не по char: символ вне BMP занимает две
    /// единицы UTF-16, и посимвольный обход разорвал бы суррогатную пару.
    /// </summary>
    public static Value BCharacters(Ctx ctx, Value source)
    {
        _ = ctx;
        string value = ExpectString("символы", source, "строка");
        var points = new List<Value>();
        int index = 0;
        while (index < value.Length)
        {
            int width = PointWidth(value, index);
            points.Add(Value.Text(value.Substring(index, width)));
            index += width;
        }
        return Value.List([.. points]);
    }

    /// <summary>«код символа»: кодовая точка первого символа строки.</summary>
    /// <remarks>
    /// char.ConvertToUtf32 собирает суррогатную пару в одну точку; value[0]
    /// отдал бы половину пары, и цель разошлась бы со свидетелем на эмодзи.
    ///
    /// Зовётся он только на НАСТОЯЩЕЙ паре. На одинокой половине он бросает
    /// ArgumentException, и та уезжала наружу сырым английским текстом .NET под
    /// кодом «CLI», тогда как остальные цели отвечали числом половины. Первая
    /// единица одинокой половины и есть её кодовая точка — «длина» такой строки
    /// уже считает её за один знак, и «код символа» обязан считать так же.
    /// </remarks>
    public static Value BCharCode(Ctx ctx, Value source)
    {
        _ = ctx;
        string value = ExpectString("код символа", source, "строка");
        if (value.Length == 0)
        {
            throw Fail(FlangError.CodeBuiltinArgs, "«код символа»: строка пуста");
        }
        return Value.Number(PointWidth(value, 0) == 2 ? char.ConvertToUtf32(value, 0) : value[0]);
    }

    /// <summary>«символ по коду»: строка ровно из одного символа.</summary>
    /// <remarks>
    /// char.ConvertFromUtf32 — обратная к ConvertToUtf32, которой считает
    /// BCharCode: точка за основной плоскостью разворачивается в суррогатную
    /// пару внутри строки, а «длина» flang считает её одним символом. Суррогат
    /// отвергается явно, хотя строка C# его хранить умеет: в четырёх целях
    /// печати из восьми строка — UTF-8, и половины пары там нет.
    /// </remarks>
    public static Value BCharFromCode(Ctx ctx, Value code)
    {
        _ = ctx;
        double point = ExpectInteger("символ по коду", code, "код");
        if (point < 0 || point > 1114111)
        {
            throw Fail(
                FlangError.CodeBuiltinArgs,
                "«символ по коду»: код " + Value.NumberText(point) + " вне диапазона Unicode [0, 1114111]");
        }
        if (point >= 55296 && point <= 57343)
        {
            throw Fail(
                FlangError.CodeBuiltinArgs,
                "«символ по коду»: код " + Value.NumberText(point) + " — половина суррогатной пары, а не символ");
        }
        return Value.Text(char.ConvertFromUtf32((int)point));
    }

    /// <summary>«хеш256»: SHA-256 байтов строки шестнадцатеричной записью.</summary>
    /// <remarks>
    /// Берётся System.Security.Cryptography.SHA256 — он лежит в самом
    /// фреймворке, то есть своей зависимости не приносит; восьмая рукописная
    /// копия FIPS 180-4 была бы восьмым местом, где можно ошибиться
    /// поодиночке. Строка C# — UTF-16, поэтому байты берутся явной кодировкой
    /// UTF-8: ровно те же, что хеширует C, и оттого отпечаток совпадает с
    /// sha256sum и с прочими восемью целями знак в знак.
    /// </remarks>
    public static Value BHash256(Ctx ctx, Value text)
    {
        _ = ctx;
        string body = ExpectString("хеш256", text, "строка");
        byte[] svod = System.Security.Cryptography.SHA256.HashData(Encoding.UTF8.GetBytes(body));
        StringBuilder outText = new(64);
        foreach (byte one in svod)
        {
            outText.Append(one.ToString("x2", CultureInfo.InvariantCulture));
        }
        return Value.Text(outText.ToString());
    }

    public static Value BSplit(Ctx ctx, Value source, Value separator)
    {
        _ = ctx;
        string value = ExpectString("разделить", source, "строка");
        string mark = ExpectString("разделить", separator, "разделитель");
        if (mark.Length == 0)
        {
            throw Fail(FlangError.CodeBuiltinArgs, "«разделить»: разделитель не может быть пустым");
        }
        var parts = new List<Value>();
        bool torn = IsTorn(mark);
        int from = 0;
        for (; ; )
        {
            int found = torn
                ? FindAligned(value, mark, from)
                : value.IndexOf(mark, from, StringComparison.Ordinal);
            if (found < 0)
            {
                parts.Add(Value.Text(value[from..]));
                break;
            }
            parts.Add(Value.Text(value[from..found]));
            from = found + mark.Length;
        }
        return Value.List([.. parts]);
    }

    /// <summary>«содержит»: подстрока в строке либо значение в списке.</summary>
    public static Value BContains(Ctx ctx, Value left, Value right)
    {
        _ = ctx;
        if (left.Tag == Value.TagList)
        {
            for (int index = 0; index < Value.Size(left); index++)
            {
                if (Value.Equal(Value.At(left, index), right))
                {
                    return Value.True;
                }
            }
            return Value.False;
        }
        string value = ExpectString("содержит", left, "строка или список");
        string part = ExpectString("содержит", right, "искомая подстрока");
        if (!IsTorn(part))
        {
            return Value.Flag(value.Contains(part, StringComparison.Ordinal));
        }
        return Value.Flag(FindAligned(value, part, 0) >= 0);
    }

    /// <summary>«начинается с».</summary>
    public static Value BStartsWith(Ctx ctx, Value source, Value prefix)
    {
        _ = ctx;
        string value = ExpectString("начинается с", source, "строка");
        string start = ExpectString("начинается с", prefix, "префикс");
        if (!value.StartsWith(start, StringComparison.Ordinal))
        {
            return Value.False;
        }
        return Value.Flag(!IsTorn(start) || IsBoundary(value, start.Length));
    }

    /// <summary>
    /// Пробел по правилам ECMAScript String.prototype.trim.
    ///
    /// Ни string.Trim(), ни char.IsWhiteSpace в .NET не годятся: последний
    /// считает пробелом U+0085 (NEL) и U+001C…U+001F, которых в наборе
    /// ECMAScript нет, и не считает U+FEFF, который там есть. Разошлись бы ровно
    /// на тех входах, ради которых «к числу» и проверяется.
    /// </summary>
    private static bool IsJsSpace(char symbol)
    {
        /* Коды записаны числами, а не литералами: половина этих знаков невидима,
           и литерал в исходнике нельзя ни прочитать, ни отличить от соседнего. */
        return symbol switch
        {
            '\t'               // U+0009 табуляция
            or '\n'            // U+000A перевод строки
            or (char)0x000B    // вертикальная табуляция
            or '\f'            // U+000C перевод страницы
            or '\r'            // U+000D возврат каретки
            or ' '             // U+0020 пробел
            or (char)0x00A0    // неразрывный пробел
            or (char)0x1680
            or (char)0x2028    // разделитель строк
            or (char)0x2029    // разделитель абзацев
            or (char)0x202F
            or (char)0x205F
            or (char)0x3000
            or (char)0xFEFF    // метка порядка байтов: в наборе ECMAScript есть
                => true,
            _ => symbol >= (char)0x2000 && symbol <= (char)0x200A,
        };
    }

    private static string TrimJs(string value)
    {
        int from = 0;
        int to = value.Length;
        while (from < to && IsJsSpace(value[from]))
        {
            from += 1;
        }
        while (to > from && IsJsSpace(value[to - 1]))
        {
            to -= 1;
        }
        return value[from..to];
    }

    /// <summary>
    /// Строгий разбор «к числу»: без Infinity, NaN, шестнадцатеричных и пустой
    /// строки, иначе форма молча превращает мусор в значение.
    ///
    /// Цифры перечислены явно диапазоном ASCII: char.IsDigit в .NET — это любая
    /// десятичная цифра Unicode (в том числе арабо-индийская), а регулярное
    /// выражение builtins.mjs стоит под флагом «u», где \d — только ASCII.
    /// </summary>
    private static bool LooksLikeNumber(string value)
    {
        int index = 0;
        int size = value.Length;
        if (index < size && (value[index] == '+' || value[index] == '-'))
        {
            index += 1;
        }
        int before = 0;
        while (index < size && value[index] >= '0' && value[index] <= '9')
        {
            index += 1;
            before += 1;
        }
        int after = 0;
        if (index < size && value[index] == '.')
        {
            index += 1;
            while (index < size && value[index] >= '0' && value[index] <= '9')
            {
                index += 1;
                after += 1;
            }
            /* «1.» и «.» недопустимы: после точки обязана быть хотя бы одна
               цифра, а «.5» допустимо именно потому, что цифры есть после
               точки. */
            if (after == 0)
            {
                return false;
            }
        }
        if (before == 0 && after == 0)
        {
            return false;
        }
        if (index < size && (value[index] == 'e' || value[index] == 'E'))
        {
            index += 1;
            if (index < size && (value[index] == '+' || value[index] == '-'))
            {
                index += 1;
            }
            int digits = 0;
            while (index < size && value[index] >= '0' && value[index] <= '9')
            {
                index += 1;
                digits += 1;
            }
            if (digits == 0)
            {
                return false;
            }
        }
        return index == size;
    }

    /// <summary>«к числу».</summary>
    public static Value BToNumber(Ctx ctx, Value source)
    {
        _ = ctx;
        if (source.Tag == Value.TagWord)
        {
            return WordToNumber(source);
        }
        string value = ExpectString("к числу", source, "строка");
        string trimmed = TrimJs(value);
        if (!LooksLikeNumber(trimmed))
        {
            throw Fail(
                FlangError.CodeBuiltinArgs,
                "«к числу»: строка " + Value.QuoteJson(value) + " не является числом");
        }
        /* Переполнение (1e999) даёт ±Infinity и ловится следующей проверкой:
           текст разобран, но конечным числом не является. Инвариантная культура
           обязательна — иначе разделителем дробной части оказалась бы запятая. */
        if (!double.TryParse(trimmed, NumberStyles.Float, CultureInfo.InvariantCulture, out double result))
        {
            /* .NET до 3.0 бросал OverflowException вместо ±Infinity; TryParse
               возвращает false. Для нас это «не конечное число». */
            throw Fail(
                FlangError.CodeBuiltinArgs,
                "«к числу»: строка " + Value.QuoteJson(value) + " не является конечным числом");
        }
        if (double.IsNaN(result) || double.IsInfinity(result))
        {
            throw Fail(
                FlangError.CodeBuiltinArgs,
                "«к числу»: строка " + Value.QuoteJson(value) + " не является конечным числом");
        }
        return Value.Number(result);
    }

    /// <summary>
    /// «к числу или беда»: отказ, ставший значением.
    ///
    /// Обоснование формы — в builtins.mjs, раздел «отказ, ставший значением».
    /// Разбор не повторяется, а переиспользуется: тексты обязаны совпасть с
    /// интерпретатором, и единственный способ гарантировать это — один разбор
    /// на обе формы. Отказать эта форма не может вовсе.
    /// </summary>
    public static Value BToNumberOrFailure(Ctx ctx, Value source)
    {
        try
        {
            return Value.Variant("Разобрано", [new Field("значение", BToNumber(ctx, source))]);
        }
        catch (FlangError failure)
        {
            return Value.Variant(
                "Не разобрано",
                [
                    new Field("код", Value.Text(failure.Code)),
                    new Field("сообщение", Value.Text(failure.Text)),
                ]);
        }
    }

    /// <summary>
    /// «к строке». Признак печатается по-русски («да»/«нет»), «ничто» — словом
    /// «ничто»: поверхность языка русская, и кодогенераторы обязаны это
    /// повторять, а не печатать true/false (SPEC, раздел 5).
    /// </summary>
    public static Value BToString(Ctx ctx, Value value)
    {
        _ = ctx;
        return value.Tag switch
        {
            Value.TagString => value,
            Value.TagNumber => Value.Text(Value.NumberText(value.Num)),
            Value.TagFlag => Value.Text(value.Bit ? "да" : "нет"),
            Value.TagNothing => Value.Text("ничто"),
            Value.TagWord => Value.Text(Value.Describe(value)),
            _ => throw Fail(
                FlangError.CodeBuiltinArgs,
                "«к строке»: ожидается скаляр, получено " + Value.TypeName(value)),
        };
    }

    /// <summary>«пусто».</summary>
    public static Value BEmpty(Ctx ctx, Value value)
    {
        _ = ctx;
        if (value.Tag == Value.TagList)
        {
            return Value.Flag(Value.Size(value) == 0);
        }
        if (value.Tag == Value.TagString)
        {
            return Value.Flag(value.Str.Length == 0);
        }
        throw Fail(
            FlangError.CodeBuiltinArgs,
            "«пусто»: ожидается строка или список, получено " + Value.TypeName(value));
    }

    /// <summary>«голова».</summary>
    public static Value BHead(Ctx ctx, Value value)
    {
        _ = ctx;
        Value list = ExpectList("голова", value, "аргумент");
        if (Value.Size(list) == 0)
        {
            throw Fail(FlangError.CodeBuiltinArgs, "«голова»: список пуст");
        }
        return Value.At(list, 0);
    }

    /// <summary>
    /// «хвост». Копирует, как и в JS: список flang — массив, а массив нельзя
    /// разделить с суффиксом без копирования. Значит рекурсия «голова и хвост»
    /// по длинному списку квадратична, ровно как у интерпретатора.
    /// </summary>
    public static Value BTail(Ctx ctx, Value value)
    {
        _ = ctx;
        Value list = ExpectList("хвост", value, "аргумент");
        if (Value.Size(list) == 0)
        {
            throw Fail(FlangError.CodeBuiltinArgs, "«хвост»: список пуст");
        }
        var next = new Value[Value.Size(list) - 1];
        Array.Copy(list.Items, 1, next, 0, next.Length);
        return Value.List(next);
    }

    /* ── Доказанный путь четырёх форм: то же без сторожа частичности ────────
     *
     * Частичная форма отказывает не всегда, а на пустом. Там, где непустота
     * ДОКАЗАНА проверкой типов (flang/src/types.mjs, «длинаНиз»), узел
     * приезжает с отметкой «доказана», и печать зовёт эти методы. Сверка типа
     * остаётся: ExpectList ловит не пустоту, а другой вид значения. */

    /// <summary>«разделить … по …» с доказанно непустым разделителем.</summary>
    public static Value BSplitProven(Ctx ctx, Value source, Value separator)
    {
        _ = ctx;
        string value = ExpectString("разделить", source, "строка");
        string mark = ExpectString("разделить", separator, "разделитель");
        var parts = new List<Value>();
        bool torn = IsTorn(mark);
        int from = 0;
        for (; ; )
        {
            int found = torn
                ? FindAligned(value, mark, from)
                : value.IndexOf(mark, from, StringComparison.Ordinal);
            if (found < 0)
            {
                parts.Add(Value.Text(value[from..]));
                break;
            }
            parts.Add(Value.Text(value[from..found]));
            from = found + mark.Length;
        }
        return Value.List([.. parts]);
    }

    /// <summary>«код символа» доказанно непустой строки.</summary>
    /// <remarks>Пара собирается ConvertToUtf32, одинокая половина отдаётся сама
    /// собой — ровно как в BCharCode: доказанная непустота снимает проверку на
    /// пустоту, а не меру, которой считается первая кодовая точка.</remarks>
    public static Value BCharCodeProven(Ctx ctx, Value source)
    {
        _ = ctx;
        string value = ExpectString("код символа", source, "строка");
        return Value.Number(PointWidth(value, 0) == 2 ? char.ConvertToUtf32(value, 0) : value[0]);
    }

    /// <summary>«голова» доказанно непустого списка.</summary>
    public static Value BHeadProven(Ctx ctx, Value value)
    {
        _ = ctx;
        Value list = ExpectList("голова", value, "аргумент");
        // Ветвь пустого списка недостижима — непустота доказана при печати; читается
        // нулевой элемент тем же способом, что в BHead, чтобы у двух дорог не
        // разошлось представление списка.
        return Value.Size(list) == 0 ? Value.Nothing() : Value.At(list, 0);
    }

    /// <summary>«хвост» доказанно непустого списка.</summary>
    public static Value BTailProven(Ctx ctx, Value value)
    {
        _ = ctx;
        Value list = ExpectList("хвост", value, "аргумент");
        int n = Value.Size(list);
        var next = new Value[n == 0 ? 0 : n - 1];
        if (n > 0)
        {
            Array.Copy(list.Items, 1, next, 0, next.Length);
        }
        return Value.List(next);
    }

    /// <summary>
    /// «элемент N в СПИСОК». Список flang здесь — массив, поэтому N-й элемент
    /// стоит того же, что первый: обхода нет. Границы и текст отказа повторяют
    /// вычислитель дословно — их сверяет дифференциальная проверка.
    /// </summary>
    public static Value BElement(Ctx ctx, Value index, Value value)
    {
        double position = ExpectInteger("элемент", index, "индекс");
        Value list = ExpectList("элемент", value, "список");
        int length = Value.Size(list);
        double at = position - ctx.IndexBase;
        if (at < 0 || at >= length)
        {
            throw Fail(
                FlangError.CodeBuiltinArgs,
                "«элемент»: индекс " + Value.NumberText(position) + " вне списка длиной "
                    + length.ToString(CultureInfo.InvariantCulture));
        }
        return Value.At(list, (int)at);
    }

    /// <summary>
    /// «добавить … к …»: дописывает в конец, исходный список не меняется.
    ///
    /// За постоянное время, когда ячейка за концом ещё ничья, и копией во всех
    /// остальных случаях. Разбор приёма и доказательство неизменяемости лежат
    /// при классе Value.Grow; тот же приём и по той же причине стоит в
    /// рантаймах C (fl_b_dobavit), Rust (Items::grown), Go (BAppend) и Java.
    ///
    /// Прежняя безусловная копия была ВЕРНА, но стоила O(длины) за вызов, а
    /// значит накопление списка n вызовами — O(n²). Шаг напечатанного кода —
    /// вход в функцию, и если один шаг стоит O(длины), предел шагов не
    /// ограничивает работу ничем: точка «Строить скобки» от 42 и 0 и 0 и "" и []
    /// при объявленных 5 000 000 шагов упиралась в предел 273 с вместо секунды.
    ///
    /// Просто дописать в общий массив нельзя: два «добавить» от одного значения
    /// заняли бы одну ячейку и испортили бы друг друга. Разрешение спрашивается
    /// у Grow, а не у длины массива.
    /// </summary>
    public static Value BAppend(Ctx ctx, Value item, Value value)
    {
        Value list = ExpectList("добавить", value, "второй аргумент");
        int end = Value.Size(list);
        Value.Grow? spare = list.Spare;
        if (spare is not null && spare.Owner == ctx && end == spare.Filled && end < list.Items.Length)
        {
            list.Items[end] = item;
            spare.Filled = end + 1;
            return Value.Grown(list.Items, end + 1, spare);
        }
        /* Копия — с запасом, чтобы следующие «добавить» шли уже на месте. Запас
           равен длине, то есть массив удваивается: за n «добавить»
           перевыделений log₂n, а не n. У самого края int запаса брать не из
           чего — там продление идёт впритык, и следующее «добавить» снова
           копирует. */
        int capacity = end < (int.MaxValue - 8) / 2 ? 2 * (end + 1) : end + 1;
        var cells = new Value[capacity];
        Array.Copy(list.Items, cells, end);
        cells[end] = item;
        return Value.Grown(cells, end + 1, new Value.Grow(end + 1) { Owner = ctx });
    }

    /// <summary>
    /// «приписать … к …»: тот же список с элементом впереди.
    ///
    /// Копирует по той же причине, что <c>BAppend</c>, и постоянного времени
    /// здесь быть не может: список — массив <c>Value[]</c>, ячейки ПЕРЕД началом
    /// у него нет, а запасом ёмкости в общем массиве пришлось бы кому-то владеть,
    /// тогда как значение flang по договору неизменяемо и разделяемо.
    ///
    /// Копия при этом ОДНА на вызов, а не одна на элемент, как у свёртки, которой
    /// приписывание в начало писали до появления формы. Цена по всем восьми
    /// целям — в SPEC, раздел «Стоимость встроенных форм».
    /// </summary>
    public static Value BPrepend(Ctx ctx, Value item, Value value)
    {
        Value list = ExpectList("приписать", value, "второй аргумент");
        int size = Value.Size(list);
        var next = new Value[size + 1];
        next[0] = item;
        Array.Copy(list.Items, 0, next, 1, size);
        return Value.Grown(next, size + 1, new Value.Grow(size + 1) { Owner = ctx });
    }

    /// <summary>«остаток от».</summary>
    public static Value BRemainder(Ctx ctx, Value left, Value right)
    {
        _ = ctx;
        double a = ExpectNumber("остаток от", left, "делимое");
        double b = ExpectNumber("остаток от", right, "делитель");
        return Value.Number(UnsignedZero(a % b));
    }

    /// <summary>Нулевой итог произведения, частного и остатка — +0, а не -0, как у вычислителя flang.</summary>
    internal static double UnsignedZero(double x)
    {
        return x == 0.0 ? 0.0 : x;
    }

    /// <summary>«процентов от»: (процент / 100) * значение, порядок ядра.</summary>
    public static Value BPercentOf(Ctx ctx, Value left, Value right)
    {
        _ = ctx;
        double a = ExpectNumber("процентов от", left, "процент");
        double b = ExpectNumber("процентов от", right, "значение");
        return Value.Number(UnsignedZero((a / 100) * b));
    }

    // ───────────────────────────── граница входа ─────────────────────────────
    //
    // Объявленные типы параметров — ДАННЫМИ. Прогонщик сверяет по ним значения,
    // пришедшие снаружи, ДО вызова функции.
    //
    // Зачем это здесь, а не в самих функциях. Доказательство завершения
    // `тотальной` стоит НА ТИПЕ: у `неотрицательное` есть дно 0 и потолок 2^53−1, ниже
    // которого `н минус 1` точно меньше `н`, и сторож убывания в такую функцию
    // не печатается вовсе. Значение вне типа выносит вместе с типом и
    // доказательство: `1e300 минус 1` равно `1e300`, цепочка вечна, а ловить её
    // нечем. Дверь одна и стоит она ДО вычисления.
    //
    // Таблицу печатает бэкенд вместе с программой (`Entry`), а строит её
    // `flang/src/types.mjs` (`таблицаВхода`) — тем же пониманием слов «значение
    // подходит типу», каким сверяется `flang run --args`.

    /// <summary>Не сверяется: значение-функция, параметр полиморфизма, применение типа.</summary>
    public const int TypeUnknown = 0;
    /// <summary>Число, включая уточнения `неотрицательное` и `целое`.</summary>
    public const int TypeNumber = 1;
    /// <summary>Строка.</summary>
    public const int TypeText = 2;
    /// <summary>Признак.</summary>
    public const int TypeFlag = 3;
    /// <summary>«ничто».</summary>
    public const int TypeNull = 4;
    /// <summary>Список.</summary>
    public const int TypeList = 5;
    /// <summary>Запись.</summary>
    public const int TypeRecord = 6;
    /// <summary>Сумма типов.</summary>
    public const int TypeSum = 7;
    public const int TypeExact = 8;
    public const int TypeFraction = 9;
    public const int TypeWord = 10;

    /// <summary>Поле записи или варианта: имя и место его типа в таблице типов.</summary>
    /// <remarks>Собирает описание поля.</remarks>
    public readonly struct TypeField(string name, int type)
    {
        /// <summary>Имя поля в исходной программе flang.</summary>
        public readonly string Name = name;

        /// <summary>Индекс типа поля в таблице типов.</summary>
        public readonly int Type = type;
    }

    /// <summary>Вариант суммы: имя дискриминанта и отрезок его полей.</summary>
    /// <remarks>Собирает описание варианта.</remarks>
    public readonly struct TypeVariant(string name, int fieldFrom, int fieldCount)
    {
        /// <summary>Имя варианта.</summary>
        public readonly string Name = name;

        /// <summary>Начало отрезка полей в общем массиве.</summary>
        public readonly int FieldFrom = fieldFrom;

        /// <summary>Длина отрезка полей.</summary>
        public readonly int FieldCount = fieldCount;
    }

    /// <summary>
    /// Объявленный тип. Поля и варианты лежат сплошными отрезками общих
    /// массивов, а тип называет своё начало и длину.
    /// </summary>
    /// <remarks>Собирает описание типа.</remarks>
    public readonly struct TypeSpec(
        int kind,
        string name,
        string owner,
        bool optional,
        bool integral,
        bool bounded,
        double low,
        double high,
        int of,
        int fieldFrom,
        int fieldCount,
        int variantFrom,
        int variantCount)
    {
        /// <summary>Вид типа.</summary>
        public readonly int Kind = kind;

        /// <summary>Печатное имя типа: «неотрицательное», «список числа».</summary>
        public readonly string Name = name;

        /// <summary>Имя записи или суммы без кавычек — для текстов о полях.</summary>
        public readonly string Owner = owner;

        /// <summary>«… или ничто»: отсутствие значения законно.</summary>
        public readonly bool Optional = optional;

        /// <summary>Целое ли.</summary>
        public readonly bool Integral = integral;

        /// <summary>Есть ли конечный отрезок (у `число` его нет).</summary>
        public readonly bool Bounded = bounded;

        /// <summary>Нижняя граница отрезка.</summary>
        public readonly double Low = low;

        /// <summary>Верхняя граница отрезка.</summary>
        public readonly double High = high;

        /// <summary>Тип элемента списка.</summary>
        public readonly int Of = of;

        /// <summary>Начало отрезка полей записи.</summary>
        public readonly int FieldFrom = fieldFrom;

        /// <summary>Длина отрезка полей записи.</summary>
        public readonly int FieldCount = fieldCount;

        /// <summary>Начало отрезка вариантов.</summary>
        public readonly int VariantFrom = variantFrom;

        /// <summary>Длина отрезка вариантов.</summary>
        public readonly int VariantCount = variantCount;
    }

    /// <summary>Параметр функции: чей он, как называется и какого он типа.</summary>
    /// <remarks>Собирает описание параметра.</remarks>
    public readonly struct EntryParam(string function, string name, int type)
    {
        /// <summary>Имя функции flang.</summary>
        public readonly string Function = function;

        /// <summary>Имя параметра.</summary>
        public readonly string Name = name;

        /// <summary>Индекс типа в таблице типов.</summary>
        public readonly int Type = type;
    }

    /// <summary>Граница входа программы целиком.</summary>
    /// <remarks>Собирает границу входа.</remarks>
    public sealed class EntryTable(
        TypeSpec[] types,
        TypeField[] fields,
        TypeVariant[] variants,
        EntryParam[] parameters)
    {
        /// <summary>Объявленные типы.</summary>
        public readonly TypeSpec[] Types = types;

        /// <summary>Поля записей и вариантов, сплошным массивом.</summary>
        public readonly TypeField[] Fields = fields;

        /// <summary>Варианты сумм, сплошным массивом.</summary>
        public readonly TypeVariant[] Variants = variants;

        /// <summary>Параметры функций в объявленном порядке.</summary>
        public readonly EntryParam[] Params = parameters;
    }

    private static void CheckNumberType(TypeSpec spec, Value value, string label)
    {
        if (value.Tag != Value.TagNumber || double.IsNaN(value.Num) || double.IsInfinity(value.Num))
        {
            throw Fail(FlangError.CodeType, label + " не соответствует типу " + spec.Name);
        }
        // Целость проверяется ДО отрезка и на ней же кончается: у свидетеля тот же
        // порядок, и второй отказ на одном значении был бы вторым текстом про
        // одну беду.
        if (spec.Integral && System.Math.Floor(value.Num) != value.Num)
        {
            throw Fail(
                FlangError.CodeType,
                label + ": " + Value.NumberText(value.Num) + " не целое, а тип " + spec.Name + " — целый");
        }
        if (spec.Bounded && (value.Num < spec.Low || value.Num > spec.High))
        {
            throw Fail(
                FlangError.CodeType, label + ": " + Value.NumberText(value.Num) + " вне " + spec.Name);
        }
    }

    private static string? ExactDefect(Value[] digits)
    {
        if (digits.Length > 0)
        {
            Value top = digits[digits.Length - 1];
            if (top.Tag == Value.TagNumber && top.Num == 0 && !double.IsNegative(top.Num))
            {
                return "старший разряд нулевой, а канон требует снять старшие нули";
            }
        }
        foreach (Value item in digits)
        {
            double digit = item.Num;
            string text = Value.NumberText(digit);
            if (item.Tag != Value.TagNumber || !double.IsFinite(digit))
            {
                return "разряд не написан числом: посчитанное в точное целое без названного перевода не втекает";
            }
            if (digit < 0)
            {
                return "разряд " + text + " отрицателен, а точное целое ниже нуля значений не имеет";
            }
            if (System.Math.Floor(digit) != digit)
            {
                return "разряд " + text + " не целый, а разряды точного целого целы";
            }
            if (double.IsNegative(digit))
            {
                return "разряд минус ноль — не ноль канона: нулевой разряд пишется без знака";
            }
            if (digit >= 4194304)
            {
                return "разряд " + text + " не меньше основания 4194304";
            }
        }
        return null;
    }

    private static double ExactSmall(Value[] digits)
    {
        double total = 0;
        for (int at = digits.Length - 1; at >= 0; at--)
        {
            total = digits[at].Num + 4194304.0 * total;
        }
        return total;
    }

    private static string? FractionDefect(Value[] halves)
    {
        if (halves.Length != 2)
        {
            return "точное дробное записывается парой: числитель над знаменателем";
        }
        if (halves[0].Tag != Value.TagList || halves[1].Tag != Value.TagList)
        {
            return "обе половины точного дробного — списки разрядов: числитель и знаменатель";
        }
        Value[] top = Value.Elements(halves[0]);
        Value[] bottom = Value.Elements(halves[1]);
        string? defect = ExactDefect(top);
        if (defect != null)
        {
            return "числитель: " + defect;
        }
        defect = ExactDefect(bottom);
        if (defect != null)
        {
            return "знаменатель: " + defect;
        }
        if (bottom.Length == 0)
        {
            return "знаменатель пуст: ноль внизу не определён";
        }
        if (top.Length == 0)
        {
            return bottom.Length == 1 && bottom[0].Num == 1 ? null : "нулевая дробь записывается пустыми разрядами над [1]";
        }
        if (top.Length > 2 || bottom.Length > 2)
        {
            return "дробь длиннее двух разрядов в записи не сверяется на сокращённость — получите её вычислением";
        }
        double left = ExactSmall(top);
        double right = ExactSmall(bottom);
        int steps = 128;
        for (; steps > 0 && right != 0; steps--)
        {
            double rest = left % right;
            left = right;
            right = rest;
        }
        if (steps == 0)
        {
            return "сокращённость не установлена за 128 шагов Евклида";
        }
        return left == 1 ? null : "дробь не сокращена: числитель и знаменатель делятся на " + Value.NumberText(left);
    }

    private static void CheckCountedType(TypeSpec spec, Value value, string label)
    {
        if (value.Tag != Value.TagList)
        {
            throw Fail(FlangError.CodeType, label + " не соответствует типу " + spec.Name);
        }
        bool fraction = spec.Kind == TypeFraction;
        string? defect = fraction ? FractionDefect(Value.Elements(value)) : ExactDefect(Value.Elements(value));
        if (defect != null)
        {
            throw Fail(FlangError.CodeType, (fraction ? "точное дробное" : "точное целое") + " записано не в каноне: " + defect);
        }
    }

    private static Value CheckWordType(TypeSpec spec, Value value, bool take, string label)
    {
        if (value.Tag == Value.TagWord && value.Str == spec.Name)
        {
            return value;
        }
        if (take && value.Tag != Value.TagWord)
        {
            try
            {
                return WordConvert(spec.Name, value);
            }
            catch (FlangError)
            {
            }
        }
        throw Fail(FlangError.CodeType, label + " не соответствует типу " + spec.Name);
    }

    private static Field[] CheckFields(
        EntryTable table, int from, int count, Field[] given, bool take, string label, string owner, bool ofVariant)
    {
        Field[] taken = (Field[])given.Clone();
        for (int index = 0; index < count; index++)
        {
            TypeField declared = table.Fields[from + index];
            int found = -1;
            for (int at = 0; at < taken.Length; at++)
            {
                if (taken[at].Name == declared.Name)
                {
                    found = at;
                    break;
                }
            }
            if (found < 0)
            {
                // Необязательное поле можно не задавать: отсутствие — это «ничто».
                if (table.Types[declared.Type].Optional)
                {
                    continue;
                }
                if (ofVariant)
                {
                    throw Fail(
                        FlangError.CodeType,
                        label + ": вариант «" + owner + "» требует поле «" + declared.Name + "»");
                }
                throw Fail(
                    FlangError.CodeType,
                    label + ": не задано поле «" + declared.Name + "» записи «" + owner + "»");
            }
            Value checkedValue = CheckTyped(table, declared.Type, taken[found].Value, take, label + "." + declared.Name);
            taken[found] = new Field(taken[found].Name, checkedValue);
        }
        return taken;
    }

    private static Value CheckTyped(EntryTable table, int index, Value value, bool take, string label)
    {
        if (index < 0 || index >= table.Types.Length)
        {
            return value;
        }
        TypeSpec spec = table.Types[index];
        if (spec.Optional && value.Tag == Value.TagNothing)
        {
            return value;
        }
        string mismatch = label + " не соответствует типу " + spec.Name;
        switch (spec.Kind)
        {
            case TypeNumber:
                CheckNumberType(spec, value, label);
                return value;
            case TypeExact:
            case TypeFraction:
                CheckCountedType(spec, value, label);
                return value;
            case TypeWord:
                return CheckWordType(spec, value, take, label);
            case TypeText:
                if (value.Tag != Value.TagString)
                {
                    throw Fail(FlangError.CodeType, mismatch);
                }
                return value;
            case TypeFlag:
                if (value.Tag != Value.TagFlag)
                {
                    throw Fail(FlangError.CodeType, mismatch);
                }
                return value;
            case TypeNull:
                if (value.Tag != Value.TagNothing)
                {
                    throw Fail(FlangError.CodeType, mismatch);
                }
                return value;
            case TypeList:
                if (value.Tag != Value.TagList)
                {
                    throw Fail(FlangError.CodeType, mismatch);
                }
                Value[] items = (Value[])Value.Elements(value).Clone();
                for (int at = 0; at < items.Length; at++)
                {
                    items[at] = CheckTyped(table, spec.Of, items[at], take, label + "[" + at + "]");
                }
                return take ? Value.List(items) : value;
            case TypeRecord:
                if (value.Tag != Value.TagRecord)
                {
                    throw Fail(FlangError.CodeType, mismatch);
                }
                Field[] taken = CheckFields(table, spec.FieldFrom, spec.FieldCount, value.Fields, take, label, spec.Owner, false);
                foreach (Field field in value.Fields)
                {
                    bool declared = false;
                    for (int at = 0; at < spec.FieldCount; at++)
                    {
                        if (table.Fields[spec.FieldFrom + at].Name == field.Name)
                        {
                            declared = true;
                            break;
                        }
                    }
                    if (!declared)
                    {
                        throw Fail(
                            FlangError.CodeType,
                            label + ": запись «" + spec.Owner + "» не имеет поля «" + field.Name + "»");
                    }
                }
                return take ? Value.Record(taken) : value;
            case TypeSum:
                if (value.Tag != Value.TagVariant && value.Tag != Value.TagRecord)
                {
                    throw Fail(FlangError.CodeType, mismatch);
                }
                int variant = -1;
                if (value.Tag == Value.TagVariant)
                {
                    for (int at = 0; at < spec.VariantCount; at++)
                    {
                        if (table.Variants[spec.VariantFrom + at].Name == value.Str)
                        {
                            variant = spec.VariantFrom + at;
                            break;
                        }
                    }
                }
                if (variant < 0)
                {
                    throw Fail(
                        FlangError.CodeType, label + ": ожидался вариант типа «" + spec.Owner + "»");
                }
                CheckFields(
                    table,
                    table.Variants[variant].FieldFrom,
                    table.Variants[variant].FieldCount,
                    value.Fields,
                    false,
                    label,
                    table.Variants[variant].Name,
                    true);
                return value;
            default:
                return value;
        }
    }

    public static void CheckEntry(EntryTable table, string name, Value[] args)
    {
        int declared = 0;
        foreach (EntryParam param in table.Params)
        {
            if (param.Function == name)
            {
                declared++;
            }
        }
        if (declared == 0 || declared != args.Length)
        {
            return;
        }
        int at = 0;
        foreach (EntryParam param in table.Params)
        {
            if (param.Function != name)
            {
                continue;
            }
            args[at] = CheckTyped(
                table, param.Type, args[at], true, "вызов функции «" + name + "»: аргумент «" + param.Name + "»");
            at++;
        }
    }
}
