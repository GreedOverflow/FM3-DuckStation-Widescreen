-- ============================================================================
-- ЭТАП 1: Портреты (0x8009F478), мимика и шум (0x8009F4D8) -> POLY_FT4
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

w32(0x80200300, 0x80300000) -- Указатель кольцевого буфера POLY_FT4

local base = 0x80200040
local words = {}
local labels = {}
local fixups = {}

local function label(name) labels[name] = base + (#words) * 4 end
local function emit(word) table.insert(words, word) end
local function emit_j(t) table.insert(fixups, { idx = #words + 1, type = "j", target = t }); emit(0x08000000) end
local function emit_bne(rs, rt, t) table.insert(fixups, { idx = #words + 1, type = "bne", rs = rs, rt = rt, target = t }); emit(0x14000000) end

-- Вход из 0x8009F478 или 0x8009F4D8:
-- В delay slot выполнилось move $a1, $s0, а в $ra лежит адрес возврата (0x8009F480 или 0x8009F4E0)!
-- Просто подменяем $a1 на новый POLY_FT4 и делаем j 0x800BC7D0 ($ra остаётся нетронутым!)
emit(0x3C0A8020)              -- lui   $t2, 0x8020
emit(0x8D480300)              -- lw    $t0, 0x0300($t2)     ; $t0 = слот POLY_FT4
emit(0x25090030)              -- addiu $t1, $t0, 48
emit(0x3C0B8032)              -- lui   $t3, 0x8032          ; граница 128 КБ
emit(0x012B582B)              -- sltu  $t3, $t1, $t3
emit_bne(11, 0, "save_ptr")
emit(0x00000000)
emit(0x3C098030)              -- lui   $t1, 0x8030
label("save_ptr")
emit(0xAD490300)              -- sw    $t1, 0x0300($t2)

-- Заголовок POLY_FT4 (len=9) и код 0x2C (с сохранением полупрозрачности 0x02 из SPRT) + RGB
emit(0x3C090900)              -- lui   $t1, 0x0900
emit(0xAC090000)              -- sw    $t1, 0($t0)
emit(0x8E090004)              -- lw    $t1, 4($s0)
emit(0x3C0B02FF)              -- lui   $t3, 0x02FF
emit(0x356BFFFF)              -- ori   $t3, $t3, 0xFFFF
emit(0x012B4824)              -- and   $t1, $t1, $t3
emit(0x3C0B2C00)              -- lui   $t3, 0x2C00
emit(0x012B4825)              -- or    $t1, $t1, $t3
emit(0xAC090004)              -- sw    $t1, 4($t0)

-- X, Y, W, H из $s0 -> X_new = (X - 160)*3/4 + 160, W_new = W*3/4
emit(0x86090008)              -- lh    $t1, 8($s0)
emit(0x860C000A)              -- lh    $t4, 10($s0)
emit(0x960D0010)              -- lhu   $t5, 16($s0)
emit(0x960E0012)              -- lhu   $t6, 18($s0)

emit(0x2529FF60)              -- addiu $t1, $t1, -160
emit(0x240F0003)              -- li    $t7, 3
emit(0x012F0018)              -- mult  $t1, $t7
emit(0x00004812)              -- mflo  $t1
emit(0x00094883)              -- sra   $t1, $t1, 2
emit(0x252900A0)              -- addiu $t1, $t1, 160        ; X_left

emit(0x01AF0018)              -- mult  $t5, $t7
emit(0x00005812)              -- mflo  $t3
emit(0x000B5883)              -- sra   $t3, $t3, 2          ; W_new
emit(0x012B5821)              -- addu  $t3, $t1, $t3        ; X_right
emit(0x018E7821)              -- addu  $t7, $t4, $t6        ; Y_bottom

emit(0xA5090008)              -- sh    $t1, 8($t0)
emit(0xA50C000A)              -- sh    $t4, 10($t0)
emit(0xA50B0010)              -- sh    $t3, 16($t0)
emit(0xA50C0012)              -- sh    $t4, 18($t0)
emit(0xA5090018)              -- sh    $t1, 24($t0)
emit(0xA50F001A)              -- sh    $t7, 26($t0)
emit(0xA50B0020)              -- sh    $t3, 32($t0)
emit(0xA50F0022)              -- sh    $t7, 34($t0)

-- UV, CLUT и TPage (8-bit = 0x0080)
emit(0x9209000C)              -- lbu   $t1, 12($s0)
emit(0x920C000D)              -- lbu   $t4, 13($s0)
emit(0x860B000E)              -- lhu   $t3, 14($s0)
emit(0x240F0080)              -- li    $t7, 0x0080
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

-- Подменяем $a1 на POLY_FT4 ($t0) и вызываем AddPrim (0x800BC7D0)
emit(0x01002821)              -- move  $a1, $t0
emit_j("0x800BC7D0")
emit(0x00000000)

for _, f in ipairs(fixups) do
    local target_addr = tonumber(f.target) or labels[f.target]
    local pc = base + (f.idx - 1) * 4
    if f.type == "j" then
        words[f.idx] = bit.bor(0x08000000, bit.band(bit.rshift(target_addr, 2), 0x03FFFFFF))
    elseif f.type == "bne" then
        local off = bit.band((target_addr - (pc + 4)) / 4, 0xFFFF)
        words[f.idx] = bit.bor(0x14000000, bit.lshift(f.rs, 21), bit.lshift(f.rt, 16), off)
    end
end

for i, v in ipairs(words) do
    w32(base + (i - 1) * 4, v)
end

-- Ставим прыжок на 0x80200040 в ОБЕ точки: основной портрет (0x8009F478) и накладки (0x8009F4D8)
w32(0x8009F478, 0x08080010)
w32(0x8009F4D8, 0x08080010)
print("[Stage 1] Both Portrait branches hooked (0x8009F478 & 0x8009F4D8)!")
