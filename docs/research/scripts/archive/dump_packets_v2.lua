
local ffi = require("ffi")
local hw = PCSX.HWEvents
local ram = ffi.cast("uint8_t*", PCSX.getMemPtr())
local words = ffi.cast("uint32_t*", ram)

local total = tonumber(hw.size())
local seen = {}
local dumped = 0

print("===== FM3 DMA PACKETS V2 =====")

for first = 0, total - 1, 4096 do
    local wanted = math.min(4096, total - first)
    local events, copied = hw.read(first, wanted)

    for i = 0, tonumber(copied) - 1 do
        local e = events[i]

        if tonumber(e.type) == 0x0401
        and tonumber(e.payload[1]) == 3 then

            local addr = tonumber(e.payload[2])
            local count = tonumber(e.payload[3])

            if addr >= 4 and addr + 4 * (count + 1) < 0x800000
            and count > 0 and count <= 32
            and not seen[addr] then

                local header = tonumber(words[addr / 4])
                local headerCount = bit.band(
                    bit.rshift(header, 24), 0xFF
                )

                if headerCount == count then
                    seen[addr] = true
                    dumped = dumped + 1

                    print("")
                    print(string.format(
                        "NODE %02d @ %08X header=%08X count=%d next=%06X",
                        dumped, addr, header, count,
                        bit.band(header, 0xFFFFFF)
                    ))

                    -- Читаем заголовок и ВСЕ следующие GPU-слова.
                    for w = 0, count do
                        local a = addr + w * 4
                        print(string.format(
                            "  %08X : %08X",
                            a, tonumber(words[a / 4])
                        ))
                    end
                end

                if dumped >= 16 then break end
            end
        end
    end

    if dumped >= 16 then break end
end

print("")
print("Nodes dumped: " .. dumped)
print("===== COMPLETE =====")
