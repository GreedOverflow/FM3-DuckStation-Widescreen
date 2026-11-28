-- ============================================================================
-- Front Mission 3 (SLUS-010.11 RU) - Universal AddPrim Widescreen 16:9 Hook v8
-- Исправлено переполнение кольцевого буфера и конвертация 512px SPRT -> POLY_FT4
-- ============================================================================

local mem = PCSX.getMemPtr()

local function r32(addr)
    local o = bit.band(addr, 0x7FFFFF)
    return mem[o] + mem[o+1]*256 + mem[o+2]*65536 + mem[o+3]*16777216
end

local function w32(addr, val)
    local o = bit.band(addr, 0x7FFFFF)
    mem[o]   = bit.band(val, 0xFF)
    mem[o+1] = bit.band(bit.rshift(val, 8), 0xFF)
    mem[o+2] = bit.band(bit.rshift(val, 16), 0xFF)
    mem[o+3] = bit.band(bit.rshift(val, 24), 0xFF)
end

w32(0x80200400, 0x80300000) -- Указатель кольцевого буфера POLY_FT4
w32(0x80200404, 160)        -- Центр экрана (160 или 256)
w32(0x80200408, 0x0000)     -- Текущий TPage

local base = 0x80200000
local words = {}
local labels = {}
local fixups = {}

