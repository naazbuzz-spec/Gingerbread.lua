-- Gingerbread Collector | Kingdom of Essentia Tycoon

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")

local Player = Players.LocalPlayer
local Enabled, Mode, Alive = false, "Walk", true
local Skip = setmetatable({}, { __mode = "k" }) -- target -> time it can be retried

local RETRY_AFTER = 60  -- seconds before the same character can be tried again
local WALK_TIMEOUT = 12 -- seconds before giving up on one character
local BLOCKED = { "house", "shop", "stall", "board", "floor", "tree", "lamp" }

---------------- GUI ----------------
local GUI = Instance.new("ScreenGui")
GUI.Name = "GingerbreadCollector"
GUI.ResetOnSpawn = false
GUI.DisplayOrder = 999

local function mount()
    local parents = {}
    pcall(function() table.insert(parents, gethui()) end)
    pcall(function() table.insert(parents, game:GetService("CoreGui")) end)
    pcall(function() table.insert(parents, Player:WaitForChild("PlayerGui", 10)) end)
    for _, parent in ipairs(parents) do
        pcall(function()
            local old = parent:FindFirstChild(GUI.Name)
            if old then old:Destroy() end
        end)
    end
    for _, parent in ipairs(parents) do
        if pcall(function() GUI.Parent = parent end) and GUI.Parent then return true end
    end
    return false
end

if not mount() then
    warn("[Gingerbread] Could not create the GUI")
    return
end

local Frame = Instance.new("Frame")
Frame.Size = UDim2.new(0, 210, 0, 204)
Frame.Position = UDim2.new(0.5, -105, 0.3, 0)
Frame.BackgroundColor3 = Color3.fromRGB(35, 25, 20)
Frame.Active = true
Frame.Parent = GUI

local function makeLabel(text, y, height, size)
    local l = Instance.new("TextLabel")
    l.Size = UDim2.new(1, 0, 0, height)
    l.Position = UDim2.new(0, 0, 0, y)
    l.BackgroundTransparency = 1
    l.TextColor3 = Color3.new(1, 1, 1)
    l.TextSize = size
    l.Text = text
    l.Parent = Frame
    return l
end

local function makeButton(text, y)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, -20, 0, 30)
    b.Position = UDim2.new(0, 10, 0, y)
    b.BackgroundColor3 = Color3.fromRGB(120, 65, 25)
    b.TextColor3 = Color3.new(1, 1, 1)
    b.TextSize = 14
    b.Text = text
    b.Parent = Frame
    return b
end

local Title = makeLabel("Gingerbread Collector", 0, 28, 15)
Title.Active = true
local Toggle = makeButton("Auto Collect: OFF", 30)
local ModeButton = makeButton("Mode: Walk", 64)
local Scan = makeButton("Scan (print to console)", 98)
local Close = makeButton("Close GUI", 132)
local Status = makeLabel("Idle", 170, 28, 12)

-- dragging (mouse and touch), by the title bar
local dragInput, dragStart, startPos
Title.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragInput, dragStart, startPos = input, input.Position, Frame.Position
    end
end)

local moveConnection = UserInputService.InputChanged:Connect(function(input)
    if not dragInput then return end
    local isTouch = dragInput.UserInputType == Enum.UserInputType.Touch
    if (isTouch and input == dragInput)
        or (not isTouch and input.UserInputType == Enum.UserInputType.MouseMovement) then
        local d = input.Position - dragStart
        Frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X,
            startPos.Y.Scale, startPos.Y.Offset + d.Y)
    end
end)

local endConnection = UserInputService.InputEnded:Connect(function(input)
    if dragInput and (input == dragInput
        or input.UserInputType == Enum.UserInputType.MouseButton1) then
        dragInput = nil
    end
end)

---------------- DETECTION ----------------
local function isOrange(color)
    local h, s, v = Color3.toHSV(color)
    return h >= 0.035 and h <= 0.11 and s >= 0.55 and v >= 0.6
