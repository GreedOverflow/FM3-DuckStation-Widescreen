
local ffi = require("ffi")

local hw = PCSX.HWEvents
local ram = ffi.cast("uint8_t*", PCSX.getMemPtr())
local words = ffi.cast("uint32_t*", ram)

local TARGET_FRAMES = 150
local BASE_START = 10
local BASE_END = 40
local MOVE_END = 80
local MAX_NODES = 64
local READ_CHUNK = 4096

_G.FM3_MOVE_COMPARE_ID = (_G.FM3_MOVE_COMPARE_ID or 0) + 1
local runID = _G.FM3_MOVE_COMPARE_ID

local active = true
local frame = 0
local lastEvent = 0
local totalEvents = 0
local gpuEvents = 0
local linkedEvents = 0
local invalidNodes = 0

local phases = {
    before = {},
    after = {}
}

local function getPhase(f)
    if f >= BASE_START and f <= BASE_END then
        return phases.before
    elseif f > MOVE_END then
        return phases.after
    end
    return nil
end

local function captureNode(addr, count, currentFrame)
    local phase = getPhase(currentFrame)
    if not phase then return end

    if addr < 0 or addr + 4 * (count + 1) > 0x800000 then
        invalidNodes = invalidNodes + 1
        return
    end

    if count < 1 or count > 32 then
        invalidNodes = invalidNodes + 1
        return
    end

    local index = math.floor(addr / 4)
    local header = tonumber(words[index])

    if math.floor(header / 16777216) ~= count then
        invalidNodes = invalidNodes + 1
        return
    end

    local command = tonumber(words[index + 1])
    local opcode = math.floor(command / 16777216)

    if opcode < 0x20 or opcode > 0x3F then
        return
    end

    local node = phase[addr]

    if not node then
        local total = 0
        for _ in pairs(phase) do total = total + 1 end

        if total >= MAX_NODES then return end

        node = {
            addr = addr,
            firstFrame = currentFrame,
            hits = 0
        }
        phase[addr] = node
    end

    node.lastFrame = currentFrame
    node.hits = node.hits + 1
    node.count = count
    node.opcode = opcode
    node.words = {}

    for i = 1, count do
        node.words[i] = tonumber(words[index + i])
    end
end

local function scanEvents(currentFrame)
    local available = hw.size()
    if available <= lastEvent then return end

    while lastEvent < available do
        local wanted = math.min(READ_CHUNK, available - lastEvent)
        local events, copied = hw.read(lastEvent, wanted)

        if not events or copied <= 0 then break end

        for i = 0, copied - 1 do
            local ev = events[i]
            local typ = tonumber(ev.type)

            totalEvents = totalEvents + 1

            if typ == 0x0401 then
                gpuEvents = gpuEvents + 1

                local mode = tonumber(ev.payload[1])
                if mode == 3 then
                    linkedEvents = linkedEvents + 1

                    local addr = tonumber(ev.payload[2])
                    local count = tonumber(ev.payload[3])

                    captureNode(addr, count, currentFrame)
                end
            end
        end

        lastEvent = lastEvent + copied
    end
end

local function sortedKeys(t)
    local keys = {}
    for k in pairs(t) do
        keys[#keys + 1] = k
    end
    table.sort(keys)
    return keys
end

local function sameNode(a, b)
    if not a or not b then return false end
    if a.count ~= b.count then return false end

    for i = 1, a.count do
        if a.words[i] ~= b.words[i] then
            return false
        end
    end

    return true
end

local function printNode(node, label)
    print(string.format(
        "%s @ %08X GP0=%02X words=%d hits=%d frames=%d-%d",
        label,
        node.addr,
        node.opcode,
        node.count,
        node.hits,
        node.firstFrame,
        node.lastFrame
    ))

    for i = 1, node.count do
        print(string.format(
            "  +%02X : %08X",
            (i - 1) * 4,
            node.words[i]
        ))
    end
end

local function finishCapture()
    if not active then return end
    active = false

    hw.disarm()
    scanEvents(frame)

    local before = phases.before
    local after = phases.after

    local unchanged = 0
    local changed = 0
    local added = 0
    local removed = 0

    print("")
    print("===== FM3 MOVEMENT COMPARISON =====")
    print("Frames: " .. frame)
    print("Events: " .. totalEvents)
    print("GPU commands: " .. gpuEvents)
    print("Linked-list commands: " .. linkedEvents)
    print("Invalid/overwritten nodes: " .. invalidNodes)
    print("")

    print("BEFORE unique nodes: " .. #sortedKeys(before))
    print("AFTER unique nodes: " .. #sortedKeys(after))
    print("")

    print("===== CHANGED / NEW / REMOVED NODES =====")

    for _, addr in ipairs(sortedKeys(before)) do
        local a = before[addr]
        local b = after[addr]

        if not b then
            removed = removed + 1
            printNode(a, "REMOVED")
            print("")
        elseif sameNode(a, b) then
            unchanged = unchanged + 1
        else
            changed = changed + 1
            printNode(a, "BEFORE")
            printNode(b, "AFTER")
            print("")
        end
    end

    for _, addr in ipairs(sortedKeys(after)) do
        if not before[addr] then
            added = added + 1
            printNode(after[addr], "NEW")
            print("")
        end
    end

    print("===== SUMMARY =====")
    print("Unchanged addresses: " .. unchanged)
    print("Changed packets: " .. changed)
    print("New addresses: " .. added)
    print("Removed addresses: " .. removed)
    print("===== END COMPARISON =====")

    print("[FM3 COMPARE] Capture complete. Emulator will pause now.")
    PCSX.pauseEmulator()
end

local listener

listener = PCSX.Events.createEventListener("GPU::Vsync", function()
    if not active or _G.FM3_MOVE_COMPARE_ID ~= runID then
        return
    end

    PCSX.nextTick(function()
        if not active or _G.FM3_MOVE_COMPARE_ID ~= runID then
            return
        end

        frame = frame + 1
        scanEvents(frame)

        if frame == BASE_END then
            print("")
            print("[FM3 COMPARE] BASELINE CAPTURED.")
            print("[FM3 COMPARE] MOVE ONE CELL NOW.")
            print("[FM3 COMPARE] Then do not touch anything.")
            print("")
        elseif frame == MOVE_END then
            print("[FM3 COMPARE] Movement window ended.")
            print("[FM3 COMPARE] Capturing stationary post-move state.")
        end

        if frame % 25 == 0 then
            print(string.format(
                "[FM3 COMPARE] Frames: %d/%d",
                frame,
                TARGET_FRAMES
            ))
        end

        if frame >= TARGET_FRAMES then
            finishCapture()
        end
    end)
end)

_G.FM3_MOVE_COMPARE_LISTENER = listener

hw.disarm()
hw.clear()
hw.arm("GPU", "DMA")

print("[FM3 COMPARE] GPU/DMA capture armed.")
print("[FM3 COMPARE] First 40 frames: do not move.")
print("[FM3 COMPARE] At frame 40: move Wanzer exactly one cell.")
print("[FM3 COMPARE] After movement: do not touch anything.")
print("[FM3 COMPARE] Target: 150 VSync frames.")
print("[FM3 COMPARE] Resume emulator now.")
