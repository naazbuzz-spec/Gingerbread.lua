-- Gingerbread Collector + Pine Farm | Kingdom of Essentia Tycoon
-- One menu. One worker loop runs its jobs in order, so they never fight over your character.

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Player = Players.LocalPlayer

local SEED_KEEP = 5     -- Auto Buy only buys while you hold fewer seeds than this
local SKY_HEIGHT = 8    -- gingerbread more than this many studs above the lowest one is skipped
local RETRY_GONE = 60   -- seconds before a collected gingerbread is looked at again
local RETRY_MISS = 10   -- seconds before one you walked away from is tried again
local WALK_TIMEOUT = 30 -- give up on one gingerbread after this long

local on = { Collect = false, Teleport = false, Buy = false, Sow = false, Harvest = false, Clear = false, Remove = false, AFK = true }
local SEED = "Gingerbread Pine"
local alive = true
local connections = {}
local skipUntil = {}

local Remotes = ReplicatedStorage:WaitForChild("RemoteEvents", 10)
if not Remotes then return warn("[Combo] RemoteEvents not found") end

local function fire(name, ...)
    local remote = Remotes:FindFirstChild(name)
    if remote then remote:FireServer(...) end
end

local function getCharacter()
    local char = Player.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if root and hum and hum.Health > 0 then return char, root, hum end
end

local function findTool(name)
    for _, holder in ipairs({ Player:FindFirstChild("Backpack"), Player.Character }) do
        local tool = holder and holder:FindFirstChild(name)
        if tool then return tool end
    end
end

---------------- GUI ----------------
local parent = Player:WaitForChild("PlayerGui")
local okHide, hidden = pcall(gethui)
if okHide and hidden then parent = hidden end
local oldGui = parent:FindFirstChild("GingerPine")
if oldGui then oldGui:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "GingerPine", false, 999
gui.Parent = parent

local frame = Instance.new("Frame")
frame.Size = UDim2.new(0, 210, 0, 362)
frame.Position = UDim2.new(0.6, 0, 0.15, 0)
frame.BackgroundColor3 = Color3.fromRGB(30, 35, 45)
frame.Active = true
frame.Parent = gui

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 26)
title.BackgroundTransparency = 1
title.TextColor3 = Color3.new(1, 1, 1)
title.TextSize = 15
title.Text = "Gingerbread + Pine (drag me)"
title.Parent = frame

local function button(y)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, -16, 0, 28)
    b.Position = UDim2.new(0, 8, 0, y)
    b.BackgroundColor3 = Color3.fromRGB(60, 110, 70)
    b.TextColor3 = Color3.new(1, 1, 1)
    b.TextSize = 14
    b.Parent = frame
    return b
end

local function toggle(key, label, y)
    local b = button(y)
    local function show() b.Text = label .. ": " .. (on[key] and "ON" or "OFF") end
    show()
    b.MouseButton1Click:Connect(function()
        on[key] = not on[key]
        show()
    end)
end

toggle("Collect", "Auto Collect gingerbread", 30)

local modeButton = button(62)
modeButton.Text = "Collect mode: Walk"
modeButton.MouseButton1Click:Connect(function()
    on.Teleport = not on.Teleport
    modeButton.Text = "Collect mode: " .. (on.Teleport and "Teleport" or "Walk")
end)

toggle("Buy", "Auto Buy seeds", 94)
toggle("Sow", "Auto Sow", 126)
toggle("Harvest", "Auto Harvest", 158)
toggle("Clear", "Clear after harvest", 190)
toggle("Remove", "Remove other plants", 222)
toggle("AFK", "Anti-AFK", 254)

local closeButton = button(286)
closeButton.Text = "Close GUI"

local status = Instance.new("TextLabel")
status.Size = UDim2.new(1, -16, 0, 30)
status.Position = UDim2.new(0, 8, 0, 320)
status.BackgroundTransparency = 1
status.TextColor3 = Color3.new(1, 1, 1)
status.TextSize = 11
status.TextWrapped = true
status.Text = "Idle"
status.Parent = frame

-- drag by the title
local dragInput, dragStart, startPos
title.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragInput, dragStart, startPos = input, input.Position, frame.Position
    end
