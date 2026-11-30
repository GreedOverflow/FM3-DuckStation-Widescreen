
local ffi = require("ffi")

local hw = PCSX.HWEvents
local ram = ffi.cast("uint8_t*", PCSX.getMemPtr())
local words = ffi.cast("uint32_t*", ram)

-- НАСТРОЙКИ
local TARGET_FRAMES = 150
local MAX_NODES = 24
local MAX_WORDS = 32
local READ_CHUNK = 4096

-- Защита от повторного запуска
_G.FM3_CAPTURE_RUN_ID = (_G.FM3_CAPTURE_RUN_ID or 0) + 1
local runID = _G.FM3_CAPTURE_RUN_ID

local active = true
local frame = 0
local lastEvent = 0
local gpuEvents = 0
local linkedEvents = 0
local invalidNodes = 0

local nodes = {}
local nodeByAddress = {}
local opcodeCounts = {}

local function log(s)
    print("[FM3 CAPTURE] " .. s)
end

-- Сохраняем содержимое DMA-узла в Lua-память.
-- Только полигональные команды GP0 0x20-0x3F.
local function captureNode(addr, count, currentFrame)
    if addr < 4 or addr + 4 * (count + 1) >= 0x800000 then
        invalidNodes = invalidNodes + 1
        return
    end

    if count < 1 or count > MAX_WORDS then
        return
    end

    local index = math.floor(addr / 4)
    local header = tonumber(words[index])
    local headerCount = math.floor(header / 16777216)

    if headerCount ~= count then
        invalidNodes = invalidNodes + 1
        return
    end

    local command = tonumber(words[index + 1])
    local opcode = math.floor(command / 16777216)

    if opcode < 0x20 or opcode > 0x3F then
        return
    end

    opcodeCounts[opcode] = (opcodeCounts[opcode] or 0) + 1

    local existing = nodeByAddress[addr]
    local node

    if existing then
        node = nodes[existing]
    elseif #nodes < MAX_NODES then
        node = {
            addr = addr,
            firstFrame = currentFrame,
            lastFrame = currentFrame,
            words = {}
        }

        nodes[#nodes + 1] = node
        nodeByAddress[addr] = #nodes
    else
        return
    end

    node.lastFrame = currentFrame
    node.count = count
    node.opcode = opcode

    -- Заголовок + все GPU-слова.
    for w = 0, count do
        node.words[w + 1] = tonumber(words[index + w])
    end
end

-- Читаем только новые события с момента предыдущего VSync.
local function scanEvents()
    local total = tonumber(hw.size())

    while lastEvent < total do
        local wanted = math.min(READ_CHUNK, total - lastEvent)
        local events, copied = hw.read(lastEvent, wanted)
        copied = tonumber(copied)

        if copied <= 0 then
            break
        end

        for i = 0, copied - 1 do
            local e = events[i]

            if tonumber(e.type) == 0x0401 then
                gpuEvents = gpuEvents + 1

                if tonumber(e.payload[1]) == 3 then
                    linkedEvents = linkedEvents + 1

                    local addr = tonumber(e.payload[2])
                    local count = tonumber(e.payload[3])

                    captureNode(addr, count, frame)
                end
            end
        end

        lastEvent = lastEvent + copied
    end
end

local function finishCapture()
    if not active then return end
    active = false

    hw.disarm()

    -- Забираем события, пришедшие до последнего VSync.
    scanEvents()

    PCSX.pauseEmulator()

    log("CAPTURE COMPLETE")
    log("Frames: " .. frame)
    log("Events: " .. tonumber(hw.size()))
    log("GPU commands: " .. gpuEvents)
    log("Linked-list commands: " .. linkedEvents)
    log("Invalid or overwritten nodes: " .. invalidNodes)
    log("Unique polygon nodes: " .. #nodes)

    print("")
    print("===== POLYGON OPCODE COUNTS =====")

    for opcode, count in pairs(opcodeCounts) do
        print(string.format("GP0 %02X : %d", opcode, count))
    end

    print("")
    print("===== CAPTURED DMA NODES =====")

    for i, node in ipairs(nodes) do
        print("")
        print(string.format(
            "NODE %02d @ %08X GP0=%02X words=%d frames=%d-%d",
            i,
            node.addr,
            node.opcode,
            node.count,
            node.firstFrame,
            node.lastFrame
        ))

        for w = 1, #node.words do
            print(string.format(
                "  %08X : %08X",
                node.addr + (w - 1) * 4,
                node.words[w]
            ))
        end
    end

    print("")
    log("EMULATOR SHOULD NOW BE PAUSED.")
    print("===== END OF CAPTURE =====")
end

-- Создаём VSync listener.
local listener = PCSX.Events.createEventListener(
    "GPU::Vsync",
    function()
        if not active or _G.FM3_CAPTURE_RUN_ID ~= runID then
            return
        end

        PCSX.nextTick(function()
            if not active or _G.FM3_CAPTURE_RUN_ID ~= runID then
                return
            end

            frame = frame + 1
            scanEvents()

            if frame % 25 == 0 then
                log("Frames captured: " .. frame .. "/" .. TARGET_FRAMES)
            end

            if frame >= TARGET_FRAMES then
                finishCapture()
            end
        end)
    end
)

-- Сбрасываем старую трассу и включаем новую.
hw.disarm()
hw.clear()

local ok, err = pcall(function()
    hw.arm("GPU", "DMA")
end)

if not ok then
    active = false
    log("ERROR: cannot arm GPU/DMA: " .. tostring(err))
    return
end

_G.FM3_CAPTURE_LISTENER = listener
_G.FM3_CAPTURE_ACTIVE = true

log("GPU/DMA capture armed.")
log("Target: " .. TARGET_FRAMES .. " VSync frames.")
log("Resume emulator now. Do not move the Wanzer.")
log("The script will stop and pause automatically.")
