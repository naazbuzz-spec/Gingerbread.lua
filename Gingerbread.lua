
-- Gingerbread Collector v3
-- Experimental colour filter

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local UIS = game:GetService("UserInputService")

local Player = Players.LocalPlayer
local Enabled = false
local Mode = "Walk"

local GUI = Instance.new("ScreenGui")
GUI.Name = "GingerbreadCollector"
GUI.ResetOnSpawn = false
GUI.Parent = Player:WaitForChild("PlayerGui")

local Frame = Instance.new("Frame")
Frame.Size = UDim2.fromOffset(220, 145)
Frame.Position = UDim2.new(0.5, -110, 0.4, 0)
Frame.BackgroundColor3 = Color3.fromRGB(40, 20, 45)
Frame.Parent = GUI

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, 0, 0, 30)
Title.Text = "GINGERBREAD COLLECTOR"
Title.TextColor3 = Color3.new(1,1,1)
Title.BackgroundTransparency = 1
Title.Parent = Frame

local function makeButton(text, y)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, -16, 0, 30)
    b.Position = UDim2.fromOffset(8, y)
    b.Text = text
    b.TextColor3 = Color3.new(1,1,1)
    b.BackgroundColor3 = Color3.fromRGB(160, 60, 120)
    b.Parent = Frame
    return b
end

local Toggle = makeButton("Auto Collect: OFF", 35)
local ModeButton = makeButton("Mode: Walk", 70)
local Close = makeButton("Close", 105)

Toggle.MouseButton1Click:Connect(function()
    Enabled = not Enabled
    Toggle.Text = Enabled and "Auto Collect: ON" or "Auto Collect: OFF"
end)

ModeButton.MouseButton1Click:Connect(function()
    Mode = Mode == "Walk" and "Teleport" or "Walk"
    ModeButton.Text = "Mode: " .. Mode
end)

Close.MouseButton1Click:Connect(function()
    Enabled = false
    GUI:Destroy()
end)

-- Drag GUI
local dragging, dragStart, startPos

Frame.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
    or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = Frame.Position
    end
end)

UIS.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
    or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        Frame.Position = UDim2.new(
            startPos.X.Scale, startPos.X.Offset + delta.X,
            startPos.Y.Scale, startPos.Y.Offset + delta.Y
        )
    end
end)

UIS.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
    or input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end)

local function isGingerbread(part)
    local c = part.Color
    local size = part.Size

    local brightOrange =
        c.R > 0.85 and
        c.G > 0.20 and c.G < 0.55 and
        c.B < 0.18

    local notFloor =
        size.X < 8 and
        size.Y < 8 and
        size.Z < 8

    return brightOrange and notFloor
end

task.spawn(function()
    while GUI.Parent do
        task.wait(1.5)

        if Enabled then
            local character = Player.Character
            local root = character and character:FindFirstChild("HumanoidRootPart")
            local humanoid = character and character:FindFirstChildOfClass("Humanoid")

            if root and humanoid then
                local nearest, nearestDistance

                for _, part in ipairs(Workspace:GetDescendants()) do
                    if part:IsA("BasePart") and isGingerbread(part) then
                        local distance = (part.Position - root.Position).Magnitude

                        if distance <= 100 and
                        (not nearestDistance or distance < nearestDistance) then
                            nearest = part
                            nearestDistance = distance
                        end
                    end
                end

                if nearest then
                    if Mode == "Teleport" then
                        root.CFrame = nearest.CFrame + Vector3.new(0, 3, 0)
                    else
                        humanoid:MoveTo(nearest.Position)
                    end
                    task.wait(2)
                end
            end
        end
    end
end)
