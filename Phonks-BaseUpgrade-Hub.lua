-- Авто-прокачка всех предметов на базе (Jump To Steal Phonks) для кастомного сервера SpleIII.
-- Тип элемента: Toggle. Пока тумблер включён — скрипт нажимает UpgradeButton
-- у слотов, у которых текущий уровень меньше TargetLevel.
local SpleIII, task, wait, sleep, spawn, delay = ...

local CONFIG = {
    -- До какого уровня прокачивать каждый предмет.
    TargetLevel = 85,

    -- Имя базы. Если не найдено — пробуем Plot_<LocalPlayer.Name>, затем любой Plot_*.
    PlotName = "Plot_AlkashTW",

    -- Пауза между проверками после нажатия (чтобы уровень успел обновиться).
    PressCheckDelay = 0.06,
    -- Пауза между слотами.
    ClickInterval = 0.05,
    -- Пауза, если подходящих для прокачки слотов сейчас нет.
    IdleInterval = 0.5,

    Debug = false,
}

local Players = game:GetService("Players")
local VirtualInputManager = game:GetService("VirtualInputManager")
local localPlayer = Players.LocalPlayer

local function log(...)
    if CONFIG.Debug then
        print("[PhonksBaseUpgrade]", ...)
    end
end

local function getPlot()
    local candidates = {
        CONFIG.PlotName,
        "Plot_" .. localPlayer.Name,
        "Plot_" .. localPlayer.DisplayName,
    }
    for _, name in ipairs(candidates) do
        if name and name ~= "" then
            local plot = workspace:FindFirstChild(name)
            if plot then
                return plot
            end
        end
    end

    for _, child in ipairs(workspace:GetChildren()) do
        if child.Name:match("^Plot_") then
            return child
        end
    end

    return nil
end

local function getSlots(plot)
    local result = {}

    for _, desc in ipairs(plot:GetDescendants()) do
        if desc.Name == "Slots" then
            for _, slot in ipairs(desc:GetChildren()) do
                if slot.Name:match("^Slot%d+$") then
                    local upgradePart = slot:FindFirstChild("UpgradePart")
                    local upgradeGui = upgradePart and upgradePart:FindFirstChild("UpgradeGUI")
                    local button = upgradeGui and upgradeGui:FindFirstChild("UpgradeButton")
                    local levels = button and button:FindFirstChild("Levels")
                    if button and button:IsA("GuiButton") and levels and levels:IsA("TextLabel") then
                        table.insert(result, {
                            slot = slot,
                            button = button,
                            levels = levels,
                        })
                    end
                end
            end
        end
    end

    return result
end

local function parseLevel(text)
    if type(text) ~= "string" then
        return nil, nil
    end
    local current = tonumber(text:match("Level%s*(%d+)"))
    local nextLevel = tonumber(text:match(">%s*Level%s*(%d+)"))
    return current, nextLevel
end

local function getSignalFunctions(signal)
    if type(getconnections) ~= "function" then
        return nil
    end
    local ok, connections = pcall(getconnections, signal)
    if not ok or type(connections) ~= "table" then
        return nil
    end
    return connections
end

local function pressSignal(signal)
    if not signal then
        return false
    end

    if type(firesignal) == "function" then
        local ok = pcall(firesignal, signal)
        if ok then
            return true
        end
    end

    local connections = getSignalFunctions(signal)
    if connections then
        local called = false
        for _, connection in ipairs(connections) do
            local fn = connection.Function or connection["function"]
            if type(fn) == "function" then
                local ok = pcall(fn)
                if ok then
                    called = true
                end
            end
        end
        if called then
            return true
        end
    end

    return false
end

local function getButtonCenter(button)
    local ok, x, y = pcall(function()
        local pos = button.AbsolutePosition
        local size = button.AbsoluteSize
        return pos.X + size.X / 2, pos.Y + size.Y / 2
    end)
    if ok and type(x) == "number" and type(y) == "number" then
        return x, y
    end
    return nil, nil
end

local function clickViaMouse(button)
    local x, y = getButtonCenter(button)
    if not x or not y then
        return false
    end

    if type(mousemoveabs) == "function" and type(mouse1click) == "function" then
        local ok = pcall(function()
            mousemoveabs(x, y)
            task.wait(0.02)
            mouse1click()
        end)
        if ok then
            return true
        end
    end

    local ok = pcall(function()
        VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 0)
        VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 0)
    end)
    return ok
end

while SpleIII.isActive() do
    local plot = getPlot()
    if not plot then
        log("База не найдена")
        task.wait(CONFIG.IdleInterval)
    else
        local slots = getSlots(plot)
        local didWork = false

        for _, entry in ipairs(slots) do
            if not SpleIII.isActive() then
                break
            end

            if entry.button.Parent ~= nil and entry.levels.Parent ~= nil then
                local current, nextLevel = parseLevel(entry.levels.Text)
                if current and current < CONFIG.TargetLevel then
                    didWork = true
                    local beforeText = entry.levels.Text

                    pressSignal(entry.button.MouseButton1Click)
                    task.wait(CONFIG.PressCheckDelay)

                    if entry.levels.Text == beforeText then
                        -- Если сигнал не сработал — пробуем Activated и затем клик мышью.
                        pressSignal(entry.button.Activated)
                        task.wait(CONFIG.PressCheckDelay)
                    end
                    if entry.levels.Text == beforeText then
                        clickViaMouse(entry.button)
                        task.wait(CONFIG.PressCheckDelay)
                    end

                    log("Слот", entry.slot:GetFullName(), "уровень", current, "->", nextLevel)
                    task.wait(CONFIG.ClickInterval)
                end
            end
        end

        if not didWork then
            task.wait(CONFIG.IdleInterval)
        end
    end
end

-- Код после выключения тумблера.
print("[PhonksBaseUpgrade] Авто-прокачка остановлена.")
