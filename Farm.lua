-- Gingerbread Pine Farm | Kingdom of Essentia Tycoon
local SEED = "Gingerbread Pine" -- changes to whichever seed you hold
local KEEP = 5 -- Auto Buy only buys while you have fewer seeds than this

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local Player = Players.LocalPlayer
local Remotes = game:GetService("ReplicatedStorage"):WaitForChild("RemoteEvents", 10)
if not Remotes then return warn("[Farm] RemoteEvents not found") end

local function fire(name, ...)
    local remote = Remotes:FindFirstChild(name)
    if remote then remote:FireServer(...) else warn("[Farm] missing " .. name) end
end

local on = { Buy = false, Sow = false, Harvest = false, Clear = false, AFK = true }
local alive, connections = true, {}

---------------- GUI ----------------
local parent = Player:WaitForChild("PlayerGui")
pcall(function() parent = gethui() end)
local old = parent:FindFirstChild("PineFarm")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "PineFarm", false, 999
gui.Parent = parent

local frame = Instance.new("Frame")
frame.Size = UDim2.new(0, 180, 0, 270)
frame.Position = UDim2.new(0.65, 0, 0.2, 0)
frame.BackgroundColor3 = Color3.fromRGB(25, 45, 30)
frame.Parent = gui

local function make(class, text, y)
    local b = Instance.new(class)
    b.Size = UDim2.new(1, -12, 0, 30)
    b.Position = UDim2.new(0, 6, 0, y)
    b.BackgroundColor3 = Color3.fromRGB(50, 100, 60)
    b.TextColor3 = Color3.new(1, 1, 1)
    b.TextSize = 14
    b.Text = text
    b.Parent = frame
    return b
end

local title = make("TextLabel", "Pine Farm (drag)", 4)
title.Active = true

local function toggle(key, label, y)
    local b = make("TextButton", "", y)
    local function show() b.Text = label .. ": " .. (on[key] and "ON" or "OFF") end
    show()
    b.MouseButton1Click:Connect(function() on[key] = not on[key]; show() end)
end

toggle("Buy", "Auto Buy", 36)
toggle("Sow", "Auto Sow", 68)
toggle("Harvest", "Auto Harvest", 100)
toggle("Clear", "Clear after harvest", 132)
toggle("AFK", "Anti-AFK", 164)
local close = make("TextButton", "Close", 200)
local status = make("TextLabel", "Idle", 234)
status.TextSize, status.TextWrapped = 11, true

local drag, from, start
title.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.Touch
        or i.UserInputType == Enum.UserInputType.MouseButton1 then
        drag, from, start = i, i.Position, frame.Position
    end
end)
table.insert(connections, UIS.InputChanged:Connect(function(i)
    if drag and (i == drag or i.UserInputType == Enum.UserInputType.MouseMovement) then
        local d = i.Position - from
        frame.Position = UDim2.new(start.X.Scale, start.X.Offset + d.X, start.Y.Scale, start.Y.Offset + d.Y)
    end
end))
table.insert(connections, UIS.InputEnded:Connect(function(i)
    if i == drag or i.UserInputType == Enum.UserInputType.MouseButton1 then drag = nil end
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
    for _, c in ipairs(connections) do c:Disconnect() end
    gui:Destroy()
end
close.MouseButton1Click:Connect(stop)

---------------- FARM ----------------
local function findTool(name)
    for _, holder in ipairs({ Player:FindFirstChild("Backpack"), Player.Character }) do
        local tool = holder and holder:FindFirstChild(name)
        if tool then return tool end
    end
end

local myTycoon
local function getTycoon()
    if myTycoon and myTycoon.Parent then return myTycoon end
    local root = Player.Character and Player.Character:FindFirstChild("HumanoidRootPart")
    local nearest, best = nil, 150
    for _, t in ipairs(workspace:GetChildren()) do
        if t.Name:match("^Tycoon%d+$") then
            for _, d in ipairs(t:GetDescendants()) do
                -- a crop with your user id proves this tycoon is yours
                if d:GetAttribute("OwnerId") == Player.UserId then
                    myTycoon = t
                    return t
                end
                -- otherwise use the closest plot cell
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

local function goTo(cell)
    local char = Player.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return false end
    root.CFrame = CFrame.new(cell.Position + Vector3.new(0, 3, 0))
    task.wait(0.2)
    return true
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

local function harvest()
    for _, field in ipairs(getFields()) do
        local cells = cellsByIndex(field)
        for _, crop in ipairs(field:GetChildren()) do
            if not (alive and on.Harvest) then return end
            local index = crop:GetAttribute("CellIndex")
            local started = crop:GetAttribute("GrowthStartTime")
            local duration = crop:GetAttribute("GrowthDuration")
            local ready = crop:GetAttribute("CanHarvest") == true
                or (started and duration and os.time() - started >= duration)
            local cell = index and cells[index]
            if crop:IsA("Model") and ready and goTo(cell or crop:GetPivot()) then
                local scythe = findTool("Scythe")
                local hum = Player.Character:FindFirstChildOfClass("Humanoid")
                if scythe and hum then hum:EquipTool(scythe) end
                fire("HarvestEvent", crop)
                if on.Clear and cell then
                    fire("UprootEvent", field, cell.CFrame * CFrame.Angles(0, math.pi / 2, 0), index)
                end
                task.wait(0.4)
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
            if not seed or seed:GetAttribute("amount") == 0 then return end
            if cell:GetAttribute("Occupied") ~= true and goTo(cell) then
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
    if amount < KEEP then fire("BuySeedEvent", SEED) end
end

task.spawn(function()
    while alive and gui.Parent do
        local ok, err = pcall(function()
            local held = Player.Character and Player.Character:FindFirstChildOfClass("Tool")
            if held and held:GetAttribute("amount") and held.Name ~= "Aqua" and held.Name ~= "Sprout" then
                SEED = held.Name
            end
            title.Text = SEED
            if on.Buy then buy() end
            if on.Harvest then harvest() end
            if on.Sow then sow() end
            local fields, cells, crops = getFields(), 0, 0
            for _, f in ipairs(fields) do
                for _ in pairs(cellsByIndex(f)) do cells = cells + 1 end
                for _, c in ipairs(f:GetChildren()) do
                    if c:GetAttribute("CropId") then crops = crops + 1 end
                end
            end
            local seed = findTool(SEED)
            status.Text = "plots " .. #fields .. " cells " .. cells .. " crops " .. crops
                .. " seeds " .. tostring(seed and seed:GetAttribute("amount") or 0)
        end)
        if not ok then
            warn("[Farm] " .. tostring(err))
            status.Text = tostring(err)
        end
        task.wait(1.5)
    end
    stop()
end)
