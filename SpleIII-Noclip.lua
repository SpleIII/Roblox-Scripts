-- Noclip с уведомлениями через SetCore
-- Сохраняет исходное состояние CanCollide каждой части и возвращает его при
-- выключении, чтобы персонаж после ноклипа не начинал странно ходить.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")
local localPlayer = Players.LocalPlayer

local noclipEnabled = false
local noclipConnection = nil
local originalCollide = setmetatable({}, { __mode = "k" })

local function notify(title, text)
    pcall(function()
        StarterGui:SetCore("SendNotification", {
            Title = title,
            Text = text,
            Duration = 2,
        })
    end)
end

getgenv().AddNotification = function(title, text, duration)
    pcall(function()
        StarterGui:SetCore("SendNotification", {
            Title = title,
            Text = text,
            Duration = duration or 3,
        })
    end)
end

local function applyNoclip(character)
    if not character then return end
    for _, part in ipairs(character:GetDescendants()) do
        if part:IsA("BasePart") then
            if originalCollide[part] == nil then
                originalCollide[part] = part.CanCollide
            end
            if part.CanCollide then
                part.CanCollide = false
            end
        end
    end
end

local function restoreNoclip()
    if noclipConnection then
        noclipConnection:Disconnect()
        noclipConnection = nil
    end
    for part, wasCollidable in pairs(originalCollide) do
        if part and part.Parent then
            pcall(function()
                part.CanCollide = wasCollidable
            end)
        end
    end
    originalCollide = setmetatable({}, { __mode = "k" })
end

local function toggleNoclip()
    noclipEnabled = not noclipEnabled
    if noclipEnabled then
        applyNoclip(localPlayer.Character)
        if noclipConnection then
            noclipConnection:Disconnect()
        end
        noclipConnection = RunService.Stepped:Connect(function()
            if noclipEnabled then
                applyNoclip(localPlayer.Character)
            end
        end)
        notify("✅ NoClip", "Ноклип - Включён")
    else
        restoreNoclip()
        notify("❌ NoClip", "Ноклип - Выключен")
    end
end

-- Настройка кнопки (по умолчанию N)
local bind = "N"

-- Обработчик нажатия
UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if not gameProcessed and input.KeyCode == Enum.KeyCode[bind] then
        toggleNoclip()
    end
end)
