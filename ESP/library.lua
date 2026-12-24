-- esp.lua
--// Variables
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local localPlayer = Players.LocalPlayer
-- camera берём каждый кадр в updateEsp: некоторые игры подменяют CurrentCamera.
local cache = {}

--// Поиск тела игрока для игр с кастомными моделями (Minecraft-стиль и т.п.).
-- Иногда Player.Character пустой/служебный, а реальное тело — отдельная модель
-- в workspace с Humanoid, другим именем корня и без стандартной связи с игроком.
local customBodyPlayers = game:GetService("Players")
local customBodyCache = {}
local customBodyStrong = {}
local customBodyOwners = {}
local customBodyOrphans = {}
local customBodyQueued = {}
local customBodyQueue = {}
local customBodyQueueHead = 1
local customBodyQueueTail = 0
local customBodyRetry = {}
local customBodyLastPump = 0
local customBodyLastCleanup = 0
local customBodyScanQueue = {}
local customBodyScanHead = 1
local customBodyScanTail = 0
local CUSTOM_BODY_PUMP_INTERVAL = 0.05
local CUSTOM_BODY_CLEANUP_INTERVAL = 2

local CHARACTER_PARTS_CACHE_TTL = 1
local characterPartsCache = setmetatable({}, { __mode = "k" })

--// Оружие/инструменты в руках тоже являются потомками персонажа (Tool/Model).
-- Их части нельзя путать с головой/корнем тела (иначе аимбот целится в оружие).
local WEAPON_NAME_HINTS = {
    "weapon", "viewmodel", "firearm", "pistol", "rifle", "shotgun", "sniper",
    "handgun", "revolver", "carbine", "knife", "sword", "melee",
    "оружие", "оружи", "пистолет", "автомат", "винтовк", "ружь", "нож", "меч"
}
local WEAPON_EXACT_NAMES = {
    gun = true, guns = true, tool = true, tools = true, blade = true,
    weapon = true, weapons = true
}
local WEAPON_PART_HINTS = {
    "muzzle", "barrel", "magazine", "trigger", "grip", "scope", "bolt",
    "chamber", "receiver", "suppressor", "silencer", "slide", "hilt",
    "blade", "crosshair", "ammo", "handle"
}

local function isWeaponContainerName(name)
    if not name or name == "" then return false end
    local lower = string.lower(tostring(name))
    if WEAPON_EXACT_NAMES[lower] then return true end
    if lower:find("gunmodel", 1, true) or lower:find("gun_", 1, true) or lower:find("_gun", 1, true) then
        return true
    end
    for _, hint in ipairs(WEAPON_NAME_HINTS) do
        if string.find(lower, hint, 1, true) then return true end
    end
    return false
end

local function isWeaponPartName(name)
    if not name or name == "" then return false end
    local lower = string.lower(tostring(name))
    for _, hint in ipairs(WEAPON_PART_HINTS) do
        if string.find(lower, hint, 1, true) then return true end
    end
    return false
end

local function hasWeaponContainerAncestor(instance, stopAt)
    local current = instance
    local depth = 0
    while current and current ~= stopAt and depth < 12 do
        if current:IsA("Tool") or current:IsA("Accoutrement") or current:IsA("Accessory") then
            return true
        end
        if current ~= instance
            and (current:IsA("Model") or current:IsA("Folder") or current:IsA("Configuration"))
            and isWeaponContainerName(current.Name) then
            return true
        end
        current = current.Parent
        depth = depth + 1
    end
    return false
end

local function isWeaponOrAccessoryPart(part, character)
    if not part then return false end
    if hasWeaponContainerAncestor(part, character) then return true end
    if isWeaponPartName(part.Name) then return true end
    return false
end

local function isWeaponLikeModel(model)
    if not model then return false end
    if isWeaponContainerName(model.Name) then return true end
    if hasWeaponContainerAncestor(model, workspace) then return true end
    if model:FindFirstChildOfClass("Humanoid") then return false end
    local scanned, weaponParts = 0, 0
    for _, child in ipairs(model:GetChildren()) do
        scanned = scanned + 1
        if child:IsA("BasePart") and (isWeaponPartName(child.Name) or isWeaponContainerName(child.Name)) then
            weaponParts = weaponParts + 1
        elseif child:IsA("Model") and isWeaponContainerName(child.Name) then
            weaponParts = weaponParts + 1
        end
        if scanned >= 12 then break end
    end
    return scanned > 0 and weaponParts >= 2
end

local function queryCharacterParts(character)
    local root = character:FindFirstChild("HumanoidRootPart")
        or character:FindFirstChild("Torso")
        or character:FindFirstChild("UpperTorso")
        or character:FindFirstChild("RootPart")
        or character:FindFirstChild("Root")
        or character:FindFirstChild("Body")
    if not (root and root:IsA("BasePart")) then
        root = character.PrimaryPart
        if not (root and root:IsA("BasePart")) then root = nil end
    end

    local head = character:FindFirstChild("Head") or character:FindFirstChild("head")
    if not (head and head:IsA("BasePart")) then head = nil end

    local humanoid = character:FindFirstChildOfClass("Humanoid")

    if not root or not head or not humanoid then
        -- Один проход по потомкам вместо отдельных GetDescendants для корня,
        -- головы и Humanoid: раньше это вызывалось по несколько раз за кадр.
        local bestRootPart, bestRootVolume = nil, -1
        local bestHeadPart, bestHeadY = nil, -math.huge
        local scanned = 0
        for _, descendant in ipairs(character:GetDescendants()) do
            scanned = scanned + 1
            if scanned > 300 then break end
            if not isWeaponOrAccessoryPart(descendant, character) then
                if not humanoid and descendant:IsA("Humanoid") then
                    humanoid = descendant
                end
                if descendant:IsA("BasePart") then
                    if not root then
                        local lowerName = string.lower(descendant.Name)
                        if string.find(lowerName, "root", 1, true)
                            or string.find(lowerName, "hip", 1, true)
                            or string.find(lowerName, "torso", 1, true)
                            or string.find(lowerName, "body", 1, true) then
                            root = descendant
                        else
                            local volume = descendant.Size.X * descendant.Size.Y * descendant.Size.Z
                            if volume > bestRootVolume then
                                bestRootVolume = volume
                                bestRootPart = descendant
                            end
                        end
                    end
                    if not head then
                        local lowerName = string.lower(descendant.Name)
                        if string.find(lowerName, "head", 1, true) then
                            head = descendant
                        else
                            local y = descendant.Position.Y
                            if y > bestHeadY then
                                bestHeadY = y
                                bestHeadPart = descendant
                            end
                        end
                    end
                    if root and head and humanoid then break end
                end
            end
        end
        if not root then root = bestRootPart end
        if not head then head = bestHeadPart end
    end
    return root, head, humanoid
end

local function getCachedCharacterParts(character)
    if not character or not character:IsA("Model") then return nil, nil, nil end
    local now = os.clock()
    local entry = characterPartsCache[character]
    if entry and now - entry.time < CHARACTER_PARTS_CACHE_TTL then
        local root, head, humanoid = entry.root, entry.head, entry.humanoid
        if (root == nil or root.Parent) and (head == nil or head.Parent)
            and (humanoid == nil or humanoid.Parent) then
            return root, head, humanoid
        end
    end
    local root, head, humanoid = queryCharacterParts(character)
    characterPartsCache[character] = {
        root = root,
        head = head,
        humanoid = humanoid,
        time = now,
    }
    return root, head, humanoid
end

local function getCharacterHumanoid(character)
    local _, _, humanoid = getCachedCharacterParts(character)
    return humanoid
end

local function getCharacterRoot(character)
    local root = getCachedCharacterParts(character)
    return root
end

local function getCharacterHead(character)
    local _, head = getCachedCharacterParts(character)
    return head
end

-- Для ESP/аимбота достаточно корня и головы: у кастомных моделей Humanoid
-- может отсутствовать (или быть вложенным) — тогда просто не показываем HP.
local function isUsableCharacter(character)
    if not character or not character:IsA("Model") then return false end
    local root, head = getCachedCharacterParts(character)
    return root ~= nil and head ~= nil
end

local function getPlayerByValue(value)
    if value == nil then return nil end
    if typeof(value) == "Instance" then
        if value:IsA("Player") then return value end
        return nil
    end
    local text = tostring(value)
    if text == "" then return nil end
    local player = customBodyPlayers:FindFirstChild(text)
    if player and player:IsA("Player") then return player end
    local userId = tonumber(text)
    for _, candidate in ipairs(customBodyPlayers:GetPlayers()) do
        if (userId and candidate.UserId == userId)
            or candidate.Name == text
            or candidate.DisplayName == text then
            return candidate
        end
    end
    return nil
end

local function attributeKeyHintsPlayer(key)
    local lower = string.lower(tostring(key))
    return lower:find("owner", 1, true) ~= nil
        or lower:find("player", 1, true) ~= nil
        or lower:find("user", 1, true) ~= nil
        or lower:find("char", 1, true) ~= nil
        or lower:find("creator", 1, true) ~= nil
        or lower:find("controller", 1, true) ~= nil
end

local function resolvePlayerValue(value)
    if value == nil then return nil end
    if typeof(value) == "Instance" then
        if value:IsA("Player") then return value end
        return nil
    end
    local kind = typeof(value)
    if kind ~= "string" and kind ~= "number" then return nil end
    return getPlayerByValue(value)
end

