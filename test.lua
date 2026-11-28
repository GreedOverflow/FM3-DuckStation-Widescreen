-- ============================================================================
-- Front Mission 3 (SLUS-010.11 RU) - AddPrim Widescreen 16:9 Hook v14
-- Синхронизация очистки карты сжатых пакетов с реальным рендером (ClearOTagR)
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

w32(0x80200404, 160) -- Центр экрана (160 или 256)
w32(0x8020040C, 1)   -- Текущий ID кадра (1..254)

local base = 0x80200000
local words = {}
local labels = {}
local fixups = {}

local function label(name) labels[name] = base + (#words) * 4 end
local function emit(word) table.insert(words, word) end
local function emit_j(t) table.insert(fixups, { idx = #words + 1, type = "j", target = t }); emit(0x08000000) end
local function emit_beq(rs, rt, t) table.insert(fixups, { idx = #words + 1, type = "beq", rs = rs, rt = rt, target = t }); emit(0x10000000) end
local function emit_bne(rs, rt, t) table.insert(fixups, { idx = #words + 1, type = "bne", rs = rs, rt = rt, target = t }); emit(0x14000000) end

local function emit_squash_x(offset)
    emit(0x84A80000 + offset)     -- lh    $t0, offset($a1)
    emit(0x010B4023)              -- subu  $t0, $t0, $t3
    emit(0x01090018)              -- mult  $t0, $t1
    emit(0x00004012)              -- mflo  $t0
    emit(0x00084083)              -- sra   $t0, $t0, 2
    emit(0x010B4021)              -- addu  $t0, $t0, $t3
    emit(0xA4A80000 + offset)     -- sh    $t0, offset($a1)
end

-- === ТОЧКА ВХОДА AddPrim ($a0 = OT, $a1 = пакет GPU) ===
emit(0x90A80007)              -- lbu   $t0, 7($a1)

-- 1. DrawAreaEnd (0xE4) -> определяем ширину экрана (320 или 512)
emit(0x240900E4)
emit_beq(8, 9, "check_res")

-- 2. Постоянная метка в карте 0x80350000 (НЕ сбрасывается на Vsync, сбрасывается только в ClearOTagR!)
emit(0x3C09001F)              -- lui   $t1, 0x001F
emit(0x3529FFFC)              -- ori   $t1, $t1, 0xFFFC
emit(0x00A94824)              -- and   $t1, $a1, $t1
emit(0x00094882)              -- srl   $t1, $t1, 2
emit(0x3C0A8035)              -- lui   $t2, 0x8035
emit(0x01495021)              -- addu  $t2, $t2, $t1
emit(0x914B0000)              -- lbu   $t3, 0($t2)
emit(0x3C0C8020)              -- lui   $t4, 0x8020
emit(0x918D040C)              -- lbu   $t5, 0x040C($t4)
emit_beq(11, 13, "exit_addprim")
emit(0x00000000)
emit(0xA14D0000)              -- sb    $t5, 0($t2)

-- 3. Фильтр примитивов
emit(0x310800FC)              -- andi  $t0, $t0, 0xFC

emit(0x24090064)              -- SPRT
emit_beq(8, 9, "handle_sprt")
emit(0x24090074)              -- SPRT_8
emit_beq(8, 9, "handle_sprt")
emit(0x2409007C)              -- SPRT_16
emit_beq(8, 9, "handle_sprt")

emit(0x24090028)              -- POLY_F4
emit_beq(8, 9, "handle_poly_f4")
emit(0x2409002C)              -- POLY_FT4 (портрет в бою, прицел!)
emit_beq(8, 9, "handle_poly_ft4")
emit(0x24090038)              -- POLY_G4
emit_beq(8, 9, "handle_poly_g4")
emit(0x2409003C)              -- POLY_GT4
emit_beq(8, 9, "handle_poly_gt4")
emit(0x00000000)
emit_j("exit_addprim")
emit(0x00000000)

-- --- ОПРЕДЕЛЕНИЕ ШИРИНЫ ЭКРАНА (0xE4) ---
label("check_res")
emit(0x94A80004)
emit(0x310803FF)
emit(0x29080190)
emit(0x24090100)
emit_beq(8, 0, "store_center")
emit(0x00000000)
emit(0x240900A0)
label("store_center")
emit(0x3C088020)
emit(0xAD090404)
emit_j("exit_addprim")
emit(0x00000000)

-- --- ОБРАБОТКА SPRT ---
label("handle_sprt")
emit(0x3C0B8020)
emit(0x8D6B0404)
emit(0x84A80008)
emit(0x84AC000A)

emit(0x240D00A0)
emit_bne(11, 13, "sprt_center")
emit(0x290D00B5)
emit_bne(13, 0, "sprt_center")
emit(0x298D00C9)
emit_bne(13, 0, "sprt_center")
emit(0x00000000)
emit(0x240D0140)
emit(0x01A84023)
emit(0x24090003)
emit(0x01090018)
emit(0x00004012)
emit(0x00084083)
emit(0x01A84023)
emit(0xA4A80008)
emit_j("exit_addprim")
emit(0x00000000)

label("sprt_center")
emit(0x010B4023)
emit(0x24090003)
emit(0x01090018)
emit(0x00004012)
emit(0x00084083)
emit(0x010B4021)
emit(0xA4A80008)
emit_j("exit_addprim")
emit(0x00000000)

-- --- POLY_F4 ---
label("handle_poly_f4")
emit(0x84A8000A)
emit(0x84A9000E)
emit_bne(8, 9, "exit_addprim")
emit(0x00000000)
emit(0x3C0B8020)
emit(0x8D6B0404)
emit(0x24090003)
emit_squash_x(8)
emit_squash_x(12)
emit_squash_x(16)
emit_squash_x(20)
emit_j("exit_addprim")
emit(0x00000000)

-- --- POLY_G4 ---
label("handle_poly_g4")
emit(0x84A8000A)
emit(0x84A90012)
emit_bne(8, 9, "exit_addprim")
emit(0x00000000)

-- --- POLY_FT4 (портрет в бою, прицел) ---
label("handle_poly_ft4")
emit(0x3C0B8020)
emit(0x8D6B0404)
emit(0x24090003)
emit_squash_x(8)
emit_squash_x(16)
emit_squash_x(24)
emit_squash_x(32)
emit_j("exit_addprim")
emit(0x00000000)

-- --- POLY_GT4 ---
label("handle_poly_gt4")
emit(0x84A8000A)
emit(0x84A90016)
emit_bne(8, 9, "exit_addprim")
emit(0x00000000)
emit(0x3C0B8020)
emit(0x8D6B0404)
emit(0x24090003)
emit_squash_x(8)
emit_squash_x(20)
emit_squash_x(32)
emit_squash_x(44)

-- --- ВЫХОД В ОРИГИНАЛЬНЫЙ AddPrim (0x800BC7D8) ---
label("exit_addprim")
emit(0x3C0600FF)
emit(0x34C6FFFF)
emit(0x0802F1F6)
emit(0x00000000)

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

-- Очищаем карту сжатых пакетов ТОЛЬКО в момент реальной очистки OT (ClearOTagR = 0x800BC780)!
local frame_id = 1
if _G.fm3_ot_bp then _G.fm3_ot_bp:remove() end
_G.fm3_ot_bp = PCSX.addBreakpoint(0x800BC780, 'Exec', 4, 'ot_clear', function()
    frame_id = (frame_id % 254) + 1
    mem[0x20040C] = frame_id
    return false
end)

if _G.fm3_exe_guard then _G.fm3_exe_guard:remove() end
_G.fm3_exe_guard = PCSX.Events.createEventListener('GPU::Vsync', function()
    if r32(0x800BC7D0) == 0x3C0600FF and r32(0x800BC7D8) == 0x3C07FF00 then
        w32(0x800BC7D0, 0x08080000)
        w32(0x800BC7D4, 0x00000000)
        print("[FM3-16:9] AddPrim v14 hooked cleanly!")
    end
end)

print(string.format("[FM3-16:9] Universal AddPrim v14 (%d words) loaded!", #words))

