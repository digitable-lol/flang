# flang · MSI driver

**[Documentation](https://digitable-lol.github.io/flang/en/msi-driver.html)** ·
**[Документация](https://digitable-lol.github.io/flang/msi-driver.html)**

The example models the MSI controller of the JH7110 PCIe bridge
using the NetBSD driver as a reference. Compare the state transitions
in `msi.flang` with the `u32` bit operations in `msi-words.flang`.

Пример моделирует контроллер MSI моста PCIe JH7110 по драйверу NetBSD.
Сравните переходы между состояниями в `msi.flang` с побитовыми операциями
над `u32` в `msi-words.flang`.

From the repository root / Из корня репозитория

```sh
flang test docs/examples/driver/msi/msi.flang
flang test docs/examples/driver/msi/msi-words.flang
```
