# Карта чит-блоков пилотов и Wanzers — SLUS-01011

**Статус:** структурное сопоставление полной базы DuckStation CHTDB. Это адресная карта игровых данных, не карта графических буферов.

## Источник и охват

Источник: [DuckStation CHTDB — SLUS-01011.cht](https://github.com/duckstation/chtdb/blob/master/cheats/SLUS-01011.cht), версия базы, blob SHA `28fb3a6cb057281b378b9c8e2eaafb78914cad3b`.

Полный файл получен и разобран целиком (1,401,634 символа):
- 3,641 cheat-секция;
- Pilot Codes — 1,952 секции;
- Wanzer Codes — 1,664 секции;
- Other Codes — 25 секций.

## 1. Пилотные записи: общий шаблон

В `Pilot Codes` обнаружено **16 профилей по 122 блока каждый**. У всех совпадает набор полей и порядок. Следовательно, это повторяющаяся структура записи пилота, а не случайные адреса.

### Адреса основных полей по пилотам

| Профиль в базе | Current HP | Max HP | Infinite AP | Max AP | Stunned selector | Confusion selector |
|---|---:|---:|---:|---:|---:|---:|
| Alisa Takemura | `8011920A` | `8011920C` | `30119220` | `30119221` | `30119245` | `30119246` |
| Dennis Mcarth | `80118952` | `80118954` | `30118968` | `30118969` | `3011898D` | `3011898E` |
| Emma Klamsky | `8011866A` | `8011866C` | `30118680` | `30118681` | `301186A5` | `301186A6` |
| Hei Fong Liu | `8011937E` | `80119380` | `30119394` | `30119395` | `301193B9` | `301193BA` |
| Isao Takemura | `80119AC2` | `80119AC4` | `30119AD8` | `30119AD9` | `30119AFD` | `30119AFE` |
| Jose Astrada | `80118C3A` | `80118C3C` | `30118C50` | `30118C51` | `30118C75` | `30118C76` |
| Kazuki Takemura | `801184F6` | `801184F8` | `3011850C` | `3011850D` | `30118531` | `30118532` |
| Linny Barilar | `80118F22` | `80118F24` | `30118F38` | `30118F39` | `30118F5D` | `30118F5E` |
| Marcus Armstrong | `80119096` | `80119098` | `301190AC` | `301190AD` | `301190D1` | `301190D2` |
| Mayor Edward | `8011994E` | `80119950` | `30119964` | `30119965` | `30119989` | `3011998A` |
| Mijo Shinjo | `801194F2` | `801194F4` | `30119508` | `30119509` | `3011952D` | `3011952E` |
| Pham Luis | `80119666` | `80119668` | `3011967C` | `3011967D` | `301196A1` | `301196A2` |
| Ryogo Kusama | `801187DE` | `801187E0` | `301187F4` | `301187F5` | `30118819` | `3011881A` |
| Xiang Mei Lu | `80118DAE` | `80118DB0` | `30118DC4` | `30118DC5` | `30118DE9` | `30118DEA` |
| Xiao Hua Lan | `801197DA` | `801197DC` | `301197F0` | `301197F1` | `30119815` | `30119816` |
| Xiao Hua Lan Pilot (внутренняя группа Yun Lai Fa) | `80118AC6` | `80118AC8` | `30118ADC` | `30118ADD` | `30118B01` | `30118B02` |

**Размерность и типы записей по формату кодов:**
- Current HP и Max HP: 16-битные записи `0x80`, значение читов `270F` (9999).
- Infinite AP и Max AP: отдельные байтовые записи `0x30`, значение `63` (99 десятичное). Это согласуется с пользовательским наблюдением HUD `99/99`.
- Stunned и Confusion: байтовые поля `0x30` с селектором `00??`; база позволяет подставить значение, но сама по себе не раскрывает полный enum статусов.

### Относительная раскладка внутри записи пилота

За точку отсчёта принят адрес Current HP = H:
- Max HP: H + `0x02`.
- Max Ace Rank: H + `0x08`.
- Select Picture: H + `0x10`.
- Infinite AP: H + `0x16`.
- Max AP: H + `0x17`.
- Select If Can Move: H + `0x24`.
- Equipped Battle Skill Slots 1–6: H + `0x2A` … H + `0x2F`.
- Select Stunned Status: H + `0x3B`.
- Select Confusion Status: H + `0x3C`.
- 96 индивидуальных Battle Skill stock-полей: H + `0x4A` … H + `0xA9` (непрерывный байтовый диапазон).
- Шаг между Current HP пилотных записей в списке: `0x174`.

Поля владения оружием расположены перед H: отдельные 16-битные записи для Melee, Rifle, Machine Gun, Shotgun, Flamer, Missile, Cannon, Beam и Grenade. В читах они подписаны как Max Skill Level. Также есть специальный массивный код `All Skill Levels Max` — это не одно обычное поле.

**Исключение по имени:** последний профиль в файле записан как `Pilot Codes\Xiao Hua Lan Pilot\Yun Lai Fa\...`. В таблице он оставлен под именем корневого профиля; вложенное имя не переинтерпретируется без дополнительного подтверждения.

### Состав 122 блоков каждого пилота

- 7 базовых полей: HP, Max HP, Ace Rank, Picture, AP, Max AP, Can Move.
- 9 отдельных уровней владения оружием + 1 специальный код All Skill Levels Max.
- 6 слотов установленных боевых навыков.
- 1 специальный код Have 100 Of Every Battle Skill.
- 96 отдельных полей количества/наличия Battle Skills.
- 2 селектора статуса: Stunned и Confusion.

Сумма: 7 + 9 + 1 + 6 + 1 + 96 + 2 = **122**.

### Индивидуальные Battle Skills (96 полей)

В блоках пилота названия следующие (значения в базе для индивидуальных записей — байт `65`; не следует трактовать это как доказательство точного игрового количества до проверки механики):

- Have 100 Of Battle Skill Blackout
- Have 100 Of Battle Skill Brace i
- Have 100 Of Battle Skill Brace II
- Have 100 Of Battle Skill Initiative i
- Have 100 Of Battle Skill Initiative II
- Have 100 Of Battle Skill Initiative III
- Have 100 Of Battle Skill Ap-30
- Have 100 Of Battle Skill Ap-60
- Have 100 Of Battle Skill Ap-0
- Have 100 Of Battle Skill Evade i Up
- Have 100 Of Battle Skill Evade II Up
- Have 100 Of Battle Skill Evade-Max
- Have 100 Of Battle Skill Def-C1 Up
- Have 100 Of Battle Skill Def-C2 Up
- Have 100 Of Battle Skill Def-Cmax
- Have 100 Of Battle Skill E-Def-C1 Down
- Have 100 Of Battle Skill E-Def-C2 Down
- Have 100 Of Battle Skill E-Def-Cnul
- Have 100 Of Battle Skill E-Evade 1 Down
- Have 100 Of Battle Skill E-Evade 2 Down
- Have 100 Of Battle Skill E-Evade Nul
- Have 100 Of Battle Skill E-Acc1 Down
- Have 100 Of Battle Skill E-Acc2 Down
- Have 100 Of Battle Skill E-Acc Nul
- Have 100 Of Battle Skill E-Skill 1
- Have 100 Of Battle Skill E-Skill 2
- Have 100 Of Battle Skill E-Skill 3
- Have 100 Of Battle Skill Chaff
- Have 100 Of Battle Skill Guard-B
- Have 100 Of Battle Skill Avoid20
- Have 100 Of Battle Skill Avoid40
- Have 100 Of Battle Skill Avoid80
- Have 100 Of Battle Skill Dmgfix100
- Have 100 Of Battle Skill Dmgfix200
- Have 100 Of Battle Skill Dmgfix400
- Have 100 Of Battle Skill Prvnt Loss
- Have 100 Of Battle Skill Escape
- Have 100 Of Battle Skill Auto Countr
- Have 100 Of Battle Skill Auto i
- Have 100 Of Battle Skill Auto II
- Have 100 Of Battle Skill Rvnge-Body
- Have 100 Of Battle Skill Rvnge-Same
- Have 100 Of Battle Skill Revenge i
- Have 100 Of Battle Skill Revenge II
- Have 100 Of Battle Skill Revenge III
- Have 100 Of Battle Skill Dbl Punch i
- Have 100 Of Battle Skill Dbl Punch II
- Have 100 Of Battle Skill Dbl Shot i
- Have 100 Of Battle Skill Dbl Shot II
- Have 100 Of Battle Skill Dbl Assault
- Have 100 Of Battle Skill Salvo
- Have 100 Of Battle Skill Hrd Knocks
- Have 100 Of Battle Skill Tackle i
- Have 100 Of Battle Skill Tackle II
- Have 100 Of Battle Skill Tackle III
- Have 100 Of Battle Skill Shieldatk i
- Have 100 Of Battle Skill Shieldatk II
- Have 100 Of Battle Skill Shieldatk III
- Have 100 Of Battle Skill Rofup i
- Have 100 Of Battle Skill Rofup II
- Have 100 Of Battle Skill Rofup III
- Have 100 Of Battle Skill Body Smash
- Have 100 Of Battle Skill Arm Smash
- Have 100 Of Battle Skill Leg Smash
- Have 100 Of Battle Skill Rndm Smash
- Have 100 Of Battle Skill Aim Body
- Have 100 Of Battle Skill Aim-Arm
- Have 100 Of Battle Skill Aim-Leg
- Have 100 Of Battle Skill Aim
- Have 100 Of Battle Skill Skill+1 Up
- Have 100 Of Battle Skill Skill+2 Up
- Have 100 Of Battle Skill Skill+3 Up
- Have 100 Of Battle Skill Melee i
- Have 100 Of Battle Skill Melee II
- Have 100 Of Battle Skill Melee III
- Have 100 Of Battle Skill Hit or Miss
- Have 100 Of Battle Skill Zoom i
- Have 100 Of Battle Skill Zoom II
- Have 100 Of Battle Skill Zoom III
- Have 100 Of Battle Skill Stun Punch
- Have 100 Of Battle Skill Panic Shot
- Have 100 Of Battle Skill Eject Punch
- Have 100 Of Battle Skill Pilot Dmg i
- Have 100 Of Battle Skill Pilot Dmg II
- Have 100 Of Battle Skill Pilot Dmg III
- Have 100 Of Battle Skill Fast Atk
- Have 100 Of Battle Skill Toppleshot
- Have 100 Of Battle Skill Topplepnch
- Have 100 Of Battle Skill Pilot Eject
- Have 100 Of Battle Skill Expx2
- Have 100 Of Battle Skill Expx3
- Have 100 Of Battle Skill Expx4
- Have 100 Of Battle Skill Bkupmelee
- Have 100 Of Battle Skill Bkupfire
- Have 100 Of Battle Skill Firingsquad
- Have 100 Of Battle Skill Gangbeating

## 2. Wanzer-записи и HP частей

В `Wanzer Codes` обнаружено 16 именованных профилей. Для каждого есть повторяющийся набор частей и параметров: Body, Leg, L Arm, R Arm, L Hand, L Shoulder, R Hand, R Shoulder, Backpack и 8 слотов содержимого Backpack.

### Current HP по частям

Адреса Body взяты из индивидуальных блоков `Body Codes\Infinite Hp`. Адреса следующих частей сопоставлены по постоянным смещениям, совпадающим с записями общего чита Infinite HP для всех союзников:
- Body = B;
- Leg = B + `0x30`;
- L Arm = B + `0x60`;
- R Arm = B + `0x90`.
Для каждой части Max HP находится на адресе Current HP + `0x02`.

| Wanzer-профиль | Body HP | Leg HP | L Arm HP | R Arm HP |
|---|---:|---:|---:|---:|
| Alisa Takemura | `0x8011B5E2` | `0x8011B612` | `0x8011B642` | `0x8011B672` |
| Dennis Mcarth | `0x8011A75A` | `0x8011A78A` | `0x8011A7BA` | `0x8011A7EA` |
| Emma Klamsky | `0x8011A282` | `0x8011A2B2` | `0x8011A2E2` | `0x8011A312` |
| Hei Fong Liu | `0x8011B84E` | `0x8011B87E` | `0x8011B8AE` | `0x8011B8DE` |
| Isao Takemura | `0x8011C46A` | `0x8011C49A` | `0x8011C4CA` | `0x8011C4FA` |
| Jose Astrada | `0x8011AC32` | `0x8011AC62` | `0x8011AC92` | `0x8011ACC2` |
| Kazuki Takemura | `0x8011A016` | `0x8011A046` | `0x8011A076` | `0x8011A0A6` |
| Linny Barilar | `0x8011B10A` | `0x8011B13A` | `0x8011B16A` | `0x8011B19A` |
| Marcus Armstrong | `0x8011B376` | `0x8011B3A6` | `0x8011B3D6` | `0x8011B406` |
| Mayor Edward | `0x8011C1FE` | `0x8011C22E` | `0x8011C25E` | `0x8011C28E` |
| Mijo Shinjo | `0x8011BABA` | `0x8011BAEA` | `0x8011BB1A` | `0x8011BB4A` |
| Pham Luis | `0x8011BD26` | `0x8011BD56` | `0x8011BD86` | `0x8011BDB6` |
| Ryogo Kusama | `0x8011A4EE` | `0x8011A51E` | `0x8011A54E` | `0x8011A57E` |
| Xiang Mei Lu | `0x8011AE9E` | `0x8011AECE` | `0x8011AEFE` | `0x8011AF2E` |
| Xiao Hua Lan | `0x8011BF92` | `0x8011BFC2` | `0x8011BFF2` | `0x8011C022` |
| Yun Lai Fah | `0x8011A9C6` | `0x8011A9F6` | `0x8011AA26` | `0x8011AA56` |

**Важно о структуре заголовков:** часть блоков в файле сгруппирована непоследовательно. Например, Leg-поля Dennis находятся под отдельным корнем `Wanzer Codes\Leg\...`, а некоторые Leg-поля других профилей размещены непосредственно под именем Wanzer, без подкатегории `Leg Codes`. Это особенность организации cheat-файла, а не доказательство отсутствия детали. Сопоставлять такие блоки следует по адресам и повторяющимся смещениям, а не только по текстовой вложенности заголовков.

### Повторяющийся состав Wanzer-профиля

- Body — 13 блоков: Picture, Part Name, Part Type, Weight, Def-C upgrade, HP level, Def-C, HP multiplier, Battle Skill, Infinite HP, Max HP, Power, Def-C class.
- Leg — 13 блоков: Picture, Part Name, Part Type, Weight, Evade upgrade, HP level, Booster upgrade, Evade, HP multiplier, Battle Skill, Infinite HP, Max HP, Move.
- L Arm и R Arm — по 10 блоков: идентификаторы детали, вес, HP upgrades, Battle Skill, Infinite/Max HP, Accuracy.
- L/R Hand и L/R Shoulder — по 11 блоков на каждую: идентификаторы, оружие/AP, класс, анимация, damage/hits, accuracy, range.
- Backpack — 6 блоков: идентификаторы, вес, Capacity, Additional Power.
- Equipped Backpack Item Slots — 8 байтовых селекторов.

Сумма для полного профиля: 13 + 13 + 10 + 10 + 11 + 11 + 11 + 11 + 6 + 8 = **104 блока**.

## 3. Общие читы Other Codes: союзники и враги

В 25 секциях `Other Codes` есть не только вспомогательные коды, но и важные массивы адресов:

| Код | Записей в коде | Что охватывает |
|---|---:|---|
| Allies Can Always Move | 17 | флаги движения союзных записей |
| Infinite AP (All Allies) | 17 | AP-поля союзников |
| Infinite Pilot HP (All Allies) | 17 | HP пилотов |
| Infinite Body HP (All Allies) | 17 | Body HP |
| Infinite Leg HP (All Allies) | 17 | Leg HP |
| Infinite L Arm HP (All Allies) | 17 | L Arm HP |
| Infinite R Arm HP (All Allies) | 17 | R Arm HP |
| Enemies Cannot Move | 13 | флаги движения вражеских записей |
| Enemies About To Surrender | 13 | статус/флаг сдачи врагов |
| Enemies Are Stunned | 13 | Stunned для врагов |
| Enemies Are Confused | 13 | Confused для врагов |

### Неименованный 17-й союзный слот

Общие читы на союзников содержат **17 адресов**, тогда как индивидуальные Pilot Codes и именованные Wanzer Codes описывают по 16 профилей. Последний адресный элемент в общих массивах не имеет отдельного именованного профиля в этих разделах:
- Pilot HP: `0x80119C36`;
- AP: `0x80119C4C`;
- Body HP: `0x8011C6D6`;
- Leg HP: `0x8011C706`;
- L Arm HP: `0x8011C736`;
- R Arm HP: `0x8011C766`.

Не присваивать этому слоту имя без проверки в игре. Он может быть резервной/дополнительной записью, но это пока только гипотеза.

## 4. Статусы: что действительно есть в базе

### Индивидуальные поля пилотов
У каждого из 16 пилотных профилей есть два байтовых селектора:
- `Select Stunned Status`;
- `Select Confusion Status`.

Это **не коды “игнорировать статус”**. По названию и форме `00??` они предназначены для выбора/записи значения соответствующего поля статуса. Сами допустимые значения enum из этой записи не установлены.

### Глобальные коды врагов
В `Other Codes` есть:
- Enemies Cannot Move;
- Enemies About To Surrender;
- Enemies Are Stunned;
- Enemies Are Confused.

В этой базе не найдено отдельных заголовков с буквальными названиями Concussion, Ignore Stun, Ignore Confusion или универсального Ignore All Status. Термин Confusion не следует автоматически переводить как Concussion/контузия: в файле это именно Confusion. Другие статусы могут существовать в игре, но эта конкретная база их не перечисляет отдельными читаемыми кодами.

### Поле движения
`Select If Can Move` присутствует в каждом пилотном профиле, а общий код Allies Can Always Move меняет 17 адресов. Это отдельный контрольный флаг, который стоит сопоставить с состояниями оглушения/неспособности действовать, но пока нельзя считать его эквивалентом Stunned.

## 5. Практическая ценность для исследования HUD

Приоритетные контрольные данные:
1. Pilot HP / Max HP — потенциальные входы для портретной/пилотной полосы HP и цифровых глифов.
2. Wanzer Body/Leg/Arm HP и Max HP — потенциальные входы для частей HP-индикатора меха.
3. AP / Max AP — подтверждённая пользовательским тестом область логики ОД: чит даёт 99/99, а плашка над ванзером показывает расходуемый остаток.
4. Stunned / Confusion / Can Move — кандидаты для сопоставления с пиктограммами статусов, блокировкой действий и изменением UI.
5. Battle Skill slots и skill stock — игровые данные; не считать графическими ресурсами. Они полезны для поиска UI-индикаторов навыков и цепочек только если будет проведена корреляция RAM ↔ GPU capture.

Эти поля не являются графическими буферами. Рабочая гипотеза для тестирования:
`RAM state → gameplay/UI calculation → HUD value/icon/bar → 2D primitives → OT/DMA/GPU`.

## 6. Рекомендуемая следующая проверка

В одной и той же боевой сцене снять RAM/GPU capture для трёх состояний:
- обычное HP/AP без читов;
- включённые HP/AP читы;
- статус Stunned или Confusion на выбранном пилоте/враге.

Сопоставить:
- изменения значений в известных адресах;
- отображаемые числа и плашки;
- полосы HP и цифровые глифы;
- значки статусов и блокировку команды;
- адреса/координаты/цвета соответствующих GPU-примитивов.

Не включать все читы сразу: менять один класс данных за раз, чтобы не спутать причинно-следственную связь.

## 7. Правила интерпретации

- Адрес из CHTDB — это адрес, куда чит записывает значение, а не автоматически доказанный адрес исходной переменной, читаемой рендерером.
- Название чита — метка автора базы, не официальная документация внутренней структуры игры.
- `0x30` и `0x80` здесь отражают типы GameShark-записей, а не графические форматы.
- Адресные закономерности и повторяющиеся смещения помогают выстроить гипотезу о записях, но требуют проверки в RAM на целевой сборке.
- В текущем widescreen-треке эти поля использовать как контрольные значения, не как прямые патч-точки рендеринга.
