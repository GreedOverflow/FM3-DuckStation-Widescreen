-- ============================================================================
-- Front Mission 3 (SLUS-010.11 RU) - Universal AddPrim Widescreen 16:9 Hook v6
-- Авто-определение 320/512px, конвертация крупных SPRT -> POLY_FT4 и правка 2D-полигонов
-- ============================================================================

local mem = PCSX.getMemPtr()

local function w32(addr, val)
    local o = bit.band(addr, 0x7FFFFF)
    mem[o]   = bit.band(val, 0xFF)
    mem[o+1] = bit.band(bit.rshift(val, 8), 0xFF)
    mem[o+2] = bit.band(bit.rshift(val, 16), 0xFF)
    mem[o+3] = bit.band(bit.rshift(val, 24), 0xFF)
end

-- Инициализируем переменные состояния в 0x80200400:
-- 0x80200400: указатель кольцевого буфера POLY_FT4 (старт 0x80300000)
-- 0x80200404: центр экрана X (160 для 320px или 256 для 512px)
-- 0x80200408: последний перехваченный TPage (по умолчанию 0x0080 - 8-bit)
w32(0x80200400, 0x80300000)
w32(0x80200404, 160)
w32(0x80200408, 0x0080)

local base = 0x80200000
local words = {}
local labels = {}
local fixups = {}

