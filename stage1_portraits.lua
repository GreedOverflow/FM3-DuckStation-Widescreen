-- ============================================================================
-- ЭТАП 1 (v6): Портреты (SPRT -> POLY_FT4) + мимика с защитой слова 1 после AddPrim
-- ============================================================================

local mem = PCSX.getMemPtr()

local function w32(addr, val)
    local o = bit.band(addr, 0x7FFFFF)
    mem[o]   = bit.band(val, 0xFF)
    mem[o+1] = bit.band(bit.rshift(val, 8), 0xFF)
    mem[o+2] = bit.band(bit.rshift(val, 16), 0xFF)
    mem[o+3] = bit.band(bit.rshift(val, 24), 0xFF)
end

-- Откатываем старые хуки
if _G.bp_portrait then _G.bp_portrait:remove(); _G.bp_portrait = nil end
if _G.bp_portrait2 then _G.bp_portrait2:remove(); _G.bp_portrait2 = nil end
if _G.fm3_stage1_guard then _G.fm3_stage1_guard:remove(); _G.fm3_stage1_guard = nil end
w32(0x8009F478, 0x0C02F1F4)
w32(0x8009F4D8, 0x0C02F1F4)

w32(0x80200300, 0x80300000) -- Указатель кольцевого буфера POLY_FT4

local base = 0x80200040
local words = {}
local labels = {}
local fixups = {}