end

local function isPlayerThing(obj)
    while obj and obj ~= Workspace do
        if obj:IsA("Model") and Players:GetPlayerFromCharacter(obj) then return true end
        obj = obj.Parent
    end
    return false
end

local function visibleParts(obj)
    local parts = {}
    if obj:IsA("BasePart") then table.insert(parts, obj) end
    for _, d in ipairs(obj:GetDescendants()) do
        if d:IsA("BasePart") and d.Transparency < 1 then table.insert(parts, d) end
        if #parts > 60 then break end
    end
    return parts
end

local function isGingerbread(obj)
    local name = obj.Name:lower()
    for _, word in ipairs(BLOCKED) do
        if name:find(word) then return false end
    end

    local size
    if obj:IsA("Model") then
        local _, boxSize = obj:GetBoundingBox()
        size = boxSize
    else
        size = obj.Size
    end
    -- must be roughly character sized (rejects floors and buildings)
    if size.Y < 2 or size.Y > 12 or size.X > 10 or size.Z > 10 then return false end

    local parts = visibleParts(obj)
    if #parts == 0 or #parts > 60 then return false end

    if name:find("ginger") then return true end

    -- colour match: upright, multi-part (or Humanoid) model that is mostly orange
    if not obj:IsA("Model") then return false end
    if #parts < 4 and not obj:FindFirstChildOfClass("Humanoid") then return false end
    if size.Y < math.max(size.X, size.Z) * 0.8 then return false end

    local orange, total = 0, 0
    for _, p in ipairs(parts) do
        local volume = p.Size.X * p.Size.Y * p.Size.Z
        total = total + volume
        if isOrange(p.Color) then orange = orange + volume end
    end
    return total > 0 and orange / total >= 0.5
end

local function findTargets()
    local found, taken = {}, {}
    for i, obj in ipairs(Workspace:GetDescendants()) do
        if i % 3000 == 0 then task.wait() end -- avoid freezing
        local candidate = obj:IsA("Model")
            or (obj:IsA("BasePart") and obj.Name:lower():find("ginger"))
        if candidate and obj.Parent then
            local parent, inside = obj.Parent, false
            while parent and parent ~= Workspace do
                if taken[parent] then inside = true break end
                parent = parent.Parent
            end
            if not inside then
                local ok, match = pcall(isGingerbread, obj)
                if ok and match and not isPlayerThing(obj) then
                    taken[obj] = true
                    table.insert(found, obj)
                end
            end
        end
    end
    return found
end

---------------- MOVEMENT ----------------
local function getCharacter()
    local char = Player.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if root and hum and hum.Health > 0 then return char, root, hum end
end

local function getTouchPart(target)
    local parts = visibleParts(target)
    -- include invisible hitboxes that have a touch listener
    for _, d in ipairs(target:GetDescendants()) do
        if d.Name == "TouchInterest" and d.Parent:IsA("BasePart") then
            return d.Parent
        end
    end
    if target:FindFirstChild("TouchInterest") then return target end
    if target:IsA("Model") and target.PrimaryPart then return target.PrimaryPart end
    return target:FindFirstChild("HumanoidRootPart") or parts[1]
end

local function touch(root, part)
    if firetouchinterest and part:FindFirstChild("TouchInterest") then
        pcall(function()
            firetouchinterest(root, part, 0)
            task.wait(0.1)
            firetouchinterest(root, part, 1)
        end)
    end
end

