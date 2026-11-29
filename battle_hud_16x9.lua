-- ============================================================================
-- Front Mission 3 (SLUS-010.11 PSCD RU) - Widescreen 16:9 Battle HUD (Vsync)
-- Модификация сформированных пакетов в OT перед отрисовкой GPU
-- ============================================================================

local mem = PCSX.getMemPtr()

local function r8(addr) return mem[bit.band(addr, 0x7FFFFF)] end
local function r16u(addr)
    local o = bit.band(addr, 0x7FFFFF)
    return mem[o] + mem[o + 1] * 256
end
local function r16s(addr)
    local v = r16u(addr)
    return v >= 32768 and (v - 65536) or v
end
local function r32(addr)
    local o = bit.band(addr, 0x7FFFFF)
    return mem[o] + mem[o + 1] * 256 + mem[o + 2] * 65536 + mem[o + 3] * 16777216
end
local function w16(addr, val)
    local o = bit.band(addr, 0x7FFFFF)
    local v = bit.band(math.floor(val + 0.5), 0xFFFF)
    mem[o] = bit.band(v, 0xFF)
    mem[o + 1] = bit.rshift(v, 8)
end

-- Очищаем старые хуки и брейкпоинты
if _G.fm3_hud_bp then _G.fm3_hud_bp:remove(); _G.fm3_hud_bp = nil end
if _G.tmp_bp then _G.tmp_bp:remove(); _G.tmp_bp = nil end
if _G.fm3_hud_vsync then _G.fm3_hud_vsync:remove(); _G.fm3_hud_vsync = nil end

local cache = {}

local function scale_x_center(x)
    return math.floor((x - 160) * 3 / 4 + 160 + 0.5)
end

local function scale_w(w)
    if w == 0 then return 0 end
    local sign = w < 0 and -1 or 1
    local aw = math.abs(w)
    local nw = math.floor(aw * 3 / 4 + 0.5)
    if nw < 1 then nw = 1 end
    return nw * sign
end

local function classify_packet(addr, y0)
    -- 1. Иконка цели над юнитом (3D-привязка)
    if addr >= 0x800E5770 and addr <= 0x800E57F0 then
        return "3d"
    end

    -- 2. Основной боевой HUD обоих буферов (тактика, статус, диалоги)
    if addr >= 0x8012B020 and addr <= 0x8013EC00 then
        if (addr >= 0x8012B350 and addr <= 0x8012B6F0) or
           (addr >= 0x80131340 and addr <= 0x80133150) then
            return "3d"
        end
        if y0 < 160 and (
           (addr >= 0x80139DF0 and addr <= 0x8013A3F0) or
           (addr >= 0x8013DDF0 and addr <= 0x8013E3F0)) then
            return "3d"
        end
        return "hud"
    end

    -- 3. Баннеры смены хода и фазы
    if addr >= 0x801E7800 and addr <= 0x801E9100 then
        return "hud"
    end

    -- 4. Скошенные шкалы HP в фазе анимации дуэли
    if addr >= 0x801F0F00 and addr <= 0x801F2B00 then
        if y0 >= 180 and y0 <= 230 then
            return "hud"
        end
    end

    return nil
end

