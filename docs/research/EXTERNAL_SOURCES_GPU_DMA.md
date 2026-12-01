# Внешние технические источники: GPU, DMA и эмуляторы

> Здесь перечислены внешние источники. Они описывают инструменты и общие форматы, но не доказывают, что конкретная функция или структура реализована в FM3 именно таким образом.

## 1. PCSX-Redux — официальная документация

- [Redux basics](https://pcsx-redux.consoledev.net/Lua/redux-basics/)
- [Lua events](https://pcsx-redux.consoledev.net/Lua/events/)
- [Memory and registers](https://pcsx-redux.consoledev.net/Lua/memory-and-registers/)
- [Expansion carts](https://pcsx-redux.consoledev.net/Lua/expansion-carts/)
- [Breakpoints](https://pcsx-redux.consoledev.net/Lua/breakpoints/)
- [GPU Logger](https://pcsx-redux.consoledev.net/Debugging/gpu-logger/)

Документация описывает доступные Lua API, события, память/регистры, точки останова и GPU Logger. Сигнатуры и особенности API следует сверять с документацией версии PCSX-Redux, реально используемой при запуске.

В исследовании использовались/проверялись следующие понятия:
- PCSX.HWEvents.arm(source, ...), disarm, size, clear, full, read, save, load;
- PCSX.getMemPtr() для доступа к эмулируемой RAM;
- события GPUCommand, GPUControl, DMAStart, DMAComplete;
- VSync event listener и отложенное выполнение через PCSX.nextTick.

Наличие API в документации не подтверждает корректность конкретного скрипта. Скрипт должен отдельно проверяться на реальном состоянии игры и корректно обрабатывать лимиты, повторное использование RAM и время жизни пакетов.


### Структура HWEvent и поля GPU/DMA

В используемом описании PCSX-Redux событие HWEvent имеет размер 32 байта и включает:
- cycle: uint64_t;
- pc: uint32_t;
- type, flags: uint16_t;
- payload[4]: четыре uint32_t.

Важные типы событий:
- GPUCommand: 0x0401;
- GPUControl: 0x0402;
- DMAStart: 0x0201;
- DMAComplete: 0x0202.

Для GPUCommand в DMA linked-list режиме:
- payload[0] — первое слово GP0;
- payload[1] — режим/тип прихода команды;
- payload[2] — значение порта или DMA address;
- payload[3] — число слов пакета/передачи;
- оставшиеся слова DMA-пакета читаются из эмулируемой RAM по DMA address.

Для DMAStart полезно сохранять channel, MADR, BCR и CHCR. Не предполагать, что числовой RAM offset автоматически равен MIPS virtual address: проверить адресацию на конкретном пакете по содержимому памяти.

PCSX.getMemPtr() предоставляет доступ к эмулируемой RAM (до 8 MB в документированном API). Само наличие указателя не означает, что память можно читать без проверки границ и времени жизни данных. DMA packet memory может переиспользоваться игрой после передачи GPU.

Для VSync listener:
- PCSX.Events.createEventListener("GPU::Vsync", callback);
- сохранять объект listener в долгоживущей Lua-переменной, чтобы его не собрал GC;
- сложную обработку переносить в PCSX.nextTick(), поскольку callback события выполняется в чувствительном контексте.

Эти поля и сигнатуры — справка по PCSX-Redux API. Они не означают, что текущий Lua capture уже сохраняет полный набор метаданных или историю всех пакетов.

## 2. PS1 GPU / GP0 reference

- [PSX-SPX — GPU](https://psx-spx.consoledev.net/graphicsprocessingunitgpu/)
- [PSX-SPX — graphics/file formats](https://psx-spx.consoledev.net/dev/ps1/cdr/cdromfileformats/graphics/)

Эти материалы используются как справочник по формату GP0-команд, GPU-примитивам, текстурам, CLUT/TPAGE, blending и VRAM. Они дают общую семантику форматов, но не классифицируют конкретный пакет FM3 как HUD или 3D.

## 3. DuckStation — пользовательские пост-шейдеры

- [DuckStation Post Processing documentation](https://github.com/stenzek/duckstation/wiki/Post-Processing)
- [DuckStation source repository](https://github.com/stenzek/duckstation)
- [Post-processing implementation](https://github.com/stenzek/duckstation/tree/master/src/util)
- [GPU core](https://github.com/stenzek/duckstation/blob/master/src/core/gpu.cpp)
- [Hardware renderer](https://github.com/stenzek/duckstation/blob/master/src/core/gpu_hw.cpp)
- [Software renderer](https://github.com/stenzek/duckstation/blob/master/src/core/gpu_sw.cpp)

По документации и исходникам DuckStation пользовательская shader chain относится к постобработке готового изображения. Это полезно для экранных прототипов и масок, но само по себе не даёт доступ к DMA tags, Prim_Addr, GP0 opcode, UV/CLUT или отдельным примитивам до растеризации.

Точный набор поддерживаемых форматов и UI зависит от версии DuckStation. На целевой сборке FM3 загрузка собственного shader ещё должна быть проверена.

## 4. Внешний проект-референс

- [ITSeniy/Front-Mission-3-PC](https://github.com/ITSeniy/Front-Mission-3-PC)
- [PSXRecomp GPU runtime](https://github.com/ITSeniy/Front-Mission-3-PC/blob/master/psxrecomp-master/runtime/src/gpu.c)
- [Widescreen implementation notes](https://github.com/ITSeniy/Front-Mission-3-PC/blob/master/psxrecomp-master/WIDESCREEN.md)

Внешний PC-порт полезен как архитектурный ориентир для различения screen-space SPRT и 3D-tagged/billboard primitives, а также для понимания рисков per-primitive scaling и culling. Это не доказательство совпадения механизма с оригинальным PS1 EXE FM3.

## 5. Правила цитирования и переноса

1. Для формата PS1 ссылаться на PSX-SPX/PSX Wiki, для API Redux — на официальную документацию PCSX-Redux, для shader chain — на документацию/исходники DuckStation.
2. Внешний код использовать как пример архитектуры, а не как доказательство поведения FM3.
3. Если заимствуется код, отдельно проверять лицензию и сохранять необходимые notices.
4. Внутренние результаты проекта записывать в тестовые документы с версией ROM/эмулятора и сырым логом.


## 6. PCSX-Redux: расширенная VRAM и replay

- [PCSX-Redux CLI flags](https://pcsx-redux.consoledev.net/cli_flags/) — `-8mb` и `-2mb` управляют именно основной RAM.
- [PCSX-Redux GPU Logger](https://pcsx-redux.consoledev.net/Debugging/gpu-logger/)
- [PCSX-Redux playbook: localizing bugs](https://pcsx-redux.consoledev.net/Lua/playbook-localizing-bugs/) — dump/replay GPU command stream и разделение GPU-side от CPU/timing причин.
- [PSX-SPX GPU specification](https://psx-spx.consoledev.net/graphicsprocessingunitgpu/) — GP1(09h), Y=512..1023, GP0(E1h).bit11 и аппаратные ограничения второго bank.
- [PCSX-Redux upstream changelog mirror, 2026-10-15](https://www.emucr.com/2026/10/pcsx-redux-git-20261015.html) — в записи PR #2241 перечислены 2 MB VRAM fitment, GP1(09h) bank gate, upper-bank support в software renderer, 1024-row OpenGL VRAM, viewer и save-state.

Практическое различие: 2 MB guest VRAM fitment не является host-side framebuffer allocation для W + 4:3 + W. Для текущей задачи это отдельная, низкоприоритетная диагностическая функция.
