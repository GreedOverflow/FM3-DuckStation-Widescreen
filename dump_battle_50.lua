-- ============================================================================
-- Front Mission 3 - Быстрый дампер 2D HUD (50 тиков Vsync + автопауза)
-- ============================================================================

local OUTPUT_FILE = "C:/FM3_Widescreen_Patch/battle_hud_50frames_clean.csv"
local MAX_FRAMES = 50

local mem = PCSX.getMemPtr()

local function r8(addr) return mem[bit.band(addr, 0x7FFFFF)] end
local function r16u(addr)
    local o = bit.band(addr, 0x7FFFFF)
    return mem[o] + mem[o+1] * 256
end
local function r16s(addr)
    local v = r16u(addr)
    return v >= 32768 and (v - 65536) or v
end
local function r32(addr)
    local o = bit.band(addr, 0x7FFFFF)
    return mem[o] + mem[o+1]*256 + mem[o+2]*65536 + mem[o+3]*16777216
end

if _G.fm3_multi_dumper then _G.fm3_multi_dumper:remove(); _G.fm3_multi_dumper = nil end

local frame_num = 0
local records = {}
local seen_primitives = {}

_G.fm3_multi_dumper = PCSX.Events.createEventListener('GPU::Vsync', function()
    frame_num = frame_num + 1

    local global_visited = {}
    local ot_count = 0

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
                    ot_count = ot_count + 1
                    cur = addr
                    local idx = 0
                    local last_tpage = 0

                    while cur and not global_visited[cur] do
                        global_visited[cur] = true
                        local t = r32(cur)
                        local l = bit.rshift(t, 24)
                        local nxt = bit.band(t, 0x00FFFFFF)

                        if l > 0 then
                            idx = idx + 1
                            local code_raw = r8(cur + 7)
                            local cmd = bit.band(code_raw, 0xFC)

                            if code_raw == 0xE1 then
                                last_tpage = bit.band(r32(cur + 4), 0xFFFF)
                            end

                            -- Фильтр только 2D-зоны (< 0x80140000)
                            if cur < 0x80140000 then
                                local ptype, x0, y0, w, h, extra = nil, 0, 0, 0, 0, ""

                                if cmd == 0x64 or cmd == 0x74 or cmd == 0x7C then
                                    ptype = (cmd == 0x64 and "SPRT") or (cmd == 0x74 and "SPRT_8") or "SPRT_16"
                                    x0, y0 = r16s(cur + 8), r16s(cur + 10)
                                    local u0, v0 = r8(cur + 12), r8(cur + 13)
                                    local clut = r16u(cur + 14)
                                    w = (cmd == 0x74 and 8) or (cmd == 0x7C and 16) or r16u(cur + 16)
                                    h = (cmd == 0x74 and 8) or (cmd == 0x7C and 16) or r16u(cur + 18)
                                    extra = string.format(";;;;;;%d;%d;0x%04X;0x%04X", u0, v0, clut, last_tpage)

                                elseif cmd == 0x60 or cmd == 0x68 or cmd == 0x70 then
                                    ptype = (cmd == 0x60 and "TILE") or (cmd == 0x68 and "TILE_1") or "TILE_8"
                                    x0, y0 = r16s(cur + 8), r16s(cur + 10)
                                    w = (cmd == 0x68 and 1) or (cmd == 0x70 and 8) or r16u(cur + 12)
                                    h = (cmd == 0x68 and 1) or (cmd == 0x70 and 8) or r16u(cur + 14)
                                    extra = string.format(";;;;;;;;;0x%04X", last_tpage)

                                elseif cmd == 0x28 or cmd == 0x38 then
                                    x0, y0 = r16s(cur + 8),  r16s(cur + 10)
                                    local x1, y1 = r16s(cur + 12), r16s(cur + 14)
                                    local x2, y2 = r16s(cur + 16), r16s(cur + 18)
                                    local x3, y3 = r16s(cur + 20), r16s(cur + 22)
                                    if math.abs(y0 - y1) <= 2 and math.abs(y2 - y3) <= 2 then
                                        ptype = (cmd == 0x28) and "POLY_F4" or "POLY_G4"
                                        w, h = x1 - x0, y2 - y0
                                        extra = string.format(";%d;%d;%d;%d;%d;%d;;;0x%04X", x1, y1, x2, y2, x3, y3, last_tpage)
                                    end

                                elseif cmd == 0x2C then
                                    x0, y0 = r16s(cur + 8),  r16s(cur + 10)
                                    local u0, v0 = r8(cur + 12),   r8(cur + 13)
                                    local clut   = r16u(cur + 14)
                                    local x1, y1 = r16s(cur + 16), r16s(cur + 18)
                                    local tp     = r16u(cur + 22)
                                    local x2, y2 = r16s(cur + 24), r16s(cur + 26)
                                    local x3, y3 = r16s(cur + 32), r16s(cur + 34)
                                    if math.abs(y0 - y1) <= 2 and math.abs(y2 - y3) <= 2 then
                                        ptype = "POLY_FT4"
                                        w, h = x1 - x0, y2 - y0
                                        extra = string.format(";%d;%d;%d;%d;%d;%d;%d;%d;0x%04X;0x%04X", x1, y1, x2, y2, x3, y3, u0, v0, clut, tp)
                                    end

                                elseif cmd == 0x40 then
                                    x0, y0 = r16s(cur + 8),  r16s(cur + 10)
                                    local x1, y1 = r16s(cur + 12), r16s(cur + 14)
                                    if y0 == y1 or x0 == x1 then
                                        ptype = "LINE_F2"
                                        w, h = x1 - x0, y1 - y0
                                        extra = string.format(";%d;%d;;;;;;;0x%04X", x1, y1, last_tpage)
                                    end
                                end

                                if ptype and x0 >= -300 and x0 <= 600 and y0 >= -300 and y0 <= 500 then
                                    local key = string.format("%08X_%02X_%d_%d_%d_%d", cur, code_raw, x0, y0, w, h)
                                    if not seen_primitives[key] then
                                        seen_primitives[key] = true
                                        local line = string.format("%d;%d;%d;0x%08X;0x%02X;%s;%d;%d;%d;%d%s",
                                            frame_num, ot_count, idx, cur, code_raw, ptype, x0, y0, w, h, extra)
                                        table.insert(records, line)
                                    end
                                end
                            end
                        end

                        if nxt == 0x00FFFFFF or nxt == 0 then break end
                        cur = bit.bor(0x80000000, nxt)
                    end
                end
            end
        end
    end

    if frame_num >= MAX_FRAMES then
        _G.fm3_multi_dumper:remove()
        _G.fm3_multi_dumper = nil

        local file, err = io.open(OUTPUT_FILE, "w")
        if not file then
            print("[Battle Dumper] Ошибка: " .. tostring(err))
            return
        end

        file:write("FirstFrame;OT_ID;Order;Prim_Addr;Code_Hex;Type;X0;Y0;W;H;X1;Y1;X2;Y2;X3;Y3;U0;V0;CLUT;TPage\n")
        for _, r in ipairs(records) do file:write(r .. "\n") end
        file:close()

        print(string.format("[Battle Dumper] Готово! %d кадров -> %d уникальных 2D-пакетов в %s", MAX_FRAMES, #records, OUTPUT_FILE))
        PCSX.pauseEmulator()
    end
end)

print("[Battle Dumper] Захват 50 тиков (без тормозов + автопауза на 50-м кадре)...")