local function label(name) labels[name] = base + (#words) * 4 end
local function emit(word) table.insert(words, word) end
local function emit_j(t) table.insert(fixups, { idx = #words + 1, type = "j", target = t }); emit(0x08000000) end
local function emit_beq(rs, rt, t) table.insert(fixups, { idx = #words + 1, type = "beq", rs = rs, rt = rt, target = t }); emit(0x10000000) end
local function emit_bne(rs, rt, t) table.insert(fixups, { idx = #words + 1, type = "bne", rs = rs, rt = rt, target = t }); emit(0x14000000) end

-- === ТОЧКА ВХОДА AddPrim ($a0 = OT, $a1 = пакет GPU) ===
emit(0x90A80007)              -- lbu   $t0, 7($a1)

-- 1. DrawTPage (0xE1) -> сохраняем TPage
emit(0x240900E1)              -- li    $t1, 0xE1
emit_beq(8, 9, "save_tpage")

-- 2. DrawAreaEnd (0xE4) -> определяем ширину экрана (320 или 512)
emit(0x240900E4)              -- li    $t1, 0xE4
emit_beq(8, 9, "check_res")

-- 3. Маскируем биты текстуры/прозрачности
emit(0x310800FC)              -- andi  $t0, $t0, 0xFC

-- Проверка на SPRT (0x64)
emit(0x24090064)              -- li    $t1, 0x64
emit_beq(8, 9, "handle_sprt")

-- Проверка на SPRT_8 (0x74) и SPRT_16 (0x7C)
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

-- --- СОХРАНЕНИЕ TPage (0xE1) ---
label("save_tpage")
emit(0x94A80004)              -- lhu   $t0, 4($a1)
emit(0x310801FF)              -- andi  $t0, $t0, 0x01FF
emit(0x3C098020)              -- lui   $t1, 0x8020
emit(0xAD280408)              -- sw    $t0, 0x0408($t1)
emit_j("exit_addprim")
emit(0x00000000)              -- nop

-- --- ОПРЕДЕЛЕНИЕ ШИРИНЫ ЭКРАНА (0xE4) ---
label("check_res")
emit(0x94A80004)              -- lhu   $t0, 4($a1)
emit(0x310803FF)              -- andi  $t0, $t0, 0x03FF
emit(0x29080190)              -- slti  $t0, $t0, 400
emit(0x24090100)              -- li    $t1, 256
emit_beq(8, 0, "store_center")
emit(0x00000000)              -- nop
emit(0x240900A0)              -- li    $t1, 160
label("store_center")
emit(0x3C088020)              -- lui   $t0, 0x8020
emit(0xAD090404)              -- sw    $t1, 0x0404($t0)
emit_j("exit_addprim")
emit(0x00000000)              -- nop

-- --- ОБРАБОТКА МЕЛКИХ СПРАЙТОВ (320px и буквы) ---
label("handle_small_sprt")
emit(0x3C0B8020)              -- lui   $t3, 0x8020
emit(0x8D6B0404)              -- lw    $t3, 0x0404($t3)
emit(0x84A80008)              -- lh    $t0, 8($a1)
emit(0x84AC000A)              -- lh    $t4, 10($a1)

-- Проверка на "ЗАГРУЗКА..." (320px, X > 180, Y > 200) -> правый край
emit(0x240D00A0)              -- li    $t5, 160
emit_bne(11, 13, "sprt_center")
emit(0x290D00B5)              -- slti  $t5, $t0, 181
emit_bne(13, 0, "sprt_center")
emit(0x298D00C9)              -- slti  $t5, $t4, 201
emit_bne(13, 0, "sprt_center")
emit(0x00000000)              -- nop
emit(0x240D0140)              -- li    $t5, 320
emit(0x01A84023)              -- subu  $t0, $t5, $t0
emit(0x24090003)              -- li    $t1, 3
emit(0x01090018)              -- mult  $t0, $t1
emit(0x00004012)              -- mflo  $t0
emit(0x00084083)              -- sra   $t0, $t0, 2
emit(0x01A84023)              -- subu  $t0, $t5, $t0
emit(0xA4A80008)              -- sh    $t0, 8($a1)
emit_j("exit_addprim")
emit(0x00000000)              -- nop

label("sprt_center")
emit(0x010B4023)              -- subu  $t0, $t0, $t3
emit(0x24090003)              -- li    $t1, 3
emit(0x01090018)              -- mult  $t0, $t1
emit(0x00004012)              -- mflo  $t0
emit(0x00084083)              -- sra   $t0, $t0, 2
emit(0x010B4021)              -- addu  $t0, $t0, $t3
emit(0xA4A80008)              -- sh    $t0, 8($a1)
emit_j("exit_addprim")
emit(0x00000000)              -- nop

-- --- ОБРАБОТКА SPRT (0x64): для 512px конвертируем в POLY_FT4, для 320px сдвигаем X ---
label("handle_sprt")
emit(0x3C0A8020)              -- lui   $t2, 0x8020
emit(0x8D4B0404)              -- lw    $t3, 0x0404($t2)
emit(0x240D0100)              -- li    $t5, 256
emit_bne(11, 13, "handle_small_sprt") -- Если 320px (центр 160), идём в безопасный сдвиг X!
emit(0x00000000)              -- nop

-- Выделяем 48 байт из кольцевого буфера 0x80300000 .. 0x80310000 (безопасная проверка sltu!)
emit(0x8D480400)              -- lw    $t0, 0x0400($t2)     ; $t0 = текущий слот
emit(0x25090030)              -- addiu $t1, $t0, 48         ; следующий слот
emit(0x3C0B8031)              -- lui   $t3, 0x8031          ; граница 0x80310000
emit(0x012B682B)              -- sltu  $t5, $t1, $t3        ; $t5 = 1 если $t1 < 0x80310000
emit_bne(13, 0, "save_ptr")
emit(0x00000000)              -- nop
emit(0x3C098030)              -- lui   $t1, 0x8030          ; сброс в начало буфера!
label("save_ptr")
emit(0xAD490400)              -- sw    $t1, 0x0400($t2)

-- Заголовок POLY_FT4 (len = 9) и код 0x2C + RGB из SPRT
emit(0x3C090900)              -- lui   $t1, 0x0900
emit(0xAC090000)              -- sw    $t1, 0($t0)
emit(0x8CA90004)              -- lw    $t1, 4($a1)
emit(0x3C0B00FF)              -- lui   $t3, 0x00FF
emit(0x356BFFFF)              -- ori   $t3, $t3, 0xFFFF
emit(0x012B4824)              -- and   $t1, $t1, $t3
emit(0x3C0B2C00)              -- lui   $t3, 0x2C00
emit(0x012B4825)              -- or    $t1, $t1, $t3
emit(0xAC090004)              -- sw    $t1, 4($t0)

-- X_left = (X - 256) * 3 / 4 + 256
emit(0x84A90008)              -- lh    $t1, 8($a1)
emit(0x84AC000A)              -- lh    $t4, 10($a1)
emit(0x2529FF00)              -- addiu $t1, $t1, -256
emit(0x240E0003)              -- li    $t6, 3
emit(0x012E0018)              -- mult  $t1, $t6
emit(0x00004812)              -- mflo  $t1
emit(0x00094883)              -- sra   $t1, $t1, 2
emit(0x25290100)              -- addiu $t1, $t1, 256        ; X_left

-- W_new = W * 3 / 4
emit(0x94AD0010)              -- lhu   $t5, 16($a1)
emit(0x01AE0018)              -- mult  $t5, $t6
emit(0x00006812)              -- mflo  $t5
emit(0x000D6883)              -- sra   $t5, $t5, 2
emit(0x012D6821)              -- addu  $t5, $t1, $t5        ; X_right
emit(0x94AE0012)              -- lhu   $t6, 18($a1)
emit(0x018E7021)              -- addu  $t6, $t4, $t6        ; Y_bottom

-- 4 вершины
emit(0xA5090008)              -- sh    $t1, 8($t0)
emit(0xA50C000A)              -- sh    $t4, 10($t0)
emit(0xA50D0010)              -- sh    $t5, 16($t0)
emit(0xA50C0012)              -- sh    $t4, 18($t0)
emit(0xA5090018)              -- sh    $t1, 24($t0)
emit(0xA50E001A)              -- sh    $t6, 26($t0)
emit(0xA50D0020)              -- sh    $t5, 32($t0)
emit(0xA50E0022)              -- sh    $t6, 34($t0)

-- UV, CLUT и TPage
emit(0x90A9000C)              -- lbu   $t1, 12($a1)
emit(0x90AC000D)              -- lbu   $t4, 13($a1)
emit(0x84AB000E)              -- lhu   $t3, 14($a1)
emit(0x8D4F0408)              -- lw    $t7, 0x0408($t2)     ; TPage
emit(0x94AD0010)              -- lhu   $t5, 16($a1)
emit(0x94AE0012)              -- lhu   $t6, 18($a1)
emit(0x012D6821)              -- addu  $t5, $t1, $t5
emit(0x25ADFFFF)              -- addiu $t5, $t5, -1
emit(0x018E7021)              -- addu  $t6, $t4, $t6
emit(0x25CEFFFF)              -- addiu $t6, $t6, -1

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

-- Подменяем указатель пакета $a1 на наш POLY_FT4 ($t0)
emit(0x01002821)              -- move  $a1, $t0
emit_j("exit_addprim")
emit(0x00000000)              -- nop

-- --- ОБРАБОТКА 2D 4-УГОЛЬНИКОВ (только если Y0 == Y1) ---
label("handle_quad")
emit(0x84A8000A)              -- lh    $t0, 10($a1)
emit(0x84A90012)              -- lh    $t1, 18($a1)
emit_bne(8, 9, "exit_addprim")
emit(0x00000000)              -- nop

emit(0x3C0B8020)              -- lui   $t3, 0x8020
emit(0x8D6B0404)              -- lw    $t3, 0x0404($t3)
emit(0x24090003)              -- li    $t1, 3

emit(0x84A80008)              -- lh    $t0, 8($a1)
emit(0x010B4023)              -- subu  $t0, $t0, $t3
emit(0x01090018)              -- mult  $t0, $t1
emit(0x00004012)              -- mflo  $t0
emit(0x00084083)              -- sra   $t0, $t0, 2
emit(0x010B4021)              -- addu  $t0, $t0, $t3
emit(0xA4A80008)              -- sh    $t0, 8($a1)
emit(0x84A80010)              -- lh    $t0, 16($a1)
emit(0x010B4023)              -- subu  $t0, $t0, $t3
emit(0x01090018)              -- mult  $t0, $t1
emit(0x00004012)              -- mflo  $t0
emit(0x00084083)              -- sra   $t0, $t0, 2
emit(0x010B4021)              -- addu  $t0, $t0, $t3
emit(0xA4A80010)              -- sh    $t0, 16($a1)
emit(0x84A80018)              -- lh    $t0, 24($a1)
emit(0x010B4023)              -- subu  $t0, $t0, $t3
emit(0x01090018)              -- mult  $t0, $t1
emit(0x00004012)              -- mflo  $t0
emit(0x00084083)              -- sra   $t0, $t0, 2
emit(0x010B4021)              -- addu  $t0, $t0, $t3
emit(0xA4A80018)              -- sh    $t0, 24($a1)
emit(0x84A80020)              -- lh    $t0, 32($a1)
emit(0x010B4023)              -- subu  $t0, $t0, $t3
emit(0x01090018)              -- mult  $t0, $t1
emit(0x00004012)              -- mflo  $t0
emit(0x00084083)              -- sra   $t0, $t0, 2
emit(0x010B4021)              -- addu  $t0, $t0, $t3
emit(0xA4A80020)              -- sh    $t0, 32($a1)
-- --- ВЫХОД В ОРИГИНАЛЬНЫЙ AddPrim (0x800BC7D8) ---
label("exit_addprim")
emit(0x3C0600FF)              -- lui   $a2, 0x00FF
emit(0x34C6FFFF)              -- ori   $a2, $a2, 0xFFFF
emit(0x0802F1F6)              -- j     0x800BC7D8
emit(0x00000000)              -- nop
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
if _G.fm3_exe_guard then _G.fm3_exe_guard:remove() end
_G.fm3_exe_guard = PCSX.Events.createEventListener('GPU::Vsync', function()
if r32(0x800BC7D0) == 0x3C0600FF then
w32(0x800BC7D0, 0x08080000)
w32(0x800BC7D4, 0x00000000)
print("[FM3-16:9] AddPrim v8 hooked cleanly!")
end
end)
print(string.format("[FM3-16:9] Universal AddPrim v8 (%d words) loaded!", #words))