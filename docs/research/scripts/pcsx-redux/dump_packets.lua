
local ffi = require("ffi")
local hw = PCSX.HWEvents
local ram = ffi.cast("uint8_t*", PCSX.getMemPtr())
local words = ffi.cast("uint32_t*", ram)

local total = tonumber(hw.size())
local seen = {}

print("===== FM3 DMA PACKET MEMORY DUMP =====")
print("Events: " .. total)

local dumped = 0

for first = 0, total - 1, 4096 do
    local wanted = math.min(4096, total - first)
    local events, copied = hw.read(first, wanted)

    for i = 0, tonumber(copied) - 1 do
        local e = events[i]

        if tonumber(e.type) == 0x0401
        and tonumber(e.payload[1]) == 3 then

            local addr = tonumber(e.payload[2])
            local count = tonumber(e.payload[3])

            if addr >= 4 and addr + 64 < 0x800000
            and count > 0 and count <= 32
            and not seen[addr] then

                seen[addr] = true
                dumped = dumped + 1

                print("")
                print(string.format(
                    "PACKET %02d: address=%08X words=%d",
                    dumped, addr, count
                ))

                -- Показываем слово перед адресом и до 12 слов после него.
                local start = math.floor((addr - 4) / 4)
                for w = 0, math.min(count + 1, 12) do
                    local value = tonumber(words[start + w])
                    print(string.format(
                        "  [%08X] %08X",
                        addr - 4 + w * 4, value
                    ))
                end

                if dumped >= 12 then
                    break
                end
            end
        end
    end

    if dumped >= 12 then break end
end

print("")
print("Unique packets dumped: " .. dumped)
print("===== DUMP COMPLETE =====")
