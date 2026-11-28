-- ============================================================================
-- Front Mission 3 (SLUS-010.11 RU) - Universal AddPrim Widescreen 16:9 Hook v5
-- ============================================================================

local mem = PCSX.getMemPtr()

local function w32(addr, val)
    local o = bit.band(addr, 0x7FFFFF)
    mem[o]   = bit.band(val, 0xFF)
    mem[o+1] = bit.band(bit.rshift(val, 8), 0xFF)
    mem[o+2] = bit.band(bit.rshift(val, 16), 0xFF)
    mem[o+3] = bit.band(bit.rshift(val, 24), 0xFF)
end

-- Мини-компоновщик с авто-расчётом адресов меток (исключает ошибки смещений!)
local base = 0x80200000
local words = {}
local labels = {}
local fixups = {}

local function label(name)
    labels[name] = base + (#words) * 4
end

local function emit(word)
    table.insert(words, word)
end

local function emit_j(target_label)
    table.insert(fixups, { idx = #words + 1, type = "j", target = target_label })
    emit(0x08000000)
end

local function emit_beq(rs, rt, target_label)
    table.insert(fixups, { idx = #words + 1, type = "beq", rs = rs, rt = rt, target = target_label })
    emit(0x10000000)
end

local function emit_bne(rs, rt, target_label)
    table.insert(fixups, { idx = #words + 1, type = "bne", rs = rs, rt = rt, target = target_label })
    emit(0x14000000)
end

-- === КОД ПЕРЕХВАТЧИКА AddPrim ===
-- Вход: $a0 = OT, $a1 = пакет GPU. Используем только $t0, $t1, $t2, $t3.

-- Читаем байт команды GPU (смещение +7 в пакете $a1)
emit(0x90A80007)              -- lbu   $t0, 7($a1)
emit(0x310800FC)              -- andi  $t0, $t0, 0xFC

-- 1. Проверка на SPRT (0x64, 0x74, 0x7C)
emit(0x24090064)              -- li    $t1, 0x64
emit_beq(8, 9, "handle_sprt")
emit(0x24090074)              -- li    $t1, 0x74
emit_beq(8, 9, "handle_sprt")
emit(0x2409007C)              -- li    $t1, 0x7C
emit_beq(8, 9, "handle_sprt")

-- 2. Проверка на 4-угольники POLY_F4 (0x28), POLY_FT4 (0x2C), POLY_G4 (0x38), POLY_GT4 (0x3C)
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

-- --- ОБРАБОТКА SPRT (центрируем X для 320px) ---
label("handle_sprt")
emit(0x84A80008)              -- lh    $t0, 8($a1)
emit(0x2508FF60)              -- addiu $t0, $t0, -160
emit(0x24090003)              -- li    $t1, 3
emit(0x01090018)              -- mult  $t0, $t1
emit(0x00004012)              -- mflo  $t0
emit(0x00084083)              -- sra   $t0, $t0, 2
emit(0x250800A0)              -- addiu $t0, $t0, 160
emit(0xA4A80008)              -- sh    $t0, 8($a1)
emit_j("exit_addprim")
emit(0x00000000)              -- nop

-- --- ОБРАБОТКА 2D 4-УГОЛЬНИКОВ (только если Y0 == Y1, чтобы не трогать 3D!) ---
label("handle_quad")
emit(0x84A8000A)              -- lh    $t0, 10($a1) (Y0)
emit(0x84A90012)              -- lh    $t1, 18($a1) (Y1)
emit_bne(8, 9, "exit_addprim")
emit(0x24090003)              -- li    $t1, 3 (в delay slot!)

-- X0 (+8)
emit(0x84A80008)              -- lh    $t0, 8($a1)
emit(0x2508FF60)              -- addiu $t0, $t0, -160
emit(0x01090018)              -- mult  $t0, $t1
emit(0x00004012)              -- mflo  $t0
emit(0x00084083)              -- sra   $t0, $t0, 2
emit(0x250800A0)              -- addiu $t0, $t0, 160
emit(0xA4A80008)              -- sh    $t0, 8($a1)

-- X1 (+16)
emit(0x84A80010)              -- lh    $t0, 16($a1)
emit(0x2508FF60)              -- addiu $t0, $t0, -160
emit(0x01090018)              -- mult  $t0, $t1
emit(0x00004012)              -- mflo  $t0
emit(0x00084083)              -- sra   $t0, $t0, 2
emit(0x250800A0)              -- addiu $t0, $t0, 160
emit(0xA4A80010)              -- sh    $t0, 16($a1)

-- X2 (+24)
emit(0x84A80018)              -- lh    $t0, 24($a1)
emit(0x2508FF60)              -- addiu $t0, $t0, -160
emit(0x01090018)              -- mult  $t0, $t1
emit(0x00004012)              -- mflo  $t0
emit(0x00084083)              -- sra   $t0, $t0, 2
emit(0x250800A0)              -- addiu $t0, $t0, 160
emit(0xA4A80018)              -- sh    $t0, 24($a1)

-- X3 (+32) — ВАЖНО: смещение 32 = 0x0020!
emit(0x84A80020)              -- lh    $t0, 32($a1)
emit(0x2508FF60)              -- addiu $t0, $t0, -160
emit(0x01090018)              -- mult  $t0, $t1
emit(0x00004012)              -- mflo  $t0
emit(0x00084083)              -- sra   $t0, $t0, 2
emit(0x250800A0)              -- addiu $t0, $t0, 160
emit(0xA4A80020)              -- sh    $t0, 32($a1)

-- --- ВОЗВРАТ В ОРИГИНАЛЬНЫЙ AddPrim (0x800BC7D8) ---
label("exit_addprim")
emit(0x3C0600FF)              -- lui   $a2, 0x00FF
emit(0x34C6FFFF)              -- ori   $a2, $a2, 0xFFFF
emit(0x0802F1F6)              -- j     0x800BC7D8
emit(0x00000000)              -- nop

-- Разрешаем все метки автоматически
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

-- Ставим перехват в начало AddPrim (0x800BC7D0)
w32(0x800BC7D0, 0x08080000)   -- j 0x80200000
w32(0x800BC7D4, 0x00000000)   -- nop

print(string.format("[FM3-16:9] Universal AddPrim v5 compiled (%d words) and active!", #words))
