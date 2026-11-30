
local ffi = require("ffi")
local hw = PCSX.HWEvents
local ram = ffi.cast("uint8_t*", PCSX.getMemPtr())

print("===== FM3 RECORDER PROBE =====")

-- 1. Проверяем запись и восстановление 16 байт в конце RAM.
local testOffset = 0x7FFFE0
local saved = {}

for i = 0, 15 do
    saved[i] = tonumber(ram[testOffset + i])
end

local writeOK = true
for i = 0, 15 do
    local value = (0xA5 + i * 7) % 256
    ram[testOffset + i] = value
    if tonumber(ram[testOffset + i]) ~= value then
        writeOK = false
    end
end

-- Восстанавливаем исходные значения.
for i = 0, 15 do
    ram[testOffset + i] = saved[i]
end

print("RAM write/read test: " .. (writeOK and "PASS" or "FAIL"))

-- 2. Функции ручного запуска и остановки захвата.
_G.FM3_PROBE_START = function()
    hw.disarm()
    hw.clear()

    local ok, err = pcall(function()
        hw.arm("GPU", "DMA")
    end)

    if not ok then
        print("ARM FAILED: " .. tostring(err))
        return
    end

    print("GPU/DMA capture started.")
    print("Play for 2-5 seconds, then run FM3_PROBE_STOP().")
end

_G.FM3_PROBE_STOP = function()
    hw.disarm()

    local count = tonumber(hw.size())
    print("Captured events: " .. count)

    local wanted = math.min(count, 12)
    if wanted == 0 then
        print("No events captured.")
        return
    end

    local events, copied = hw.read(0, wanted)
    copied = tonumber(copied)

    print("First " .. copied .. " events:")
    for i = 0, copied - 1 do
        local e = events[i]
        print(string.format(
            "%02d cycle=%s pc=%08X type=%04X flags=%04X payload=%08X %08X %08X %08X",
            i,
            tostring(e.cycle),
            tonumber(e.pc),
            tonumber(e.type),
            tonumber(e.flags),
            tonumber(e.payload[0]),
            tonumber(e.payload[1]),
            tonumber(e.payload[2]),
            tonumber(e.payload[3])
        ))
    end
end

print("Probe loaded.")
print("Start: FM3_PROBE_START()")
print("Stop:  FM3_PROBE_STOP()")
print("===== READY =====")