local function label(name) labels[name] = base + (#words) * 4 end
local function emit(word) table.insert(words, word) end
local function emit_j(addr) table.insert(fixups, { idx = #words + 1, type = "j", target = addr }); emit(0x08000000) end
local function emit_jal(addr) table.insert(fixups, { idx = #words + 1, type = "jal", target = addr }); emit(0x0C000000) end
local function emit_bne(rs, rt, t) table.insert(fixups, { idx = #words + 1, type = "bne", rs = rs, rt = rt, target = t }); emit(0x14000000) end

-- === ВЕТКА 2 (0x8009F4D8 -> возврат на 0x8009F4E0): $s0 это SPRT портрета ===
label("branch2_sprt")
-- Сохраняем ВСЕ используемые регистры на стек (64 байта)
emit(0x27BDFFC0)              -- addiu $sp, $sp, -64
emit(0xAFBF0028)              -- sw    $ra, 40($sp)
emit(0xAFA40024)              -- sw    $a0, 36($sp)
emit(0xAFA70020)              -- sw    $a3, 32($sp)
emit(0xAFA80000)              -- sw    $t0, 0($sp)
emit(0xAFA90004)              -- sw    $t1, 4($sp)
emit(0xAFAA0008)              -- sw    $t2, 8($sp)
emit(0xAFAB000C)              -- sw    $t3, 12($sp)
emit(0xAFAC0010)              -- sw    $t4, 16($sp)
emit(0xAFAD0014)              -- sw    $t5, 20($sp)
emit(0xAFAE0018)              -- sw    $t6, 24($sp)
emit(0xAFAF001C)              -- sw    $t7, 28($sp)

-- Выделяем слот в буфере 0x80300000 .. 0x80320000
emit(0x3C0A8020)              -- lui   $t2, 0x8020
emit(0x8D480300)              -- lw    $t0, 0x0300($t2)
emit(0x25090030)              -- addiu $t1, $t0, 48
emit(0x3C0B8032)              -- lui   $t3, 0x8032
emit(0x012B582B)              -- sltu  $t3, $t1, $t3
emit_bne(11, 0, "save_ptr")
emit(0x00000000)
emit(0x3C098030)              -- lui   $t1, 0x8030
label("save_ptr")
emit(0xAD490300)              -- sw    $t1, 0x0300($t2)

-- Сохраняем адрес нашего нового пакета ($t0) в слот 44($sp)
emit(0xAFA8002C)              -- sw    $t0, 44($sp)

-- Заголовок POLY_FT4 (len=9) и код 0x2C + RGB из SPRT
emit(0x3C090900)              -- lui   $t1, 0x0900
emit(0xAC090000)              -- sw    $t1, 0($t0)
emit(0x8E090004)              -- lw    $t1, 4($s0)
emit(0x3C0B02FF)              -- lui   $t3, 0x02FF
emit(0x356BFFFF)              -- ori   $t3, $t3, 0xFFFF
emit(0x012B4824)              -- and   $t1, $t1, $t3
emit(0x3C0B2C00)              -- lui   $t3, 0x2C00
emit(0x012B4825)              -- or    $t1, $t1, $t3
emit(0xAC090004)              -- sw    $t1, 4($t0)
emit(0xAFA90030)              -- sw    $t1, 48($sp)         ; сохраняем код+RGB в 48($sp)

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
emit(0x252900A0)              -- addiu $t1, $t1, 160

emit(0x01AF0018)              -- mult  $t5, $t7
emit(0x00005812)              -- mflo  $t3
emit(0x000B5883)              -- sra   $t3, $t3, 2
emit(0x012B5821)              -- addu  $t3, $t1, $t3
emit(0x018E7821)              -- addu  $t7, $t4, $t6

emit(0xA5090008)              -- sh    $t1, 8($t0)
emit(0xA50C000A)              -- sh    $t4, 10($t0)
emit(0xA50B0010)              -- sh    $t3, 16($t0)
emit(0xA50C0012)              -- sh    $t4, 18($t0)
emit(0xA5090018)              -- sh    $t1, 24($t0)
emit(0xA50F001A)              -- sh    $t7, 26($t0)
emit(0xA50B0020)              -- sh    $t3, 32($t0)
emit(0xA50F0022)              -- sh    $t7, 34($t0)

-- UV, CLUT и живой TPage из регистра $fp ($30)!
emit(0x9209000C)              -- lbu   $t1, 12($s0)
emit(0x920C000D)              -- lbu   $t4, 13($s0)
emit(0x860B000E)              -- lhu   $t3, 14($s0)
emit(0x012D6821)              -- addu  $t5, $t1, $t5
emit(0x25ADFFFF)              -- addiu $t5, $t5, -1
emit(0x018E7021)              -- addu  $t6, $t4, $t6
emit(0x25CEFFFF)              -- addiu $t6, $t6, -1

emit(0xA109000C)              -- sb    $t1, 12($t0)
emit(0xA10C000D)              -- sb    $t4, 13($t0)
emit(0xA50B000E)              -- sh    $t3, 14($t0)
emit(0xA10D0014)              -- sb    $t5, 20($t0)
emit(0xA10C0015)              -- sb    $t4, 21($t0)
emit(0xA51E0016)              -- sh    $fp, 22($t0)         ; TPage из $fp!
emit(0xA109001C)              -- sb    $t1, 28($t0)
emit(0xA10E001D)              -- sb    $t6, 29($t0)
emit(0xA10D0024)              -- sb    $t5, 36($t0)
emit(0xA10E0025)              -- sb    $t6, 37($t0)

-- Вызываем AddPrim(ot = 36($sp), prim = $t0)
emit(0x8FA40024)              -- lw    $a0, 36($sp)
emit(0x01002821)              -- move  $a1, $t0
emit_jal(0x800BC7D0)          -- jal   AddPrim
emit(0x00000000)

-- Восстанавливаем слово 1 (код 0x2C + RGB) ПОСЛЕ AddPrim!
emit(0x8FA8002C)              -- lw    $t0, 44($sp)         ; адрес нашего POLY_FT4
emit(0x8FA90030)              -- lw    $t1, 48($sp)         ; код 0x2C + RGB
emit(0xAC090004)              -- sw    $t1, 4($t0)

-- Полностью восстанавливаем все регистры со стека
emit(0x8FA80000)              -- lw    $t0, 0($sp)
emit(0x8FA90004)              -- lw    $t1, 4($sp)
emit(0x8FAA0008)              -- lw    $t2, 8($sp)
emit(0x8FAB000C)              -- lw    $t3, 12($sp)
emit(0x8FAC0010)              -- lw    $t4, 16($sp)
emit(0x8FAD0014)              -- lw    $t5, 20($sp)
emit(0x8FAE0018)              -- lw    $t6, 24($sp)
emit(0x8FAF001C)              -- lw    $t7, 28($sp)
emit(0x8FA70020)              -- lw    $a3, 32($sp)
emit(0x8FBF0028)              -- lw    $ra, 40($sp)
emit(0x27BD0040)              -- addiu $sp, $sp, 64
emit_j(0x8009F4E0)            -- j     0x8009F4E0
emit(0x00000000)

for _, f in ipairs(fixups) do
    local target_addr = type(f.target) == "number" and f.target or labels[f.target]
    local pc = base + (f.idx - 1) * 4
    if f.type == "j" then
        words[f.idx] = bit.bor(0x08000000, bit.band(bit.rshift(target_addr, 2), 0x03FFFFFF))
    elseif f.type == "jal" then
        words[f.idx] = bit.bor(0x0C000000, bit.band(bit.rshift(target_addr, 2), 0x03FFFFFF))
    elseif f.type == "bne" then
        local off = bit.band((target_addr - (pc + 4)) / 4, 0xFFFF)
        words[f.idx] = bit.bor(0x14000000, bit.lshift(f.rs, 21), bit.lshift(f.rt, 16), off)
    end
end

for i, v in ipairs(words) do
    w32(base + (i - 1) * 4, v)
end

local j_branch2 = bit.bor(0x08000000, bit.band(bit.rshift(labels["branch2_sprt"], 2), 0x03FFFFFF))
w32(0x8009F4D8, j_branch2)

print(string.format("[Stage 1 v6] Full file active at 0x%08X!", labels["branch2_sprt"]))
