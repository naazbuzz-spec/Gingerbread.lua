-- Gingerbread Collector | Kingdom of Essentia Tycoon

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")

local Player = Players.LocalPlayer
local Enabled, Mode, Alive = false, "Walk", true
local SkipSky = false
local SKY_HEIGHT = 25 -- studs above the lowest gingerbread counts as "sky"
local Skip = setmetatable({}, { __mode = "k" }) -- target -> time it can be retried

local RETRY_AFTER = 60  -- seconds before the same character can be tried again
local WALK_TIMEOUT = 30 -- seconds before giving up on one character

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
Frame.Size = UDim2.new(0, 210, 0, 238)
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
local Sky = makeButton("Sky ones: collect", 166)
local Status = makeLabel("Idle", 204, 28, 12)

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
local function isPlayerThing(obj)
    while obj and obj ~= Workspace do
        if obj:IsA("Model") and Players:GetPlayerFromCharacter(obj) then return true end
        obj = obj.Parent
    end
    return false
end

local function findTargets()
    local found = {}
    local folder = Workspace:FindFirstChild("Christmas Event")
    if not folder then return found end
    for _, obj in ipairs(folder:GetChildren()) do
        if obj.Name == "Gingerbread" and obj:IsA("BasePart") and obj.Transparency < 1 then
            table.insert(found, obj)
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
    return target -- each Gingerbread is a single MeshPart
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

    while Alive and Enabled and target.Parent and target.Transparency < 1 and os.clock() - started < WALK_TIMEOUT do
        if Player.Character ~= char or not root.Parent or hum.Health <= 0 then return end
        local part = getTouchPart(target)
        if not part or not part.Parent then break end

        if Mode == "Teleport" then
            -- hold on the target so you do not fall off before it registers
            for step = 1, 15 do
                if not (Enabled and root.Parent and part.Parent and part.Transparency < 1) then break end
                local bob = (step % 2 == 0) and 0.5 or -0.5
                root.CFrame = CFrame.new(part.Position + Vector3.new(0, bob, 0))
                root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
                if step % 5 == 0 then touch(root, part) end
                task.wait(0.1)
            end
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
    if Enabled then
        local gone = not target.Parent or target.Transparency >= 1
        Skip[target] = os.clock() + (gone and RETRY_AFTER or 10)
    end
end

local function nearestTarget()
    local targets = findTargets()
    local _, root = getCharacter()
    if not root then return nil end
    local best, bestDistance
    local ground = math.huge
    for _, target in ipairs(targets) do ground = math.min(ground, target.Position.Y) end
    for _, target in ipairs(targets) do
        local tooHigh = SkipSky and target.Position.Y > ground + SKY_HEIGHT
        if target.Parent and not tooHigh and os.clock() >= (Skip[target] or 0) then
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

Sky.MouseButton1Click:Connect(function()
    SkipSky = not SkipSky
    Sky.Text = SkipSky and "Sky ones: skip" or "Sky ones: collect"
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
                    Status.Text = "Collecting... " .. #findTargets() .. " found"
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
