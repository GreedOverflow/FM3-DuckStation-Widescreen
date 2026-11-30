
local hw = PCSX.HWEvents
local total = tonumber(hw.size())
local chunkSize = 4096

local types = {}
local modes = {}
local opcodes = {}
local pcs = {}
local dmaSamples = {}
local dmaStarts = {}
local gpuCount = 0

print("===== FM3 TRACE ANALYSIS =====")
print("Total events: " .. total)

local function inc(t, key)
    t[key] = (t[key] or 0) + 1
end

for first = 0, total - 1, chunkSize do
    local wanted = math.min(chunkSize, total - first)
    local events, copied = hw.read(first, wanted)

    for i = 0, tonumber(copied) - 1 do
        local e = events[i]
        local typ = tonumber(e.type)
        inc(types, string.format("%04X", typ))

        if typ == 0x0401 then
            gpuCount = gpuCount + 1

            local mode = tonumber(e.payload[1])
            local word = tonumber(e.payload[0])
            local pc = tonumber(e.pc)

            inc(modes, tostring(mode))
            inc(opcodes, string.format("%02X", bit.rshift(word, 24)))
            inc(pcs, string.format("%08X", pc))

            if mode == 3 and #dmaSamples < 40 then
                dmaSamples[#dmaSamples + 1] = {
                    pc = pc,
                    word = word,
                    address = tonumber(e.payload[2]),
                    words = tonumber(e.payload[3])
                }
            end
        elseif typ == 0x0201 then
            if #dmaStarts < 40 then
                dmaStarts[#dmaStarts + 1] = {
                    channel = tonumber(e.payload[0]),
                    madr = tonumber(e.payload[1]),
                    bcr = tonumber(e.payload[2]),
                    chcr = tonumber(e.payload[3])
                }
            end
        end
    end
end

local function printSorted(title, data, limit)
    local list = {}
    for key, count in pairs(data) do
        list[#list + 1] = {key = key, count = count}
    end

    table.sort(list, function(a, b)
        return a.count > b.count
    end)

    print("")
    print("--- " .. title .. " ---")
    for i = 1, math.min(limit, #list) do
        print(string.format("%-12s %d", list[i].key, list[i].count))
    end
end

printSorted("EVENT TYPES", types, 20)
print("GPUCommand total: " .. gpuCount)
printSorted("GPU ARRIVAL MODES", modes, 10)
printSorted("GPU COMMAND OPCODES", opcodes, 20)
printSorted("GPU COMMAND PCs", pcs, 15)

print("")
print("--- FIRST LINKED-LIST GPU COMMANDS ---")
for i, s in ipairs(dmaSamples) do
    print(string.format(
        "%02d PC=%08X GP0=%08X RAM=%08X WORDS=%d",
        i, s.pc, s.word, s.address, s.words
    ))
end

print("")
print("--- FIRST DMA STARTS ---")
for i, s in ipairs(dmaStarts) do
    print(string.format(
        "%02d CH=%d MADR=%08X BCR=%08X CHCR=%08X",
        i, s.channel, s.madr, s.bcr, s.chcr
    ))
end

print("===== ANALYSIS COMPLETE =====")