local function findPlayerInAttributes(container)
    if not container then return nil end
    local ok, attrs = pcall(function()
        return container:GetAttributes()
    end)
    if not ok or type(attrs) ~= "table" then return nil end
    for key, value in pairs(attrs) do
        if typeof(value) == "Instance" and value:IsA("Player") then
            return value
        end
        if attributeKeyHintsPlayer(key) then
            local player = resolvePlayerValue(value)
            if player then return player end
        end
    end
    return nil
end

local playerModelLinks = {}
local playerModelLinksRefreshed = nil
local function refreshPlayerModelLinks()
    local now = os.clock()
    if playerModelLinksRefreshed and now - playerModelLinksRefreshed < 2 then return end
    playerModelLinksRefreshed = now
    local links = {}
    for _, player in ipairs(customBodyPlayers:GetPlayers()) do
        local okAttrs, attrs = pcall(function()
            return player:GetAttributes()
        end)
        if okAttrs and type(attrs) == "table" then
            for _, value in pairs(attrs) do
                if typeof(value) == "Instance" and not value:IsA("Player") then
                    links[value] = player
                end
            end
        end
        for _, child in ipairs(player:GetChildren()) do
            if child:IsA("ObjectValue") then
                local value = child.Value
                if typeof(value) == "Instance" and value:IsA("Model") then
                    links[value] = player
                end
            elseif child:IsA("Folder") or child:IsA("Configuration") then
                for _, sub in ipairs(child:GetChildren()) do
                    if sub:IsA("ObjectValue") then
                        local value = sub.Value
                        if typeof(value) == "Instance" and value:IsA("Model") then
                            links[value] = player
                        end
                    end
                end
            end
        end
    end
    playerModelLinks = links
end

local function getLinkedPlayer(model)
    local attrPlayer = findPlayerInAttributes(model)
    if attrPlayer then return attrPlayer end
    local humanoid = model:FindFirstChildOfClass("Humanoid")
    if humanoid then
        attrPlayer = findPlayerInAttributes(humanoid)
        if attrPlayer then return attrPlayer end
    end

    local visited = 0
    local function scanValues(container, depth)
        if depth > 2 then return nil end
        for _, child in ipairs(container:GetChildren()) do
            visited = visited + 1
            if visited > 120 then return nil end
            if child:IsA("ObjectValue") then
                local value = child.Value
                if typeof(value) == "Instance" and value:IsA("Player") then return value end
            elseif child:IsA("StringValue") or child:IsA("IntValue") or child:IsA("NumberValue") then
                local childName = string.lower(child.Name)
                local hinted = attributeKeyHintsPlayer(childName)
                    or childName:find("id", 1, true) ~= nil
                    or childName:find("name", 1, true) ~= nil
                if hinted then
                    local player = getPlayerByValue(child.Value)
                    if player then return player end
                end
            elseif depth < 2 and (child:IsA("Folder") or child:IsA("Configuration") or child:IsA("Model")) then
                local found = scanValues(child, depth + 1)
                if found then return found end
            end
        end
        return nil
    end
    local linked = scanValues(model, 0)
    if linked then return linked end

    -- Ссылка со стороны игрока (ObjectValue / атрибут), обновляется раз в 2 секунды.
    refreshPlayerModelLinks()
    linked = playerModelLinks[model]
    if linked then return linked end
    return nil
end

local function getPartNetworkOwner(part)
    if not part or not part:IsA("BasePart") then return nil end
    local ok, owner = pcall(function()
        return part:GetNetworkOwner()
    end)
    if ok and owner and owner:IsA("Player") then
        return owner
    end
    return nil
end

-- Проверяем только корень/голову и пару деталей, а не GetDescendants каждый раз.
local function getModelNetworkOwner(model)
    if not model then return nil end
    local owner = getPartNetworkOwner(getCharacterRoot(model))
        or getPartNetworkOwner(getCharacterHead(model))
        or getPartNetworkOwner(model.PrimaryPart)
    if owner then return owner end
    local scanned = 0
    for _, child in ipairs(model:GetChildren()) do
        if child:IsA("BasePart") then
            owner = getPartNetworkOwner(child)
            if owner then return owner end
            scanned = scanned + 1
            if scanned >= 3 then break end
        end
    end
    return nil
end

local function matchesPlayerName(name, player)
    if not name or name == "" or not player then return false end
    local lower = string.lower(name)
    local playerName = string.lower(player.Name)
    local displayName = string.lower(player.DisplayName or "")
    if lower == playerName or (displayName ~= "" and lower == displayName) then
        return true
    end
    local userId = tostring(player.UserId)
    if name == userId or lower:find(userId, 1, true) then
        return true
    end
    -- "Player_123", "Character@Name", "Rig Name" и т.п.
    if #playerName >= 4 and lower:find(playerName, 1, true) then
        return true
    end
    if #displayName >= 4 and displayName ~= playerName
        and lower:find(displayName, 1, true) then
        return true
    end
    return false
end

local function getBodyNameScore(model, humanoid, player)
    if matchesPlayerName(model.Name, player) then return 2 end
    if humanoid and matchesPlayerName(humanoid.DisplayName, player) then return 2 end
    local ancestor = model.Parent
    local depth = 0
    while ancestor and ancestor ~= workspace and depth < 4 do
        if matchesPlayerName(ancestor.Name, player) then return 2 end
        ancestor = ancestor.Parent
        depth = depth + 1
    end
    return 0
end

-- Быстрая проверка: стоит ли вообще ставить модель в очередь на разбор.
-- Нужна для ригов без Humanoid, которые привязаны к игроку атрибутом/значением/именем.
local function hasCustomBodyHint(model)
    if not model or not model:IsA("Model") or model:IsA("Player") then return false end
    if isWeaponLikeModel(model) then return false end
    if getCharacterHumanoid(model) then return true end
    if getLinkedPlayer(model) then return true end
    for _, player in ipairs(customBodyPlayers:GetPlayers()) do
        if getBodyNameScore(model, nil, player) >= 2 then return true end
    end
    return false
end

