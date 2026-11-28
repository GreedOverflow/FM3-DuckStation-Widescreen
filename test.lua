-- ============================================================================
-- Front Mission 3 (SLUS-010.11 RU) - Widescreen 16:9 Live Patch (PCSX-Redux)
-- Требует: Configuration -> Emulation -> 8MB RAM = ON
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

-- ----------------------------------------------------------------------------
-- МОДУЛЬ 1: Конвертер SPRT -> POLY_FT4 для титульного экрана (0x80200000)
-- ----------------------------------------------------------------------------
local title_bg_code = {
    0x3C088020, -- lui   $t0, 0x8020
    0xAD1F0200, -- sw    $ra, 0x0200($t0)       ; сохраняем $ra

    -- Вычисляем адрес в буфере POLY_FT4: 0x80300000 + $s2 * 64
    0x3C088030, -- lui   $t0, 0x8030
    0x00124980, -- sll   $t1, $s2, 6
    0x01094021, -- addu  $t0, $t0, $t1          ; $t0 = наш новый пакет POLY_FT4

    -- Формируем заголовок POLY_FT4 (len = 9 слов) и код 0x2C + RGB(0x80,0x80,0x80)
    0x3C090900, -- lui   $t1, 0x0900
    0xAC090000, -- sw    $t1, 0($t0)            ; tag: len = 9
    0x3C092C80, -- lui   $t1, 0x2C80
    0x35298080, -- ori   $t1, $t1, 0x8080
    0xAC090004, -- sw    $t1, 4($t0)            ; code = 0x2C, RGB = 128,128,128

    -- Читаем X, Y, W, H из оригинального пакета SPRT ($a1)
    0x84A90008, -- lh    $t1, 8($a1)            ; X
    0x84AA000A, -- lh    $t2, 10($a1)           ; Y
    0x94AB0010, -- lhu   $t3, 16($a1)           ; W
    0x94AC0012, -- lhu   $t4, 18($a1)           ; H

    -- Сжимаем X для экрана 512px: X_new = (X - 256) * 3 / 4 + 256
    0x2529FF00, -- addiu $t1, $t1, -256
    0x240D0003, -- li    $t5, 3
    0x012D0018, -- mult  $t1, $t5
    0x00004812, -- mflo  $t1
    0x00094883, -- sra   $t1, $t1, 2
    0x25290100, -- addiu $t1, $t1, 256          ; $t1 = X_left

    -- Сжимаем ширину W_new = W * 3 / 4
    0x016D0018, -- mult  $t3, $t5
    0x00005812, -- mflo  $t3
    0x000B5883, -- sra   $t3, $t3, 2            ; $t3 = W_new
    0x012B5821, -- addu  $t3, $t1, $t3          ; $t3 = X_right
    0x014C6021, -- addu  $t4, $t2, $t4          ; $t4 = Y_bottom

    -- Записываем 4 экранные вершины (X, Y)
    0xA5090008, -- sh    $t1, 8($t0)            ; X0
    0xA50A000A, -- sh    $t2, 10($t0)           ; Y0
    0xA50B0010, -- sh    $t3, 16($t0)           ; X1
    0xA50A0012, -- sh    $t2, 18($t0)           ; Y1
    0xA5090018, -- sh    $t1, 24($t0)           ; X2
    0xA50C001A, -- sh    $t4, 26($t0)           ; Y2
    0xA50B0020, -- sh    $t3, 32($t0)           ; X3
    0xA50C0022, -- sh    $t4, 34($t0)           ; Y3

    -- Текстурные координаты U, V, CLUT и TPage
    0x90A9000C, -- lbu   $t1, 12($a1)           ; U0
    0x90AA000D, -- lbu   $t2, 13($a1)           ; V0
    0x84AB000E, -- lhu   $t3, 14($a1)           ; CLUT
    0x962C0008, -- lhu   $t4, 8($s1)            ; TPage из таблицы тайлов
    0x94AD0010, -- lhu   $t5, 16($a1)           ; W
    0x94AE0012, -- lhu   $t6, 18($a1)           ; H
    0x012D6821, -- addu  $t5, $t1, $t5
    0x25ADFFFF, -- addiu $t5, $t5, -1           ; U1 = U0 + W - 1
    0x014E7021, -- addu  $t6, $t2, $t6
    0x25CEFFFF, -- addiu $t6, $t6, -1           ; V1 = V0 + H - 1

    0xA109000C, -- sb    $t1, 12($t0)           ; U0
    0xA10A000D, -- sb    $t2, 13($t0)           ; V0
    0xA50B000E, -- sh    $t3, 14($t0)           ; CLUT
    0xA10D0014, -- sb    $t5, 20($t0)           ; U1
    0xA10A0015, -- sb    $t2, 21($t0)           ; V0
    0xA50C0016, -- sh    $t4, 22($t0)           ; TPage
    0xA109001C, -- sb    $t1, 28($t0)           ; U0
    0xA10E001D, -- sb    $t6, 29($t0)           ; V1
    0xA10D0024, -- sb    $t5, 36($t0)           ; U1
    0xA10E0025, -- sb    $t6, 37($t0)           ; V1

    -- Подменяем $a1 на наш POLY_FT4 и вызываем AddPrim (0x800BC7D0)
    0x01002821, -- move  $a1, $t0
    0x0C02F1F4, -- jal   0x800BC7D0
    0x00000000, -- nop

    -- Восстанавливаем $ra и возвращаемся в цикл (0x8014D498)
    0x3C088020, -- lui   $t0, 0x8020
    0x8D1F0200, -- lw    $ra, 0x0200($t0)
    0x08053526, -- j     0x8014D498
    0x00000000  -- nop
}

-- Загружаем машинный код в 0x80200000
for i, v in ipairs(title_bg_code) do
    w32(0x80200000 + (i - 1) * 4, v)
end

-- Удаляем старый слушатель при перезапуске скрипта и ставим свежий авто-инжектор
if _G.fm3_ws_hook then
    _G.fm3_ws_hook:remove()
end

_G.fm3_ws_hook = PCSX.Events.createEventListener('GPU::Vsync', function()
    -- Автоматически ставим хук на титульный оверлей при его загрузке
    if r32(0x8014D490) == 0x0C02F1F4 then
        w32(0x8014D490, 0x08080000)
        print("[FM3-16:9] Title screen overlay hooked!")
    end
end)

print("[FM3-16:9] test.lua loaded successfully!")