end)
table.insert(connections, UIS.InputChanged:Connect(function(input)
    if dragInput and (input == dragInput or input.UserInputType == Enum.UserInputType.MouseMovement) then
        local d = input.Position - dragStart
        frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X,
            startPos.Y.Scale, startPos.Y.Offset + d.Y)
    end
end))
table.insert(connections, UIS.InputEnded:Connect(function(input)
    if input == dragInput or input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragInput = nil
    end
end))

table.insert(connections, Player.Idled:Connect(function()
    if on.AFK then
        pcall(function()
            local vu = game:GetService("VirtualUser")
            vu:CaptureController()
            vu:ClickButton2(Vector2.new())
        end)
    end
end))

local function stop()
    if not alive then return end
    alive = false
    for key in pairs(on) do on[key] = false end
    for _, c in ipairs(connections) do c:Disconnect() end
    gui:Destroy()
end
closeButton.MouseButton1Click:Connect(stop)

---------------- PINE FARM ----------------
local myTycoon
local function getTycoon()
    if myTycoon and myTycoon.Parent then return myTycoon end
    local root = Player.Character and Player.Character:FindFirstChild("HumanoidRootPart")
    local nearest, best = nil, 150
    for _, t in ipairs(workspace:GetChildren()) do
        if t.Name:match("^Tycoon%d+$") then
            for _, d in ipairs(t:GetDescendants()) do
                if d:GetAttribute("OwnerId") == Player.UserId then
                    myTycoon = t
                    return t
                end
                if root and d.Name == "GridCell" and d:IsA("BasePart") then
                    local distance = (d.Position - root.Position).Magnitude
                    if distance < best then nearest, best = t, distance end
                end
            end
        end
    end
    return nearest
end

local function getFields()
    local fields, tycoon = {}, getTycoon()
    if tycoon then
        for _, d in ipairs(tycoon:GetDescendants()) do
            if d.Name == "ConveyField" then table.insert(fields, d) end
        end
    end
    return fields
end

local function cellsByIndex(field)
    local cells = {}
    local grid = field:FindFirstChild("GridOverlay")
    for _, c in ipairs(grid and grid:GetChildren() or {}) do
        if c:IsA("BasePart") and c:GetAttribute("CellIndex") then
            cells[c:GetAttribute("CellIndex")] = c
        end
    end
    return cells
end

local function goToPos(pos)
    local _, root = getCharacter()
    if not root then return false end
    root.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
    task.wait(0.2)
    return true
end

local function equipScythe()
    local _, _, hum = getCharacter()
    local scythe = findTool("Scythe")
    if hum and scythe then hum:EquipTool(scythe) end
end

local function harvest()
    for _, field in ipairs(getFields()) do
        local cells = cellsByIndex(field)
        for _, crop in ipairs(field:GetChildren()) do
            if not (alive and on.Harvest) then return end
            if crop:IsA("Model") then
                local index = crop:GetAttribute("CellIndex")
                local started = crop:GetAttribute("GrowthStartTime")
                local duration = crop:GetAttribute("GrowthDuration")
                local ready = crop:GetAttribute("CanHarvest") == true
                    or (started and duration and os.time() - started >= duration)
                local cell = index and cells[index]
                if ready and goToPos(cell and cell.Position or crop:GetPivot().Position) then
                    equipScythe()
                    fire("HarvestEvent", crop)
                    if on.Clear and cell then
                        fire("UprootEvent", field, cell.CFrame * CFrame.Angles(0, math.pi / 2, 0), index)
                    end
                    task.wait(0.4)
                end
            end
        end
    end
end

-- removes every planted crop whose name is not your seed (harvest first, so ripe ones are kept)
local function removeOthers()
    for _, field in ipairs(getFields()) do
        local cells = cellsByIndex(field)
        for _, crop in ipairs(field:GetChildren()) do
            if not (alive and on.Remove) then return end
            if crop:IsA("Model") and crop:GetAttribute("CropId") and crop.Name ~= SEED then
                local index = crop:GetAttribute("CellIndex")
                local cell = index and cells[index]
                if cell and goToPos(cell.Position) then
                    fire("UprootEvent", field, cell.CFrame * CFrame.Angles(0, math.pi / 2, 0), index)
                    task.wait(0.4)
                end
            end
        end
    end
end