local function collect(target)
    local char, root, hum = getCharacter()
    if not char then return end
    local started, lastPos, lastCheck = os.clock(), root.Position, os.clock()

    while Alive and Enabled and target.Parent and os.clock() - started < WALK_TIMEOUT do
        if Player.Character ~= char or not root.Parent or hum.Health <= 0 then return end
        local part = getTouchPart(target)
        if not part or not part.Parent then break end

        if Mode == "Teleport" then
            root.CFrame = CFrame.new(part.Position + Vector3.new(0, 1, 0))
            task.wait(0.3)
        else
            hum:MoveTo(part.Position)
            task.wait(0.2)
        end
        if not root.Parent or not part.Parent then break end

        local offset = root.Position - part.Position
        if Vector3.new(offset.X, 0, offset.Z).Magnitude < 4 and math.abs(offset.Y) < 8 then
            touch(root, part)
            task.wait(0.5)
            break
        end

        if Mode == "Walk" and os.clock() - lastCheck > 1.5 then
            if (root.Position - lastPos).Magnitude < 2 then hum.Jump = true end
            lastPos, lastCheck = root.Position, os.clock()
        end
    end

    -- only mark it if we were not interrupted by the OFF button
    if Enabled then Skip[target] = os.clock() + RETRY_AFTER end
end

local function nearestTarget()
    local targets = findTargets()
    local _, root = getCharacter()
    if not root then return nil end
    local best, bestDistance
    for _, target in ipairs(targets) do
        if target.Parent and os.clock() >= (Skip[target] or 0) then
            local part = getTouchPart(target)
            if part then
                local distance = (part.Position - root.Position).Magnitude
                if not bestDistance or distance < bestDistance then
                    best, bestDistance = target, distance
                end
            end
        end
    end
    return best
end

---------------- BUTTONS ----------------
Toggle.MouseButton1Click:Connect(function()
    Enabled = not Enabled
    Toggle.Text = Enabled and "Auto Collect: ON" or "Auto Collect: OFF"
    if not Enabled then
        Status.Text = "Idle"
        local _, root, hum = getCharacter()
        if hum then hum:MoveTo(root.Position) end
    end
end)

ModeButton.MouseButton1Click:Connect(function()
    Mode = Mode == "Walk" and "Teleport" or "Walk"
    ModeButton.Text = "Mode: " .. Mode
end)

Scan.MouseButton1Click:Connect(function()
    local _, root = getCharacter()
    if not root then return end
    local lines = {}
    local function describe(label, obj)
        local text = label .. " " .. obj:GetFullName() .. " [" .. obj.ClassName .. "]"
        if obj:IsA("BasePart") then
            text = text .. " size=" .. tostring(obj.Size) .. " color=" .. tostring(obj.Color)
        end
        table.insert(lines, text)
    end

    -- nearby parts first: stand next to a gingerbread character before scanning
    local near = 0
    for _, p in ipairs(Workspace:GetDescendants()) do
        if p:IsA("BasePart") and not isPlayerThing(p)
            and (p.Position - root.Position).Magnitude < 12 then
            describe("NEAR", p)
            near = near + 1
            if near >= 40 then break end
        end
    end

    local targets = findTargets()
    for i = 1, math.min(#targets, 40) do describe("MATCH", targets[i]) end

    local report = table.concat(lines, "\n")
    print(report)
    local copied = setclipboard and pcall(setclipboard, report)
    Status.Text = #targets .. " matches. " .. (copied and "Copied!" or "Type /console")
end)

Close.MouseButton1Click:Connect(function()
    Alive, Enabled = false, false
    moveConnection:Disconnect()
    endConnection:Disconnect()
    GUI:Destroy()
end)

---------------- MAIN LOOP ----------------
task.spawn(function()
    while Alive and GUI.Parent do
        if Enabled then
            local ok, err = pcall(function()
                local target = nearestTarget()
                if target and Enabled then
                    Status.Text = "Going to " .. target.Name
                    collect(target)
                else
                    Status.Text = "Searching..."
                end
            end)
            if not ok then warn("[Gingerbread] " .. tostring(err)) end
        end
        task.wait(1)
    end
    -- reached if the script is run again and this GUI is replaced
    Alive, Enabled = false, false
    moveConnection:Disconnect()
    endConnection:Disconnect()
end)