-- Обход только контейнеров и моделей с Humanoid (без перебора всех Part'ов).
local function forEachCharacterModel(container, callback, depth)
    depth = depth or 1
    if depth > 6 then return end
    for _, child in ipairs(container:GetChildren()) do
        if child:IsA("Model") and not child:IsA("Player") and not isWeaponLikeModel(child) then
            if child:FindFirstChildOfClass("Humanoid") ~= nil then
                callback(child)
            else
                forEachCharacterModel(child, callback, depth + 1)
            end
        elseif child:IsA("Folder") or child:IsA("Configuration") or child:IsA("Actor") then
            forEachCharacterModel(child, callback, depth + 1)
        end
    end
end

local function clearCustomBodyForPlayer(player)
    local old = customBodyCache[player]
    if old and customBodyOwners[old] == player then
        customBodyOwners[old] = nil
    end
    customBodyCache[player] = nil
    customBodyStrong[player] = nil
end

local function setCustomBodyForPlayer(player, model, strong)
    local old = customBodyCache[player]
    if old and old ~= model and customBodyOwners[old] == player then
        customBodyOwners[old] = nil
    end
    customBodyCache[player] = model
    customBodyStrong[player] = strong and true or false
    customBodyOwners[model] = player
end

local function enqueueCustomBodyModel(model)
    if not model or not model:IsA("Model") or model:IsA("Player") then return end
    if customBodyQueued[model] then return end
    local assigned = customBodyOwners[model]
    if assigned and customBodyStrong[assigned] then return end
    customBodyQueued[model] = true
    customBodyQueueTail = customBodyQueueTail + 1
    customBodyQueue[customBodyQueueTail] = model
end

local function scheduleCustomBodyRetry(model)
    local retry = customBodyRetry[model]
    if retry then
        if retry.tries >= 6 then
            customBodyRetry[model] = nil
            return
        end
        retry.tries = retry.tries + 1
        retry.time = os.clock() + 0.25
        return
    end
    local count = 0
    for _ in pairs(customBodyRetry) do
        count = count + 1
        if count >= 128 then return end
    end
    customBodyRetry[model] = {time = os.clock() + 0.25, tries = 1}
end

local function inspectCustomBodyModel(model)
    if not model or not model.Parent then return end
    if not model:IsA("Model") or model:IsA("Player") then return end
    if isWeaponLikeModel(model) then return end
    local localPlayer = customBodyPlayers.LocalPlayer
    if localPlayer and model == localPlayer.Character then return end
    if customBodyPlayers:GetPlayerFromCharacter(model) then return end

    local linked = getLinkedPlayer(model)
    local namePlayer = nil
    if not linked then
        local humanoid = getCharacterHumanoid(model)
        for _, player in ipairs(customBodyPlayers:GetPlayers()) do
            if getBodyNameScore(model, humanoid, player) >= 2 then
                namePlayer = player
                break
            end
        end
    end
    local owner = nil
    if not linked and not namePlayer then
        owner = getModelNetworkOwner(model)
    end
    local directPlayer = linked or namePlayer or owner
    if not directPlayer then return end
    if directPlayer.Parent ~= customBodyPlayers then
        customBodyOrphans[directPlayer] = model
        return
    end

    local newStrong = linked ~= nil or namePlayer ~= nil
    local assignedOwner = customBodyOwners[model]
    if assignedOwner and assignedOwner.Parent and customBodyCache[assignedOwner] == model then
        if linked ~= nil and assignedOwner ~= directPlayer then
            -- Явная привязка к другому игроку важнее прежней догадки по network owner.
            clearCustomBodyForPlayer(assignedOwner)
        elseif assignedOwner == directPlayer then
            if newStrong and not customBodyStrong[assignedOwner] then
                customBodyStrong[assignedOwner] = true
            end
            if isUsableCharacter(model) then
                customBodyRetry[model] = nil
            end
            return
        else
            return
        end
    end

    -- У кастомных ригов Humanoid может отсутствовать или появиться позже —
    -- ориентируемся на корень и голову модели.
    local humanoid = getCharacterHumanoid(model)
    if not isUsableCharacter(model) then
        if humanoid or newStrong then
            scheduleCustomBodyRetry(model)
        end
        return
    end
    if not humanoid then
        -- Без Humanoid доверяем только явной привязке и модели из нескольких частей,
        -- чтобы случайный объект с network owner игрока не стал его телом.
        if not newStrong then return end
        local root = getCharacterRoot(model)
        local head = getCharacterHead(model)
        if not (root and head) or root == head then return end
    end
    customBodyRetry[model] = nil

    local existing = customBodyCache[directPlayer]
    if existing == model then
        if newStrong and not customBodyStrong[directPlayer] then
            customBodyStrong[directPlayer] = true
        end
        return
    end
    local oldHum = existing and getCharacterHumanoid(existing)
    local existingAlive = existing and existing.Parent
        and customBodyStrong[directPlayer]
        and not (oldHum and oldHum.Health <= 0)
    -- Не перетираем живое сильное тело слабой привязкой (network owner).
    if not existingAlive or (newStrong and not customBodyStrong[directPlayer]) then
        setCustomBodyForPlayer(directPlayer, model, newStrong)
    end
end

local function pushCustomBodyScan(container, depth)
    if not container or depth > 6 then return end
    customBodyScanTail = customBodyScanTail + 1
    customBodyScanQueue[customBodyScanTail] = {container = container, depth = depth}
end

local function validateCustomBodies()
    for player, body in pairs(customBodyCache) do
        if not player.Parent or not body or not body.Parent then
            clearCustomBodyForPlayer(player)
        elseif not isUsableCharacter(body) then
            -- Модель могла временно пересоздавать части (респавн) — попробуем найти её снова.
            scheduleCustomBodyRetry(body)
            clearCustomBodyForPlayer(player)
        elseif customBodyOwners[body] ~= player then
            customBodyOwners[body] = player
        end
    end
    for player, body in pairs(customBodyOrphans) do
        if not player or not body or not body.Parent then
            customBodyOrphans[player] = nil
        end
    end
    for model in pairs(customBodyRetry) do
        if not model.Parent then
            customBodyRetry[model] = nil
        end
    end
end

local function pumpCustomBodies(now)
    local retryBudget = 4
    for model, info in pairs(customBodyRetry) do
        if not model.Parent or not model:IsA("Model") then
            customBodyRetry[model] = nil
        elseif info.time <= now then
            customBodyRetry[model] = nil
            enqueueCustomBodyModel(model)
            retryBudget = retryBudget - 1
            if retryBudget <= 0 then break end
        end
    end

    -- Первичный обход workspace идёт небольшими порциями, без фризов раз в 2 сек.
    local visitedChildren = 0
    while customBodyScanHead <= customBodyScanTail and visitedChildren < 80 do
        local entry = customBodyScanQueue[customBodyScanHead]
        if not entry or not entry.container
            or (entry.container ~= workspace and not entry.container.Parent) then
            customBodyScanQueue[customBodyScanHead] = nil
            customBodyScanHead = customBodyScanHead + 1
        else
            if not entry.children then
                local ok, children = pcall(function()
                    return entry.container:GetChildren()
                end)
                entry.children = (ok and children) or {}
                entry.index = 1
            end
            local children = entry.children
            local index = entry.index
            while index <= #children and visitedChildren < 80 do
                local child = children[index]
                index = index + 1
                visitedChildren = visitedChildren + 1
                if child and child.Parent then
                    if child:IsA("Model") and not child:IsA("Player") then
                        if hasCustomBodyHint(child) then
                            enqueueCustomBodyModel(child)
                        elseif entry.depth < 6 then
                            pushCustomBodyScan(child, entry.depth + 1)
                        end
                    elseif child:IsA("Folder") or child:IsA("Configuration") or child:IsA("Actor") then
                        if entry.depth < 6 then
                            pushCustomBodyScan(child, entry.depth + 1)
                        end
                    end
                end
            end
            entry.index = index
            if index > #children then
                customBodyScanQueue[customBodyScanHead] = nil
                customBodyScanHead = customBodyScanHead + 1
            end
        end
    end
    if customBodyScanHead > customBodyScanTail then
        customBodyScanQueue = {}
        customBodyScanHead = 1
        customBodyScanTail = 0
    end

    local processed = 0
    local deadline = now + 0.0015
    while customBodyQueueHead <= customBodyQueueTail and processed < 3 and os.clock() < deadline do
        local model = customBodyQueue[customBodyQueueHead]
        customBodyQueue[customBodyQueueHead] = nil
        customBodyQueueHead = customBodyQueueHead + 1
        processed = processed + 1
        if model then
            customBodyQueued[model] = nil
            if model.Parent then
                inspectCustomBodyModel(model)
            end
        end
    end
    if customBodyQueueHead > customBodyQueueTail then
        customBodyQueue = {}
        customBodyQueueHead = 1
        customBodyQueueTail = 0
    end
end

local function refreshCustomBodies(force)
    local now = os.clock()
    if now - customBodyLastCleanup >= CUSTOM_BODY_CLEANUP_INTERVAL then
        customBodyLastCleanup = now
        validateCustomBodies()
    end
    if not force and now - customBodyLastPump < CUSTOM_BODY_PUMP_INTERVAL then
        return
    end
    customBodyLastPump = now
    pumpCustomBodies(now)
end

workspace.DescendantAdded:Connect(function(instance)
    if instance:IsA("Model") and not instance:IsA("Player") then
        enqueueCustomBodyModel(instance)
    elseif instance:IsA("Humanoid") then
        local model = instance.Parent
        while model and model ~= workspace and not model:IsA("Model") do
            model = model.Parent
        end
        if model and model ~= workspace then
            enqueueCustomBodyModel(model)
        end
    end
end)

workspace.DescendantRemoving:Connect(function(instance)
    local model
    if instance:IsA("Model") then
        model = instance
    elseif instance:IsA("Humanoid") then
        model = instance.Parent
        while model and model ~= workspace and not model:IsA("Model") do
            model = model.Parent
        end
    end
    if not model or model == workspace then return end
    customBodyRetry[model] = nil
    local owner = customBodyOwners[model]
    if owner then
        customBodyOwners[model] = nil
        if customBodyCache[owner] == model then
            customBodyCache[owner] = nil
            customBodyStrong[owner] = nil
        end
    end
end)

customBodyPlayers.PlayerAdded:Connect(function(player)
    clearCustomBodyForPlayer(player)
    local orphan = customBodyOrphans[player]
    if orphan and orphan.Parent and isUsableCharacter(orphan) then
        customBodyOrphans[player] = nil
        setCustomBodyForPlayer(player, orphan, true)
    end
end)

customBodyPlayers.PlayerRemoving:Connect(function(player)
    clearCustomBodyForPlayer(player)
    customBodyOrphans[player] = nil
end)

pushCustomBodyScan(workspace, 1)

local function isPlayerSameTeam(player, otherPlayer)
    if not player or not otherPlayer then return false end
    local team = player.Team
    local otherTeam = otherPlayer.Team
    if team ~= nil and otherTeam ~= nil then
        return team == otherTeam
    end
    return false
end

local function isCustomPlayerBody(model)
    return customBodyOwners[model] ~= nil
end

local characterVisibleCache = setmetatable({}, { __mode = "k" })

local function isCharacterVisible(character)
    if not character or not character:IsA("Model") then return false end
    local now = os.clock()
    local cached = characterVisibleCache[character]
    if cached and now - cached.time < 0.5 then
        return cached.visible
    end
    local visible = false
    local ok, descendants = pcall(function()
        return character:GetDescendants()
    end)
    if ok and descendants then
        local scanned = 0
        for _, descendant in ipairs(descendants) do
            scanned = scanned + 1
            if scanned > 150 then break end
            if descendant:IsA("BasePart") then
                local transparency = descendant.Transparency
                local okMod, modifier = pcall(function()
                    return descendant.LocalTransparencyModifier
                end)
                if okMod and type(modifier) == "number" and modifier > transparency then
                    transparency = modifier
                end
                local size = descendant.Size
                if transparency < 0.95 and size.X > 0.01 and size.Y > 0.01 and size.Z > 0.01 then
                    visible = true
                    break
                end
            end
        end
    end
    characterVisibleCache[character] = { visible = visible, time = now }
    return visible
end

local function resolvePlayerCharacter(player)
    if not player then return nil end
    refreshCustomBodies(false)
    local customBody = customBodyCache[player]
    if customBody and isWeaponLikeModel(customBody) then
        clearCustomBodyForPlayer(player)
        customBody = nil
    end
    if customBody and (not customBody.Parent or not isUsableCharacter(customBody)) then
        if customBody.Parent then
            scheduleCustomBodyRetry(customBody)
        end
        clearCustomBodyForPlayer(player)
        customBody = nil
    end

    local character = player.Character
    local usableStandard = isUsableCharacter(character)
    local usableCustom = customBody and customBody ~= character and customBody.Parent
        and isUsableCharacter(customBody) and not isWeaponLikeModel(customBody)

    if usableCustom and customBodyStrong[player] then
        -- Явная привязка (атрибут/ObjectValue/имя): в играх с кастомными моделями
        -- Player.Character часто остаётся пустой или скрытой заготовкой.
        local customHum = getCharacterHumanoid(customBody)
        if not (customHum and customHum.Health <= 0) then
            return customBody
        end
    end

    if usableCustom and usableStandard and not customBodyStrong[player] then
        -- Слабая привязка по network owner: предпочитаем её только если
        -- стандартный персонаж полностью скрыт, а кастомная модель видна.
        if not isCharacterVisible(character) and isCharacterVisible(customBody) then
            return customBody
        end
    end

    if usableStandard then
        if usableCustom then
            local standardHumanoid = getCharacterHumanoid(character)
            local customHumanoid = getCharacterHumanoid(customBody)
            if standardHumanoid and customHumanoid
                and standardHumanoid.Health <= 0 and customHumanoid.Health > 0 then
                return customBody
            end
        end
        return character
    end
    if usableCustom then
        return customBody
    end
    return character
end

local skeletonBoneAliases = {
    {"Head", {"head"}},
    {"Torso", {"uppertorso", "torso", "body", "chest", "trunk", "humanoidrootpart", "root"}},
    {"LowerTorso", {"lowertorso", "hips", "pelvis"}},
    {"LeftArm", {"leftupperarm", "leftarm", "armleft", "arml", "larm"}},
    {"LeftLowerArm", {"leftlowerarm", "leftforearm"}},
    {"LeftHand", {"lefthand"}},
    {"RightArm", {"rightupperarm", "rightarm", "armright", "armr", "rarm"}},
    {"RightLowerArm", {"rightlowerarm", "rightforearm"}},
    {"RightHand", {"righthand"}},
    {"LeftLeg", {"leftupperleg", "leftleg", "legleft", "legl", "lleg"}},
    {"LeftLowerLeg", {"leftlowerleg", "leftcalf", "leftshin"}},
    {"LeftFoot", {"leftfoot"}},
    {"RightLeg", {"rightupperleg", "rightleg", "legright", "legr", "rleg"}},
    {"RightLowerLeg", {"rightlowerleg", "rightcalf", "rightshin"}},
    {"RightFoot", {"rightfoot"}},
}

--// Settings
local ESP_SETTINGS = {
    BoxOutlineColor = Color3.new(0, 0, 0),
    BoxColor = Color3.new(1, 1, 1),
    NameColor = Color3.new(1, 1, 1),
    HealthOutlineColor = Color3.new(0, 0, 0),
    HealthHighColor = Color3.new(0, 1, 0),
    HealthLowColor = Color3.new(1, 0, 0),
    CharSize = Vector2.new(4, 6),
    Teamcheck = false,
    IgnoreBots = false,
    WallCheck = false,
    Chams = false,
    ChamsVisible = true,
    ChamsVisibleColor = Color3.fromRGB(255, 0, 0),
    ChamsHidden = false,
    ChamsHiddenColor = Color3.fromRGB(0, 170, 255),
    ChamsTransparency = 0.5,
    ChamsWallCheck = false,
    ChamsTeamCheck = false,
    ChamsIgnoreBots = false,
    InstanceESP = false,
    Enabled = false,
    ShowBox = false,
    BoxType = "2D",
    ShowName = false,
    ShowHealth = false,
    ShowDistance = false,
    ShowSkeletons = false,
    ShowTracer = false,
    TracerColor = Color3.new(1, 1, 1),
    TracerThickness = 2,
    SkeletonsColor = Color3.new(1, 1, 1),
    TracerPosition = "Bottom",
}

local function create(class, properties)
    local drawing = Drawing.new(class)
    drawing.Visible = false
    for property, value in pairs(properties) do
        drawing[property] = value
    end
    return drawing
end

local function createEsp(target)
    local esp = {
        target = target,
        isPlayer = target:IsA("Player"),
        visible = false,
        nameOn = false,
        boxOn = false,
        cornerOn = false,
        healthOn = false,
        distanceOn = false,
        tracerOn = false,
        skeletonOn = false,
        chamsOn = false,
        chams = nil,
        chamsCharacter = nil,
        chamsColor = nil,
        chamsTransparency = nil,
        chamsDepthMode = nil,
        boxLines = {},
        skeletonLines = {},
        cachedCharacter = nil,
        skeletonCharacter = nil,
        rootPart = nil,
        head = nil,
        humanoid = nil,
    }

    esp.name = create("Text", {
        Color = ESP_SETTINGS.NameColor,
        Outline = true,
        Center = true,
        Size = 13
    })
    esp.boxOutline = create("Square", {
        Color = ESP_SETTINGS.BoxOutlineColor,
        Thickness = 3,
        Filled = false
    })
    esp.box = create("Square", {
        Color = ESP_SETTINGS.BoxColor,
        Thickness = 1,
        Filled = false
    })
    esp.healthOutline = create("Line", {
        Thickness = 3,
        Color = ESP_SETTINGS.HealthOutlineColor
    })
    esp.health = create("Line", {
        Thickness = 1
    })
    esp.distance = create("Text", {
        Color = Color3.new(1, 1, 1),
        Size = 12,
        Outline = true,
        Center = true
    })
    esp.tracer = create("Line", {
        Thickness = ESP_SETTINGS.TracerThickness,
        Color = ESP_SETTINGS.TracerColor,
        Transparency = 1
    })

    cache[target] = esp
end

    local function createInstanceEspObjects(esp, rootPart)
        if esp.bb then return esp.bb end
        local ok, gui = pcall(function()
            local bb = Instance.new("BillboardGui")
            bb.Name = "SpleIII_WH"
            bb.AlwaysOnTop = true
            bb.ResetOnSpawn = false
            bb.LightInfluence = 0
            bb.ClipsDescendants = false
            bb.Enabled = false
            bb.Size = UDim2.new(0, 60, 0, 90)
            bb.StudsOffsetWorldSpace = Vector3.new(0, 0.3, 0)

            local outline = Instance.new("Frame")
            outline.Name = "Outline"
            outline.BackgroundTransparency = 1
            outline.Size = UDim2.new(1, 0, 1, 0)
            outline.Position = UDim2.new(0, 0, 0, 0)
            outline.BorderSizePixel = 0
            outline.ZIndex = 1
            local stroke = Instance.new("UIStroke")
            stroke.Color = ESP_SETTINGS.BoxColor
            stroke.Thickness = 1.5
            stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
            stroke.Parent = outline

            local nameLabel = Instance.new("TextLabel")
            nameLabel.Name = "Name"
            nameLabel.BackgroundTransparency = 1
            nameLabel.AnchorPoint = Vector2.new(0.5, 1)
            nameLabel.Position = UDim2.new(0.5, 0, 0, -2)
            nameLabel.Size = UDim2.new(1, 120, 0, 16)
            nameLabel.Font = Enum.Font.SourceSansSemibold
            nameLabel.TextSize = 14
            nameLabel.TextColor3 = ESP_SETTINGS.NameColor
            nameLabel.TextStrokeTransparency = 0
            nameLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
            nameLabel.Text = ""
            nameLabel.Visible = false
            nameLabel.ZIndex = 3

            local distLabel = Instance.new("TextLabel")
            distLabel.Name = "Distance"
            distLabel.BackgroundTransparency = 1
            distLabel.AnchorPoint = Vector2.new(0.5, 0)
            distLabel.Position = UDim2.new(0.5, 0, 1, 2)
            distLabel.Size = UDim2.new(1, 120, 0, 14)
            distLabel.Font = Enum.Font.SourceSans
            distLabel.TextSize = 12
            distLabel.TextColor3 = Color3.new(1, 1, 1)
            distLabel.TextStrokeTransparency = 0
            distLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
            distLabel.Text = ""
            distLabel.Visible = false
            distLabel.ZIndex = 3

            local healthBg = Instance.new("Frame")
            healthBg.Name = "HealthBg"
            healthBg.BackgroundColor3 = Color3.new(0, 0, 0)
            healthBg.BorderSizePixel = 0
            healthBg.AnchorPoint = Vector2.new(1, 0)
            healthBg.Position = UDim2.new(0, -4, 0, 0)
            healthBg.Size = UDim2.new(0, 4, 1, 0)
            healthBg.Visible = false
            healthBg.ZIndex = 2

            local healthFill = Instance.new("Frame")
            healthFill.Name = "HealthFill"
            healthFill.BackgroundColor3 = ESP_SETTINGS.HealthHighColor
            healthFill.BorderSizePixel = 0
            healthFill.AnchorPoint = Vector2.new(0, 1)
            healthFill.Position = UDim2.new(0, 0, 1, 0)
            healthFill.Size = UDim2.new(1, 0, 1, 0)
            healthFill.ZIndex = 3
            healthFill.Parent = healthBg

            outline.Parent = bb
            nameLabel.Parent = bb
            distLabel.Parent = bb
            healthBg.Parent = bb
            return bb
        end)
        if not ok or not gui then return nil end
        local parented = false
        pcall(function()
            gui.Parent = game:GetService("CoreGui")
            parented = gui.Parent ~= nil
        end)
        if not parented then
            pcall(function()
                local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
                if playerGui then
                    gui.Parent = playerGui
                    parented = gui.Parent ~= nil
                end
            end)
        end
        if not parented and rootPart then
            pcall(function()
                gui.Parent = rootPart
            end)
        end
        esp.bb = gui
        esp.bbOutline = gui:FindFirstChild("Outline")
        esp.bbStroke = esp.bbOutline and esp.bbOutline:FindFirstChildOfClass("UIStroke")
        esp.bbNameLabel = gui:FindFirstChild("Name")
        esp.bbDistLabel = gui:FindFirstChild("Distance")
        esp.bbHealthBg = gui:FindFirstChild("HealthBg")
        esp.bbHealthFill = esp.bbHealthBg and esp.bbHealthBg:FindFirstChild("HealthFill")
        esp.bbOn = false
        esp.bbAdornee = nil
        esp.bbW = 0
        esp.bbH = 0
        esp.bbNameText = nil
        esp.bbDistText = nil
        esp.bbHealthPct = nil
        esp.bbOutlineVisible = nil
        return gui
    end

    local function updateInstanceEsp(esp, rootPart, humanoid, target, isPlayer, cameraPosition,
        pixelsPerStudAtUnit, showBox, showName, showHealth, showDistance)
        local bb = esp.bb or createInstanceEspObjects(esp, rootPart)
        if not bb then return end
        if not bb.Parent then
            local reparented = false
            pcall(function()
                bb.Parent = game:GetService("CoreGui")
                reparented = bb.Parent ~= nil
            end)
            if not reparented then
                pcall(function() bb.Parent = rootPart end)
            end
        end
        if esp.bbAdornee ~= rootPart then
            esp.bbAdornee = rootPart
            pcall(function() bb.Adornee = rootPart end)
        end
        if not esp.bbOn then
            esp.bbOn = true
            pcall(function() bb.Enabled = true end)
        end

        local rootPos = rootPart.Position
        local dx = cameraPosition.X - rootPos.X
        local dy = cameraPosition.Y - rootPos.Y
        local dz = cameraPosition.Z - rootPos.Z
        local distance = math.sqrt(dx * dx + dy * dy + dz * dz)
        local pixelsPerStud = pixelsPerStudAtUnit / math.max(distance, 0.5)
        local width = math.clamp(math.floor(5.04 * pixelsPerStud), 12, 520)
        local height = math.clamp(math.floor(5.32 * pixelsPerStud), 14, 560)
        if esp.bbW ~= width or esp.bbH ~= height then
            esp.bbW, esp.bbH = width, height
            pcall(function()
                bb.Size = UDim2.new(0, width, 0, height)
            end)
        end

        local outline = esp.bbOutline
        if outline then
            if esp.bbOutlineVisible ~= showBox then
                esp.bbOutlineVisible = showBox
                pcall(function()
                    outline.Visible = showBox
                end)
            end
        end

        local nameLabel = esp.bbNameLabel
        if nameLabel then
            local displayName = nil
            if showName then
                displayName = target.Name
                if not isPlayer and humanoid then
                    local humanoidName = humanoid.DisplayName
                    if humanoidName and humanoidName ~= "" and humanoidName ~= "Humanoid" then
                        displayName = humanoidName
                    end
                end
                displayName = string.lower(displayName)
            end
            if esp.bbNameText ~= displayName then
                esp.bbNameText = displayName
                pcall(function()
                    nameLabel.Visible = displayName ~= nil
                    nameLabel.Text = displayName or ""
                end)
            end
        end

        local distLabel = esp.bbDistLabel
        if distLabel then
            local distText = nil
            if showDistance then
                local distanceTenth = math.floor(distance * 10 + 0.5)
                distText = string.format("%.1f studs", distanceTenth / 10)
            end
            if esp.bbDistText ~= distText then
                esp.bbDistText = distText
                pcall(function()
                    distLabel.Visible = distText ~= nil
                    distLabel.Text = distText or ""
                end)
            end
        end

        local healthBg = esp.bbHealthBg
        if healthBg then
            local pct = nil
            if showHealth and humanoid then
                local maxHealth = humanoid.MaxHealth
                pct = maxHealth > 0 and math.clamp(humanoid.Health / maxHealth, 0, 1) or 0
            end
            local pctKey = pct and math.floor(pct * 100 + 0.5) or -1
            if esp.bbHealthPct ~= pctKey then
                esp.bbHealthPct = pctKey
                pcall(function()
                    healthBg.Visible = pct ~= nil
                    if pct then
                        esp.bbHealthFill.Size = UDim2.new(1, 0, pct, 0)
                        esp.bbHealthFill.BackgroundColor3 = ESP_SETTINGS.HealthLowColor:Lerp(ESP_SETTINGS.HealthHighColor, pct)
                    end
                end)
            end
        end
    end

    local function hideInstanceEsp(esp)
        if esp.bb and esp.bbOn then
            esp.bbOn = false
            pcall(function()
                esp.bb.Enabled = false
            end)
        end
    end

local function hideChams(esp)
    if esp.chams and esp.chamsOn then
        esp.chamsOn = false
        pcall(function()
            local chams = esp.chams
            chams.Enabled = false
            -- Отвязываем Adornee: выключенный Highlight не должен продолжать
            -- висеть на персонаже и тратить ресурсы движка.
            chams.Adornee = nil
        end)
        esp.chamsCharacter = nil
    end
end

local function ensureChams(esp, character, transparency, depthMode)
    if esp.chams and esp.chams.Parent then
        return esp.chams
    end
    local ok, highlight = pcall(function()
        local instance = Instance.new("Highlight")
        instance.FillTransparency = transparency
        instance.OutlineTransparency = 1
        instance.DepthMode = depthMode
        instance.Adornee = character
        instance.Parent = workspace
        return instance
    end)
    if ok and highlight then
        esp.chams = highlight
        esp.chamsOn = false
        esp.chamsCharacter = nil
        esp.chamsColor = nil
        esp.chamsTransparency = nil
        esp.chamsDepthMode = nil
        return highlight
    end
    return nil
end

local function updateChams(esp, character, enabled, color, transparency, depthMode)
    if not enabled or not character or not character.Parent then
        hideChams(esp)
        return
    end
    if transparency == nil then
        transparency = 0.5
    end
    if depthMode == nil then
        depthMode = Enum.HighlightDepthMode.AlwaysOnTop
    end
    local highlight = ensureChams(esp, character, transparency, depthMode)
    if not highlight then return end
    if esp.chamsCharacter ~= character then
        esp.chamsCharacter = character
        pcall(function()
            highlight.Adornee = character
        end)
    end
    if esp.chamsColor ~= color then
        esp.chamsColor = color
        pcall(function()
            highlight.FillColor = color
        end)
    end
    if esp.chamsTransparency ~= transparency then
        esp.chamsTransparency = transparency
        pcall(function()
            highlight.FillTransparency = transparency
        end)
    end
    if esp.chamsDepthMode ~= depthMode then
        esp.chamsDepthMode = depthMode
        pcall(function()
            highlight.DepthMode = depthMode
        end)
    end
    if not esp.chamsOn then
        esp.chamsOn = true
        pcall(function()
            highlight.Enabled = true
        end)
    end
end

local function applyTargetChams(esp, character, showVisible, showHidden, fullyHidden, wallBlocked,
    visibleColor, hiddenColor, transparency)
    if showHidden and fullyHidden then
        updateChams(esp, character, true, hiddenColor, transparency, Enum.HighlightDepthMode.AlwaysOnTop)
    elseif showVisible then
        -- Occluded красит только реально видимую часть тела, даже если часть модели за стеной.
        updateChams(esp, character, true, visibleColor, transparency, Enum.HighlightDepthMode.Occluded)
    elseif showHidden and wallBlocked then
        updateChams(esp, character, true, hiddenColor, transparency, Enum.HighlightDepthMode.AlwaysOnTop)
    else
        hideChams(esp)
    end
end

local function hideDrawings(esp)
    if not esp.visible then
        return
    end

    if esp.nameOn then
        esp.name.Visible = false
        esp.nameOn = false
    end
    if esp.boxOn then
        esp.box.Visible = false
        esp.boxOutline.Visible = false
        esp.boxOn = false
    end
    if esp.cornerOn then
        for i = 1, #esp.boxLines do
            esp.boxLines[i].Visible = false
        end
        esp.cornerOn = false
    end
    if esp.healthOn then
        esp.healthOutline.Visible = false
        esp.health.Visible = false
        esp.healthOn = false
    end
    if esp.distanceOn then
        esp.distance.Visible = false
        esp.distanceOn = false
    end
    if esp.tracerOn then
        esp.tracer.Visible = false
        esp.tracerOn = false
    end
    if esp.skeletonOn then
        for i = 1, #esp.skeletonLines do
            esp.skeletonLines[i][1].Visible = false
        end
        esp.skeletonOn = false
    end

    esp.visible = false
end

local function hideAll(esp)
    hideDrawings(esp)
    hideInstanceEsp(esp)
    hideChams(esp)
end

local function removeEsp(target)
    local esp = cache[target]
    if not esp then return end

    local function safeRemove(drawing)
        pcall(function()
            drawing:Remove()
        end)
    end

    safeRemove(esp.name)
    safeRemove(esp.box)
    safeRemove(esp.boxOutline)
    safeRemove(esp.healthOutline)
    safeRemove(esp.health)
    safeRemove(esp.distance)
    safeRemove(esp.tracer)

    for i = 1, #esp.boxLines do
        safeRemove(esp.boxLines[i])
    end
    for i = 1, #esp.skeletonLines do
        safeRemove(esp.skeletonLines[i][1])
    end

    if esp.chams then
        safeRemove(esp.chams)
        esp.chams = nil
    end

    if esp.bb then
        pcall(function()
            esp.bb:Destroy()
        end)
        esp.bb = nil
        esp.bbOn = false
    end

    cache[target] = nil
end

-- Кэшируем ссылки на части персонажа, чтобы не искать их каждый кадр.
local function getCharacterParts(esp, character)
    if esp.cachedCharacter ~= character
        or not esp.rootPart or not esp.rootPart.Parent
        or not esp.head or not esp.head.Parent then
        esp.cachedCharacter = character
        esp.rootPart = getCharacterRoot(character)
        esp.head = getCharacterHead(character)
        esp.humanoid = getCharacterHumanoid(character)
    end
    return esp.rootPart, esp.head, esp.humanoid
end

local function ensureCornerLines(esp)
    if #esp.boxLines > 0 then
        return
    end
    for i = 1, 16 do
        local isInner = i >= 9
        local line = create("Line", {
            Thickness = isInner and 2 or 1,
            Color = isInner and ESP_SETTINGS.BoxOutlineColor or ESP_SETTINGS.BoxColor,
            Transparency = 1
        })
        esp.boxLines[#esp.boxLines + 1] = line
    end
end

local function normalizeBoneName(name)
    return string.lower(name):gsub("[%s_%-]", "")
end

local function clearSkeletonLines(esp)
    for i = 1, #esp.skeletonLines do
        local lineData = esp.skeletonLines[i]
        pcall(function()
            lineData[1]:Remove()
        end)
    end
    esp.skeletonLines = {}
end

local function ensureSkeletonLines(esp, character)
    local needRebuild = esp.skeletonCharacter ~= character
    if not needRebuild and #esp.skeletonLines > 0 then
        for i = 1, #esp.skeletonLines do
            local lineData = esp.skeletonLines[i]
            if not lineData[2].Parent or not lineData[3].Parent then
                needRebuild = true
                break
            end
        end
    end
    if needRebuild then
        if #esp.skeletonLines > 0 then
            clearSkeletonLines(esp)
        end
        esp.skeletonCharacter = character
    elseif #esp.skeletonLines > 0 then
        return
    end

    local parts = {}
    for _, child in ipairs(character:GetChildren()) do
        if child:IsA("BasePart") then
            local key = normalizeBoneName(child.Name)
            if not parts[key] then
                parts[key] = child
            end
        end
    end

    local resolved = {}
    for i = 1, #skeletonBoneAliases do
        local entry = skeletonBoneAliases[i]
        local key = entry[1]
        local aliases = entry[2]
        for j = 1, #aliases do
            local part = parts[aliases[j]]
            if part then
                resolved[key] = part
                break
            end
        end
    end

    local function addPair(parentKey, childKey)
        local parentPart = resolved[parentKey]
        local childPart = resolved[childKey]
        if parentPart and childPart then
            local skeletonLine = create("Line", {
                Thickness = 1,
                Color = ESP_SETTINGS.SkeletonsColor,
                Transparency = 1
            })
            esp.skeletonLines[#esp.skeletonLines + 1] = {skeletonLine, parentPart, childPart}
        end
    end

    addPair("Head", "Torso")
    addPair("Torso", "LowerTorso")
    addPair("Torso", "LeftArm")
    addPair("LeftArm", "LeftLowerArm")
    addPair("LeftLowerArm", "LeftHand")
    addPair("Torso", "RightArm")
    addPair("RightArm", "RightLowerArm")
    addPair("RightLowerArm", "RightHand")
    if resolved.LowerTorso then
        addPair("LowerTorso", "LeftLeg")
        addPair("LowerTorso", "RightLeg")
    else
        addPair("Torso", "LeftLeg")
        addPair("Torso", "RightLeg")
    end
    addPair("LeftLeg", "LeftLowerLeg")
    addPair("LeftLowerLeg", "LeftFoot")
    addPair("RightLeg", "RightLowerLeg")
    addPair("RightLowerLeg", "RightFoot")
end

local wallRaycastParams = RaycastParams.new()
wallRaycastParams.FilterType = Enum.RaycastFilterType.Exclude
wallRaycastParams.IgnoreWater = true

local visibilitySampleNames = {
    "UpperTorso", "Torso", "LowerTorso", "Chest", "Body", "Trunk",
    "Left Arm", "Right Arm", "Left Leg", "Right Leg"
}

local function isPointVisible(cameraPosition, part, character)
    if not part then return false end
    local direction = part.Position - cameraPosition
    if direction.Magnitude <= 0.01 then return true end
    local result = workspace:Raycast(cameraPosition, direction, wallRaycastParams)
    return result == nil or result.Instance:IsDescendantOf(character)
end

-- Проверяет, скрыта ли цель целиком. Если виден хотя бы один сэмпл тела,
-- видимые чамсы должны красить только видимые части, а не отключаться полностью.
local function isCharacterFullyHidden(character, rootPart, head, cameraPosition)
    if isPointVisible(cameraPosition, rootPart, character) then return false end
    if isPointVisible(cameraPosition, head, character) then return false end
    for i = 1, #visibilitySampleNames do
        local part = character:FindFirstChild(visibilitySampleNames[i])
        if part and part:IsA("BasePart") and isPointVisible(cameraPosition, part, character) then
            return false
        end
    end
    return true
end

local espWasEnabled = false

local function isPointInsideViewport(viewportSize, point)
    return point.Z > 0.15
        and point.X >= 0 and point.X <= viewportSize.X
        and point.Y >= 0 and point.Y <= viewportSize.Y
end

-- Возвращает экранную точку-якорь для ESP/чамсов или nil, если персонаж
-- вне экрана (за камерой / вне FOV). Проверяем корень, голову и центр тела:
-- если видна хотя бы одна из этих точек — рендерим, иначе полностью скрываем.
local function getCharacterScreenPoint(camera, viewportSize, rootPart, head)
    local rootPos = rootPart.Position
    local rootPoint, rootOnScreen = camera:WorldToViewportPoint(rootPos)
    -- Корень за камерой: персонаж целиком вне зоны видимости, не тратим
    -- дополнительные проекции головы/центра тела.
    if rootPoint.Z <= 0.15 then return nil end
    if rootOnScreen and isPointInsideViewport(viewportSize, rootPoint) then
        return rootPoint
    end
    if not head then return nil end
    local headPos = head.Position
    local headPoint, headOnScreen = camera:WorldToViewportPoint(headPos)
    if headOnScreen and isPointInsideViewport(viewportSize, headPoint) then
        return rootPoint
    end
    if (headPos - rootPos).Magnitude > 0.05 then
        local midPoint, midOnScreen = camera:WorldToViewportPoint((rootPos + headPos) * 0.5)
        if midOnScreen and isPointInsideViewport(viewportSize, midPoint) then
            return rootPoint
        end
    end
    return nil
end

local function updateEsp()
    local showName = ESP_SETTINGS.ShowName
    local showBox = ESP_SETTINGS.ShowBox
    local boxType = ESP_SETTINGS.BoxType
    local showHealth = ESP_SETTINGS.ShowHealth
    local showDistance = ESP_SETTINGS.ShowDistance
    local showSkeletons = ESP_SETTINGS.ShowSkeletons
    local showChams = ESP_SETTINGS.Chams
    local showChamsVisible = showChams and ESP_SETTINGS.ChamsVisible
    local showChamsHidden = showChams and ESP_SETTINGS.ChamsHidden
    local chamsVisibleColor = ESP_SETTINGS.ChamsVisibleColor
    local chamsHiddenColor = ESP_SETTINGS.ChamsHiddenColor
    local chamsTransparency = ESP_SETTINGS.ChamsTransparency
    local chamsWallCheck = ESP_SETTINGS.ChamsWallCheck
    local chamsTeamCheck = ESP_SETTINGS.ChamsTeamCheck
    local chamsIgnoreBots = ESP_SETTINGS.ChamsIgnoreBots
    local showTracer = ESP_SETTINGS.ShowTracer
    local instanceEsp = ESP_SETTINGS.InstanceESP and true or false
    local teamCheck = ESP_SETTINGS.Teamcheck
    local wallCheck = ESP_SETTINGS.WallCheck
    local ignoreBots = ESP_SETTINGS.IgnoreBots

    local anyWhDrawings = showName or showBox or showHealth or showDistance or showSkeletons or showTracer
    local whEnabled = ESP_SETTINGS.Enabled and (anyWhDrawings or instanceEsp)
    -- Чамсы работают из своего раздела и не требуют включённого WallHack.
    local chamsEnabled = showChamsVisible or showChamsHidden

    -- Ничего не включено: прячем всё один раз и выходим без цикла по целям.
    if not whEnabled and not chamsEnabled then
        if espWasEnabled then
            for _, esp in pairs(cache) do
                hideAll(esp)
            end
            espWasEnabled = false
        end
        return
    end
    espWasEnabled = true

    local camera = workspace.CurrentCamera
    if not camera then return end

    -- Проверка видимости нужна для проверки стен или для окраски чамсов
    -- за стеной. Если включены только видимые чамсы, Highlight.Occluded
    -- сам скрывает их за геометрией карты.
    local checkVisibility = (whEnabled and wallCheck) or showChamsHidden
        or (chamsEnabled and chamsWallCheck)
    local viewportSize = camera.ViewportSize
    local cameraPosition = camera.CFrame.Position
    local pixelsPerStudAtUnit = 1
    if whEnabled then
        pixelsPerStudAtUnit = (viewportSize.Y * 0.5) / math.tan(math.rad(camera.FieldOfView) * 0.5)
    end
    refreshCustomBodies(false)

    if checkVisibility then
        local localCharacter = resolvePlayerCharacter(localPlayer) or localPlayer.Character
        if localCharacter then
            wallRaycastParams.FilterDescendantsInstances = {localCharacter}
        else
            wallRaycastParams.FilterDescendantsInstances = {}
        end
    end

    for target, esp in pairs(cache) do
        local isPlayer = esp.isPlayer
        local character
        if isPlayer then
            character = resolvePlayerCharacter(target)
        else
            character = target
        end
        if not character then
            hideAll(esp)
            continue
        end

        -- У WallHack и чамсов свои проверки команды/ботов/стен.
        local whAllowed = whEnabled
        local chamsAllowed = chamsEnabled
        if not isPlayer and customBodyOwners[target] ~= nil then
            -- Кастомное тело игрока рисует запись самого игрока, а не «бот».
            whAllowed = false
            chamsAllowed = false
        end
        if not isPlayer and ignoreBots then
            whAllowed = false
        end
        if not isPlayer and chamsIgnoreBots then
            chamsAllowed = false
        end
        if isPlayer and ((whAllowed and teamCheck) or (chamsAllowed and chamsTeamCheck)) then
            if isPlayerSameTeam(target, localPlayer) then
                if whAllowed and teamCheck then whAllowed = false end
                if chamsAllowed and chamsTeamCheck then chamsAllowed = false end
            end
        end
        if not whAllowed and not chamsAllowed then
            hideAll(esp)
            continue
        end

        local rootPart, head, humanoid = getCharacterParts(esp, character)
        if not (rootPart and head) then
            hideAll(esp)
            continue
        end

        local rootPos = rootPart.Position

        -- Жёсткое отсечение: если корень, голова и центр тела не попадают
        -- в экран (игрок за камерой или вне FOV), полностью скрываем чамсы,
        -- боксы, текст, трейсеры и не тратим рейкасты/рендер Highlight.
        local screenPoint = getCharacterScreenPoint(camera, viewportSize, rootPart, head)
        if not screenPoint then
            hideAll(esp)
            continue
        end
        local depth = screenPoint.Z
        if depth < 0.05 then depth = 0.05 end

        local wallBlocked = false
        local fullyHidden = false
        if checkVisibility then
            -- Видимость меняется не каждый кадр: кэшируем на ~0.08 с, чтобы
            -- не делать по 10-12 рейкастов на каждую цель каждый кадр.
            local now = os.clock()
            local cached = esp.visCheckedAt
                and now - esp.visCheckedAt < 0.08
                and esp.visCharacter == character
                and esp.visRoot == rootPart
                and esp.visHead == head
                and esp.visShowHidden == showChamsHidden
            if cached then
                wallBlocked = esp.visWallBlocked and true or false
                fullyHidden = esp.visFullyHidden and true or false
            else
                local direction = rootPos - cameraPosition
                if direction.Magnitude > 0.01 then
                    local result = workspace:Raycast(cameraPosition, direction, wallRaycastParams)
                    if result and not result.Instance:IsDescendantOf(character) then
                        wallBlocked = true
                    end
                end
                -- Полностью ли цель за стеной: если видна только часть тела,
                -- видимые чамсы красят лишь видимые участки через DepthMode.Occluded.
                if showChamsHidden and wallBlocked then
                    fullyHidden = isCharacterFullyHidden(character, rootPart, head, cameraPosition)
                end
                esp.visCheckedAt = now
                esp.visCharacter = character
                esp.visRoot = rootPart
                esp.visHead = head
                esp.visWallBlocked = wallBlocked
                esp.visFullyHidden = fullyHidden
                esp.visShowHidden = showChamsHidden
            end
        end

        -- Чамсы: отдельные проверки стены/команды/ботов из раздела «Чамсы».
        -- При «Проверке стен» в разделе чамсов цель за стеной не подсвечиваем.
        local chamsShouldRender = chamsAllowed and not (chamsWallCheck and wallBlocked)
        if chamsShouldRender then
            applyTargetChams(esp, character, showChamsVisible, showChamsHidden, fullyHidden, wallBlocked,
                chamsVisibleColor, chamsHiddenColor, chamsTransparency)
        else
            hideChams(esp)
        end

        if not whAllowed then
            hideDrawings(esp)
            hideInstanceEsp(esp)
            continue
        end

        if wallBlocked and wallCheck then
            -- Цель за стеной: рисунки ESP скрываем, чамсы уже обработаны выше.
            hideDrawings(esp)
            hideInstanceEsp(esp)
            continue
        end

        if instanceEsp then
            -- Обход №2: ESP через BillboardGui на самом персонаже (AlwaysOnTop).
            -- Не зависит от Drawing/WorldToViewportPoint и виден через стены.
            hideDrawings(esp)
            updateInstanceEsp(esp, rootPart, humanoid, target, isPlayer, cameraPosition,
                pixelsPerStudAtUnit, showBox, showName, showHealth, showDistance)
        else
        if esp.bbOn then hideInstanceEsp(esp) end
        esp.visible = true

        -- Размер бокса считаем через перспективу: 1 WorldToViewportPoint вместо 3.
        local pixelsPerStud = pixelsPerStudAtUnit / depth
        if pixelsPerStud > 400 then
            pixelsPerStud = 400
        end
        local charSize = 2.8 * pixelsPerStud
        local boxWidth = math.max(6, math.floor(charSize * 1.8))
        local boxHeight = math.max(8, math.floor(charSize * 1.9))
        local boxX = math.floor(screenPoint.X - boxWidth * 0.5)
        local boxY = math.floor(screenPoint.Y - charSize * 0.8)

        if showName then
            local displayName = target.Name
            if not isPlayer and humanoid then
                local humanoidName = humanoid.DisplayName
                if humanoidName and humanoidName ~= "" and humanoidName ~= "Humanoid" then
                    displayName = humanoidName
                end
            end
            displayName = string.lower(displayName)
            local nameX = boxX + boxWidth / 2
            local nameY = boxY - 16
            if not esp.nameOn then
                esp.name.Text = displayName
                esp.lastNameText = displayName
                esp.name.Position = Vector2.new(nameX, nameY)
                esp.namePosX, esp.namePosY = nameX, nameY
                esp.name.Color = ESP_SETTINGS.NameColor
                esp.name.Visible = true
                esp.nameOn = true
            else
                if esp.lastNameText ~= displayName then
                    esp.lastNameText = displayName
                    esp.name.Text = displayName
                end
                if esp.namePosX ~= nameX or esp.namePosY ~= nameY then
                    esp.namePosX, esp.namePosY = nameX, nameY
                    esp.name.Position = Vector2.new(nameX, nameY)
                end
            end
        elseif esp.nameOn then
            esp.name.Visible = false
            esp.nameOn = false
        end

        if showBox then
            if boxType == "2D" then
                if esp.cornerOn then
                    for i = 1, #esp.boxLines do
                        esp.boxLines[i].Visible = false
                    end
                    esp.cornerOn = false
                end
                -- Белый бокс чуть внутри чёрной обводки: при одинаковом размере
                -- обводка толщиной 3 полностью перекрывала белый бокс (чёрные боксы).
                local boxInset = 2
                if esp.lastBoxX ~= boxX or esp.lastBoxY ~= boxY
                    or esp.lastBoxW ~= boxWidth or esp.lastBoxH ~= boxHeight then
                    esp.lastBoxX, esp.lastBoxY = boxX, boxY
                    esp.lastBoxW, esp.lastBoxH = boxWidth, boxHeight
                    esp.boxOutline.Size = Vector2.new(boxWidth, boxHeight)
                    esp.boxOutline.Position = Vector2.new(boxX, boxY)
                    esp.box.Size = Vector2.new(math.max(2, boxWidth - boxInset * 2), math.max(2, boxHeight - boxInset * 2))
                    esp.box.Position = Vector2.new(boxX + boxInset, boxY + boxInset)
                end
                if not esp.boxOn then
                    esp.box.Color = ESP_SETTINGS.BoxColor
                    esp.boxOutline.Color = ESP_SETTINGS.BoxOutlineColor
                    esp.box.Visible = true
                    esp.boxOutline.Visible = true
                    esp.boxOn = true
                end
            else
                if esp.boxOn then
                    esp.box.Visible = false
                    esp.boxOutline.Visible = false
                    esp.boxOn = false
                end
                ensureCornerLines(esp)
                local boxLines = esp.boxLines
                if esp.lastCornerX ~= boxX or esp.lastCornerY ~= boxY
                    or esp.lastCornerW ~= boxWidth or esp.lastCornerH ~= boxHeight then
                    esp.lastCornerX, esp.lastCornerY = boxX, boxY
                    esp.lastCornerW, esp.lastCornerH = boxWidth, boxHeight
                    local lineW = boxWidth / 5
                    local lineH = boxHeight / 6
                    local lineT = 1
                    -- top left
                    boxLines[1].From = Vector2.new(boxX - lineT, boxY - lineT)
                    boxLines[1].To = Vector2.new(boxX + lineW, boxY - lineT)
                    boxLines[2].From = Vector2.new(boxX - lineT, boxY - lineT)
                    boxLines[2].To = Vector2.new(boxX - lineT, boxY + lineH)
                    -- top right
                    boxLines[3].From = Vector2.new(boxX + boxWidth - lineW, boxY - lineT)
                    boxLines[3].To = Vector2.new(boxX + boxWidth + lineT, boxY - lineT)
                    boxLines[4].From = Vector2.new(boxX + boxWidth + lineT, boxY - lineT)
                    boxLines[4].To = Vector2.new(boxX + boxWidth + lineT, boxY + lineH)
                    -- bottom left
                    boxLines[5].From = Vector2.new(boxX - lineT, boxY + boxHeight - lineH)
                    boxLines[5].To = Vector2.new(boxX - lineT, boxY + boxHeight + lineT)
                    boxLines[6].From = Vector2.new(boxX - lineT, boxY + boxHeight + lineT)
                    boxLines[6].To = Vector2.new(boxX + lineW, boxY + boxHeight + lineT)
                    -- bottom right
                    boxLines[7].From = Vector2.new(boxX + boxWidth - lineW, boxY + boxHeight + lineT)
                    boxLines[7].To = Vector2.new(boxX + boxWidth + lineT, boxY + boxHeight + lineT)
                    boxLines[8].From = Vector2.new(boxX + boxWidth + lineT, boxY + boxHeight - lineH)
                    boxLines[8].To = Vector2.new(boxX + boxWidth + lineT, boxY + boxHeight + lineT)
                    -- inline
                    boxLines[9].From = Vector2.new(boxX, boxY)
                    boxLines[9].To = Vector2.new(boxX, boxY + lineH)
                    boxLines[10].From = Vector2.new(boxX, boxY)
                    boxLines[10].To = Vector2.new(boxX + lineW, boxY)
                    boxLines[11].From = Vector2.new(boxX + boxWidth - lineW, boxY)
                    boxLines[11].To = Vector2.new(boxX + boxWidth, boxY)
                    boxLines[12].From = Vector2.new(boxX + boxWidth, boxY)
                    boxLines[12].To = Vector2.new(boxX + boxWidth, boxY + lineH)
                    boxLines[13].From = Vector2.new(boxX, boxY + boxHeight - lineH)
                    boxLines[13].To = Vector2.new(boxX, boxY + boxHeight)
                    boxLines[14].From = Vector2.new(boxX, boxY + boxHeight)
                    boxLines[14].To = Vector2.new(boxX + lineW, boxY + boxHeight)
                    boxLines[15].From = Vector2.new(boxX + boxWidth - lineW, boxY + boxHeight)
                    boxLines[15].To = Vector2.new(boxX + boxWidth, boxY + boxHeight)
                    boxLines[16].From = Vector2.new(boxX + boxWidth, boxY + boxHeight)
                    boxLines[16].To = Vector2.new(boxX + boxWidth, boxY + boxHeight - lineH)
                end
                if not esp.cornerOn then
                    for i = 1, #boxLines do
                        boxLines[i].Visible = true
                    end
                    esp.cornerOn = true
                end
            end
        else
            if esp.boxOn then
                esp.box.Visible = false
                esp.boxOutline.Visible = false
                esp.boxOn = false
            end
            if esp.cornerOn then
                for i = 1, #esp.boxLines do
                    esp.boxLines[i].Visible = false
                end
                esp.cornerOn = false
            end
        end

        if showHealth and humanoid then
            local maxHealth = humanoid.MaxHealth
            local healthPercentage = maxHealth > 0 and math.clamp(humanoid.Health / maxHealth, 0, 1) or 0
            local healthPctInt = math.floor(healthPercentage * 100 + 0.5)
            if not esp.healthOn or esp.healthPctInt ~= healthPctInt
                or esp.healthBoxX ~= boxX or esp.healthBoxY ~= boxY or esp.healthBoxH ~= boxHeight then
                esp.healthBoxX, esp.healthBoxY, esp.healthBoxH = boxX, boxY, boxHeight
                esp.healthPctInt = healthPctInt
                esp.healthOutline.From = Vector2.new(boxX - 6, boxY + boxHeight)
                esp.healthOutline.To = Vector2.new(boxX - 6, boxY)
                esp.health.From = Vector2.new(boxX - 5, boxY + boxHeight)
                esp.health.To = Vector2.new(boxX - 5, boxY + boxHeight - healthPercentage * boxHeight)
                esp.health.Color = ESP_SETTINGS.HealthLowColor:Lerp(ESP_SETTINGS.HealthHighColor, healthPercentage)
                if not esp.healthOn then
                    esp.healthOutline.Visible = true
                    esp.health.Visible = true
                    esp.healthOn = true
                end
            end
        elseif esp.healthOn then
            esp.healthOutline.Visible = false
            esp.health.Visible = false
            esp.healthOn = false
        end

        if showDistance then
            local dx = cameraPosition.X - rootPos.X
            local dy = cameraPosition.Y - rootPos.Y
            local dz = cameraPosition.Z - rootPos.Z
            local distance = math.sqrt(dx * dx + dy * dy + dz * dz)
            local distanceTenth = math.floor(distance * 10 + 0.5)
            local distanceX = boxX + boxWidth / 2
            local distanceY = boxY + boxHeight + 5
            if not esp.distanceOn then
                esp.distance.Text = string.format("%.1f studs", distanceTenth / 10)
                esp.distance.Position = Vector2.new(distanceX, distanceY)
                esp.distance.Visible = true
                esp.distanceOn = true
                esp.distanceTenth = distanceTenth
                esp.distancePosX, esp.distancePosY = distanceX, distanceY
            else
                if esp.distanceTenth ~= distanceTenth then
                    esp.distanceTenth = distanceTenth
                    esp.distance.Text = string.format("%.1f studs", distanceTenth / 10)
                end
                if esp.distancePosX ~= distanceX or esp.distancePosY ~= distanceY then
                    esp.distancePosX, esp.distancePosY = distanceX, distanceY
                    esp.distance.Position = Vector2.new(distanceX, distanceY)
                end
            end
        elseif esp.distanceOn then
            esp.distance.Visible = false
            esp.distanceOn = false
        end

        if showSkeletons then
            ensureSkeletonLines(esp, character)
            for i = 1, #esp.skeletonLines do
                local lineData = esp.skeletonLines[i]
                local skeletonLine = lineData[1]
                local parentPart = lineData[2]
                local childPart = lineData[3]
                if parentPart and parentPart.Parent and childPart and childPart.Parent then
                    local parentPosition = camera:WorldToViewportPoint(parentPart.Position)
                    local childPosition = camera:WorldToViewportPoint(childPart.Position)
                    skeletonLine.From = Vector2.new(parentPosition.X, parentPosition.Y)
                    skeletonLine.To = Vector2.new(childPosition.X, childPosition.Y)
                    if not skeletonLine.Visible then
                        skeletonLine.Visible = true
                    end
                elseif skeletonLine.Visible then
                    skeletonLine.Visible = false
                end
            end
            esp.skeletonOn = true
        elseif esp.skeletonOn then
            for i = 1, #esp.skeletonLines do
                esp.skeletonLines[i][1].Visible = false
            end
            esp.skeletonOn = false
        end

        if showTracer then
            local hideTracer = teamCheck and isPlayer and isPlayerSameTeam(target, localPlayer)
            if hideTracer then
                if esp.tracerOn then
                    esp.tracer.Visible = false
                    esp.tracerOn = false
                end
            else
                local tracerY
                local tracerPosition = ESP_SETTINGS.TracerPosition
                if tracerPosition == "Top" then
                    tracerY = 0
                elseif tracerPosition == "Middle" then
                    tracerY = viewportSize.Y / 2
                else
                    tracerY = viewportSize.Y
                end
                local fromX, fromY = viewportSize.X / 2, tracerY
                local toX, toY = screenPoint.X, screenPoint.Y
                if not esp.tracerOn then
                    esp.tracer.Color = ESP_SETTINGS.TracerColor
                    esp.tracer.Thickness = ESP_SETTINGS.TracerThickness
                    esp.tracer.From = Vector2.new(fromX, fromY)
                    esp.tracer.To = Vector2.new(toX, toY)
                    esp.tracerFX, esp.tracerFY = fromX, fromY
                    esp.tracerTX, esp.tracerTY = toX, toY
                    esp.tracer.Visible = true
                    esp.tracerOn = true
                elseif esp.tracerFX ~= fromX or esp.tracerFY ~= fromY
                    or esp.tracerTX ~= toX or esp.tracerTY ~= toY then
                    esp.tracer.From = Vector2.new(fromX, fromY)
                    esp.tracer.To = Vector2.new(toX, toY)
                    esp.tracerFX, esp.tracerFY = fromX, fromY
                    esp.tracerTX, esp.tracerTY = toX, toY
                end
            end
        elseif esp.tracerOn then
            esp.tracer.Visible = false
            esp.tracerOn = false
        end
        end
    end
end

for _, player in ipairs(Players:GetPlayers()) do
    if player ~= localPlayer then
        createEsp(player)
    end
end

Players.PlayerAdded:Connect(function(player)
    if player ~= localPlayer and not cache[player] then
        createEsp(player)
    end
end)

Players.PlayerRemoving:Connect(function(player)
    removeEsp(player)
end)

--// Боты/НПС: модели в workspace с Humanoid, не привязанные к игрокам
local function isNpcModel(model)
    if not model or not model:IsA("Model") then return false end
    if model == localPlayer.Character or model == resolvePlayerCharacter(localPlayer) then return false end
    if Players:GetPlayerFromCharacter(model) then return false end
    -- Кастомные тела игроков не должны считаться ботами.
    if isCustomPlayerBody(model) then return false end
    return getCharacterHumanoid(model) ~= nil
end

local function addNpcFromInstance(instance)
    if instance:IsA("Model") then
        if isNpcModel(instance) and not cache[instance] then
            createEsp(instance)
        end
    elseif instance:IsA("Humanoid") then
        local model = instance.Parent
        while model and model ~= workspace and not model:IsA("Model") do
            model = model.Parent
        end
        if model and model ~= workspace and isNpcModel(model) and not cache[model] then
            createEsp(model)
        end
    end
end

forEachCharacterModel(workspace, function(model)
    addNpcFromInstance(model)
end)

workspace.DescendantAdded:Connect(addNpcFromInstance)

workspace.DescendantRemoving:Connect(function(instance)
    if instance:IsA("Model") then
        if cache[instance] then removeEsp(instance) end
    elseif instance:IsA("Humanoid") then
        local model = instance.Parent
        while model and model ~= workspace and not model:IsA("Model") do
            model = model.Parent
        end
        if model and cache[model] then removeEsp(model) end
    end
end)

RunService.RenderStepped:Connect(updateEsp)
return ESP_SETTINGS