local function label(name) labels[name] = base + (#words) * 4 end
local function emit(word) table.insert(words, word) end
local function emit_j(t) table.insert(fixups, { idx = #words + 1, type = "j", target = t }); emit(0x08000000) end
local function emit_beq(rs, rt, t) table.insert(fixups, { idx = #words + 1, type = "beq", rs = rs, rt = rt, target = t }); emit(0x10000000) end
local function emit_bne(rs, rt, t) table.insert(fixups, { idx = #words + 1, type = "bne", rs = rs, rt = rt, target = t }); emit(0x14000000) end
local function emit_blez(rs, t) table.insert(fixups, { idx = #words + 1, type = "blez", rs = rs, target = t }); emit(0x18000000) end
local function emit_bgtz(rs, t) table.insert(fixups, { idx = #words + 1, type = "bgtz", rs = rs, target = t }); emit(0x1C000000) end

-- === ТОЧКА ВХОДА AddPrim ($a0 = OT, $a1 = пакет GPU) ===
-- Сохраняем $t4-$t7 на стек, чтобы не повредить вызывающий код
emit(0x27BDFFF0)              -- addiu $sp, $sp, -16
emit(0xAFA40000)              -- sw    $a0, 0($sp)
emit(0xAFA50004)              -- sw    $a1, 4($sp)

-- Читаем байт команды GPU (+7 в пакете $a1)
emit(0x90A80007)              -- lbu   $t0, 7($a1)

-- 1. Проверка на DrawTPage (0xE1) -> запоминаем TPage!
emit(0x240900E1)              -- li    $t1, 0xE1
emit_beq(8, 9, "save_tpage")

-- 2. Проверка на DrawAreaEnd (0xE4) -> определяем ширину экрана (320 или 512)!
emit(0x240900E4)              -- li    $t1, 0xE4
emit_beq(8, 9, "check_res")

-- 3. Маскируем биты текстуры/прозрачности для примитивов
emit(0x310800FC)              -- andi  $t0, $t0, 0xFC

-- Проверка на SPRT (0x64)
emit(0x24090064)              -- li    $t1, 0x64
emit_beq(8, 9, "handle_sprt")

-- Проверка на SPRT_8 (0x74) и SPRT_16 (0x7C) — мелкий шрифт (сдвигаем только X)
emit(0x24090074)              -- li    $t1, 0x74
emit_beq(8, 9, "handle_small_sprt")
emit(0x2409007C)              -- li    $t1, 0x7C
emit_beq(8, 9, "handle_small_sprt")

-- Проверка на 4-угольники POLY_F4 (0x28), POLY_FT4 (0x2C), POLY_G4 (0x38), POLY_GT4 (0x3C)
emit(0x24090028)              -- li    $t1, 0x28
emit_beq(8, 9, "handle_quad")
emit(0x2409002C)              -- li    $t1, 0x2C
emit_beq(8, 9, "handle_quad")
emit(0x24090038)              -- li    $t1, 0x38
emit_beq(8, 9, "handle_quad")
emit(0x2409003C)              -- li    $t1, 0x3C
emit_beq(8, 9, "handle_quad")
emit(0x00000000)              -- nop
emit_j("exit_addprim")
emit(0x00000000)              -- nop

-- --- СОХРАНЕНИЕ TPage (пакет 0xE1) ---
label("save_tpage")
emit(0x94A80004)              -- lhu   $t0, 4($a1)
emit(0x310801FF)              -- andi  $t0, $t0, 0x01FF
emit(0x3C098020)              -- lui   $t1, 0x8020
emit(0xAD280408)              -- sw    $t0, 0x0408($t1)
emit_j("exit_addprim")
emit(0x00000000)              -- nop

-- --- ОПРЕДЕЛЕНИЕ ШИРИНЫ ЭКРАНА (пакет 0xE4) ---
label("check_res")
emit(0x94A80004)              -- lhu   $t0, 4($a1)
emit(0x310803FF)              -- andi  $t0, $t0, 0x03FF     ; X1 экрана (319 или 511)
emit(0x29080190)              -- slti  $t0, $t0, 400        ; $t0 = 1 если 320px, иначе 0
emit(0x24090100)              -- li    $t1, 256
emit_beq(8, 0, "store_center")
emit(0x00000000)              -- nop
emit(0x240900A0)              -- li    $t1, 160
label("store_center")
emit(0x3C088020)              -- lui   $t0, 0x8020
emit(0xAD090404)              -- sw    $t1, 0x0404($t0)
emit_j("exit_addprim")
emit(0x00000000)              -- nop

-- --- МЕЛКИЕ СПРАЙТЫ ШРИФТА (W <= 16) ---
label("handle_small_sprt")
emit(0x3C098020)              -- lui   $t1, 0x8020
emit(0x8D290404)              -- lw    $t1, 0x0404($t1)     ; $t1 = центр (160 или 256)
emit(0x84A80008)              -- lh    $t0, 8($a1)          ; X
emit(0x01094023)              -- subu  $t0, $t0, $t1        ; X - center
emit(0x240A0003)              -- li    $t2, 3
emit(0x010A0018)              -- mult  $t0, $t2
emit(0x00004012)              -- mflo  $t0
emit(0x00084083)              -- sra   $t0, $t0, 2
emit(0x01094021)              -- addu  $t0, $t0, $t1        ; + center
emit(0xA4A80008)              -- sh    $t0, 8($a1)
emit_j("exit_addprim")
emit(0x00000000)              -- nop

-- --- КРУПНЫЕ СПРАЙТЫ (0x64): если W <= 16 -> как шрифт; если W > 16 -> в POLY_FT4! ---
label("handle_sprt")
emit(0x94A80010)              -- lhu   $t0, 16($a1)         ; W
emit(0x29080011)              -- slti  $t0, $t0, 17         ; W <= 16?
emit_bne(8, 0, "handle_small_sprt")
emit(0x00000000)              -- nop

-- Берём слот из кольцевого буфера (0x80200400)
emit(0x3C0A8020)              -- lui   $t2, 0x8020
emit(0x8D480400)              -- lw    $t0, 0x0400($t2)     ; $t0 = адрес POLY_FT4
emit(0x25090030)              -- addiu $t1, $t0, 48         ; следующий слот (+48 байт)
emit(0x3C0B8031)              -- lui   $t3, 0x8031          ; граница 64 КБ (0x80310000)
emit_bne(9, 11, "save_ptr")
emit(0x00000000)              -- nop
emit(0x3C098030)              -- lui   $t1, 0x8030          ; сброс в начало буфера
label("save_ptr")
emit(0xAD490400)              -- sw    $t1, 0x0400($t2)

-- Заголовок POLY_FT4 (len = 9) и код 0x2C + оригинальный RGB из SPRT (+4..+6)
emit(0x3C090900)              -- lui   $t1, 0x0900
emit(0xAC090000)              -- sw    $t1, 0($t0)
emit(0x8CA90004)              -- lw    $t1, 4($a1)          ; RGB + код SPRT
emit(0x3C0B00FF)              -- lui   $t3, 0x00FF
emit(0x356BFFFF)              -- ori   $t3, $t3, 0xFFFF
emit(0x012B4824)              -- and   $t1, $t1, $t3        ; оставляем только RGB
emit(0x3C0B2C00)              -- lui   $t3, 0x2C00          ; код POLY_FT4 (0x2C)
emit(0x012B4825)              -- or    $t1, $t1, $t3
emit(0xAC090004)              -- sw    $t1, 4($t0)

-- Координаты X, Y, W, H и центр экрана
emit(0x8D4B0404)              -- lw    $t3, 0x0404($t2)     ; $t3 = центр (160 или 256)
emit(0x84A90008)              -- lh    $t1, 8($a1)          ; X
emit(0x84AC000A)              -- lh    $t4, 10($a1)         ; Y

-- Проверка на надпись "ЗАГРУЗКА..." (320px, X > 200, Y > 200) -> сдвиг вправо!
emit(0x240D00A0)              -- li    $t5, 160
emit_bne(11, 13, "calc_center_x")
emit(0x292D00C9)              -- slti  $t5, $t1, 201
emit_bne(13, 0, "calc_center_x")
emit(0x298D00C9)              -- slti  $t5, $t4, 201
emit_bne(13, 0, "calc_center_x")
emit(0x00000000)              -- nop
-- Привязка к правому краю: X_left = 320 - (320 - X) * 3 / 4
emit(0x240D0140)              -- li    $t5, 320
emit(0x01A94823)              -- subu  $t1, $t5, $t1        ; 320 - X
emit(0x240E0003)              -- li    $t6, 3
emit(0x012E0018)              -- mult  $t1, $t6
emit(0x00004812)              -- mflo  $t1
emit(0x00094883)              -- sra   $t1, $t1, 2
emit(0x01A94823)              -- subu  $t1, $t5, $t1        ; $t1 = X_left
emit_j("calc_width")
emit(0x00000000)              -- nop

label("calc_center_x")
emit(0x012B4823)              -- subu  $t1, $t1, $t3        ; X - center
emit(0x240E0003)              -- li    $t6, 3
emit(0x012E0018)              -- mult  $t1, $t6
emit(0x00004812)              -- mflo  $t1
emit(0x00094883)              -- sra   $t1, $t1, 2
emit(0x012B4821)              -- addu  $t1, $t1, $t3        ; $t1 = X_left

label("calc_width")
emit(0x94AD0010)              -- lhu   $t5, 16($a1)         ; W
emit(0x240E0003)              -- li    $t6, 3
emit(0x01AE0018)              -- mult  $t5, $t6
emit(0x00006812)              -- mflo  $t5
emit(0x000D6883)              -- sra   $t5, $t5, 2          ; W_new
emit(0x012D6821)              -- addu  $t5, $t1, $t5        ; $t5 = X_right
emit(0x94AE0012)              -- lhu   $t6, 18($a1)         ; H
emit(0x018E7021)              -- addu  $t6, $t4, $t6        ; $t6 = Y_bottom

-- Запись 4 вершин (X, Y)
emit(0xA5090008)              -- sh    $t1, 8($t0)
emit(0xA50C000A)              -- sh    $t4, 10($t0)
emit(0xA50D0010)              -- sh    $t5, 16($t0)
emit(0xA50C0012)              -- sh    $t4, 18($t0)
emit(0xA5090018)              -- sh    $t1, 24($t0)
emit(0xA50E001A)              -- sh    $t6, 26($t0)
emit(0xA50D0020)              -- sh    $t5, 32($t0)
emit(0xA50E0022)              -- sh    $t6, 34($t0)

-- UV, CLUT и TPage из 0x80200408
emit(0x90A9000C)              -- lbu   $t1, 12($a1)         ; U0
emit(0x90AC000D)              -- lbu   $t4, 13($a1)         ; V0
emit(0x84AB000E)              -- lhu   $t3, 14($a1)         ; CLUT
emit(0x8D4F0408)              -- lw    $t7, 0x0408($t2)     ; TPage
emit(0x94AD0010)              -- lhu   $t5, 16($a1)         ; W
emit(0x94AE0012)              -- lhu   $t6, 18($a1)         ; H
emit(0x012D6821)              -- addu  $t5, $t1, $t5
emit(0x25ADFFFF)              -- addiu $t5, $t5, -1         ; U1
emit(0x018E7021)              -- addu  $t6, $t4, $t6
emit(0x25CEFFFF)              -- addiu $t6, $t6, -1         ; V1

emit(0xA109000C)              -- sb    $t1, 12($t0)
emit(0xA10C000D)              -- sb    $t4, 13($t0)
emit(0xA50B000E)              -- sh    $t3, 14($t0)
emit(0xA10D0014)              -- sb    $t5, 20($t0)
emit(0xA10C0015)              -- sb    $t4, 21($t0)
emit(0xA50F0016)              -- sh    $t7, 22($t0)
emit(0xA109001C)              -- sb    $t1, 28($t0)
emit(0xA10E001D)              -- sb    $t6, 29($t0)
emit(0xA10D0024)              -- sb    $t5, 36($t0)
emit(0xA10E0025)              -- sb    $t6, 37($t0)
-- Подменяем $a1 на наш POLY_FT4 ($t0) в стеке и на выходе
emit(0xAFA80004)              -- sw    $t0, 4($sp)
emit_j("exit_addprim")
emit(0x00000000)              -- nop
-- --- ОБРАБОТКА 2D 4-УГОЛЬНИКОВ (только если Y0 == Y1) ---
label("handle_quad")
emit(0x84A8000A)              -- lh    $t0, 10($a1) (Y0)
emit(0x84A90012)              -- lh    $t1, 18($a1) (Y1)
emit_bne(8, 9, "exit_addprim")
emit(0x00000000)              -- nop
emit(0x3C0B8020)              -- lui   $t3, 0x8020
emit(0x8D6B0404)              -- lw    $t3, 0x0404($t3)     ; $t3 = центр (160 или 256)
emit(0x24090003)              -- li    $t1, 3
-- X0 (+8)
emit(0x84A80008)              -- lh    $t0, 8($a1)
emit(0x010B4023)              -- subu  $t0, $t0, $t3
emit(0x01090018)              -- mult  $t0, $t1
emit(0x00004012)              -- mflo  $t0
emit(0x00084083)              -- sra   $t0, $t0, 2
emit(0x010B4021)              -- addu  $t0, $t0, $t3
emit(0xA4A80008)              -- sh    $t0, 8($a1)
-- X1 (+16)
emit(0x84A80010)              -- lh    $t0, 16($a1)
emit(0x010B4023)              -- subu  $t0, $t0, $t3
emit(0x01090018)              -- mult  $t0, $t1
emit(0x00004012)              -- mflo  $t0
emit(0x00084083)              -- sra   $t0, $t0, 2
emit(0x010B4021)              -- addu  $t0, $t0, $t3
emit(0xA4A80010)              -- sh    $t0, 16($a1)
-- X2 (+24)
emit(0x84A80018)              -- lh    $t0, 24($a1)
emit(0x010B4023)              -- subu  $t0, $t0, $t3
emit(0x01090018)              -- mult  $t0, $t1
emit(0x00004012)              -- mflo  $t0
emit(0x00084083)              -- sra   $t0, $t0, 2
emit(0x010B4021)              -- addu  $t0, $t0, $t3
emit(0xA4A80018)              -- sh    $t0, 24($a1)
-- X3 (+32)
emit(0x84A80020)              -- lh    $t0, 32($a1)
emit(0x010B4023)              -- subu  $t0, $t0, $t3
emit(0x01090018)              -- mult  $t0, $t1
emit(0x00004012)              -- mflo  $t0
emit(0x00084083)              -- sra   $t0, $t0, 2
emit(0x010B4021)              -- addu  $t0, $t0, $t3
emit(0xA4A80020)              -- sh    $t0, 32($a1)
-- --- ВЫХОД В ОРИГИНАЛЬНЫЙ AddPrim (0x800BC7D8) ---
label("exit_addprim")
emit(0x8FA40000)              -- lw    $a0, 0($sp)
emit(0x8FA50004)              -- lw    $a1, 4($sp)
emit(0x27BD0010)              -- addiu $sp, $sp, 16
emit(0x3C0600FF)              -- lui   $a2, 0x00FF
emit(0x34C6FFFF)              -- ori   $a2, $a2, 0xFFFF
emit(0x0802F1F6)              -- j     0x800BC7D8
emit(0x00000000)              -- nop
-- Авто-расчёт всех меток
for _, f in ipairs(fixups) do
local target_addr = labels[f.target]
local pc = base + (f.idx - 1) * 4
if f.type == "j" then
words[f.idx] = bit.bor(0x08000000, bit.band(bit.rshift(target_addr, 2), 0x03FFFFFF))
elseif f.type == "beq" then
local off = bit.band((target_addr - (pc + 4)) / 4, 0xFFFF)
words[f.idx] = bit.bor(0x10000000, bit.lshift(f.rs, 21), bit.lshift(f.rt, 16), off)
elseif f.type == "bne" then
local off = bit.band((target_addr - (pc + 4)) / 4, 0xFFFF)
words[f.idx] = bit.bor(0x14000000, bit.lshift(f.rs, 21), bit.lshift(f.rt, 16), off)
end
end
for i, v in ipairs(words) do
w32(base + (i - 1) * 4, v)
end
w32(0x800BC7D0, 0x08080000)   -- j 0x80200000
w32(0x800BC7D4, 0x00000000)   -- nop
print(string.format("[FM3-16:9] Universal AddPrim v6 (%d words) active!", #words))

if _G.fm3_exe_guard then _G.fm3_exe_guard:remove() end
_G.fm3_exe_guard = PCSX.Events.createEventListener('GPU::Vsync', function()
    local m = PCSX.getMemPtr()
    local inst = m[0xBC7D0] + m[0xBC7D1]*256 + m[0xBC7D2]*65536 + m[0xBC7D3]*16777216
    if inst == 0x3C0600FF then
        w32(0x800BC7D0, 0x08080000)
        w32(0x800BC7D4, 0x00000000)
        print("[FM3-16:9] Re-hooked AddPrim after EXE load!")
    end
end)
