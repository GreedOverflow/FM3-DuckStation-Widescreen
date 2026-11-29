-- ============================================================================
-- Front Mission 3 - Дампер боевого HUD (50 тиков Vsync)
-- Захватывает SPRT, POLY_F4/FT4/G4/GT4, TILE и LINE_F2
-- ============================================================================

local OUTPUT_FILE = "C:/FM3_Widescreen_Patch/battle_hud_50frames.csv"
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

_G.fm3_multi_dumper = PCSX.Events.createEventListener('GPU::Vsync', function()
    frame_num = frame_num + 1

    local global_visited = {}
    local ot_count = 0

    for addr = 0x800D0000, 0x801FF000, 4 do
        if not global_visited[addr] then
            local tag = r32(addr)
            local len = bit.rshift(tag, 24)
            local next_ptr = bit.band(tag, 0x00FFFFFF)

            if len == 0 and next_ptr >= 0x010000 and next_ptr <= 0x7FFFFC then
                local cur = bit.bor(0x80000000, next_ptr)
                local steps = 0
                local prims = 0
                local local_vis = { [addr] = true }

                while steps < 3500 and not local_vis[cur] do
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
                            local line = nil

                            if code_raw == 0xE1 then
                                last_tpage = bit.band(r32(cur + 4), 0xFFFF)
                            end

                            if cmd == 0x64 or cmd == 0x74 or cmd == 0x7C then
                                local ptype = (cmd == 0x64 and "SPRT") or (cmd == 0x74 and "SPRT_8") or "SPRT_16"
                                local x0, y0 = r16s(cur + 8), r16s(cur + 10)
                                local u0, v0 = r8(cur + 12), r8(cur + 13)
                                local clut = r16u(cur + 14)
                                local w = (cmd == 0x74 and 8) or (cmd == 0x7C and 16) or r16u(cur + 16)
                                local h = (cmd == 0x74 and 8) or (cmd == 0x7C and 16) or r16u(cur + 18)
                                line = string.format("%d;%d;%d;0x%08X;0x%02X;%s;%d;%d;%d;%d;;;;;;%d;%d;0x%04X;0x%04X",
                                    frame_num, ot_count, idx, cur, code_raw, ptype, x0, y0, w, h, u0, v0, clut, last_tpage)

                            elseif cmd == 0x60 or cmd == 0x68 or cmd == 0x70 then
                                -- TILE (0x60), TILE_1 (0x68), TILE_8 (0x70) - сплошные прямоугольники без текстур (полоски HP)
                                local ptype = (cmd == 0x60 and "TILE") or (cmd == 0x68 and "TILE_1") or "TILE_8"
                                local x0, y0 = r16s(cur + 8), r16s(cur + 10)
                                local w = (cmd == 0x68 and 1) or (cmd == 0x70 and 8) or r16u(cur + 12)
                                local h = (cmd == 0x68 and 1) or (cmd == 0x70 and 8) or r16u(cur + 14)
                                line = string.format("%d;%d;%d;0x%08X;0x%02X;%s;%d;%d;%d;%d;;;;;;;;;0x%04X",
                                    frame_num, ot_count, idx, cur, code_raw, ptype, x0, y0, w, h, last_tpage)

                            elseif cmd == 0x28 then
                                local x0, y0 = r16s(cur + 8),  r16s(cur + 10)
                                local x1, y1 = r16s(cur + 12), r16s(cur + 14)
                                local x2, y2 = r16s(cur + 16), r16s(cur + 18)
                                local x3, y3 = r16s(cur + 20), r16s(cur + 22)
                                if math.abs(y0 - y1) <= 2 and math.abs(y2 - y3) <= 2 then
                                    line = string.format("%d;%d;%d;0x%08X;0x%02X;POLY_F4;%d;%d;%d;%d;%d;%d;%d;%d;%d;%d;;;0x%04X",
                                        frame_num, ot_count, idx, cur, code_raw, x0, y0, x1 - x0, y2 - y0, x1, y1, x2, y2, x3, y3, last_tpage)
                                end

                            elseif cmd == 0x2C then
                                local x0, y0 = r16s(cur + 8),  r16s(cur + 10)
                                local u0, v0 = r8(cur + 12),   r8(cur + 13)
                                local clut   = r16u(cur + 14)
                                local x1, y1 = r16s(cur + 16), r16s(cur + 18)
                                local tp     = r16u(cur + 22)
                                local x2, y2 = r16s(cur + 24), r16s(cur + 26)
                                local x3, y3 = r16s(cur + 32), r16s(cur + 34)
                                if math.abs(y0 - y1) <= 2 and math.abs(y2 - y3) <= 2 then
                                    line = string.format("%d;%d;%d;0x%08X;0x%02X;POLY_FT4;%d;%d;%d;%d;%d;%d;%d;%d;%d;%d;%d;%d;0x%04X;0x%04X",
                                        frame_num, ot_count, idx, cur, code_raw, x0, y0, x1 - x0, y2 - y0, x1, y1, x2, y2, x3, y3, u0, v0, clut, tp)
                                end

                            elseif cmd == 0x38 then
                                local x0, y0 = r16s(cur + 8),  r16s(cur + 10)
                                local x1, y1 = r16s(cur + 12), r16s(cur + 14)
                                local x2, y2 = r16s(cur + 16), r16s(cur + 18)
                                local x3, y3 = r16s(cur + 20), r16s(cur + 22)
                                if math.abs(y0 - y1) <= 2 and math.abs(y2 - y3) <= 2 then
                                    line = string.format("%d;%d;%d;0x%08X;0x%02X;POLY_G4;%d;%d;%d;%d;%d;%d;%d;%d;%d;%d;;;0x%04X",
                                        frame_num, ot_count, idx, cur, code_raw, x0, y0, x1 - x0, y2 - y0, x1, y1, x2, y2, x3, y3, last_tpage)
                                end

                            elseif cmd == 0x40 then
                                -- LINE_F2 (одиночная линия: разделители, указатели, рамки)
                                local x0, y0 = r16s(cur + 8),  r16s(cur + 10)
                                local x1, y1 = r16s(cur + 12), r16s(cur + 14)
                                if y0 == y1 or x0 == x1 then
                                    line = string.format("%d;%d;%d;0x%08X;0x%02X;LINE_F2;%d;%d;%d;%d;%d;%d;;;;;;;0x%04X",
                                        frame_num, ot_count, idx, cur, code_raw, x0, y0, x1 - x0, y1 - y0, x1, y1, last_tpage)
                                end
                            end

                            if line then table.insert(records, line) end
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

        file:write("Frame;OT_ID;Order;Prim_Addr;Code_Hex;Type;X0;Y0;W;H;X1;Y1;X2;Y2;X3;Y3;U0;V0;CLUT;TPage\n")
        for _, r in ipairs(records) do file:write(r .. "\n") end
        file:close()

        print(string.format("[Battle Dumper] Готово! Записано %d кадров (%d строк) в %s", MAX_FRAMES, #records, OUTPUT_FILE))
    end
end)

print("[Battle Dumper] Захват 50 тиков боевой сцены запущен...")
