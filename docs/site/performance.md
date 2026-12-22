# Performance

How long does it take to call a function that always returns one? Sending a JSON request to a newly started C executable took **1.42 ms**. Calling the same function in a loop inside a running process took about **11 ns** per call. The first measurement mostly reflects startup and data transfer.

## What was measured

The tests used flang 0.9.8 on a shared Linux x86-64 machine with an AMD EPYC 7742 and GCC 15.2 with `-O2 -flto`. The first three runs of each timing series were discarded. At least 95% of the measurements were at or below the p95 value.

| Operation | Runs | Median | p95 |
| --- | ---: | ---: | ---: |
| Start the executable, send JSON and read the reply | 101 | 1.422 ms | 1.714 ms |
| Read and execute the source with `flang run` | 31 | 19.64 ms | 21.16 ms |
| Check the source and independently replay the proof | 21 | 32.63 ms | 33.46 ms |
| Call the function in a [C library](embedding.html) from a loop | 21 × 1 million | 11.07 ns | 11.18 ns |

The last row uses the duration of each loop divided by one million. The loop included checking the return code and summing the results. The process and library were already loaded.

Generating C took 0.04 s. Building the program with `make -j2` took another 1.25 s. Each step was measured once. These numbers exclude the time to build the [compiler itself](architecture.html).

## Memory

Resident set size (RSS) includes the memory pages resident for a process, including shared libraries. The executable had a median observed peak of **2,560 KiB**. Each of 31 separate runs waited 10 ms before sending JSON, read `/proc/PID/smaps_rollup` and repeated the read until the process exited. A brief peak between samples could go undetected.

For `flang run` and source checking, GNU time reported median peak RSS values of 18.6 and 22.7 MiB respectively over 11 separate runs each. The command for the source check appears below.

## Reproduce the measurements

Start with an empty directory. You need [flang with the independent checker](install.html), a C compiler, `make` and Python 3. Save this source as `one.flang`. Keep the name `Один` as written in the program and the JSON request.

```flang title="one.flang"
модуль «Пример»

тотальная функция «Один»
  возвращает число
  обеспечивает «ответ» результат равен 1
  пример «вызов»
    ожидается 1
  1
```

```bash
flang check one.flang --proof --strict --independent
flang run one.flang --function Один --args '{}'
flang emit one.flang --target c --out out
make -C out -j2
printf '%s\n' '{"fn":"Один","args":[]}' | out/flang_cli
```

The last command should return `{"ok":true,"value":{"n":"1"}}`. Save the following file next to `one.flang` and run `python3 measure.py`. It checks every response and prints the median time for the executable.

```python title="measure.py"
import json
import statistics
import subprocess
import time

request = '{"fn":"Один","args":[]}\n'.encode()
times = []
for _ in range(104):
    start = time.perf_counter_ns()
    run = subprocess.run(
        ["out/flang_cli"], input=request, capture_output=True, check=True
    )
    times.append((time.perf_counter_ns() - start) / 1_000_000)
    if json.loads(run.stdout) != {"ok": True, "value": {"n": "1"}}:
        raise ValueError(run.stdout)
print(f"{statistics.median(times[3:]):.4f} ms")
```

```bash title="Peak RSS for a source check on Linux"
/usr/bin/time -f 'RSS %M KiB' flang check one.flang --proof --strict --independent
```

## Compare versions

Using the [same procedure](https://github.com/digitable-lol/flang/blob/4dc93ca88a76ade227efc9db8bedc4e5d7f04994/docs/benchmarks/README.md#L12-L49), the median startup and request time was 1.413 ms on 0.9.7 and 1.422 ms on 0.9.8. Repeating the series on 0.9.8 gave 1.491 ms. Variation between runs of the same version was larger than the difference between versions.

Alternate versions on the same machine and keep build flags identical. If your application processes orders, replace the constant with the code that computes a cart total and check the results for typical basket sizes. These measurements do not cover memory growth with input size, disk access or concurrent workloads.
