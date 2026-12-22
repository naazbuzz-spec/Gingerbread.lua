
-- Gingerbread Auto Collector
-- Kingdom of Essentia Tycoon

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Player = Players.LocalPlayer
local Enabled = false
local Mode = "Walk"
local Collected = {}

local GUI = Instance.new("ScreenGui")
GUI.Name = "GingerbreadCollector"
GUI.ResetOnSpawn = false

pcall(function()
    GUI.Parent = game:GetService("CoreGui")
end)

if not GUI.Parent then
    GUI.Parent = Player:WaitForChild("PlayerGui")
end

local Frame = Instance.new("Frame")
Frame.Size = UDim2.new(0, 210, 0, 150)
Frame.Position = UDim2.new(0.5, -105, 0.5, -75)
Frame.BackgroundColor3 = Color3.fromRGB(35, 25, 20)
Frame.Parent = GUI

local function makeButton(name, text, y)
    local b = Instance.new("TextButton")
    b.Name = name
    b.Size = UDim2.new(1, -20, 0, 32)
    b.Position = UDim2.new(0, 10, 0, y)
    b.Text = text
    b.TextColor3 = Color3.new(1,1,1)
    b.BackgroundColor3 = Color3.fromRGB(120, 65, 25)
    b.Parent = Frame
    return b
end

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, 0, 0, 25)
Title.Text = "Gingerbread Collector"
Title.TextColor3 = Color3.new(1,1,1)
Title.BackgroundTransparency = 1
Title.Parent = Frame

local Toggle = makeButton("Toggle", "Auto Collect: OFF", 30)
local Walk = makeButton("Walk", "Mode: Walk", 68)
local Close = makeButton("Close", "Close GUI", 106)

-- Gingerbread Name Scanner

local ScanButton = Instance.new("TextButton")
ScanButton.Size = UDim2.new(1, -20, 0, 32)
ScanButton.Position = UDim2.new(0, 10, 0, 144)
ScanButton.Text = "SCAN GINGERBREAD"
ScanButton.TextColor3 = Color3.new(1,1,1)
ScanButton.BackgroundColor3 = Color3.fromRGB(180, 100, 35)
ScanButton.Parent = Frame

ScanButton.MouseButton1Click:Connect(function()
    local character = Player.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")

    if not root then return end

    print("=== NEARBY OBJECT SCAN ===")

    local results = {}

    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("BasePart") then
            local distance = (obj.Position - root.Position).Magnitude

            if distance <= 100 then
                local name = obj.Name:lower()

                if name:find("ginger")
                or name:find("cookie")
                or name:find("collect")
                or name:find("event") then

                    table.insert(results,
                        obj:GetFullName())
                end
            end
        end
    end

    for _, name in ipairs(results) do
        print(name)
    end

    print("Found:", #results)
end)

Toggle.MouseButton1Click:Connect(function()
    Enabled = not Enabled
    Toggle.Text = Enabled and "Auto Collect: ON" or "Auto Collect: OFF"
end)

Walk.MouseButton1Click:Connect(function()
    Mode = Mode == "Walk" and "Teleport" or "Walk"
    Walk.Text = "Mode: " .. Mode
end)

Close.MouseButton1Click:Connect(function()
    Enabled = false
    GUI:Destroy()
end)

local function findGingerbread()
    local found = {}

    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("BasePart") then
            local name = obj.Name:lower()
            local c = obj.Color

            if name:find("ginger") or
            (c.R > 0.65 and c.G > 0.15
            and c.G < 0.65 and c.B < 0.3) then
                table.insert(found, obj)
            end
        end
    end

    return found
end

task.spawn(function()
    while GUI.Parent do
        task.wait(2)

        if Enabled then
            local character = Player.Character
            local root = character and character:FindFirstChild("HumanoidRootPart")
            local humanoid = character and character:FindFirstChildOfClass("Humanoid")

            if root and humanoid then
                for _, target in ipairs(findGingerbread()) do
                    if not Enabled then break end

                    if target.Parent and not Collected[target] then
                        Collected[target] = true

                        if Mode == "Teleport" then
                            root.CFrame = target.CFrame + Vector3.new(0, 3, 0)
                        else
                            humanoid:MoveTo(target.Position)
                        end

                        task.wait(2)
                    end
                end
            end
        end
    end
end)
