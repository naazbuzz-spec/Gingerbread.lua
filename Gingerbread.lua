
-- Gingerbread Auto Collector
-- Kingdom of Essentia Tycoon
-- Initial detection framework

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local PathfindingService = game:GetService("PathfindingService")

local Player = Players.LocalPlayer

local Enabled = false
local Mode = "Walk"

local function getCharacter()
    return Player.Character
end

local function findGingerbread()
    local found = {}

    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("BasePart") then
            local name = obj.Name:lower()
            local color = obj.Color

            local named = name:find("gingerbread")
                or name:find("ginger")

            local orange = color.R > 0.65
                and color.G > 0.15
                and color.G < 0.65
                and color.B < 0.3

            if named or orange then
                table.insert(found, obj)
            end
        end
    end

    return found
end

local function collect(target)
    local character = getCharacter()
    if not character then return end

    local root = character:FindFirstChild("HumanoidRootPart")
    local humanoid = character:FindFirstChildOfClass("Humanoid")

    if not root or not humanoid then return end
    if not target.Parent then return end

    if Mode == "Teleport" then
        root.CFrame = target.CFrame + Vector3.new(0, 3, 0)
    else
        humanoid:MoveTo(target.Position)
        humanoid.MoveToFinished:Wait(3)
    end
end

while task.wait(2) do
    if Enabled then
        for _, target in ipairs(findGingerbread()) do
            if not Enabled then break end
            collect(target)
            task.wait(0.3)
        end
    end
end