local function patch_packet(addr)
    local code_raw = r8(addr + 7)
    local cmd = bit.band(code_raw, 0xFC)

    if cmd ~= 0x64 and cmd ~= 0x74 and cmd ~= 0x7C and
       cmd ~= 0x60 and cmd ~= 0x68 and cmd ~= 0x70 and
       cmd ~= 0x28 and cmd ~= 0x38 and cmd ~= 0x2C and cmd ~= 0x40 then
        return
    end

    local x0 = r16s(addr + 8)
    local y0 = r16s(addr + 10)

    if x0 < -220 or x0 > 384 or y0 < 0 or y0 > 256 then return end

    local mode = classify_packet(addr, y0)
    if not mode then return end

    local w1 = r32(addr + 8)
    local w2 = r32(addr + 12)
    local w3 = r32(addr + 16)
    local w4 = r32(addr + 24)

    local c = cache[addr]
    if c and c.code == code_raw and c.w1 == w1 and c.w2 == w2 and c.w3 == w3 and c.w4 == w4 then
        return
    end

    if cmd == 0x64 or cmd == 0x74 or cmd == 0x7C then
        if mode == "hud" then
            w16(addr + 8, scale_x_center(x0))
            if cmd == 0x64 then
                w16(addr + 16, scale_w(r16s(addr + 16)))
            end
        else
            if cmd == 0x64 then
                w16(addr + 16, scale_w(r16s(addr + 16)))
            end
        end

    elseif cmd == 0x60 or cmd == 0x68 or cmd == 0x70 then
        if mode == "hud" then
            w16(addr + 8, scale_x_center(x0))
            if cmd == 0x60 then
                w16(addr + 12, scale_w(r16s(addr + 12)))
            end
        else
            if cmd == 0x60 then
                local w = r16s(addr + 12)
                local nw = scale_w(w)
                w16(addr + 8, x0 + math.floor((w - nw) / 2))
                w16(addr + 12, nw)
            end
        end

    elseif cmd == 0x28 or cmd == 0x38 then
        if mode == "hud" then
            w16(addr + 8,  scale_x_center(x0))
            w16(addr + 12, scale_x_center(r16s(addr + 12)))
            w16(addr + 16, scale_x_center(r16s(addr + 16)))
            w16(addr + 20, scale_x_center(r16s(addr + 20)))
        end

    elseif cmd == 0x2C then
        local x1 = r16s(addr + 16)
        local x2 = r16s(addr + 24)
        local x3 = r16s(addr + 32)
        if mode == "hud" then
            w16(addr + 8,  scale_x_center(x0))
            w16(addr + 16, scale_x_center(x1))
            w16(addr + 24, scale_x_center(x2))
            w16(addr + 32, scale_x_center(x3))
        else
            local cx = (x0 + x1) / 2
            w16(addr + 8,  cx + (x0 - cx) * 3 / 4)
            w16(addr + 16, cx + (x1 - cx) * 3 / 4)
            w16(addr + 24, cx + (x2 - cx) * 3 / 4)
            w16(addr + 32, cx + (x3 - cx) * 3 / 4)
        end

    elseif cmd == 0x40 then
        if mode == "hud" then
            w16(addr + 8,  scale_x_center(x0))
            w16(addr + 12, scale_x_center(r16s(addr + 12)))
        end
    end

    cache[addr] = {
        code = code_raw,
        w1 = r32(addr + 8),
        w2 = r32(addr + 12),
        w3 = r32(addr + 16),
        w4 = r32(addr + 24)
    }
end

_G.fm3_hud_vsync = PCSX.Events.createEventListener('GPU::Vsync', function()
    local global_visited = {}

    for addr = 0x800D0000, 0x80140000, 4 do
        if not global_visited[addr] then
            local tag = r32(addr)
            local len = bit.rshift(tag, 24)
            local next_ptr = bit.band(tag, 0x00FFFFFF)

            if len == 0 and next_ptr >= 0x010000 and next_ptr <= 0x7FFFFC then
                local cur = bit.bor(0x80000000, next_ptr)
                local steps = 0
                local prims = 0
                local local_vis = { [addr] = true }

                while steps < 2000 and not local_vis[cur] do
                    local_vis[cur] = true
                    local t = r32(cur)
                    local l = bit.rshift(t, 24)
                    local nxt = bit.band(t, 0x00FFFFFF)
                    if l > 0 and l <= 16 then prims = prims + 1 end
                    if nxt == 0x00FFFFFF or nxt == 0 then break end
                    if nxt < 0x010000 or nxt > 0x7FFFFC then prims = 0; break end
                    cur = bit.bor(0x80000000, nxt)
                    steps = steps + 1
                end

                if prims >= 5 then
                    cur = addr
                    while cur and not global_visited[cur] do
                        global_visited[cur] = true
                        local t = r32(cur)
                        local l = bit.rshift(t, 24)
                        local nxt = bit.band(t, 0x00FFFFFF)

                        if l > 0 then
                            patch_packet(cur)
                        end

                        if nxt == 0x00FFFFFF or nxt == 0 then break end
                        cur = bit.bor(0x80000000, nxt)
                    end
                end
            end
        end
    end
end)

print("[FM3 16:9 HUD] Vsync-патчер 2D HUD активирован!")
