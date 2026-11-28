-- ============================================================================
-- Front Mission 3 (SLUS-010.11 RU) - Universal AddPrim Widescreen 16:9 Hook v7
-- Стабильная версия без переполнения буфера: сдвиг SPRT и сжатие 2D-полигонов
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

-- 0x80200404: центр экрана X (160 для 320px или 256 для 512px)
w32(0x80200404, 160)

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
-- Используем только $t0-$t5, ничего не ломаем и не трогаем $sp
emit(0x90A80007)              -- lbu   $t0, 7($a1)          ; байт команды GPU

-- 1. Проверка на DrawAreaEnd (0xE4) -> определяем ширину экрана (320 или 512)
emit(0x240900E4)              -- li    $t1, 0xE4
emit_beq(8, 9, "check_res")

-- 2. Маскируем биты текстуры/прозрачности
emit(0x310800FC)              -- andi  $t0, $t0, 0xFC

-- Проверка на SPRT (0x64), SPRT_8 (0x74), SPRT_16 (0x7C)
emit(0x24090064)              -- li    $t1, 0x64
emit_beq(8, 9, "handle_sprt")
emit(0x24090074)              -- li    $t1, 0x74
emit_beq(8, 9, "handle_sprt")
emit(0x2409007C)              -- li    $t1, 0x7C
emit_beq(8, 9, "handle_sprt")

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

-- --- ОБРАБОТКА SPRT (сдвиг X к центру 160/256; для "ЗАГРУЗКА..." - к правому краю) ---
label("handle_sprt")
emit(0x3C0B8020)              -- lui   $t3, 0x8020
emit(0x8D6B0404)              -- lw    $t3, 0x0404($t3)     ; $t3 = центр (160 или 256)
emit(0x84A80008)              -- lh    $t0, 8($a1)          ; X
emit(0x84AC000A)              -- lh    $t4, 10($a1)         ; Y

-- Проверка на "ЗАГРУЗКА..." (320px, X > 180, Y > 200) -> привязка к правому краю
emit(0x240D00A0)              -- li    $t5, 160
emit_bne(11, 13, "sprt_center")
emit(0x290D00B5)              -- slti  $t5, $t0, 181
emit_bne(13, 0, "sprt_center")
emit(0x298D00C9)              -- slti  $t5, $t4, 201
emit_bne(13, 0, "sprt_center")
emit(0x00000000)              -- nop
-- Правый край: X_new = 320 - (320 - X) * 3 / 4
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
emit(0x010B4023)              -- subu  $t0, $t0, $t3        ; X - center
emit(0x24090003)              -- li    $t1, 3
emit(0x01090018)              -- mult  $t0, $t1
emit(0x00004012)              -- mflo  $t0
emit(0x00084083)              -- sra   $t0, $t0, 2
emit(0x010B4021)              -- addu  $t0, $t0, $t3        ; + center
emit(0xA4A80008)              -- sh    $t0, 8($a1)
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
        print("[FM3-16:9] AddPrim hooked cleanly!")
    end
end)

print(string.format("[FM3-16:9] Universal AddPrim v7 (%d words) loaded!", #words))