local function sow()
    for _, field in ipairs(getFields()) do
        local first = findTool(SEED)
        if first then
            fire("EquipSeedEvent", first)
            task.wait(0.5)
        end
        for index, cell in pairs(cellsByIndex(field)) do
            if not (alive and on.Sow) then return end
            local seed = findTool(SEED)
            if not seed or (seed:GetAttribute("amount") or 0) <= 0 then return end
            if cell:GetAttribute("Occupied") ~= true and goToPos(cell.Position) then
                fire("EquipSeedEvent", seed)
                task.wait(0.2)
                fire("PlantEvent", field, cell.CFrame * CFrame.Angles(-math.pi, math.pi / 4, -math.pi), index)
                task.wait(0.5)
            end
        end
    end
end

local function buy()
    local seed = findTool(SEED)
    local amount = seed and seed:GetAttribute("amount") or 0
    if amount < SEED_KEEP then
        fire("BuySeedEvent", SEED)
        task.wait(1)
    end
end

-- uses the seed you are holding, unless it is a tool that is not a seed
local function updateHeldSeed()
    local held = Player.Character and Player.Character:FindFirstChildOfClass("Tool")
    if held and held:GetAttribute("amount") and held.Name ~= "Aqua" and held.Name ~= "Sprout" then
        SEED = held.Name
    end
end

---------------- GINGERBREAD ----------------
local function gingerbreadTargets()
    local found = {}
    local folder = workspace:FindFirstChild("Christmas Event")
    if folder then
        for _, obj in ipairs(folder:GetChildren()) do
            if obj.Name == "Gingerbread" and obj:IsA("BasePart") and obj.Transparency < 1 then
                table.insert(found, obj)
            end
        end
    end
    return found
end

local function nearestGingerbread()
    local _, root = getCharacter()
    if not root then return nil end
    local targets = gingerbreadTargets()
    local lowest = math.huge
    for _, t in ipairs(targets) do lowest = math.min(lowest, t.Position.Y) end
    local best, bestDistance
    for _, t in ipairs(targets) do
        if t.Position.Y <= lowest + SKY_HEIGHT and os.clock() >= (skipUntil[t] or 0) then
            local d = (t.Position - root.Position).Magnitude
            if not bestDistance or d < bestDistance then best, bestDistance = t, d end
        end
    end
    return best
end

local function touch(root, part)
    if firetouchinterest then
        pcall(function()
            firetouchinterest(root, part, 0)
            task.wait(0.05)
            firetouchinterest(root, part, 1)
        end)
    end
end

local function collectOne(target)
    local char = Player.Character
    local started = os.clock()
    while alive and on.Collect and target.Parent and target.Transparency < 1
        and os.clock() - started < WALK_TIMEOUT do
        local _, root, hum = getCharacter()
        if not root or Player.Character ~= char then return end

        if on.Teleport then
            root.CFrame = CFrame.new(target.Position + Vector3.new(0, 1, 0))
            root.AssemblyLinearVelocity = Vector3.zero
            task.wait(0.15)
        else
            hum:MoveTo(target.Position)
            task.wait(0.3)
        end

        local offset = root.Position - target.Position
        if Vector3.new(offset.X, 0, offset.Z).Magnitude < 5 and math.abs(offset.Y) < 8 then
            -- stay on it a moment so the touch registers
            for _ = 1, 5 do
                if not target.Parent then break end
                touch(root, target)
                if on.Teleport then
                    root.CFrame = CFrame.new(target.Position + Vector3.new(0, 1, 0))
                end
                task.wait(0.15)
            end
            break
        end
    end
    if target.Parent and target.Transparency < 1 then
        skipUntil[target] = os.clock() + RETRY_MISS
    else
        skipUntil[target] = os.clock() + RETRY_GONE
    end
end

---------------- MAIN LOOP ----------------
task.spawn(function()
    while alive and gui.Parent do
        local ok, err = pcall(function()
            updateHeldSeed()
            if on.Buy then buy() end
            if on.Harvest then harvest() end
            if on.Remove then removeOthers() end
            if on.Sow then sow() end
            if on.Collect then
                local target = nearestGingerbread()
                if target then
                    status.Text = "Collecting gingerbread..."
                    collectOne(target)
                else
                    status.Text = "No ground gingerbread found"
                end
            end
        end)
        if not ok then
            status.Text = "Error: " .. tostring(err):sub(1, 60)
            warn("[Combo] " .. tostring(err))
        elseif not (on.Buy or on.Harvest or on.Remove or on.Sow or on.Collect) then
            status.Text = "Idle"
        end
        task.wait(on.Collect and 0.5 or 1.5)
    end
    stop()
end)
