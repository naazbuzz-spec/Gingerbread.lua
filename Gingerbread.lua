
-- Gingerbread Scanner v2
-- Kingdom of Essentia Tycoon

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")

local Player = Players.LocalPlayer

local GUI = Instance.new("ScreenGui")
GUI.Name = "GingerbreadScanner"
GUI.ResetOnSpawn = false
GUI.Parent = Player:WaitForChild("PlayerGui")

local Frame = Instance.new("Frame")
Frame.Size = UDim2.fromOffset(270, 300)
Frame.Position = UDim2.new(0.5, -135, 0.4, 0)
Frame.BackgroundColor3 = Color3.fromRGB(40, 25, 40)
Frame.BorderSizePixel = 0
Frame.Parent = GUI

local Corner = Instance.new("UICorner")
Corner.CornerRadius = UDim.new(0, 12)
Corner.Parent = Frame

-- Draggable GUI
local dragging = false
local dragStart, startPos

local function update(input)
    local delta = input.Position - dragStart
    Frame.Position = UDim2.new(
        startPos.X.Scale,
        startPos.X.Offset + delta.X,
        startPos.Y.Scale,
        startPos.Y.Offset + delta.Y
    )
end

Frame.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
    or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = Frame.Position
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if dragging and (
        input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch
    ) then
        update(input)
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
    or input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end)

local function button(text, y, height)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, -16, 0, height)
    b.Position = UDim2.fromOffset(8, y)
    b.BackgroundColor3 = Color3.fromRGB(145, 65, 120)
    b.TextColor3 = Color3.new(1, 1, 1)
    b.TextSize = 15
    b.Text = text
    b.Parent = Frame

    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 7)
    c.Parent = b

    return b
end

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, 0, 0, 35)
Title.BackgroundTransparency = 1
Title.Text = "GINGERBREAD SCANNER"
Title.TextColor3 = Color3.new(1,1,1)
Title.TextSize = 17
Title.Parent = Frame

local Scan = button("SCAN NEARBY OBJECTS", 42, 35)

local Results = Instance.new("TextLabel")
Results.Size = UDim2.new(1, -16, 0, 170)
Results.Position = UDim2.fromOffset(8, 84)
Results.BackgroundColor3 = Color3.fromRGB(25, 20, 30)
Results.TextColor3 = Color3.new(1,1,1)
Results.TextSize = 12
Results.TextWrapped = true
Results.TextYAlignment = Enum.TextYAlignment.Top
Results.TextXAlignment = Enum.TextXAlignment.Left
Results.Text = "Stand near Gingerbread and press SCAN."
Results.Parent = Frame

local Close = button("CLOSE", 260, 30)

local function scan()
    local character = Player.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")

    if not root then return end

    local candidates = {}

    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("Model") or obj:IsA("BasePart") then
            local part = obj:IsA("Model")
                and obj.PrimaryPart
                or obj

            if part then
                local distance = (part.Position - root.Position).Magnitude

                if distance <= 60 then
                    local name = obj.Name:lower()
                    local named = name:find("ginger")
                        or name:find("cookie")
                        or name:find("collect")

                    local orange = false
                    if part:IsA("BasePart") then
                        local c = part.Color
                        orange = c.R > 0.65
                            and c.G > 0.15
                            and c.G < 0.65
                            and c.B < 0.3
                    end

                    if named or orange then
                        table.insert(candidates,
                            string.format("%s | %.1f studs | %s",
                            obj:GetFullName(),
                            distance,
                            named and "NAME MATCH" or "COLOUR MATCH"))
                    end
                end
            end
        end
    end

    local output = "SCAN RESULTS:\n"
    for i = 1, math.min(#candidates, 12) do
        output = output .. "\n" .. i .. ". " .. candidates[i]
    end

    if #candidates == 0 then
        output = output .. "\nNo candidates found."
    end

    Results.Text = output
end

Scan.MouseButton1Click:Connect(scan)

Close.MouseButton1Click:Connect(function()
    GUI:Destroy()
end)
