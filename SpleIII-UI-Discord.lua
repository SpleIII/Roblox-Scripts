local DiscordLib = {}
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local LocalPlayer = game:GetService("Players").LocalPlayer
local Mouse = LocalPlayer:GetMouse()
local HttpService = game:GetService("HttpService")
local pfp
local user
local tag
local userinfo = {}

pcall(function()
	userinfo = HttpService:JSONDecode(readfile("discordlibinfo.txt"));
end)

pfp = userinfo["pfp"] or "https://www.roblox.com/headshot-thumbnail/image?userId=".. game.Players.LocalPlayer.UserId .."&width=420&height=420&format=png"
user = game.Players.LocalPlayer.DisplayName
userid = game.Players.LocalPlayer.Name

local function SaveInfo()
	userinfo["pfp"] = pfp
	writefile("discordlibinfo.txt", HttpService:JSONEncode(userinfo));
end

local function MakeDraggable(topbarobject, object)
	local Dragging = nil
	local DragInput = nil
	local DragStart = nil
	local StartPosition = nil

	local function Update(input)
		local Delta = input.Position - DragStart
		local pos =
			UDim2.new(
				StartPosition.X.Scale,
				StartPosition.X.Offset + Delta.X,
				StartPosition.Y.Scale,
				StartPosition.Y.Offset + Delta.Y
			)
		-- Окно нельзя утащить за пределы экрана: иначе остаётся лишь узкая полоска.
		local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		local size = object.AbsoluteSize
		local anchor = object.AnchorPoint
		local centerX = pos.X.Scale * viewport.X + pos.X.Offset
		local centerY = pos.Y.Scale * viewport.Y + pos.Y.Offset
		local left = centerX - size.X * anchor.X
		local top = centerY - size.Y * anchor.Y
		left = math.clamp(left, 0, math.max(0, viewport.X - size.X))
		top = math.clamp(top, 0, math.max(0, viewport.Y - size.Y))
		object.Position = UDim2.new(0, left + size.X * anchor.X, 0, top + size.Y * anchor.Y)
	end

	topbarobject.InputBegan:Connect(
		function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				Dragging = true
				DragStart = input.Position
				StartPosition = object.Position

				input.Changed:Connect(
					function()
						if input.UserInputState == Enum.UserInputState.End then
							Dragging = false
						end
					end
				)
			end
		end
	)

	topbarobject.InputChanged:Connect(
		function(input)
			if
				input.UserInputType == Enum.UserInputType.MouseMovement or
					input.UserInputType == Enum.UserInputType.Touch
			then
				DragInput = input
			end
		end
	)

	UserInputService.InputChanged:Connect(
		function(input)
			if input == DragInput and Dragging then
				Update(input)
			end
		end
	)
end

local Discord = Instance.new("ScreenGui")
Discord.Name = "SpleIII"
Discord.Parent = game.CoreGui
Discord.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	--// Темы интерфейса и сохранение настроек между запусками.
	local CONFIG_FILE = "SpleIII-Config.json"

	--// Объединяем customServers из файла и из памяти (getgenv), чтобы
	--// не потерять серверы ни при отсутствии записи в файл, ни при
	--// устаревшем снимке в памяти. При совпадении id побеждает источник,
	--// который передан вторым (более свежий).
	local function mergeCustomServersConfig(target, source)
		for placeKey, sourceList in pairs(source) do
			if type(sourceList) == "table" then
				local targetList = target[placeKey]
				if type(targetList) ~= "table" then
					targetList = {}
					target[placeKey] = targetList
				end
				local indexById = {}
				for index, server in ipairs(targetList) do
					if type(server) == "table" and type(server.id) == "string" then
						indexById[server.id] = index
					end
				end
				for _, server in ipairs(sourceList) do
					if type(server) == "table" then
						local existing = type(server.id) == "string" and indexById[server.id] or nil
						if existing then
							targetList[existing] = server
						else
							targetList[#targetList + 1] = server
							if type(server.id) == "string" then
								indexById[server.id] = #targetList
							end
						end
					end
				end
			end
		end
	end

	local function mergeConfigTable(target, source)
		for k, v in pairs(source) do
			if k == "customServers" and type(v) == "table" then
				if type(target.customServers) ~= "table" then
					target.customServers = {}
				end
				mergeCustomServersConfig(target.customServers, v)
			else
				target[k] = v
			end
		end
	end

	local function loadConfig()
		local cfg = {}
		local fileLoaded = false
		local fileError = nil
		--// Не полагаемся на isfile(): в части экзекьюторов (в т.ч. Xeno)
		--// её может не быть, хотя readfile/writefile работают. Просто
		--// пробуем прочитать файл; отсутствие файла — штатная ситуация.
		if type(readfile) == "function" then
			local okRead, content = pcall(readfile, CONFIG_FILE)
			if not okRead then
				fileError = tostring(content)
			elseif type(content) == "string" and content ~= "" then
				--// Убираем BOM, если файл был сохранён с ним.
				content = string.gsub(content, "^\239\187\191", "")
				local okDecode, decoded = pcall(function()
					return HttpService:JSONDecode(content)
				end)
				if okDecode and type(decoded) == "table" then
					for k, v in pairs(decoded) do
						cfg[k] = v
					end
					fileLoaded = true
				else
					fileError = "JSONDecode failed"
				end
			end
		else
			fileError = "readfile unavailable"
		end
		pcall(function()
			if type(getgenv) == "function" then
				local env = getgenv()
				if type(env.SpleIII_Config) == "table" then
					mergeConfigTable(cfg, env.SpleIII_Config)
				end
			end
		end)
		return cfg, fileLoaded, fileError
	end

	local DiscordConfig = loadConfig()

	local function saveConfig()
		pcall(function()
			if type(getgenv) == "function" then
				local env = getgenv()
				env.SpleIII_Config = DiscordConfig
			end
		end)
		pcall(function()
			if type(writefile) == "function" then
				writefile(CONFIG_FILE, HttpService:JSONEncode(DiscordConfig))
			end
		end)
	end

	local THEME_ROLE_DEFAULTS = {
		window = {{32, 34, 37}},
		windowHover = {{40, 43, 46}},
		userpad = {{41, 43, 47}},
		inset = {{31, 33, 36}},
		panel = {{47, 49, 54}},
		card = {{54, 57, 63}},
		inputOuter = {{37, 40, 43}},
		input = {{48, 51, 57}},
		inputInner = {{42, 44, 48}},
		channel = {{52, 55, 60}},
		channelSelected = {{57, 60, 67}},
		soft = {{53, 56, 62}},
		hover = {{72, 76, 82}},
		sep = {{64, 68, 73}, {66, 69, 74}, {27, 42, 53}},
		sliderTrack = {{79, 84, 92}},
		overlay = {{22, 22, 22}},
		bubble = {{38, 38, 38}},
		scroll = {{18, 19, 21}, {28, 29, 32}},
		avatarBg = {{80, 83, 88}},
		edit = {{116, 127, 141}},
		editHover = {{104, 114, 127}},
		glow = {{15, 15, 15}},
		text = {{255, 255, 255}},
		textSoft = {{212, 212, 212}, {220, 221, 222}, {220, 220, 220}, {222, 222, 222}, {210, 210, 210}},
		textLight = {{184, 186, 189}, {171, 172, 176}, {193, 195, 197}, {200, 200, 200}},
		textMuted = {{127, 131, 137}, {142, 146, 152}, {126, 130, 136}, {119, 122, 127}, {113, 117, 123}, {114, 118, 125}, {101, 108, 116}, {99, 102, 109}, {150, 153, 158}},
		textMuted2 = {{79, 82, 88}, {91, 95, 101}, {210, 211, 212}},
		accent = {{114, 137, 228}, {114, 137, 218}},
		accentHover = {{103, 123, 196}},
		success = {{67, 181, 129}},
		danger = {{240, 71, 71}},
	}

	local DEFAULT_ROLE_COLORS = {}
	for role, defaults in pairs(THEME_ROLE_DEFAULTS) do
		DEFAULT_ROLE_COLORS[role] = defaults[1]
	end

	local THEME_DEFS = {
		{
			id = "dark",
			name = "Dark",
			colors = {
				window = {49, 51, 56},
				windowHover = {66, 69, 75},
				userpad = {35, 37, 41},
				inset = {30, 31, 34},
				panel = {43, 45, 49},
				card = {56, 58, 64},
				inputOuter = {30, 31, 34},
				input = {56, 58, 64},
				inputInner = {49, 51, 56},
				channel = {60, 63, 70},
				channelSelected = {64, 66, 73},
				soft = {49, 51, 56},
				hover = {64, 66, 73},
				sep = {62, 65, 71},
				sliderTrack = {64, 68, 75},
				overlay = {22, 23, 25},
				bubble = {30, 31, 34},
				scroll = {30, 31, 34},
				avatarBg = {88, 101, 242},
				edit = {88, 101, 242},
				editHover = {71, 82, 196},
				glow = {20, 21, 23},
				text = {242, 243, 245},
				textSoft = {219, 222, 225},
				textLight = {181, 186, 191},
				textMuted = {148, 155, 164},
				textMuted2 = {128, 132, 142},
				accent = {88, 101, 242},
				accentHover = {71, 82, 196},
				success = {35, 165, 90},
				danger = {218, 55, 60},
			},
		},
		{
			id = "light",
			name = "Light",
			colors = {
				window = {255, 255, 255},
				windowHover = {232, 234, 238},
				userpad = {232, 234, 238},
				inset = {242, 243, 245},
				panel = {245, 246, 248},
				card = {232, 234, 238},
				inputOuter = {226, 229, 233},
				input = {237, 239, 242},
				inputInner = {245, 246, 248},
				channel = {224, 227, 232},
				channelSelected = {213, 217, 223},
				soft = {238, 240, 243},
				hover = {207, 212, 219},
				sep = {222, 225, 230},
				sliderTrack = {196, 201, 210},
				overlay = {22, 22, 22},
				bubble = {245, 246, 248},
				scroll = {200, 204, 211},
				avatarBg = {88, 101, 242},
				edit = {88, 101, 242},
				editHover = {71, 82, 196},
				glow = {15, 15, 15},
				text = {49, 51, 56},
				textSoft = {77, 80, 87},
				textLight = {110, 113, 121},
				textMuted = {128, 132, 142},
				textMuted2 = {148, 152, 160},
				accent = {88, 101, 242},
				accentHover = {71, 82, 196},
				success = {35, 165, 90},
				danger = {218, 55, 60},
			},
		},
		{
			id = "midnight",
			name = "Midnight",
			colors = {
				window = {26, 28, 39},
				windowHover = {38, 41, 57},
				userpad = {19, 21, 29},
				inset = {16, 17, 24},
				panel = {25, 28, 38},
				card = {36, 40, 54},
				inputOuter = {18, 20, 28},
				input = {38, 42, 57},
				inputInner = {30, 33, 45},
				channel = {50, 56, 78},
				channelSelected = {59, 65, 91},
				soft = {30, 33, 45},
				hover = {57, 62, 86},
				sep = {48, 52, 68},
				sliderTrack = {58, 64, 89},
				overlay = {12, 13, 18},
				bubble = {17, 19, 26},
				scroll = {16, 17, 24},
				avatarBg = {96, 120, 255},
				edit = {96, 120, 255},
				editHover = {74, 95, 214},
				glow = {10, 11, 16},
				text = {235, 238, 248},
				textSoft = {204, 211, 230},
				textLight = {164, 174, 202},
				textMuted = {122, 132, 163},
				textMuted2 = {92, 102, 130},
				accent = {96, 120, 255},
				accentHover = {74, 95, 214},
				success = {35, 165, 90},
				danger = {218, 55, 60},
			},
		},
		{
			id = "emerald",
			name = "Emerald",
			colors = {
				window = {28, 37, 33},
				windowHover = {41, 54, 48},
				userpad = {20, 27, 24},
				inset = {17, 22, 20},
				panel = {27, 36, 32},
				card = {39, 51, 46},
				inputOuter = {18, 24, 21},
				input = {40, 53, 47},
				inputInner = {32, 42, 38},
				channel = {53, 71, 63},
				channelSelected = {63, 84, 74},
				soft = {32, 42, 38},
				hover = {60, 79, 70},
				sep = {49, 63, 57},
				sliderTrack = {63, 84, 74},
				overlay = {12, 17, 15},
				bubble = {17, 22, 20},
				scroll = {17, 22, 20},
				avatarBg = {46, 168, 108},
				edit = {46, 168, 108},
				editHover = {37, 135, 86},
				glow = {10, 15, 13},
				text = {238, 247, 241},
				textSoft = {211, 229, 219},
				textLight = {170, 200, 184},
				textMuted = {124, 154, 138},
				textMuted2 = {94, 122, 107},
				accent = {46, 168, 108},
				accentHover = {37, 135, 86},
				success = {35, 165, 90},
				danger = {218, 55, 60},
			},
		},
		{
			id = "amethyst",
			name = "Amethyst",
			colors = {
				window = {35, 31, 47},
				windowHover = {51, 45, 68},
				userpad = {26, 23, 35},
				inset = {22, 19, 30},
				panel = {34, 30, 46},
				card = {48, 42, 64},
				inputOuter = {24, 20, 33},
				input = {49, 43, 66},
				inputInner = {40, 35, 54},
				channel = {68, 58, 94},
				channelSelected = {80, 69, 111},
				soft = {40, 35, 54},
				hover = {76, 65, 104},
				sep = {61, 53, 84},
				sliderTrack = {79, 68, 109},
				overlay = {16, 13, 22},
				bubble = {22, 19, 30},
				scroll = {22, 19, 30},
				avatarBg = {142, 116, 245},
				edit = {142, 116, 245},
				editHover = {116, 92, 210},
				glow = {13, 10, 18},
				text = {242, 238, 250},
				textSoft = {220, 212, 238},
				textLight = {184, 172, 212},
				textMuted = {142, 130, 168},
				textMuted2 = {110, 99, 136},
				accent = {142, 116, 245},
				accentHover = {116, 92, 210},
				success = {35, 165, 90},
				danger = {232, 72, 96},
			},
		},
		{
			id = "crimson",
			name = "Crimson",
			colors = {
				window = {40, 30, 33},
				windowHover = {58, 44, 48},
				userpad = {30, 22, 25},
				inset = {25, 18, 21},
				panel = {39, 29, 32},
				card = {54, 42, 46},
				inputOuter = {27, 20, 22},
				input = {55, 42, 46},
				inputInner = {45, 35, 38},
				channel = {74, 56, 61},
				channelSelected = {89, 68, 75},
				soft = {45, 35, 38},
				hover = {85, 64, 70},
				sep = {68, 51, 56},
				sliderTrack = {88, 67, 73},
				overlay = {18, 13, 15},
				bubble = {25, 18, 21},
				scroll = {25, 18, 21},
				avatarBg = {225, 69, 84},
				edit = {225, 69, 84},
				editHover = {188, 53, 67},
				glow = {15, 10, 12},
				text = {250, 240, 242},
				textSoft = {232, 212, 216},
				textLight = {200, 172, 178},
				textMuted = {160, 130, 136},
				textMuted2 = {126, 99, 105},
				accent = {225, 69, 84},
				accentHover = {188, 53, 67},
				success = {35, 165, 90},
				danger = {236, 82, 96},
			},
		},
	}
	local function rgbKey(rgb)
		return string.format("%d,%d,%d", rgb[1], rgb[2], rgb[3])
	end

	local function colorKey(color)
		return string.format(
			"%d,%d,%d",
			math.floor(color.R * 255 + 0.5),
			math.floor(color.G * 255 + 0.5),
			math.floor(color.B * 255 + 0.5)
		)
	end

	local THEME_BY_ID = {}
	for _, theme in ipairs(THEME_DEFS) do
		THEME_BY_ID[theme.id] = theme
		local bg = theme.colors.window or DEFAULT_ROLE_COLORS.window
		local panel = theme.colors.panel or DEFAULT_ROLE_COLORS.panel
		local accent = theme.colors.accent or DEFAULT_ROLE_COLORS.accent
		theme.preview = {
			bg = Color3.fromRGB(bg[1], bg[2], bg[3]),
			panel = Color3.fromRGB(panel[1], panel[2], panel[3]),
			accent = Color3.fromRGB(accent[1], accent[2], accent[3]),
		}
	end

	--// Язык интерфейса: английский по умолчанию, русский и английский в списке.
	local LANGUAGE_PAIRS = {
		--// Названия тем.
		{ "Dark", "Тёмная" },
		{ "Light", "Светлая" },
		{ "Midnight", "Полночь" },
		{ "Emerald", "Изумрудная" },
		{ "Amethyst", "Аметист" },
		{ "Crimson", "Кровавая" },
		--// Собственные строки UI-библиотеки.
		{ "My Account", "Учётная запись" },
		{ "Appearance", "Внешний вид" },
		{ "Language", "Язык" },
		{ "SETTINGS", "НАСТРОЙКИ" },
		{ "MY ACCOUNT", "УЧЁТНАЯ ЗАПИСЬ" },
		{ "APPEARANCE", "ВНЕШНИЙ ВИД" },
		{ "LANGUAGE", "ЯЗЫК" },
		{ "Interface theme. Your choice is saved automatically.", "Тема интерфейса. Выбор сохраняется автоматически." },
		{ "Edit", "Изменить" },
		{ "Change", "Сменить" },
		{ "Close", "Закрыть" },
		{ "Reset", "Сбросить" },
		{ "Change your avatar", "Сменить аватар" },
		{ "Enter your new profile in a Roblox decal link.", "Введите ссылку на новую деколь Roblox." },
		{ "Change your username", "Сменить имя пользователя" },
		{ "Enter your new username.", "Введите новое имя пользователя." },
		{ "USERNAME", "ИМЯ ПОЛЬЗОВАТЕЛЯ" },
		{ "CHAGNE    AVATAR", "СМЕНИТЬ    АВАТАР" },
		{ "LMB", "ЛКМ" },
		{ "RMB", "ПКМ" },
		{ "MMB", "СКМ" },
		--// Серверы, каналы и панели хаба.
		{ "Functions", "Функции" },
		{ "Shooters", "Шутеры" },
		{ "Clicker", "Кликер" },
		{ "World", "Мир" },
		{ "Misc", "Прочее" },
		{ "Settings", "Настройки" },
		{ "Links", "Ссылки" },
		{ "SCREAMER", "СКРИМЕР" },
		{ "Simple functions", "Простые функции" },
		{ "Chams", "Чамсы" },
		{ "Checks", "Проверки" },
		{ "Aim settings", "Настройки наведения" },
		{ "Zoom", "Зум" },
		{ "Teleport to players", "Телепорт к игрокам" },
		{ "DO NOT PRESS", "НЕ НАЖИМАЙ" },
		{ "Theme is saved between launches", "Тема сохраняется между запусками" },
		{ "Theme", "Тема" },
		{ "Hide UI", "Скрыть UI" },
		{ "Rejoin", "Перезайти" },
		--// Уведомления и простые функции.
		{ "Cheats", "Читы" },
		{ "OK", "Ок" },
		{ "Fly", "Флай" },
		{ "Fly - Enabled", "Флай - Включён" },
		{ "Fly - Disabled", "Флай - Выключен" },
		{ "Fly key", "Клавиша флая" },
		{ "Noclip", "Ноклип" },
		{ "Noclip - Enabled", "Ноклип - Включён" },
		{ "Noclip - Disabled", "Ноклип - Выключен" },
		{ "Noclip key", "Клавиша ноклипа" },
		{ "Freecam", "Свободная камера" },
		{ "Freecam - Enabled", "Свободная камера - Включена" },
		{ "Freecam - Disabled", "Свободная камера - Выключена" },
		{ "Freecam key", "Клавиша свободной камеры" },
		{ "Character settings", "Параметры персонажа" },
		{ "Walk speed", "Скорость бега" },
		{ "Reset speed", "Сбросить скорость" },
		{ "Jump power", "Сила прыжка" },
		{ "Reset jump", "Сбросить прыжок" },
		{ "Gravity", "Гравитация" },
		{ "Reset gravity", "Сбросить гравитацию" },
		--// WallHack / ESP / Chams.
		{ "WallHack", "ВаллХак" },
		{ "WallHack - Enabled", "WallHack - Включён" },
		{ "WallHack - Disabled", "WallHack - Выключен" },
		{ "Box", "Бокс" },
		{ "Nickname", "Никнейм" },
		{ "Health", "Здоровье" },
		{ "Tracer", "Трасер" },
		{ "Distance", "Дистанция" },
		{ "Ignore bots", "Игнорировать ботов" },
		{ "Team check", "Проверка команды" },
		{ "Wall check", "Проверка стен" },
		{ "Skeleton", "Скелет" },
		{ "Bypass #2: ESP objects", "Обход №2: ESP объектами" },
		{ "Visible", "Видимые" },
		{ "Visible color", "Цвет видимых" },
		{ "Invisible", "Невидимые" },
		{ "Invisible color", "Цвет невидимых" },
		{ "Chams transparency", "Прозрачность чамсов" },
		--// AimBot / Silent Aim.
		{ "Aimbot", "АимБот" },
		{ "Silent Aim - Enabled (weapon/bodycam)", "Silent Aim - Включён (оружие/bodycam)" },
		{ "Silent Aim - Enabled", "Silent Aim - Включён" },
		{ "Silent Aim is not supported by this executor", "Silent Aim не поддерживается этим экзекутором" },
		{ "Silent Aim - Disabled", "Silent Aim - Выключен" },
		{ "Keep target", "Сохранять цель" },
		{ "Aimbot mode (Toggle/Hold)", "Режим аимбота (Toggle/Hold)" },
		{ "Aimbot mode: Toggle", "Режим аимбота: Toggle" },
		{ "Aimbot mode: Hold", "Режим аимбота: Hold" },
		{ "Aimbot key", "Клавиша аимбота" },
		{ "Aimbot: Active", "АимБот: Активен" },
		{ "Aimbot: Paused", "АимБот: На паузе" },
		{ "Smoothing (0 — sharp, 100 — smooth)", "Сглаживание (0 — резко, 100 — плавно)" },
		{ "Max distance (0 = unlimited)", "Макс. дистанция (0 = без лимита)" },
		{ "Target priority", "Приоритет цели" },
		{ "Priority: FOV", "Приоритет: FOV" },
		{ "Priority: Distance", "Приоритет: Дистанция" },
		{ "Priority: Health", "Приоритет: Здоровье" },
		{ "Aim mode", "Режим наведения" },
		{ "Auto", "Авто" },
		{ "Mouse (camera)", "Мышь (камера)" },
		{ "Cursor", "Курсор" },
		{ "Weapon (bodycam)", "Оружие (bodycam)" },
		{ "Weapon bodycam not found, auto mode enabled", "Оружие bodycam не найдено, включён авто-режим" },
		{ "Aim: Auto", "Наведение: Авто" },
		{ "Aim: Mouse (camera)", "Наведение: Мышь (камера)" },
		{ "Aim: Cursor", "Наведение: Курсор" },
		{ "Aim: CFrame (bodycam)", "Наведение: CFrame (bodycam)" },
		{ "Aim: Weapon (bodycam)", "Наведение: Оружие (bodycam)" },
		--// TriggerBot.
		{ "Enable", "Включить" },
		{ "Mode (Toggle/Hold)", "Режим (Toggle/Hold)" },
		{ "Trigger key", "Клавиша триггера" },
		{ "Shoot at bots/NPC", "Стрелять по ботам/NPC" },
		{ "Capture radius (px)", "Радиус захвата (px)" },
		{ "Delay between shots (ms)", "Задержка между выстрелами (мс)" },
		--// Clicker / World / Misc / Socials.
		{ "Auto clicker", "Авто-кликер" },
		{ "Speed (sec)", "Скорость (сек)" },
		{ "Clicker key", "Клавиша кликера" },
		{ "Change time", "Изменить время" },
		{ "Time of day", "Время суток" },
		{ "Reset time", "Сбросить время" },
		{ "Enable zoom", "Включить зум" },
		{ "Select player", "Выбрать игрока" },
		{ "Refresh list", "Обновить список" },
		{ "Teleport to player", "Телепорт к игроку" },
		{ "Discord Server", "Дискорд Сервер" },
		{ "Discord Studio", "Дискорд Студия" },
		{ "Telegram", "Телеграм" },
		--// Горячие клавиши, уведомления модулей и языковая панель.
		{ "Hotkeys", "Горячие клавиши" },
		{ "HOTKEYS", "ГОРЯЧИЕ КЛАВИШИ" },
		{ "Hide UI shortcut", "Бинд скрытия UI" },
		{ "Click the key below and press a new key to change the hide UI shortcut.", "Нажмите на поле ниже и нажмите новую клавишу, чтобы изменить бинд скрытия UI." },
		{ "Press key", "Нажмите клавишу" },
		{ "Choose a language", "Выберите язык" },
		{ "Choose the language you want Discord to display in.", "Выберите язык, на котором будет отображаться Discord." },
		{ "Aimbot - Enabled", "АимБот - Включён" },
		{ "Aimbot - Disabled", "АимБот - Выключен" },
		{ "TriggerBot - Enabled", "Триггер - Включён" },
		{ "TriggerBot - Disabled", "Триггер - Выключен" },
		{ "TriggerBot: Active", "Триггер: Активен" },
		{ "TriggerBot: Paused", "Триггер: На паузе" },
		{ "Auto clicker - Enabled", "Авто-кликер - Включён" },
		{ "Auto clicker - Disabled", "Авто-кликер - Выключен" },
		{ "Clicker: Active", "Кликер: Активен" },
		{ "Clicker: Paused", "Кликер: На паузе" },
		{ "Chams - Enabled", "Чамсы - Включены" },
		{ "Chams - Disabled", "Чамсы - Выключены" },
		{ "Time - Enabled", "Время - Включено" },
		{ "Time - Disabled", "Время - Выключено" },
		{ "Zoom key", "Клавиша зума" },
		{ "Zoom strength (FOV)", "Сила зума (FOV)" },
		{ "Zoom - Enabled", "Зум - Включён" },
		{ "Zoom - Disabled", "Зум - Выключен" },
		{ "Zoom: Active", "Зум: Активен" },
		{ "Zoom: Paused", "Зум: На паузе" },
		--// Кастомные серверы и пользовательские скрипты.
		{ "Scripts", "Скрипты" },
		{ "Server scripts", "Скрипты сервера" },
		{ "Toggle: runs while enabled. Button: runs once.", "Тумблер — пока включён, кнопка — один раз." },
		{ "Infinite loops must call task.wait(), otherwise the script cannot be stopped.", "В бесконечных циклах обязательно вызывайте task.wait(), иначе скрипт не остановить." },
		{ "Add element", "Добавить элемент" },
		{ "Edit elements", "Редактор элементов" },
		{ "No elements yet — add the first one.", "Элементов пока нет — добавь первый." },
		{ "New server", "Новый сервер" },
		{ "Server name", "Название сервера" },
		{ "e.g. Auto-farm", "Например: Автофарм" },
		{ "Create", "Создать" },
		{ "Cancel", "Отмена" },
		{ "Save", "Сохранить" },
		{ "Delete", "Удалить" },
		{ "Delete server", "Удалить сервер" },
		{ "Rename", "Переименовать" },
		{ "Rename server", "Переименовать сервер" },
		{ "Built-in server", "Встроенный сервер" },
		{ "Cannot be changed or deleted", "Нельзя изменить или удалить" },
		{ "Delete server?", "Удалить сервер?" },
		{ "All elements and scripts of this server will be deleted.", "Все элементы и скрипты этого сервера будут удалены." },
		{ "New element", "Новый элемент" },
		{ "Edit element", "Изменить элемент" },
		{ "Type:", "Тип:" },
		{ "Button", "Кнопка" },
		{ "Toggle", "Тумблер" },
		{ "Element name", "Название элемента" },
		{ "Code pieces (click to insert):", "Готовые части кода (нажми, чтобы вставить):" },
		{ "Write Lua code or insert a code piece above", "Напиши код или вставь часть кода кнопкой выше" },
		{ "Done", "Готово" },
		{ "Enter server name", "Введите название сервера" },
		{ "Server name is too long", "Слишком длинное название сервера" },
		{ "Server with this name already exists", "Сервер с таким названием уже есть" },
		{ "Enter element name", "Введите название элемента" },
		{ "Element name is too long", "Слишком длинное название элемента" },
		{ "Element with this name already exists", "Элемент с таким названием уже есть" },
		{ "Enter script code", "Введите код скрипта" },
		{ "Empty script", "Пустой скрипт" },
		{ "Compilation failed", "Ошибка компиляции" },
		{ "Script error", "Ошибка скрипта" },
		{ "Scripts unavailable", "Скрипты недоступны" },
		{ "This executor does not support loadstring, Lua scripts cannot run.", "Экзекутор не поддерживает loadstring — запустить Lua-скрипт нельзя." },
		{ "File saving is unavailable: servers will reset after restart.", "Сохранение файлов недоступно — серверы сбросятся после перезапуска." },
		{ "Toggle: loop", "Тумблер: цикл" },
		{ "Toggle: delay", "Тумблер: задержка" },
		{ "Bind: key", "Бинд: клавиша" },
		{ "Bind: mouse", "Бинд: мышь" },
		{ "Button: one-shot", "Кнопка: разово" },
		{ "UI notification", "Уведомление UI" },
		{ "Open UI channel", "Открыть канал UI" },
		{ "Cleanup on stop", "Очистка при остановке" },
		{ "Choose module", "Выбор модуля" },
		{ "Select a module type — base code will be inserted.", "Выбери тип модуля — базовый код подставится автоматически." },
	}

	--// Переводы на украинский и польский (ключ — английская строка из LANGUAGE_PAIRS).
	local LANGUAGE_TRANSLATIONS = {
		uk = {
			["Dark"] = "Темна",
			["Light"] = "Світла",
			["Midnight"] = "Північ",
			["Emerald"] = "Смарагдова",
			["Amethyst"] = "Аметист",
			["Crimson"] = "Кривава",
			["My Account"] = "Обліковий запис",
			["Appearance"] = "Зовнішній вигляд",
			["Language"] = "Мова",
			["SETTINGS"] = "НАЛАШТУВАННЯ",
			["MY ACCOUNT"] = "ОБЛІКОВИЙ ЗАПИС",
			["APPEARANCE"] = "ЗОВНІШНІЙ ВИГЛЯД",
			["LANGUAGE"] = "МОВА",
			["HOTKEYS"] = "ГАРЯЧІ КЛАВІШІ",
			["Interface theme. Your choice is saved automatically."] = "Тема інтерфейсу. Вибір зберігається автоматично.",
			["Edit"] = "Змінити",
			["Change"] = "Змінити",
			["Close"] = "Закрити",
			["Reset"] = "Скинути",
			["Change your avatar"] = "Змінити аватар",
			["Enter your new profile in a Roblox decal link."] = "Введіть посилання на нову декаль Roblox.",
			["Change your username"] = "Змінити ім'я користувача",
			["Enter your new username."] = "Введіть нове ім'я користувача.",
			["USERNAME"] = "ІМ'Я КОРИСТУВАЧА",
			["CHAGNE    AVATAR"] = "ЗМІНИТИ    АВАТАР",
			["LMB"] = "ЛКМ",
			["RMB"] = "ПКМ",
			["MMB"] = "СКМ",
			["Functions"] = "Функції",
			["Shooters"] = "Шутери",
			["Clicker"] = "Клікер",
			["World"] = "Світ",
			["Misc"] = "Різне",
			["Settings"] = "Налаштування",
			["Links"] = "Посилання",
			["SCREAMER"] = "СКРИМЕР",
			["Simple functions"] = "Прості функції",
			["Chams"] = "Чамси",
			["Checks"] = "Перевірки",
			["Aim settings"] = "Налаштування наведення",
			["Zoom"] = "Зум",
			["Teleport to players"] = "Телепорт до гравців",
			["DO NOT PRESS"] = "НЕ НАТИСКАЙ",
			["Theme is saved between launches"] = "Тема зберігається між запусками",
			["Theme"] = "Тема",
			["Hide UI"] = "Приховати UI",
			["Rejoin"] = "Перезайти",
			["Cheats"] = "Чити",
			["OK"] = "Ок",
			["Fly"] = "Флай",
			["Fly - Enabled"] = "Флай - Увімкнено",
			["Fly - Disabled"] = "Флай - Вимкнено",
			["Fly key"] = "Клавіша флая",
			["Noclip"] = "Нокліп",
			["Noclip - Enabled"] = "Нокліп - Увімкнено",
			["Noclip - Disabled"] = "Нокліп - Вимкнено",
			["Noclip key"] = "Клавіша нокліпа",
			["Freecam"] = "Вільна камера",
			["Freecam - Enabled"] = "Вільна камера - Увімкнена",
			["Freecam - Disabled"] = "Вільна камера - Вимкнена",
			["Freecam key"] = "Клавіша вільної камери",
			["Character settings"] = "Параметри персонажа",
			["Walk speed"] = "Швидкість бігу",
			["Reset speed"] = "Скинути швидкість",
			["Jump power"] = "Сила стрибка",
			["Reset jump"] = "Скинути стрибок",
			["Gravity"] = "Гравітація",
			["Reset gravity"] = "Скинути гравітацію",
			["WallHack"] = "ВаллХак",
			["WallHack - Enabled"] = "WallHack - Увімкнено",
			["WallHack - Disabled"] = "WallHack - Вимкнено",
			["Box"] = "Бокс",
			["Nickname"] = "Нікнейм",
			["Health"] = "Здоров'я",
			["Tracer"] = "Трейсер",
			["Distance"] = "Дистанція",
			["Ignore bots"] = "Ігнорувати ботів",
			["Team check"] = "Перевірка команди",
			["Wall check"] = "Перевірка стін",
			["Skeleton"] = "Скелет",
			["Bypass #2: ESP objects"] = "Обхід №2: ESP об'єктами",
			["Visible"] = "Видимі",
			["Visible color"] = "Колір видимих",
			["Invisible"] = "Невидимі",
			["Invisible color"] = "Колір невидимих",
			["Chams transparency"] = "Прозорість чамсів",
			["Aimbot"] = "АімБот",
			["Silent Aim - Enabled (weapon/bodycam)"] = "Silent Aim - Увімкнено (зброя/bodycam)",
			["Silent Aim - Enabled"] = "Silent Aim - Увімкнено",
			["Silent Aim is not supported by this executor"] = "Silent Aim не підтримується цим виконавцем",
			["Silent Aim - Disabled"] = "Silent Aim - Вимкнено",
			["Keep target"] = "Зберігати ціль",
			["Aimbot mode (Toggle/Hold)"] = "Режим аімбота (Toggle/Hold)",
			["Aimbot mode: Toggle"] = "Режим аімбота: Toggle",
			["Aimbot mode: Hold"] = "Режим аімбота: Hold",
			["Aimbot key"] = "Клавіша аімбота",
			["Aimbot: Active"] = "АімБот: Активен",
			["Aimbot: Paused"] = "АімБот: На паузі",
			["Smoothing (0 — sharp, 100 — smooth)"] = "Згладжування (0 — різко, 100 — плавно)",
			["Max distance (0 = unlimited)"] = "Макс. дистанція (0 = без ліміту)",
			["Target priority"] = "Пріоритет цілі",
			["Priority: FOV"] = "Пріоритет: FOV",
			["Priority: Distance"] = "Пріоритет: Дистанція",
			["Priority: Health"] = "Пріоритет: Здоров'я",
			["Aim mode"] = "Режим наведення",
			["Auto"] = "Авто",
			["Mouse (camera)"] = "Миша (камера)",
			["Cursor"] = "Курсор",
			["Weapon (bodycam)"] = "Зброя (bodycam)",
			["Weapon bodycam not found, auto mode enabled"] = "Зброю bodycam не знайдено, увімкнено авторежим",
			["Aim: Auto"] = "Наведення: Авто",
			["Aim: Mouse (camera)"] = "Наведення: Миша (камера)",
			["Aim: Cursor"] = "Наведення: Курсор",
			["Aim: CFrame (bodycam)"] = "Наведення: CFrame (bodycam)",
			["Aim: Weapon (bodycam)"] = "Наведення: Зброя (bodycam)",
			["Enable"] = "Увімкнути",
			["Mode (Toggle/Hold)"] = "Режим (Toggle/Hold)",
			["Trigger key"] = "Клавіша тригера",
			["Shoot at bots/NPC"] = "Стріляти по ботам/NPC",
			["Capture radius (px)"] = "Радіус захоплення (px)",
			["Delay between shots (ms)"] = "Затримка між пострілами (мс)",
			["Auto clicker"] = "Авто-клікер",
			["Speed (sec)"] = "Швидкість (сек)",
			["Clicker key"] = "Клавіша клікера",
			["Change time"] = "Змінити час",
			["Time of day"] = "Час доби",
			["Reset time"] = "Скинути час",
			["Enable zoom"] = "Увімкнути зум",
			["Select player"] = "Вибрати гравця",
			["Refresh list"] = "Оновити список",
			["Teleport to player"] = "Телепорт до гравця",
			["Discord Server"] = "Діскорд Сервер",
			["Discord Studio"] = "Діскорд Студія",
			["Telegram"] = "Телеграм",
			["Hotkeys"] = "Гарячі клавіші",
			["Hide UI shortcut"] = "Бінд приховування UI",
			["Click the key below and press a new key to change the hide UI shortcut."] = "Натисніть на поле нижче й натисніть нову клавішу, щоб змінити бінд приховування UI.",
			["Press key"] = "Натисніть клавішу",
			["Choose a language"] = "Виберіть мову",
			["Choose the language you want Discord to display in."] = "Виберіть мову, якою відображатиметься Discord.",
			["Aimbot - Enabled"] = "АімБот - Увімкнено",
			["Aimbot - Disabled"] = "АімБот - Вимкнено",
			["TriggerBot - Enabled"] = "Тригер - Увімкнено",
			["TriggerBot - Disabled"] = "Тригер - Вимкнено",
			["TriggerBot: Active"] = "Тригер: Активний",
			["TriggerBot: Paused"] = "Тригер: На паузі",
			["Auto clicker - Enabled"] = "Авто-клікер - Увімкнено",
			["Auto clicker - Disabled"] = "Авто-клікер - Вимкнено",
			["Clicker: Active"] = "Клікер: Активний",
			["Clicker: Paused"] = "Клікер: На паузі",
			["Chams - Enabled"] = "Чамси - Увімкнено",
			["Chams - Disabled"] = "Чамси - Вимкнено",
			["Time - Enabled"] = "Час - Увімкнено",
			["Time - Disabled"] = "Час - Вимкнено",
			["Zoom key"] = "Клавіша зуму",
			["Zoom strength (FOV)"] = "Сила зуму (FOV)",
			["Zoom - Enabled"] = "Зум - Увімкнено",
			["Zoom - Disabled"] = "Зум - Вимкнено",
			["Zoom: Active"] = "Зум: Активний",
			["Zoom: Paused"] = "Зум: На паузі",
		},
		pl = {
			["Dark"] = "Ciemny",
			["Light"] = "Jasny",
			["Midnight"] = "Północ",
			["Emerald"] = "Szmaragd",
			["Amethyst"] = "Ametyst",
			["Crimson"] = "Krwawy",
			["My Account"] = "Moje konto",
			["Appearance"] = "Wygląd",
			["Language"] = "Język",
			["SETTINGS"] = "USTAWIENIA",
			["MY ACCOUNT"] = "MOJE KONTO",
			["APPEARANCE"] = "WYGLĄD",
			["LANGUAGE"] = "JĘZYK",
			["HOTKEYS"] = "SKRÓTY KLAWISZOWE",
			["Interface theme. Your choice is saved automatically."] = "Motyw interfejsu. Wybór jest zapisywany automatycznie.",
			["Edit"] = "Edytuj",
			["Change"] = "Zmień",
			["Close"] = "Zamknij",
			["Reset"] = "Resetuj",
			["Change your avatar"] = "Zmień awatar",
			["Enter your new profile in a Roblox decal link."] = "Wprowadź link do nowej naklejki Roblox.",
			["Change your username"] = "Zmień nazwę użytkownika",
			["Enter your new username."] = "Wprowadź nową nazwę użytkownika.",
			["USERNAME"] = "NAZWA UŻYTKOWNIKA",
			["CHAGNE    AVATAR"] = "ZMIEŃ    AWATAR",
			["LMB"] = "LPM",
			["RMB"] = "PPM",
			["MMB"] = "ŚPM",
			["Functions"] = "Funkcje",
			["Shooters"] = "Strzelanki",
			["Clicker"] = "Kliker",
			["World"] = "Świat",
			["Misc"] = "Różne",
			["Settings"] = "Ustawienia",
			["Links"] = "Linki",
			["SCREAMER"] = "KRZYK",
			["Simple functions"] = "Proste funkcje",
			["Chams"] = "Chamsy",
			["Checks"] = "Sprawdzanie",
			["Aim settings"] = "Ustawienia celowania",
			["Zoom"] = "Zoom",
			["Teleport to players"] = "Teleport do graczy",
			["DO NOT PRESS"] = "NIE NACISKAJ",
			["Theme is saved between launches"] = "Motyw jest zapisywany między uruchomieniami",
			["Theme"] = "Motyw",
			["Hide UI"] = "Ukryj UI",
			["Rejoin"] = "Dołącz ponownie",
			["Cheats"] = "Cheaty",
			["OK"] = "OK",
			["Fly"] = "Lot",
			["Fly - Enabled"] = "Lot - Włączony",
			["Fly - Disabled"] = "Lot - Wyłączony",
			["Fly key"] = "Klawisz lotu",
			["Noclip"] = "Noclip",
			["Noclip - Enabled"] = "Noclip - Włączony",
			["Noclip - Disabled"] = "Noclip - Wyłączony",
			["Noclip key"] = "Klawisz noclip",
			["Freecam"] = "Wolna kamera",
			["Freecam - Enabled"] = "Wolna kamera - Włączona",
			["Freecam - Disabled"] = "Wolna kamera - Wyłączona",
			["Freecam key"] = "Klawisz wolnej kamery",
			["Character settings"] = "Ustawienia postaci",
			["Walk speed"] = "Szybkość chodu",
			["Reset speed"] = "Resetuj szybkość",
			["Jump power"] = "Siła skoku",
			["Reset jump"] = "Resetuj skok",
			["Gravity"] = "Grawitacja",
			["Reset gravity"] = "Resetuj grawitację",
			["WallHack"] = "WallHack",
			["WallHack - Enabled"] = "WallHack - Włączony",
			["WallHack - Disabled"] = "WallHack - Wyłączony",
			["Box"] = "Pudełko",
			["Nickname"] = "Nick",
			["Health"] = "Zdrowie",
			["Tracer"] = "Smuga",
			["Distance"] = "Odległość",
			["Ignore bots"] = "Ignoruj boty",
			["Team check"] = "Sprawdzanie drużyny",
			["Wall check"] = "Sprawdzanie ścian",
			["Skeleton"] = "Szkielet",
			["Bypass #2: ESP objects"] = "Obejście #2: obiekty ESP",
			["Visible"] = "Widoczni",
			["Visible color"] = "Kolor widocznych",
			["Invisible"] = "Niewidoczni",
			["Invisible color"] = "Kolor niewidocznych",
			["Chams transparency"] = "Przezroczystość chams",
			["Aimbot"] = "Aimbot",
			["Silent Aim - Enabled (weapon/bodycam)"] = "Silent Aim - Włączony (broń/bodycam)",
			["Silent Aim - Enabled"] = "Silent Aim - Włączony",
			["Silent Aim is not supported by this executor"] = "Silent Aim nie jest obsługiwany przez ten executor",
			["Silent Aim - Disabled"] = "Silent Aim - Wyłączony",
			["Keep target"] = "Trzymaj cel",
			["Aimbot mode (Toggle/Hold)"] = "Tryb aimbota (Toggle/Hold)",
			["Aimbot mode: Toggle"] = "Tryb aimbota: Toggle",
			["Aimbot mode: Hold"] = "Tryb aimbota: Hold",
			["Aimbot key"] = "Klawisz aimbota",
			["Aimbot: Active"] = "Aimbot: Aktywny",
			["Aimbot: Paused"] = "Aimbot: Wstrzymany",
			["Smoothing (0 — sharp, 100 — smooth)"] = "Wygładzanie (0 — ostro, 100 — płynnie)",
			["Max distance (0 = unlimited)"] = "Maks. odległość (0 = bez limitu)",
			["Target priority"] = "Priorytet celu",
			["Priority: FOV"] = "Priorytet: FOV",
			["Priority: Distance"] = "Priorytet: Odległość",
			["Priority: Health"] = "Priorytet: Zdrowie",
			["Aim mode"] = "Tryb celowania",
			["Auto"] = "Auto",
			["Mouse (camera)"] = "Mysz (kamera)",
			["Cursor"] = "Kursor",
			["Weapon (bodycam)"] = "Broń (bodycam)",
			["Weapon bodycam not found, auto mode enabled"] = "Nie znaleziono broni bodycam, włączono tryb auto",
			["Aim: Auto"] = "Celowanie: Auto",
			["Aim: Mouse (camera)"] = "Celowanie: Mysz (kamera)",
			["Aim: Cursor"] = "Celowanie: Kursor",
			["Aim: CFrame (bodycam)"] = "Celowanie: CFrame (bodycam)",
			["Aim: Weapon (bodycam)"] = "Celowanie: Broń (bodycam)",
			["Enable"] = "Włącz",
			["Mode (Toggle/Hold)"] = "Tryb (Toggle/Hold)",
			["Trigger key"] = "Klawisz triggera",
			["Shoot at bots/NPC"] = "Strzelaj do botów/NPC",
			["Capture radius (px)"] = "Promień przechwytywania (px)",
			["Delay between shots (ms)"] = "Opóźnienie między strzałami (ms)",
			["Auto clicker"] = "Auto kliker",
			["Speed (sec)"] = "Szybkość (sek)",
			["Clicker key"] = "Klawisz klikera",
			["Change time"] = "Zmień czas",
			["Time of day"] = "Pora dnia",
			["Reset time"] = "Resetuj czas",
			["Enable zoom"] = "Włącz zoom",
			["Select player"] = "Wybierz gracza",
			["Refresh list"] = "Odśwież listę",
			["Teleport to player"] = "Teleportuj do gracza",
			["Discord Server"] = "Serwer Discord",
			["Discord Studio"] = "Studio Discord",
			["Telegram"] = "Telegram",
			["Hotkeys"] = "Skróty klawiszowe",
			["Hide UI shortcut"] = "Skrót ukrywania UI",
			["Click the key below and press a new key to change the hide UI shortcut."] = "Kliknij pole poniżej i naciśnij nowy klawisz, aby zmienić skrót ukrywania UI.",
			["Press key"] = "Naciśnij klawisz",
			["Choose a language"] = "Wybierz język",
			["Choose the language you want Discord to display in."] = "Wybierz język wyświetlania Discorda.",
			["Aimbot - Enabled"] = "Aimbot - Włączony",
			["Aimbot - Disabled"] = "Aimbot - Wyłączony",
			["TriggerBot - Enabled"] = "TriggerBot - Włączony",
			["TriggerBot - Disabled"] = "TriggerBot - Wyłączony",
			["TriggerBot: Active"] = "TriggerBot: Aktywny",
			["TriggerBot: Paused"] = "TriggerBot: Wstrzymany",
			["Auto clicker - Enabled"] = "Auto kliker - Włączony",
			["Auto clicker - Disabled"] = "Auto kliker - Wyłączony",
			["Clicker: Active"] = "Kliker: Aktywny",
			["Clicker: Paused"] = "Kliker: Wstrzymany",
			["Chams - Enabled"] = "Chamsy - Włączone",
			["Chams - Disabled"] = "Chamsy - Wyłączone",
			["Time - Enabled"] = "Czas - Włączony",
			["Time - Disabled"] = "Czas - Wyłączony",
			["Zoom key"] = "Klawisz zoomu",
			["Zoom strength (FOV)"] = "Siła zoomu (FOV)",
			["Zoom - Enabled"] = "Zoom - Włączony",
			["Zoom - Disabled"] = "Zoom - Wyłączony",
			["Zoom: Active"] = "Zoom: Aktywny",
			["Zoom: Paused"] = "Zoom: Wstrzymany",
		},
		fr = {
			["Dark"] = "Sombre",
			["Light"] = "Clair",
			["Midnight"] = "Minuit",
			["Emerald"] = "Émeraude",
			["Amethyst"] = "Améthyste",
			["Crimson"] = "Cramoisi",
			["My Account"] = "Mon compte",
			["Appearance"] = "Apparence",
			["Language"] = "Langue",
			["SETTINGS"] = "PARAMÈTRES",
			["MY ACCOUNT"] = "MON COMPTE",
			["APPEARANCE"] = "APPARENCE",
			["LANGUAGE"] = "LANGUE",
			["Interface theme. Your choice is saved automatically."] = "Thème de l'interface. Votre choix est enregistré automatiquement.",
			["Edit"] = "Modifier",
			["Change"] = "Changer",
			["Close"] = "Fermer",
			["Reset"] = "Réinitialiser",
			["Change your avatar"] = "Changer votre avatar",
			["Enter your new profile in a Roblox decal link."] = "Entrez votre nouveau profil via un lien de décalcomanie Roblox.",
			["Change your username"] = "Changer votre nom d'utilisateur",
			["Enter your new username."] = "Entrez votre nouveau nom d'utilisateur.",
			["USERNAME"] = "NOM D'UTILISATEUR",
			["CHAGNE    AVATAR"] = "CHANGER    AVATAR",
			["LMB"] = "Clic G",
			["RMB"] = "Clic D",
			["MMB"] = "Clic M",
			["Functions"] = "Fonctions",
			["Shooters"] = "Tireurs",
			["Clicker"] = "Clicker",
			["World"] = "Monde",
			["Misc"] = "Divers",
			["Settings"] = "Paramètres",
			["Links"] = "Liens",
			["SCREAMER"] = "SCREAMER",
			["Simple functions"] = "Fonctions simples",
			["Chams"] = "Chams",
			["Checks"] = "Vérifications",
			["Aim settings"] = "Paramètres de visée",
			["Zoom"] = "Zoom",
			["Teleport to players"] = "Téléportation vers les joueurs",
			["DO NOT PRESS"] = "NE PAS APPUYER",
			["Theme is saved between launches"] = "Le thème est enregistré entre les lancements",
			["Theme"] = "Thème",
			["Hide UI"] = "Masquer l'interface",
			["Rejoin"] = "Rejoindre",
			["Cheats"] = "Triches",
			["OK"] = "OK",
			["Fly"] = "Vol",
			["Fly - Enabled"] = "Vol - Activé",
			["Fly - Disabled"] = "Vol - Désactivé",
			["Fly key"] = "Touche vol",
			["Noclip"] = "Noclip",
			["Noclip - Enabled"] = "Noclip - Activé",
			["Noclip - Disabled"] = "Noclip - Désactivé",
			["Noclip key"] = "Touche Noclip",
			["Freecam"] = "Caméra libre",
			["Freecam - Enabled"] = "Caméra libre - Activée",
			["Freecam - Disabled"] = "Caméra libre - Désactivée",
			["Freecam key"] = "Touche caméra libre",
			["Character settings"] = "Paramètres du personnage",
			["Walk speed"] = "Vitesse de marche",
			["Reset speed"] = "Réinitialiser la vitesse",
			["Jump power"] = "Force de saut",
			["Reset jump"] = "Réinitialiser le saut",
			["Gravity"] = "Gravité",
			["Reset gravity"] = "Réinitialiser la gravité",
			["WallHack"] = "WallHack",
			["WallHack - Enabled"] = "WallHack - Activé",
			["WallHack - Disabled"] = "WallHack - Désactivé",
			["Box"] = "Boîte",
			["Nickname"] = "Pseudo",
			["Health"] = "Santé",
			["Tracer"] = "Traceur",
			["Distance"] = "Distance",
			["Ignore bots"] = "Ignorer les bots",
			["Team check"] = "Vérification d'équipe",
			["Wall check"] = "Vérification des murs",
			["Skeleton"] = "Squelette",
			["Bypass #2: ESP objects"] = "Contournement n°2 : objets ESP",
			["Visible"] = "Visible",
			["Visible color"] = "Couleur visible",
			["Invisible"] = "Invisible",
			["Invisible color"] = "Couleur invisible",
			["Chams transparency"] = "Transparence des chams",
			["Aimbot"] = "Aimbot",
			["Silent Aim - Enabled (weapon/bodycam)"] = "Silent Aim - Activé (arme/bodycam)",
			["Silent Aim - Enabled"] = "Silent Aim - Activé",
			["Silent Aim is not supported by this executor"] = "Silent Aim n'est pas pris en charge par cet exécuteur",
			["Silent Aim - Disabled"] = "Silent Aim - Désactivé",
			["Keep target"] = "Garder la cible",
			["Aimbot mode (Toggle/Hold)"] = "Mode Aimbot (Toggle/Hold)",
			["Aimbot mode: Toggle"] = "Mode Aimbot : Toggle",
			["Aimbot mode: Hold"] = "Mode Aimbot : Hold",
			["Aimbot key"] = "Touche Aimbot",
			["Aimbot: Active"] = "Aimbot : Actif",
			["Aimbot: Paused"] = "Aimbot : En pause",
			["Smoothing (0 — sharp, 100 — smooth)"] = "Lissage (0 — net, 100 — fluide)",
			["Max distance (0 = unlimited)"] = "Distance max (0 = illimitée)",
			["Target priority"] = "Priorité de la cible",
			["Priority: FOV"] = "Priorité : FOV",
			["Priority: Distance"] = "Priorité : Distance",
			["Priority: Health"] = "Priorité : Santé",
			["Aim mode"] = "Mode de visée",
			["Auto"] = "Auto",
			["Mouse (camera)"] = "Souris (caméra)",
			["Cursor"] = "Curseur",
			["Weapon (bodycam)"] = "Arme (bodycam)",
			["Weapon bodycam not found, auto mode enabled"] = "Arme bodycam introuvable, mode auto activé",
			["Aim: Auto"] = "Visée : Auto",
			["Aim: Mouse (camera)"] = "Visée : Souris (caméra)",
			["Aim: Cursor"] = "Visée : Curseur",
			["Aim: CFrame (bodycam)"] = "Visée : CFrame (bodycam)",
			["Aim: Weapon (bodycam)"] = "Visée : Arme (bodycam)",
			["Enable"] = "Activer",
			["Mode (Toggle/Hold)"] = "Mode (Toggle/Hold)",
			["Trigger key"] = "Touche de déclenchement",
			["Shoot at bots/NPC"] = "Tirer sur les bots/PNJ",
			["Capture radius (px)"] = "Rayon de capture (px)",
			["Delay between shots (ms)"] = "Délai entre les tirs (ms)",
			["Auto clicker"] = "Auto-cliqueur",
			["Speed (sec)"] = "Vitesse (sec)",
			["Clicker key"] = "Touche du cliqueur",
			["Change time"] = "Changer l'heure",
			["Time of day"] = "Heure de la journée",
			["Reset time"] = "Réinitialiser l'heure",
			["Enable zoom"] = "Activer le zoom",
			["Select player"] = "Sélectionner un joueur",
			["Refresh list"] = "Actualiser la liste",
			["Teleport to player"] = "Se téléporter vers le joueur",
			["Discord Server"] = "Serveur Discord",
			["Discord Studio"] = "Studio Discord",
			["Telegram"] = "Telegram",
			["Hotkeys"] = "Raccourcis",
			["HOTKEYS"] = "RACCOURCIS",
			["Hide UI shortcut"] = "Raccourci pour masquer l'UI",
			["Click the key below and press a new key to change the hide UI shortcut."] = "Cliquez sur la touche ci-dessous et appuyez sur une nouvelle touche pour modifier le raccourci de masquage de l'interface.",
			["Press key"] = "Appuyez sur une touche",
			["Choose a language"] = "Choisir une langue",
			["Choose the language you want Discord to display in."] = "Choisissez la langue dans laquelle Discord doit s'afficher.",
			["Aimbot - Enabled"] = "Aimbot - Activé",
			["Aimbot - Disabled"] = "Aimbot - Désactivé",
			["TriggerBot - Enabled"] = "TriggerBot - Activé",
			["TriggerBot - Disabled"] = "TriggerBot - Désactivé",
			["TriggerBot: Active"] = "TriggerBot : Actif",
			["TriggerBot: Paused"] = "TriggerBot : En pause",
			["Auto clicker - Enabled"] = "Auto-cliqueur - Activé",
			["Auto clicker - Disabled"] = "Auto-cliqueur - Désactivé",
			["Clicker: Active"] = "Cliqueur : Actif",
			["Clicker: Paused"] = "Cliqueur : En pause",
			["Chams - Enabled"] = "Chams - Activés",
			["Chams - Disabled"] = "Chams - Désactivés",
			["Time - Enabled"] = "Heure - Activée",
			["Time - Disabled"] = "Heure - Désactivée",
			["Zoom key"] = "Touche zoom",
			["Zoom strength (FOV)"] = "Force du zoom (FOV)",
			["Zoom - Enabled"] = "Zoom - Activé",
			["Zoom - Disabled"] = "Zoom - Désactivé",
			["Zoom: Active"] = "Zoom : Actif",
			["Zoom: Paused"] = "Zoom : En pause",
		},
		de = {
			["Dark"] = "Dunkel",
			["Light"] = "Hell",
			["Midnight"] = "Mitternacht",
			["Emerald"] = "Smaragd",
			["Amethyst"] = "Amethyst",
			["Crimson"] = "Karmesinrot",
			["My Account"] = "Mein Konto",
			["Appearance"] = "Erscheinungsbild",
			["Language"] = "Sprache",
			["SETTINGS"] = "EINSTELLUNGEN",
			["MY ACCOUNT"] = "MEIN KONTO",
			["APPEARANCE"] = "ERSCHEINUNGSBILD",
			["LANGUAGE"] = "SPRACHE",
			["Interface theme. Your choice is saved automatically."] = "Oberflächendesign. Ihre Auswahl wird automatisch gespeichert.",
			["Edit"] = "Bearbeiten",
			["Change"] = "Ändern",
			["Close"] = "Schließen",
			["Reset"] = "Zurücksetzen",
			["Change your avatar"] = "Avatar ändern",
			["Enter your new profile in a Roblox decal link."] = "Gib dein neues Profil als Roblox-Decal-Link ein.",
			["Change your username"] = "Benutzername ändern",
			["Enter your new username."] = "Gib deinen neuen Benutzernamen ein.",
			["USERNAME"] = "BENUTZERNAME",
			["CHAGNE    AVATAR"] = "AVATAR    ÄNDERN",
			["LMB"] = "LMT",
			["RMB"] = "RMT",
			["MMB"] = "MMT",
			["Functions"] = "Funktionen",
			["Shooters"] = "Shooter",
			["Clicker"] = "Klicker",
			["World"] = "Welt",
			["Misc"] = "Sonstiges",
			["Settings"] = "Einstellungen",
			["Links"] = "Links",
			["SCREAMER"] = "SCREAMER",
			["Simple functions"] = "Einfache Funktionen",
			["Chams"] = "Chams",
			["Checks"] = "Prüfungen",
			["Aim settings"] = "Ziel-Einstellungen",
			["Zoom"] = "Zoom",
			["Teleport to players"] = "Teleport zu Spielern",
			["DO NOT PRESS"] = "NICHT DRÜCKEN",
			["Theme is saved between launches"] = "Das Design wird zwischen Sitzungen gespeichert",
			["Theme"] = "Design",
			["Hide UI"] = "UI ausblenden",
			["Rejoin"] = "Erneut beitreten",
			["Cheats"] = "Cheats",
			["OK"] = "OK",
			["Fly"] = "Fliegen",
			["Fly - Enabled"] = "Fliegen - Aktiviert",
			["Fly - Disabled"] = "Fliegen - Deaktiviert",
			["Fly key"] = "Fliegen-Taste",
			["Noclip"] = "Noclip",
			["Noclip - Enabled"] = "Noclip - Aktiviert",
			["Noclip - Disabled"] = "Noclip - Deaktiviert",
			["Noclip key"] = "Noclip-Taste",
			["Freecam"] = "Freie Kamera",
			["Freecam - Enabled"] = "Freie Kamera - Aktiviert",
			["Freecam - Disabled"] = "Freie Kamera - Deaktiviert",
			["Freecam key"] = "Taste freie Kamera",
			["Character settings"] = "Charaktereinstellungen",
			["Walk speed"] = "Laufgeschwindigkeit",
			["Reset speed"] = "Geschwindigkeit zurücksetzen",
			["Jump power"] = "Sprungkraft",
			["Reset jump"] = "Sprung zurücksetzen",
			["Gravity"] = "Schwerkraft",
			["Reset gravity"] = "Schwerkraft zurücksetzen",
			["WallHack"] = "WallHack",
			["WallHack - Enabled"] = "WallHack - Aktiviert",
			["WallHack - Disabled"] = "WallHack - Deaktiviert",
			["Box"] = "Box",
			["Nickname"] = "Spitzname",
			["Health"] = "Gesundheit",
			["Tracer"] = "Leuchtspur",
			["Distance"] = "Entfernung",
			["Ignore bots"] = "Bots ignorieren",
			["Team check"] = "Team-Prüfung",
			["Wall check"] = "Wand-Prüfung",
			["Skeleton"] = "Skelett",
			["Bypass #2: ESP objects"] = "Umgehung #2: ESP-Objekte",
			["Visible"] = "Sichtbar",
			["Visible color"] = "Sichtbare Farbe",
			["Invisible"] = "Unsichtbar",
			["Invisible color"] = "Unsichtbare Farbe",
			["Chams transparency"] = "Chams-Transparenz",
			["Aimbot"] = "Aimbot",
			["Silent Aim - Enabled (weapon/bodycam)"] = "Silent Aim - Aktiviert (Waffe/Bodycam)",
			["Silent Aim - Enabled"] = "Silent Aim - Aktiviert",
			["Silent Aim is not supported by this executor"] = "Silent Aim wird von diesem Executor nicht unterstützt",
			["Silent Aim - Disabled"] = "Silent Aim - Deaktiviert",
			["Keep target"] = "Ziel behalten",
			["Aimbot mode (Toggle/Hold)"] = "Aimbot-Modus (Toggle/Hold)",
			["Aimbot mode: Toggle"] = "Aimbot-Modus: Toggle",
			["Aimbot mode: Hold"] = "Aimbot-Modus: Hold",
			["Aimbot key"] = "Aimbot-Taste",
			["Aimbot: Active"] = "Aimbot: Aktiv",
			["Aimbot: Paused"] = "Aimbot: Pausiert",
			["Smoothing (0 — sharp, 100 — smooth)"] = "Glättung (0 — scharf, 100 — weich)",
			["Max distance (0 = unlimited)"] = "Max. Entfernung (0 = unbegrenzt)",
			["Target priority"] = "Zielpriorität",
			["Priority: FOV"] = "Priorität: FOV",
			["Priority: Distance"] = "Priorität: Entfernung",
			["Priority: Health"] = "Priorität: Gesundheit",
			["Aim mode"] = "Zielmodus",
			["Auto"] = "Auto",
			["Mouse (camera)"] = "Maus (Kamera)",
			["Cursor"] = "Cursor",
			["Weapon (bodycam)"] = "Waffe (Bodycam)",
			["Weapon bodycam not found, auto mode enabled"] = "Waffe Bodycam nicht gefunden, Auto-Modus aktiviert",
			["Aim: Auto"] = "Zielen: Auto",
			["Aim: Mouse (camera)"] = "Zielen: Maus (Kamera)",
			["Aim: Cursor"] = "Zielen: Cursor",
			["Aim: CFrame (bodycam)"] = "Zielen: CFrame (Bodycam)",
			["Aim: Weapon (bodycam)"] = "Zielen: Waffe (Bodycam)",
			["Enable"] = "Aktivieren",
			["Mode (Toggle/Hold)"] = "Modus (Toggle/Hold)",
			["Trigger key"] = "Auslösetaste",
			["Shoot at bots/NPC"] = "Auf Bots/NPC schießen",
			["Capture radius (px)"] = "Erfassungsradius (px)",
			["Delay between shots (ms)"] = "Verzögerung zwischen Schüssen (ms)",
			["Auto clicker"] = "Auto-Klicker",
			["Speed (sec)"] = "Geschwindigkeit (Sek.)",
			["Clicker key"] = "Klicker-Taste",
			["Change time"] = "Zeit ändern",
			["Time of day"] = "Tageszeit",
			["Reset time"] = "Zeit zurücksetzen",
			["Enable zoom"] = "Zoom aktivieren",
			["Select player"] = "Spieler auswählen",
			["Refresh list"] = "Liste aktualisieren",
			["Teleport to player"] = "Zum Spieler teleportieren",
			["Discord Server"] = "Discord-Server",
			["Discord Studio"] = "Discord-Studio",
			["Telegram"] = "Telegram",
			["Hotkeys"] = "Hotkeys",
			["HOTKEYS"] = "HOTKEYS",
			["Hide UI shortcut"] = "Tastenkürzel zum Ausblenden der UI",
			["Click the key below and press a new key to change the hide UI shortcut."] = "Klicken Sie unten auf die Taste und drücken Sie eine neue Taste, um das Tastenkürzel zum Ausblenden der UI zu ändern.",
			["Press key"] = "Taste drücken",
			["Choose a language"] = "Sprache auswählen",
			["Choose the language you want Discord to display in."] = "Wähle die Sprache, in der Discord angezeigt werden soll.",
			["Aimbot - Enabled"] = "Aimbot - Aktiviert",
			["Aimbot - Disabled"] = "Aimbot - Deaktiviert",
			["TriggerBot - Enabled"] = "TriggerBot - Aktiviert",
			["TriggerBot - Disabled"] = "TriggerBot - Deaktiviert",
			["TriggerBot: Active"] = "TriggerBot: Aktiv",
			["TriggerBot: Paused"] = "TriggerBot: Pausiert",
			["Auto clicker - Enabled"] = "Auto-Klicker - Aktiviert",
			["Auto clicker - Disabled"] = "Auto-Klicker - Deaktiviert",
			["Clicker: Active"] = "Klicker: Aktiv",
			["Clicker: Paused"] = "Klicker: Pausiert",
			["Chams - Enabled"] = "Chams - Aktiviert",
			["Chams - Disabled"] = "Chams - Deaktiviert",
			["Time - Enabled"] = "Zeit - Aktiviert",
			["Time - Disabled"] = "Zeit - Deaktiviert",
			["Zoom key"] = "Zoom-Taste",
			["Zoom strength (FOV)"] = "Zoomstärke (FOV)",
			["Zoom - Enabled"] = "Zoom - Aktiviert",
			["Zoom - Disabled"] = "Zoom - Deaktiviert",
			["Zoom: Active"] = "Zoom: Aktiv",
			["Zoom: Paused"] = "Zoom: Pausiert",
		},
		it = {
			["Dark"] = "Scuro",
			["Light"] = "Chiaro",
			["Midnight"] = "Mezzanotte",
			["Emerald"] = "Smeraldo",
			["Amethyst"] = "Ametista",
			["Crimson"] = "Cremisi",
			["My Account"] = "Il mio account",
			["Appearance"] = "Aspetto",
			["Language"] = "Lingua",
			["SETTINGS"] = "IMPOSTAZIONI",
			["MY ACCOUNT"] = "IL MIO ACCOUNT",
			["APPEARANCE"] = "ASPETTO",
			["LANGUAGE"] = "LINGUA",
			["Interface theme. Your choice is saved automatically."] = "Tema dell'interfaccia. La tua scelta viene salvata automaticamente.",
			["Edit"] = "Modifica",
			["Change"] = "Cambia",
			["Close"] = "Chiudi",
			["Reset"] = "Reimposta",
			["Change your avatar"] = "Cambia il tuo avatar",
			["Enter your new profile in a Roblox decal link."] = "Inserisci il tuo nuovo profilo tramite un link decal di Roblox.",
			["Change your username"] = "Cambia il tuo nome utente",
			["Enter your new username."] = "Inserisci il tuo nuovo nome utente.",
			["USERNAME"] = "NOME UTENTE",
			["CHAGNE    AVATAR"] = "CAMBIA    AVATAR",
			["LMB"] = "Clic S",
			["RMB"] = "Clic D",
			["MMB"] = "Clic C",
			["Functions"] = "Funzioni",
			["Shooters"] = "Sparatorie",
			["Clicker"] = "Clicker",
			["World"] = "Mondo",
			["Misc"] = "Varie",
			["Settings"] = "Impostazioni",
			["Links"] = "Link",
			["SCREAMER"] = "SCREAMER",
			["Simple functions"] = "Funzioni semplici",
			["Chams"] = "Chams",
			["Checks"] = "Controlli",
			["Aim settings"] = "Impostazioni mira",
			["Zoom"] = "Zoom",
			["Teleport to players"] = "Teletrasporto ai giocatori",
			["DO NOT PRESS"] = "NON PREMERE",
			["Theme is saved between launches"] = "Il tema viene salvato tra un avvio e l'altro",
			["Theme"] = "Tema",
			["Hide UI"] = "Nascondi UI",
			["Rejoin"] = "Ricongiungi",
			["Cheats"] = "Cheat",
			["OK"] = "OK",
			["Fly"] = "Volo",
			["Fly - Enabled"] = "Volo - Attivo",
			["Fly - Disabled"] = "Volo - Disattivato",
			["Fly key"] = "Tasto volo",
			["Noclip"] = "Noclip",
			["Noclip - Enabled"] = "Noclip - Attivo",
			["Noclip - Disabled"] = "Noclip - Disattivato",
			["Noclip key"] = "Tasto Noclip",
			["Freecam"] = "Telecamera libera",
			["Freecam - Enabled"] = "Telecamera libera - Attiva",
			["Freecam - Disabled"] = "Telecamera libera - Disattivata",
			["Freecam key"] = "Tasto telecamera libera",
			["Character settings"] = "Impostazioni personaggio",
			["Walk speed"] = "Velocità di camminata",
			["Reset speed"] = "Reimposta velocità",
			["Jump power"] = "Potenza salto",
			["Reset jump"] = "Reimposta salto",
			["Gravity"] = "Gravità",
			["Reset gravity"] = "Reimposta gravità",
			["WallHack"] = "WallHack",
			["WallHack - Enabled"] = "WallHack - Attivo",
			["WallHack - Disabled"] = "WallHack - Disattivato",
			["Box"] = "Riquadro",
			["Nickname"] = "Nome",
			["Health"] = "Salute",
			["Tracer"] = "Tracciante",
			["Distance"] = "Distanza",
			["Ignore bots"] = "Ignora bot",
			["Team check"] = "Controllo squadra",
			["Wall check"] = "Controllo muri",
			["Skeleton"] = "Scheletro",
			["Bypass #2: ESP objects"] = "Bypass #2: oggetti ESP",
			["Visible"] = "Visibile",
			["Visible color"] = "Colore visibile",
			["Invisible"] = "Invisibile",
			["Invisible color"] = "Colore invisibile",
			["Chams transparency"] = "Trasparenza chams",
			["Aimbot"] = "Aimbot",
			["Silent Aim - Enabled (weapon/bodycam)"] = "Silent Aim - Attivo (arma/bodycam)",
			["Silent Aim - Enabled"] = "Silent Aim - Attivo",
			["Silent Aim is not supported by this executor"] = "Silent Aim non è supportato da questo executor",
			["Silent Aim - Disabled"] = "Silent Aim - Disattivato",
			["Keep target"] = "Mantieni bersaglio",
			["Aimbot mode (Toggle/Hold)"] = "Modalità Aimbot (Toggle/Hold)",
			["Aimbot mode: Toggle"] = "Modalità Aimbot: Toggle",
			["Aimbot mode: Hold"] = "Modalità Aimbot: Hold",
			["Aimbot key"] = "Tasto Aimbot",
			["Aimbot: Active"] = "Aimbot: Attivo",
			["Aimbot: Paused"] = "Aimbot: In pausa",
			["Smoothing (0 — sharp, 100 — smooth)"] = "Smorzamento (0 — netto, 100 — fluido)",
			["Max distance (0 = unlimited)"] = "Distanza max (0 = illimitata)",
			["Target priority"] = "Priorità bersaglio",
			["Priority: FOV"] = "Priorità: FOV",
			["Priority: Distance"] = "Priorità: Distanza",
			["Priority: Health"] = "Priorità: Salute",
			["Aim mode"] = "Modalità mira",
			["Auto"] = "Auto",
			["Mouse (camera)"] = "Mouse (fotocamera)",
			["Cursor"] = "Cursore",
			["Weapon (bodycam)"] = "Arma (bodycam)",
			["Weapon bodycam not found, auto mode enabled"] = "Arma bodycam non trovata, modalità auto attivata",
			["Aim: Auto"] = "Mira: Auto",
			["Aim: Mouse (camera)"] = "Mira: Mouse (fotocamera)",
			["Aim: Cursor"] = "Mira: Cursore",
			["Aim: CFrame (bodycam)"] = "Mira: CFrame (bodycam)",
			["Aim: Weapon (bodycam)"] = "Mira: Arma (bodycam)",
			["Enable"] = "Attiva",
			["Mode (Toggle/Hold)"] = "Modalità (Toggle/Hold)",
			["Trigger key"] = "Tasto grilletto",
			["Shoot at bots/NPC"] = "Spara a bot/NPC",
			["Capture radius (px)"] = "Raggio di cattura (px)",
			["Delay between shots (ms)"] = "Ritardo tra i colpi (ms)",
			["Auto clicker"] = "Auto clic",
			["Speed (sec)"] = "Velocità (sec)",
			["Clicker key"] = "Tasto click",
			["Change time"] = "Cambia ora",
			["Time of day"] = "Ora del giorno",
			["Reset time"] = "Reimposta ora",
			["Enable zoom"] = "Attiva zoom",
			["Select player"] = "Seleziona giocatore",
			["Refresh list"] = "Aggiorna elenco",
			["Teleport to player"] = "Teletrasporto al giocatore",
			["Discord Server"] = "Server Discord",
			["Discord Studio"] = "Studio Discord",
			["Telegram"] = "Telegram",
			["Hotkeys"] = "Scorciatoie",
			["HOTKEYS"] = "SCORCIATOIE",
			["Hide UI shortcut"] = "Scorciatoia per nascondere l'UI",
			["Click the key below and press a new key to change the hide UI shortcut."] = "Fai clic sul tasto qui sotto e premi un nuovo tasto per cambiare la scorciatoia per nascondere l'UI.",
			["Press key"] = "Premi un tasto",
			["Choose a language"] = "Scegli una lingua",
			["Choose the language you want Discord to display in."] = "Scegli la lingua in cui visualizzare Discord.",
			["Aimbot - Enabled"] = "Aimbot - Attivo",
			["Aimbot - Disabled"] = "Aimbot - Disattivato",
			["TriggerBot - Enabled"] = "TriggerBot - Attivo",
			["TriggerBot - Disabled"] = "TriggerBot - Disattivato",
			["TriggerBot: Active"] = "TriggerBot: Attivo",
			["TriggerBot: Paused"] = "TriggerBot: In pausa",
			["Auto clicker - Enabled"] = "Auto clic - Attivo",
			["Auto clicker - Disabled"] = "Auto clic - Disattivato",
			["Clicker: Active"] = "Click: Attivo",
			["Clicker: Paused"] = "Click: In pausa",
			["Chams - Enabled"] = "Chams - Attivo",
			["Chams - Disabled"] = "Chams - Disattivato",
			["Time - Enabled"] = "Ora - Attiva",
			["Time - Disabled"] = "Ora - Disattivata",
			["Zoom key"] = "Tasto zoom",
			["Zoom strength (FOV)"] = "Forza zoom (FOV)",
			["Zoom - Enabled"] = "Zoom - Attivo",
			["Zoom - Disabled"] = "Zoom - Disattivato",
			["Zoom: Active"] = "Zoom: Attivo",
			["Zoom: Paused"] = "Zoom: In pausa",
		},
		tr = {
			["Dark"] = "Koyu",
			["Light"] = "Açık",
			["Midnight"] = "Gece Yarısı",
			["Emerald"] = "Zümrüt",
			["Amethyst"] = "Ametist",
			["Crimson"] = "Kızıl",
			["My Account"] = "Hesabım",
			["Appearance"] = "Görünüm",
			["Language"] = "Dil",
			["SETTINGS"] = "AYARLAR",
			["MY ACCOUNT"] = "HESABIM",
			["APPEARANCE"] = "GÖRÜNÜM",
			["LANGUAGE"] = "DİL",
			["Interface theme. Your choice is saved automatically."] = "Arayüz teması. Seçiminiz otomatik olarak kaydedilir.",
			["Edit"] = "Düzenle",
			["Change"] = "Değiştir",
			["Close"] = "Kapat",
			["Reset"] = "Sıfırla",
			["Change your avatar"] = "Avatarını değiştir",
			["Enter your new profile in a Roblox decal link."] = "Yeni profilinizi bir Roblox decal bağlantısı olarak girin.",
			["Change your username"] = "Kullanıcı adını değiştir",
			["Enter your new username."] = "Yeni kullanıcı adınızı girin.",
			["USERNAME"] = "KULLANICI ADI",
			["CHAGNE    AVATAR"] = "AVATARI    DEĞİŞTİR",
			["LMB"] = "Sol Tık",
			["RMB"] = "Sağ Tık",
			["MMB"] = "Orta Tık",
			["Functions"] = "İşlevler",
			["Shooters"] = "Nişancılar",
			["Clicker"] = "Tıklayıcı",
			["World"] = "Dünya",
			["Misc"] = "Çeşitli",
			["Settings"] = "Ayarlar",
			["Links"] = "Bağlantılar",
			["SCREAMER"] = "SCREAMER",
			["Simple functions"] = "Basit işlevler",
			["Chams"] = "Chams",
			["Checks"] = "Denetimler",
			["Aim settings"] = "Nişan ayarları",
			["Zoom"] = "Yakınlaştırma",
			["Teleport to players"] = "Oyunculara ışınlan",
			["DO NOT PRESS"] = "BASMA",
			["Theme is saved between launches"] = "Tema başlatmalar arasında kaydedilir",
			["Theme"] = "Tema",
			["Hide UI"] = "Arayüzü gizle",
			["Rejoin"] = "Yeniden katıl",
			["Cheats"] = "Hileler",
			["OK"] = "Tamam",
			["Fly"] = "Uç",
			["Fly - Enabled"] = "Uç - Etkin",
			["Fly - Disabled"] = "Uç - Devre dışı",
			["Fly key"] = "Uç tuşu",
			["Noclip"] = "Noclip",
			["Noclip - Enabled"] = "Noclip - Etkin",
			["Noclip - Disabled"] = "Noclip - Devre dışı",
			["Noclip key"] = "Noclip tuşu",
			["Freecam"] = "Serbest kamera",
			["Freecam - Enabled"] = "Serbest kamera - Etkin",
			["Freecam - Disabled"] = "Serbest kamera - Devre dışı",
			["Freecam key"] = "Serbest kamera tuşu",
			["Character settings"] = "Karakter ayarları",
			["Walk speed"] = "Yürüme hızı",
			["Reset speed"] = "Hızı sıfırla",
			["Jump power"] = "Zıplama gücü",
			["Reset jump"] = "Zıplamayı sıfırla",
			["Gravity"] = "Yer çekimi",
			["Reset gravity"] = "Yer çekimini sıfırla",
			["WallHack"] = "WallHack",
			["WallHack - Enabled"] = "WallHack - Etkin",
			["WallHack - Disabled"] = "WallHack - Devre dışı",
			["Box"] = "Kutu",
			["Nickname"] = "Takma ad",
			["Health"] = "Sağlık",
			["Tracer"] = "İzleyici",
			["Distance"] = "Mesafe",
			["Ignore bots"] = "Botları yoksay",
			["Team check"] = "Takım kontrolü",
			["Wall check"] = "Duvar kontrolü",
			["Skeleton"] = "İskelet",
			["Bypass #2: ESP objects"] = "Atlatma #2: ESP nesneleri",
			["Visible"] = "Görünür",
			["Visible color"] = "Görünür renk",
			["Invisible"] = "Görünmez",
			["Invisible color"] = "Görünmez renk",
			["Chams transparency"] = "Chams saydamlığı",
			["Aimbot"] = "Aimbot",
			["Silent Aim - Enabled (weapon/bodycam)"] = "Silent Aim - Etkin (silah/bodycam)",
			["Silent Aim - Enabled"] = "Silent Aim - Etkin",
			["Silent Aim is not supported by this executor"] = "Silent Aim bu yürütücü tarafından desteklenmiyor",
			["Silent Aim - Disabled"] = "Silent Aim - Devre dışı",
			["Keep target"] = "Hedefi koru",
			["Aimbot mode (Toggle/Hold)"] = "Aimbot modu (Toggle/Hold)",
			["Aimbot mode: Toggle"] = "Aimbot modu: Toggle",
			["Aimbot mode: Hold"] = "Aimbot modu: Hold",
			["Aimbot key"] = "Aimbot tuşu",
			["Aimbot: Active"] = "Aimbot: Etkin",
			["Aimbot: Paused"] = "Aimbot: Duraklatıldı",
			["Smoothing (0 — sharp, 100 — smooth)"] = "Yumuşatma (0 — keskin, 100 — yumuşak)",
			["Max distance (0 = unlimited)"] = "Maks. mesafe (0 = sınırsız)",
			["Target priority"] = "Hedef önceliği",
			["Priority: FOV"] = "Öncelik: FOV",
			["Priority: Distance"] = "Öncelik: Mesafe",
			["Priority: Health"] = "Öncelik: Sağlık",
			["Aim mode"] = "Nişan modu",
			["Auto"] = "Otomatik",
			["Mouse (camera)"] = "Fare (kamera)",
			["Cursor"] = "İmleç",
			["Weapon (bodycam)"] = "Silah (bodycam)",
			["Weapon bodycam not found, auto mode enabled"] = "Silah bodycam bulunamadı, otomatik mod etkinleştirildi",
			["Aim: Auto"] = "Nişan: Otomatik",
			["Aim: Mouse (camera)"] = "Nişan: Fare (kamera)",
			["Aim: Cursor"] = "Nişan: İmleç",
			["Aim: CFrame (bodycam)"] = "Nişan: CFrame (bodycam)",
			["Aim: Weapon (bodycam)"] = "Nişan: Silah (bodycam)",
			["Enable"] = "Etkinleştir",
			["Mode (Toggle/Hold)"] = "Mod (Toggle/Hold)",
			["Trigger key"] = "Tetik tuşu",
			["Shoot at bots/NPC"] = "Botlara/NPC'lere ateş et",
			["Capture radius (px)"] = "Yakalama yarıçapı (px)",
			["Delay between shots (ms)"] = "Atışlar arası gecikme (ms)",
			["Auto clicker"] = "Otomatik tıklayıcı",
			["Speed (sec)"] = "Hız (sn)",
			["Clicker key"] = "Tıklayıcı tuşu",
			["Change time"] = "Saati değiştir",
			["Time of day"] = "Günün saati",
			["Reset time"] = "Saati sıfırla",
			["Enable zoom"] = "Yakınlaştırmayı etkinleştir",
			["Select player"] = "Oyuncu seç",
			["Refresh list"] = "Listeyi yenile",
			["Teleport to player"] = "Oyuncuya ışınlan",
			["Discord Server"] = "Discord Sunucusu",
			["Discord Studio"] = "Discord Studio",
			["Telegram"] = "Telegram",
			["Hotkeys"] = "Kısayollar",
			["HOTKEYS"] = "KISAYOLLAR",
			["Hide UI shortcut"] = "Arayüzü gizleme kısayolu",
			["Click the key below and press a new key to change the hide UI shortcut."] = "Arayüz gizleme kısayolunu değiştirmek için aşağıdaki tuşa tıklayın ve yeni bir tuşa basın.",
			["Press key"] = "Tuşa bas",
			["Choose a language"] = "Bir dil seçin",
			["Choose the language you want Discord to display in."] = "Discord'un görüntüleneceği dili seçin.",
			["Aimbot - Enabled"] = "Aimbot - Etkin",
			["Aimbot - Disabled"] = "Aimbot - Devre dışı",
			["TriggerBot - Enabled"] = "TriggerBot - Etkin",
			["TriggerBot - Disabled"] = "TriggerBot - Devre dışı",
			["TriggerBot: Active"] = "TriggerBot: Etkin",
			["TriggerBot: Paused"] = "TriggerBot: Duraklatıldı",
			["Auto clicker - Enabled"] = "Otomatik tıklayıcı - Etkin",
			["Auto clicker - Disabled"] = "Otomatik tıklayıcı - Devre dışı",
			["Clicker: Active"] = "Tıklayıcı: Etkin",
			["Clicker: Paused"] = "Tıklayıcı: Duraklatıldı",
			["Chams - Enabled"] = "Chams - Etkin",
			["Chams - Disabled"] = "Chams - Devre dışı",
			["Time - Enabled"] = "Saat - Etkin",
			["Time - Disabled"] = "Saat - Devre dışı",
			["Zoom key"] = "Yakınlaştırma tuşu",
			["Zoom strength (FOV)"] = "Yakınlaştırma gücü (FOV)",
			["Zoom - Enabled"] = "Yakınlaştırma - Etkin",
			["Zoom - Disabled"] = "Yakınlaştırma - Devre dışı",
			["Zoom: Active"] = "Yakınlaştırma: Etkin",
			["Zoom: Paused"] = "Yakınlaştırma: Duraklatıldı",
		},
		es = {
			["Dark"] = "Oscuro",
			["Light"] = "Claro",
			["Midnight"] = "Medianoche",
			["Emerald"] = "Esmeralda",
			["Amethyst"] = "Amatista",
			["Crimson"] = "Carmesí",
			["My Account"] = "Mi cuenta",
			["Appearance"] = "Apariencia",
			["Language"] = "Idioma",
			["SETTINGS"] = "AJUSTES",
			["MY ACCOUNT"] = "MI CUENTA",
			["APPEARANCE"] = "APARIENCIA",
			["LANGUAGE"] = "IDIOMA",
			["Interface theme. Your choice is saved automatically."] = "Tema de la interfaz. Tu elección se guarda automáticamente.",
			["Edit"] = "Editar",
			["Change"] = "Cambiar",
			["Close"] = "Cerrar",
			["Reset"] = "Restablecer",
			["Change your avatar"] = "Cambia tu avatar",
			["Enter your new profile in a Roblox decal link."] = "Introduce tu nuevo perfil mediante un enlace de calcomanía de Roblox.",
			["Change your username"] = "Cambia tu nombre de usuario",
			["Enter your new username."] = "Introduce tu nuevo nombre de usuario.",
			["USERNAME"] = "NOMBRE DE USUARIO",
			["CHAGNE    AVATAR"] = "CAMBIAR    AVATAR",
			["LMB"] = "Clic Izq",
			["RMB"] = "Clic Der",
			["MMB"] = "Clic Med",
			["Functions"] = "Funciones",
			["Shooters"] = "Disparos",
			["Clicker"] = "Clicker",
			["World"] = "Mundo",
			["Misc"] = "Varios",
			["Settings"] = "Ajustes",
			["Links"] = "Enlaces",
			["SCREAMER"] = "SCREAMER",
			["Simple functions"] = "Funciones simples",
			["Chams"] = "Chams",
			["Checks"] = "Comprobaciones",
			["Aim settings"] = "Ajustes de puntería",
			["Zoom"] = "Zoom",
			["Teleport to players"] = "Teletransporte a jugadores",
			["DO NOT PRESS"] = "NO PULSAR",
			["Theme is saved between launches"] = "El tema se guarda entre inicio e inicio",
			["Theme"] = "Tema",
			["Hide UI"] = "Ocultar IU",
			["Rejoin"] = "Volver a unirse",
			["Cheats"] = "Trucos",
			["OK"] = "Aceptar",
			["Fly"] = "Volar",
			["Fly - Enabled"] = "Volar - Activado",
			["Fly - Disabled"] = "Volar - Desactivado",
			["Fly key"] = "Tecla de volar",
			["Noclip"] = "Noclip",
			["Noclip - Enabled"] = "Noclip - Activado",
			["Noclip - Disabled"] = "Noclip - Desactivado",
			["Noclip key"] = "Tecla de Noclip",
			["Freecam"] = "Cámara libre",
			["Freecam - Enabled"] = "Cámara libre - Activada",
			["Freecam - Disabled"] = "Cámara libre - Desactivada",
			["Freecam key"] = "Tecla de cámara libre",
			["Character settings"] = "Ajustes de personaje",
			["Walk speed"] = "Velocidad de caminar",
			["Reset speed"] = "Restablecer velocidad",
			["Jump power"] = "Potencia de salto",
			["Reset jump"] = "Restablecer salto",
			["Gravity"] = "Gravedad",
			["Reset gravity"] = "Restablecer gravedad",
			["WallHack"] = "WallHack",
			["WallHack - Enabled"] = "WallHack - Activado",
			["WallHack - Disabled"] = "WallHack - Desactivado",
			["Box"] = "Caja",
			["Nickname"] = "Apodo",
			["Health"] = "Salud",
			["Tracer"] = "Trazador",
			["Distance"] = "Distancia",
			["Ignore bots"] = "Ignorar bots",
			["Team check"] = "Comprobación de equipo",
			["Wall check"] = "Comprobación de paredes",
			["Skeleton"] = "Esqueleto",
			["Bypass #2: ESP objects"] = "Omisión n.º 2: objetos ESP",
			["Visible"] = "Visible",
			["Visible color"] = "Color visible",
			["Invisible"] = "Invisible",
			["Invisible color"] = "Color invisible",
			["Chams transparency"] = "Transparencia de chams",
			["Aimbot"] = "Aimbot",
			["Silent Aim - Enabled (weapon/bodycam)"] = "Silent Aim - Activado (arma/bodycam)",
			["Silent Aim - Enabled"] = "Silent Aim - Activado",
			["Silent Aim is not supported by this executor"] = "Silent Aim no es compatible con este ejecutor",
			["Silent Aim - Disabled"] = "Silent Aim - Desactivado",
			["Keep target"] = "Mantener objetivo",
			["Aimbot mode (Toggle/Hold)"] = "Modo Aimbot (Toggle/Hold)",
			["Aimbot mode: Toggle"] = "Modo Aimbot: Toggle",
			["Aimbot mode: Hold"] = "Modo Aimbot: Hold",
			["Aimbot key"] = "Tecla de Aimbot",
			["Aimbot: Active"] = "Aimbot: Activado",
			["Aimbot: Paused"] = "Aimbot: En pausa",
			["Smoothing (0 — sharp, 100 — smooth)"] = "Suavizado (0 — nítido, 100 — suave)",
			["Max distance (0 = unlimited)"] = "Distancia máx. (0 = ilimitada)",
			["Target priority"] = "Prioridad de objetivo",
			["Priority: FOV"] = "Prioridad: FOV",
			["Priority: Distance"] = "Prioridad: Distancia",
			["Priority: Health"] = "Prioridad: Salud",
			["Aim mode"] = "Modo de puntería",
			["Auto"] = "Automático",
			["Mouse (camera)"] = "Ratón (cámara)",
			["Cursor"] = "Cursor",
			["Weapon (bodycam)"] = "Arma (bodycam)",
			["Weapon bodycam not found, auto mode enabled"] = "Arma bodycam no encontrada, modo automático activado",
			["Aim: Auto"] = "Puntería: Automático",
			["Aim: Mouse (camera)"] = "Puntería: Ratón (cámara)",
			["Aim: Cursor"] = "Puntería: Cursor",
			["Aim: CFrame (bodycam)"] = "Puntería: CFrame (bodycam)",
			["Aim: Weapon (bodycam)"] = "Puntería: Arma (bodycam)",
			["Enable"] = "Activar",
			["Mode (Toggle/Hold)"] = "Modo (Toggle/Hold)",
			["Trigger key"] = "Tecla de disparo",
			["Shoot at bots/NPC"] = "Disparar a bots/PNJ",
			["Capture radius (px)"] = "Radio de captura (px)",
			["Delay between shots (ms)"] = "Retraso entre disparos (ms)",
			["Auto clicker"] = "Auto clic",
			["Speed (sec)"] = "Velocidad (s)",
			["Clicker key"] = "Tecla de clic",
			["Change time"] = "Cambiar hora",
			["Time of day"] = "Hora del día",
			["Reset time"] = "Restablecer hora",
			["Enable zoom"] = "Activar zoom",
			["Select player"] = "Seleccionar jugador",
			["Refresh list"] = "Actualizar lista",
			["Teleport to player"] = "Teletransportarse al jugador",
			["Discord Server"] = "Servidor de Discord",
			["Discord Studio"] = "Discord Studio",
			["Telegram"] = "Telegram",
			["Hotkeys"] = "Atajos",
			["HOTKEYS"] = "ATAJOS",
			["Hide UI shortcut"] = "Atajo para ocultar la IU",
			["Click the key below and press a new key to change the hide UI shortcut."] = "Haz clic en la tecla de abajo y pulsa una nueva tecla para cambiar el atajo de ocultar la IU.",
			["Press key"] = "Pulsa una tecla",
			["Choose a language"] = "Elige un idioma",
			["Choose the language you want Discord to display in."] = "Elige el idioma en el que se mostrará Discord.",
			["Aimbot - Enabled"] = "Aimbot - Activado",
			["Aimbot - Disabled"] = "Aimbot - Desactivado",
			["TriggerBot - Enabled"] = "TriggerBot - Activado",
			["TriggerBot - Disabled"] = "TriggerBot - Desactivado",
			["TriggerBot: Active"] = "TriggerBot: Activado",
			["TriggerBot: Paused"] = "TriggerBot: En pausa",
			["Auto clicker - Enabled"] = "Auto clic - Activado",
			["Auto clicker - Disabled"] = "Auto clic - Desactivado",
			["Clicker: Active"] = "Clic: Activado",
			["Clicker: Paused"] = "Clic: En pausa",
			["Chams - Enabled"] = "Chams - Activado",
			["Chams - Disabled"] = "Chams - Desactivado",
			["Time - Enabled"] = "Hora - Activada",
			["Time - Disabled"] = "Hora - Desactivada",
			["Zoom key"] = "Tecla de zoom",
			["Zoom strength (FOV)"] = "Intensidad del zoom (FOV)",
			["Zoom - Enabled"] = "Zoom - Activado",
			["Zoom - Disabled"] = "Zoom - Desactivado",
			["Zoom: Active"] = "Zoom: Activado",
			["Zoom: Paused"] = "Zoom: En pausa",
		},
	}

	local LANGUAGES = {
		{
			id = "en",
			native = "English, US",
			names = {
				en = "English, US",
				ru = "Английский, США",
				uk = "Англійська, США",
				pl = "Angielski, USA",
				fr = "Anglais, États-Unis",
				de = "Englisch, USA",
				it = "Inglese, USA",
				tr = "İngilizce, ABD",
				es = "Inglés, EE. UU.",
			},
		},
		{
			id = "ru",
			native = "Русский",
			names = {
				en = "Russian",
				ru = "Русский",
				uk = "Російська",
				pl = "Rosyjski",
				fr = "Russe",
				de = "Russisch",
				it = "Russo",
				tr = "Rusça",
				es = "Ruso",
			},
		},
		{
			id = "uk",
			native = "Українська",
			names = {
				en = "Ukrainian",
				ru = "Украинский",
				uk = "Українська",
				pl = "Ukraiński",
				fr = "Ukrainien",
				de = "Ukrainisch",
				it = "Ucraino",
				tr = "Ukraynaca",
				es = "Ucraniano",
			},
		},
		{
			id = "pl",
			native = "Polski",
			names = {
				en = "Polish",
				ru = "Польский",
				uk = "Польська",
				pl = "Polski",
				fr = "Polonais",
				de = "Polnisch",
				it = "Polacco",
				tr = "Lehçe",
				es = "Polaco",
			},
		},
		{
			id = "fr",
			native = "Français",
			names = {
				en = "French",
				ru = "Французский",
				uk = "Французька",
				pl = "Francuski",
				fr = "Français",
				de = "Französisch",
				it = "Francese",
				tr = "Fransızca",
				es = "Francés",
			},
		},
		{
			id = "de",
			native = "Deutsch",
			names = {
				en = "German",
				ru = "Немецкий",
				uk = "Німецька",
				pl = "Niemiecki",
				fr = "Allemand",
				de = "Deutsch",
				it = "Tedesco",
				tr = "Almanca",
				es = "Alemán",
			},
		},
		{
			id = "it",
			native = "Italiano",
			names = {
				en = "Italian",
				ru = "Итальянский",
				uk = "Італійська",
				pl = "Włoski",
				fr = "Italien",
				de = "Italienisch",
				it = "Italiano",
				tr = "İtalyanca",
				es = "Italiano",
			},
		},
		{
			id = "tr",
			native = "Türkçe",
			names = {
				en = "Turkish",
				ru = "Турецкий",
				uk = "Турецька",
				pl = "Turecki",
				fr = "Turc",
				de = "Türkisch",
				it = "Turco",
				tr = "Türkçe",
				es = "Turco",
			},
		},
		{
			id = "es",
			native = "Español",
			names = {
				en = "Spanish",
				ru = "Испанский",
				uk = "Іспанська",
				pl = "Hiszpański",
				fr = "Espagnol",
				de = "Spanisch",
				it = "Spagnolo",
				tr = "İspanyolca",
				es = "Español",
			},
		},
	}

	local function resolveLanguageId(value)
		if type(value) ~= "string" then return nil end
		local lowered = string.lower(value)
		for _, lang in ipairs(LANGUAGES) do
			if string.lower(lang.id) == lowered or string.lower(lang.native) == lowered then
				return lang.id
			end
			for _, name in pairs(lang.names) do
				if string.lower(name) == lowered then return lang.id end
			end
		end
		if lowered == "english" or lowered == "en-us" then return "en" end
		if lowered == "russian" or lowered == "ru-ru" then return "ru" end
		if lowered == "ukrainian" or lowered == "uk-ua" then return "uk" end
		if lowered == "polish" or lowered == "pl-pl" then return "pl" end
		if lowered == "french" or lowered == "fr-fr" then return "fr" end
		if lowered == "german" or lowered == "de-de" then return "de" end
		if lowered == "italian" or lowered == "it-it" then return "it" end
		if lowered == "turkish" or lowered == "tr-tr" then return "tr" end
		if lowered == "spanish" or lowered == "es-es" then return "es" end
		return nil
	end

	local function getLanguage(id)
		for _, lang in ipairs(LANGUAGES) do
			if lang.id == id then return lang end
		end
		return nil
	end

	local LanguageState = { id = resolveLanguageId(DiscordConfig.language) or "en" }

	local RU_TEXT = {}
	local EN_TEXT = {}
	for _, pair in ipairs(LANGUAGE_PAIRS) do
		if pair[1] ~= pair[2] then
			RU_TEXT[pair[1]] = pair[2]
			EN_TEXT[pair[2]] = pair[1]
		end
	end

	local UK_TEXT = LANGUAGE_TRANSLATIONS.uk or {}
	local PL_TEXT = LANGUAGE_TRANSLATIONS.pl or {}
	local FR_TEXT = LANGUAGE_TRANSLATIONS.fr or {}
	local DE_TEXT = LANGUAGE_TRANSLATIONS.de or {}
	local IT_TEXT = LANGUAGE_TRANSLATIONS.it or {}
	local TR_TEXT = LANGUAGE_TRANSLATIONS.tr or {}
	local ES_TEXT = LANGUAGE_TRANSLATIONS.es or {}
	local TEXT_BY_LANGUAGE = {
		ru = RU_TEXT,
		uk = UK_TEXT,
		pl = PL_TEXT,
		fr = FR_TEXT,
		de = DE_TEXT,
		it = IT_TEXT,
		tr = TR_TEXT,
		es = ES_TEXT,
	}
	local TEXT_TO_KEY = {}
	for _, pair in ipairs(LANGUAGE_PAIRS) do
		TEXT_TO_KEY[pair[1]] = pair[1]
		TEXT_TO_KEY[pair[2]] = pair[1]
	end
	for _, map in ipairs({ UK_TEXT, PL_TEXT, FR_TEXT, DE_TEXT, IT_TEXT, TR_TEXT, ES_TEXT }) do
		for key, value in pairs(map) do
			if TEXT_TO_KEY[value] == nil then
				TEXT_TO_KEY[value] = key
			end
		end
	end

	local function translateText(text)
		if type(text) ~= "string" or text == "" then return text end
		local key = TEXT_TO_KEY[text] or text
		local map = TEXT_BY_LANGUAGE[LanguageState.id]
		if map then
			return map[key] or key
		end
		return key
	end

	local languageChangedCallbacks = {}
	local languageRecords = setmetatable({}, {__mode = "k"})
	local languageHooked = setmetatable({}, {__mode = "k"})
	local applyingLanguage = false
	local languageUiRefresh = nil

	local function isLangExempt(instance)
		if not instance then return true end
		local okAttr, attr = pcall(function() return instance:GetAttribute("SpleIII_NoLang") end)
		if okAttr and attr then return true end
		local parent = instance.Parent
		local depth = 0
		while parent and parent ~= Discord and depth < 12 do
			local okAttr2, attr2 = pcall(function() return parent:GetAttribute("SpleIII_NoLang") end)
			if okAttr2 and attr2 then return true end
			parent = parent.Parent
			depth = depth + 1
		end
		return false
	end

	local function applyLanguageRecord(instance, rec)
		if not instance or not rec or not instance.Parent then return end
		local target = translateText(rec.key)
		local okRead, current = pcall(function() return instance.Text end)
		if not okRead or current == target then return end
		local prev = applyingLanguage
		applyingLanguage = true
		pcall(function() instance.Text = target end)
		applyingLanguage = prev
	end

	local function processLanguageText(instance)
		if not instance or isLangExempt(instance) then return end
		local ok, current = pcall(function() return instance.Text end)
		if not ok or type(current) ~= "string" then return end
		if current == "" or current == "..." then
			languageRecords[instance] = nil
			return
		end
		local rec = languageRecords[instance]
		if rec then
			if current == rec.key then
				if translateText(rec.key) ~= current then
					applyLanguageRecord(instance, rec)
				end
				return
			end
			if current == translateText(rec.key) then
				return
			end
		end
		local key = TEXT_TO_KEY[current]
		if not key then
			languageRecords[instance] = nil
			return
		end
		rec = { key = key }
		languageRecords[instance] = rec
		applyLanguageRecord(instance, rec)
	end

	local function hookTextInstance(instance)
		if not instance then return end
		if not (instance:IsA("TextLabel") or instance:IsA("TextButton")) then return end
		if languageHooked[instance] then
			processLanguageText(instance)
			return
		end
		languageHooked[instance] = true
		pcall(function()
			instance:GetPropertyChangedSignal("Text"):Connect(function()
				if applyingLanguage then return end
				processLanguageText(instance)
			end)
		end)
		processLanguageText(instance)
	end

	local function refreshLanguageVisuals()
		for instance, rec in pairs(languageRecords) do
			if instance and instance.Parent then
				applyLanguageRecord(instance, rec)
			end
		end
		if languageUiRefresh then
			pcall(languageUiRefresh)
		end
		for _, callback in ipairs(languageChangedCallbacks) do
			pcall(callback, LanguageState.id)
		end
	end

	local function resolveThemeId(value)
		if type(value) ~= "string" then return nil end
		local lowered = string.lower(value)
		for _, theme in ipairs(THEME_DEFS) do
			local enName = string.lower(theme.name)
			local ruName = string.lower(translateText(theme.name))
			if string.lower(theme.id) == lowered or enName == lowered or ruName == lowered then
				return theme.id
			end
		end
		return nil
	end

	local ThemeState = { id = resolveThemeId(DiscordConfig.theme) or "dark" }

	local ThemeMaps = {}
	for _, theme in ipairs(THEME_DEFS) do
		local map = {}
		for role, defaults in pairs(THEME_ROLE_DEFAULTS) do
			local targetRgb = theme.colors[role] or DEFAULT_ROLE_COLORS[role]
			local targetColor = Color3.fromRGB(targetRgb[1], targetRgb[2], targetRgb[3])
			for _, rgb in ipairs(defaults) do
				map[rgbKey(rgb)] = targetColor
			end
		end
		ThemeMaps[theme.id] = map
	end

	local ACCENT_BACKGROUND_KEYS = {}
	for _, theme in ipairs(THEME_DEFS) do
		for _, role in ipairs({"accent", "accentHover", "success", "danger", "edit", "editHover"}) do
			local rgb = theme.colors[role] or DEFAULT_ROLE_COLORS[role]
			ACCENT_BACKGROUND_KEYS[rgbKey(rgb)] = true
			for _, defaultRgb in ipairs(THEME_ROLE_DEFAULTS[role]) do
				ACCENT_BACKGROUND_KEYS[rgbKey(defaultRgb)] = true
			end
		end
	end

	local windowThemeRefresh = nil
	local themeChangedCallbacks = {}
	local themeRecords = setmetatable({}, {__mode = "k"})
	local themeHooked = setmetatable({}, {__mode = "k"})
	local themeRoots = setmetatable({}, {__mode = "k"})
	local themeTweenLocks = setmetatable({}, {__mode = "k"})
	local applyingTheme = false
	local THEME_COLOR_PROPS = {
		"BackgroundColor3",
		"TextColor3",
		"ImageColor3",
		"BorderColor3",
		"PlaceholderColor3",
		"ScrollBarImageColor3",
	}

	local function isThemeExempt(instance)
		if not instance then return true end
		local okAttr, attr = pcall(function() return instance:GetAttribute("SpleIII_NoTheme") end)
		if okAttr and attr then return true end
		local parent = instance.Parent
		local depth = 0
		while parent and parent ~= Discord and depth < 12 do
			local okAttr2, attr2 = pcall(function() return parent:GetAttribute("SpleIII_NoTheme") end)
			if okAttr2 and attr2 then return true end
			if parent.Name == "ColorpickerFrame" then return true end
			parent = parent.Parent
			depth = depth + 1
		end
		return false
	end

	local function isOnAccentText(instance)
		local parent = instance.Parent
		local depth = 0
		while parent and parent ~= Discord and depth < 6 do
			if parent:IsA("GuiObject") then
				local ok, bg = pcall(function() return parent.BackgroundColor3 end)
				if ok and typeof(bg) == "Color3" then
					local okTr, tr = pcall(function() return parent.BackgroundTransparency end)
					if (not okTr) or tr < 0.9 then
						if ACCENT_BACKGROUND_KEYS[colorKey(bg)] then
							return true
						end
					end
				end
			end
			parent = parent.Parent
			depth = depth + 1
		end
		return false
	end

	local function resolveThemeColor(instance, prop, key)
		local target = ThemeMaps[ThemeState.id][key]
		if not target then return nil end
		if key == "255,255,255" then
			if prop == "BackgroundColor3" then
				return Color3.fromRGB(255, 255, 255)
			end
			if (prop == "TextColor3" or prop == "ImageColor3") and isOnAccentText(instance) then
				return Color3.fromRGB(255, 255, 255)
			end
		end
		return target
	end

	local function applyColorToInstance(instance, prop, key)
		local target = resolveThemeColor(instance, prop, key)
		if not target then return end
		local okRead, current = pcall(function() return instance[prop] end)
		if not okRead or typeof(current) ~= "Color3" then return end
		if current ~= target then
			applyingTheme = true
			pcall(function() instance[prop] = target end)
			applyingTheme = false
		end
	end

	local function processColor(instance, prop, color)
		local key = colorKey(color)
		if not ThemeMaps[ThemeState.id][key] then return end
		local rec = themeRecords[instance]
		if not rec then
			rec = {}
			themeRecords[instance] = rec
		end
		rec[prop] = key
		applyColorToInstance(instance, prop, key)
	end

	local function hookThemeInstance(instance)
		if not instance or not instance:IsA("GuiObject") then return end
		if themeHooked[instance] then return end
		themeHooked[instance] = true
		if isThemeExempt(instance) then return end
		for _, prop in ipairs(THEME_COLOR_PROPS) do
			local ok, value = pcall(function() return instance[prop] end)
			if ok and typeof(value) == "Color3" then
				pcall(function()
					instance:GetPropertyChangedSignal(prop):Connect(function()
						if applyingTheme or isThemeExempt(instance) then return end
						local locks = themeTweenLocks[instance]
						if locks and locks[prop] and os.clock() < locks[prop] then return end
						local ok2, newValue = pcall(function() return instance[prop] end)
						if not ok2 or typeof(newValue) ~= "Color3" then return end
						local rec = themeRecords[instance]
						if rec and rec[prop] then
							local expected = resolveThemeColor(instance, prop, rec[prop])
							if expected and newValue == expected then return end
						end
						processColor(instance, prop, newValue)
					end)
				end)
				processColor(instance, prop, value)
			end
		end
	end

	local function registerThemeRoot(root)
		if not root or themeRoots[root] then return end
		themeRoots[root] = true
		pcall(function()
			root.DescendantAdded:Connect(function(desc)
				if desc:IsA("GuiObject") then
					hookThemeInstance(desc)
					hookTextInstance(desc)
					task.defer(function()
						if desc and desc.Parent then
							hookThemeInstance(desc)
							hookTextInstance(desc)
						end
					end)
				end
			end)
		end)
		if root:IsA("GuiObject") then
			hookThemeInstance(root)
		end
		for _, desc in ipairs(root:GetDescendants()) do
			if desc:IsA("GuiObject") then
				hookThemeInstance(desc)
				hookTextInstance(desc)
			end
		end
	end

	local function applyCurrentTheme()
		local map = ThemeMaps[ThemeState.id]
		if not map then return end
		applyingTheme = true
		for instance, rec in pairs(themeRecords) do
			if instance and instance.Parent and not isThemeExempt(instance) then
				for prop, key in pairs(rec) do
					local target = resolveThemeColor(instance, prop, key)
					if target then
						local okRead, current = pcall(function() return instance[prop] end)
						if okRead and typeof(current) == "Color3" and current ~= target then
							pcall(function() instance[prop] = target end)
						end
					end
				end
			end
		end
		applyingTheme = false
	end

	local function refreshThemeVisuals()
		applyCurrentTheme()
		if windowThemeRefresh then
			pcall(windowThemeRefresh)
		end
		local theme = THEME_BY_ID[ThemeState.id]
		for _, callback in ipairs(themeChangedCallbacks) do
			pcall(callback, ThemeState.id, theme and theme.name or "")
		end
	end

	function DiscordLib:GetTheme()
		return ThemeState.id
	end

	function DiscordLib:GetThemeName()
		local theme = THEME_BY_ID[ThemeState.id]
		return theme and translateText(theme.name) or "Dark"
	end

	function DiscordLib:GetLanguage()
		return LanguageState.id
	end

	function DiscordLib:GetLanguageName()
		local lang = getLanguage(LanguageState.id) or LANGUAGES[1]
		return lang.names[LanguageState.id] or lang.native
	end

	function DiscordLib:GetLanguages()
		local list = {}
		for _, lang in ipairs(LANGUAGES) do
			list[#list + 1] = {
				id = lang.id,
				native = lang.native,
				name = lang.names[LanguageState.id] or lang.native,
			}
		end
		return list
	end

	function DiscordLib:SetLanguage(lang)
		local id = resolveLanguageId(lang)
		if not id then return false end
		local changed = id ~= LanguageState.id
		LanguageState.id = id
		DiscordConfig.language = id
		saveConfig()
		if changed then
			refreshLanguageVisuals()
		end
		return true
	end

	function DiscordLib:OnLanguageChanged(callback)
		if type(callback) == "function" then
			languageChangedCallbacks[#languageChangedCallbacks + 1] = callback
		end
	end

	function DiscordLib:Translate(text)
		return translateText(text)
	end

	function DiscordLib:GetThemes()
		local list = {}
		for _, theme in ipairs(THEME_DEFS) do
			list[#list + 1] = { id = theme.id, name = translateText(theme.name) }
		end
		return list
	end

	function DiscordLib:GetThemeList()
		return self:GetThemes()
	end

	function DiscordLib:OnThemeChanged(callback)
		if type(callback) == "function" then
			themeChangedCallbacks[#themeChangedCallbacks + 1] = callback
		end
	end

	function DiscordLib:SetTheme(theme)
		local id = resolveThemeId(theme)
		if not id then return false end
		if id ~= ThemeState.id then
			ThemeState.id = id
			DiscordConfig.theme = id
			saveConfig()
			refreshThemeVisuals()
		end
		return true
	end

	function DiscordLib:GetSetting(key, default)
		local value = DiscordConfig[key]
		if value == nil then return default end
		return value
	end

	function DiscordLib:SetSetting(key, value)
		if key == nil then return false end
		DiscordConfig[key] = value
		saveConfig()
		return true
	end

	local function classicThemeKey(color)
		if typeof(color) ~= "Color3" then return nil end
		local key = colorKey(color)
		local map = ThemeMaps[ThemeState.id]
		if map and map[key] then
			return key
		end
		return nil
	end

	local function rememberThemeRole(instance, prop, classicColor)
		local key = classicThemeKey(classicColor)
		if not key or not instance or not prop then return nil end
		local rec = themeRecords[instance]
		if not rec then
			rec = {}
			themeRecords[instance] = rec
		end
		rec[prop] = key
		return key
	end

	local function themedColor(classicColor, prop, instance)
		if typeof(classicColor) ~= "Color3" then return classicColor end
		local key = colorKey(classicColor)
		local map = ThemeMaps[ThemeState.id]
		if not map or not map[key] then return classicColor end
		local target = resolveThemeColor(instance, prop or "BackgroundColor3", key)
		return target or map[key]
	end

	local function setThemedColor(instance, prop, classicColor)
		if not instance or not prop then return end
		local key = rememberThemeRole(instance, prop, classicColor)
		if not key then
			pcall(function() instance[prop] = classicColor end)
			return
		end
		local target = themedColor(classicColor, prop, instance)
		applyingTheme = true
		pcall(function() instance[prop] = target end)
		applyingTheme = false
	end

	local function themedTweenColor(instance, prop, classicColor)
		rememberThemeRole(instance, prop, classicColor)
		if instance and prop then
			local locks = themeTweenLocks[instance]
			if not locks then
				locks = {}
				themeTweenLocks[instance] = locks
			end
			-- Пока идёт цветовой твин, промежуточные кадры не должны
			-- перезаписывать роль цвета в теме.
			locks[prop] = os.clock() + 0.6
		end
		return themedColor(classicColor, prop, instance)
	end

	local MOUSE_BIND_NAMES = {
		[Enum.UserInputType.MouseButton1] = "MouseButton1",
		[Enum.UserInputType.MouseButton2] = "MouseButton2",
		[Enum.UserInputType.MouseButton3] = "MouseButton3",
	}
	local MOUSE_BIND_LABELS = {
		MouseButton1 = "ЛКМ",
		MouseButton2 = "ПКМ",
		MouseButton3 = "СКМ",
		MouseButton4 = "M4",
		MouseButton5 = "M5",
	}
	local MOUSE_BIND_ALIASES = {
		MouseBackButton = "MouseButton4",
		MouseForwardButton = "MouseButton5",
	}

	local function getInputBindName(input)
		if not input then return nil end
		local userInputType = input.UserInputType
		if userInputType and MOUSE_BIND_NAMES[userInputType] then
			return MOUSE_BIND_NAMES[userInputType]
		end
		local typeName = userInputType and userInputType.Name
		if type(typeName) == "string" and string.match(typeName, "^MouseButton%d+$") then
			return typeName
		end
		local keyCode = input.KeyCode
		local keyName = keyCode and keyCode.Name
		if type(keyName) == "string" and keyName ~= "Unknown" and keyName ~= "None" then
			if MOUSE_BIND_ALIASES[keyName] then
				return MOUSE_BIND_ALIASES[keyName]
			end
			if userInputType == Enum.UserInputType.Keyboard then
				return keyName
			end
		end
		return nil
	end

	local function getBindPresetName(presetbind)
		if presetbind == nil then return "Unknown" end
		local name = presetbind.Name
		if type(name) == "string" and name ~= "" then return name end
		return tostring(presetbind)
	end

	local function formatBindName(name)
		if MOUSE_BIND_LABELS[name] then
			return MOUSE_BIND_LABELS[name]
		end
		if type(name) == "string" then
			local mouseNumber = string.match(name, "^MouseButton(%d+)$")
			if mouseNumber then
				return "M" .. mouseNumber
			end
		end
		return name
	end

	registerThemeRoot(Discord)
function DiscordLib:Window(text)
	local currentservertoggled = ""
	local minimized = false
	local maximized = false
	local fs = false
	local settingsopened = false
	local openSettings, closeSettings
	local setWindowTargetSize, toggleWindowMinimized, toggleWindowMaximized
	local TOP_BAR_HEIGHT = 29
	local BASE_WIDTH, BASE_HEIGHT = 681, 396
	local targetW, targetH = BASE_WIDTH, BASE_HEIGHT
	local layoutUpdaters = {}
	local registerLayoutUpdater
	local MainFrame = Instance.new("Frame")
	local TopFrame = Instance.new("Frame")
	local Title = Instance.new("TextLabel")
	local CloseBtn = Instance.new("TextButton")
	local CloseIcon = Instance.new("ImageLabel")
	local MinimizeIcon = Instance.new("ImageLabel")
	local ServersHolder = Instance.new("Folder")
	local Userpad = Instance.new("Frame")
	local UserIcon = Instance.new("Frame")
	local UserIconCorner = Instance.new("UICorner")
	local UserImage = Instance.new("ImageLabel")
	local UserCircleImage = Instance.new("ImageLabel")
	local UserName = Instance.new("TextLabel")
	local UserTag = Instance.new("TextLabel")
	local ServersHoldFrame = Instance.new("Frame")
	local ServersHold = Instance.new("ScrollingFrame")
	local ServersHoldLayout = Instance.new("UIListLayout")
	local ServersHoldPadding = Instance.new("UIPadding")
	local TopFrameHolder = Instance.new("Frame")

	MainFrame.Name = "MainFrame"
	MainFrame.Parent = Discord
	MainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	MainFrame.BackgroundColor3 = Color3.fromRGB(32, 34, 37)
	MainFrame.BorderSizePixel = 0
	MainFrame.ClipsDescendants = true
	MainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
	MainFrame.Size = UDim2.new(0, 681, 0, 396)

	local MainFrameCorner = Instance.new("UICorner")
	MainFrameCorner.CornerRadius = UDim.new(0, 12)
	MainFrameCorner.Parent = MainFrame

	local MainFrameScale = Instance.new("UIScale")
	MainFrameScale.Scale = 1
	MainFrameScale.Parent = MainFrame

	TopFrame.Name = "TopFrame"
	TopFrame.Parent = MainFrame
	TopFrame.BackgroundColor3 = Color3.fromRGB(31, 33, 36)
	TopFrame.BackgroundTransparency = 0
	TopFrame.BorderSizePixel = 0
	TopFrame.Position = UDim2.new(0, 0, 0, 0)
	TopFrame.Size = UDim2.new(0, 681, 0, TOP_BAR_HEIGHT)

	TopFrameHolder.Name = "TopFrameHolder"
	TopFrameHolder.Parent = TopFrame
	TopFrameHolder.BackgroundColor3 = Color3.fromRGB(32, 34, 37)
	TopFrameHolder.BackgroundTransparency = 1.000
	TopFrameHolder.BorderSizePixel = 0
	TopFrameHolder.Position = UDim2.new(0, 0, 0, 0)
	TopFrameHolder.Size = UDim2.new(0, 681, 0, TOP_BAR_HEIGHT)

	--// Центр титлбара: аватар + название окна, как в новом Discord.
	local TopTextService = game:GetService("TextService")
	local topTitleText = string.upper(tostring(text or ""))
	local topTitleWidth = math.ceil(
		TopTextService:GetTextSize(
			topTitleText,
			13,
			Enum.Font.GothamBold,
			Vector2.new(1000, 100)
		).X
	)
	local topGroupWidth = 22 + 8 + topTitleWidth
	local topGroupLeft = math.max(80, (681 - topGroupWidth) / 2)

	local TopAvatar = Instance.new("ImageLabel")
	TopAvatar.Name = "TopAvatar"
	TopAvatar.Parent = TopFrame
	TopAvatar.AnchorPoint = Vector2.new(0, 0.5)
	TopAvatar.Position = UDim2.new(0, topGroupLeft, 0, TOP_BAR_HEIGHT / 2)
	TopAvatar.Size = UDim2.new(0, 22, 0, 22)
	TopAvatar.BackgroundColor3 = Color3.fromRGB(31, 33, 36)
	TopAvatar.BorderSizePixel = 0
	TopAvatar.Image = pfp
	TopAvatar.ZIndex = 11

	local TopAvatarCorner = Instance.new("UICorner")
	TopAvatarCorner.CornerRadius = UDim.new(1, 0)
	TopAvatarCorner.Parent = TopAvatar

	Title.Name = "Title"
	Title.Parent = TopFrame
	Title:SetAttribute("SpleIII_NoLang", true)
	Title.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	Title.BackgroundTransparency = 1.000
	Title.Position = UDim2.new(0, topGroupLeft + 30, 0, 0)
	Title.Size = UDim2.new(0, topTitleWidth + 12, 0, TOP_BAR_HEIGHT)
	Title.Font = Enum.Font.GothamBold
	Title.Text = topTitleText
	Title.TextColor3 = Color3.fromRGB(255, 255, 255)
	Title.TextSize = 13.000
	Title.TextXAlignment = Enum.TextXAlignment.Left
	Title.TextYAlignment = Enum.TextYAlignment.Center
	Title.ZIndex = 11

	local MinimizeBtn = Instance.new("TextButton")
	MinimizeBtn.Name = "MinimizeButton"
	MinimizeBtn.Parent = TopFrame
	MinimizeBtn.BackgroundColor3 = Color3.fromRGB(31, 33, 36)
	MinimizeBtn.BackgroundTransparency = 0
	MinimizeBtn.Position = UDim2.new(1, -102, 0, 2.5)
	MinimizeBtn.Size = UDim2.new(0, 30, 0, 24)
	MinimizeBtn.Font = Enum.Font.Gotham
	MinimizeBtn.Text = ""
	MinimizeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	MinimizeBtn.TextSize = 14.000
	MinimizeBtn.BorderSizePixel = 0
	MinimizeBtn.AutoButtonColor = false
	MinimizeBtn.ZIndex = 10

	local MinimizeBtnCorner = Instance.new("UICorner")
	MinimizeBtnCorner.CornerRadius = UDim.new(0, 6)
	MinimizeBtnCorner.Name = "MinimizeBtnCorner"
	MinimizeBtnCorner.Parent = MinimizeBtn

	MinimizeIcon.Name = "MinimizeLabel"
	MinimizeIcon.Parent = MinimizeBtn
	MinimizeIcon.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	MinimizeIcon.BackgroundTransparency = 1.000
	MinimizeIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	MinimizeIcon.Position = UDim2.new(0.5, 0, 0.5, 0)
	MinimizeIcon.Size = UDim2.new(0, 14, 0, 14)
	MinimizeIcon.ZIndex = 11
	MinimizeIcon.Image = "http://www.roblox.com/asset/?id=6035067836"
	MinimizeIcon.ImageColor3 = Color3.fromRGB(184, 186, 189)

	local MaximizeBtn = Instance.new("TextButton")
	MaximizeBtn.Name = "MaximizeButton"
	MaximizeBtn.Parent = TopFrame
	MaximizeBtn.BackgroundColor3 = Color3.fromRGB(31, 33, 36)
	MaximizeBtn.BackgroundTransparency = 0
	MaximizeBtn.Position = UDim2.new(1, -70, 0, 2.5)
	MaximizeBtn.Size = UDim2.new(0, 30, 0, 24)
	MaximizeBtn.Font = Enum.Font.Gotham
	MaximizeBtn.Text = ""
	MaximizeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	MaximizeBtn.TextSize = 14.000
	MaximizeBtn.BorderSizePixel = 0
	MaximizeBtn.AutoButtonColor = false
	MaximizeBtn.ZIndex = 10

	local MaximizeBtnCorner = Instance.new("UICorner")
	MaximizeBtnCorner.CornerRadius = UDim.new(0, 6)
	MaximizeBtnCorner.Name = "MaximizeBtnCorner"
	MaximizeBtnCorner.Parent = MaximizeBtn

	local MaximizeIcon = Instance.new("Frame")
	MaximizeIcon.Name = "MaximizeIcon"
	MaximizeIcon.Parent = MaximizeBtn
	MaximizeIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	MaximizeIcon.BackgroundTransparency = 1
	MaximizeIcon.BorderSizePixel = 0
	MaximizeIcon.Position = UDim2.new(0.5, 0, 0.5, 0)
	MaximizeIcon.Size = UDim2.new(0, 6, 0, 6)
	MaximizeIcon.ZIndex = 11

	local MaximizeIconCorner = Instance.new("UICorner")
	MaximizeIconCorner.CornerRadius = UDim.new(0, 1.5)
	MaximizeIconCorner.Parent = MaximizeIcon

	local MaximizeIconStroke = Instance.new("UIStroke")
	MaximizeIconStroke.Color = Color3.fromRGB(184, 186, 189)
	MaximizeIconStroke.Thickness = 1
	MaximizeIconStroke.LineJoinMode = Enum.LineJoinMode.Round
	MaximizeIconStroke.Parent = MaximizeIcon
	setThemedColor(MaximizeIconStroke, "Color", Color3.fromRGB(184, 186, 189))

	CloseBtn.Name = "CloseBtn"
	CloseBtn.Parent = TopFrame
	CloseBtn.BackgroundColor3 = Color3.fromRGB(31, 33, 36)
	CloseBtn.BackgroundTransparency = 0
	CloseBtn.Position = UDim2.new(1, -38, 0, 2.5)
	CloseBtn.Size = UDim2.new(0, 30, 0, 24)
	CloseBtn.Font = Enum.Font.Gotham
	CloseBtn.Text = ""
	CloseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	CloseBtn.TextSize = 14.000
	CloseBtn.BorderSizePixel = 0
	CloseBtn.AutoButtonColor = false
	CloseBtn.ZIndex = 10

	local CloseBtnCorner = Instance.new("UICorner")
	CloseBtnCorner.CornerRadius = UDim.new(0, 6)
	CloseBtnCorner.Name = "CloseBtnCorner"
	CloseBtnCorner.Parent = CloseBtn

	CloseIcon.Name = "CloseIcon"
	CloseIcon.Parent = CloseBtn
	CloseIcon.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	CloseIcon.BackgroundTransparency = 1.000
	CloseIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	CloseIcon.Position = UDim2.new(0.5, 0, 0.5, 0)
	CloseIcon.Size = UDim2.new(0, 14, 0, 14)
	CloseIcon.ZIndex = 11
	CloseIcon.Image = "http://www.roblox.com/asset/?id=6035047409"
	CloseIcon.ImageColor3 = Color3.fromRGB(184, 186, 189)

	ServersHolder.Name = "ServersHolder"
	ServersHolder.Parent = TopFrameHolder

	Userpad.Name = "Userpad"
	Userpad.Parent = TopFrameHolder
	Userpad.Active = true
	Userpad.BackgroundColor3 = Color3.fromRGB(41, 43, 47)
	Userpad.BorderSizePixel = 0
	Userpad.Position = UDim2.new(0, 4, 0, 348)
	Userpad.Size = UDim2.new(0, 243, 0, 44)

	local UserpadCorner = Instance.new("UICorner")
	UserpadCorner.CornerRadius = UDim.new(0, 10)
	UserpadCorner.Parent = Userpad

	UserIcon.Name = "UserIcon"
	UserIcon.Parent = Userpad
	UserIcon.BackgroundColor3 = Color3.fromRGB(31, 33, 36)
	UserIcon.BorderSizePixel = 0
	UserIcon.Position = UDim2.new(0, 8, 0, 6)
	UserIcon.Size = UDim2.new(0, 32, 0, 32)

	UserIconCorner.CornerRadius = UDim.new(1, 8)
	UserIconCorner.Name = "UserIconCorner"
	UserIconCorner.Parent = UserIcon

	UserImage.Name = "UserImage"
	UserImage.Parent = UserIcon
	UserImage.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	UserImage.BackgroundTransparency = 1.000
	UserImage.Size = UDim2.new(0, 32, 0, 32)
	UserImage.Image = pfp 
	
	UserCircleImage.Name = "UserImage"
	UserCircleImage.Parent = UserImage
	UserCircleImage.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	UserCircleImage.BackgroundTransparency = 1.000
	UserCircleImage.Size = UDim2.new(0, 32, 0, 32)
	UserCircleImage.Image = "rbxassetid://4031889928"
	UserCircleImage.ImageColor3 = Color3.fromRGB(41, 43, 47)
	
	UserName.Name = "UserName"
	UserName.Parent = Userpad
	UserName:SetAttribute("SpleIII_NoLang", true)
	UserName.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	UserName.BackgroundTransparency = 1.000
	UserName.BorderSizePixel = 0
	UserName.Position = UDim2.new(0, 46, 0, 5)
	UserName.Size = UDim2.new(0, 155, 0, 17)
	UserName.Font = Enum.Font.GothamSemibold
	UserName.TextColor3 = Color3.fromRGB(255, 255, 255)
	UserName.TextSize = 13.000
	UserName.TextXAlignment = Enum.TextXAlignment.Left
	UserName.ClipsDescendants = true

	UserTag.Name = "UserTag"
	UserTag.Parent = Userpad
	UserTag:SetAttribute("SpleIII_NoLang", true)
	UserTag.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	UserTag.BackgroundTransparency = 1.000
	UserTag.BorderSizePixel = 0
	UserTag.Position = UDim2.new(0, 46, 0, 21)
	UserTag.Size = UDim2.new(0, 155, 0, 17)
	UserTag.Font = Enum.Font.Gotham
	UserTag.TextColor3 = Color3.fromRGB(255, 255, 255)
	UserTag.TextSize = 13.000
	UserTag.TextTransparency = 0.300
	UserTag.TextXAlignment = Enum.TextXAlignment.Left

	UserName.Text = user
	UserTag.Text = "@" .. userid
	
	ServersHoldFrame.Name = "ServersHoldFrame"
	ServersHoldFrame.Parent = MainFrame
	ServersHoldFrame.BackgroundColor3 = Color3.fromRGB(31, 33, 36)
	ServersHoldFrame.BackgroundTransparency = 0
	ServersHoldFrame.BorderColor3 = Color3.fromRGB(27, 42, 53)
	ServersHoldFrame.Size = UDim2.new(0, 71, 0, 396)
	ServersHoldFrame.ZIndex = 0

	ServersHold.Name = "ServersHold"
	ServersHold.Parent = ServersHoldFrame
	ServersHold.Active = true
	ServersHold.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	ServersHold.BackgroundTransparency = 1.000
	ServersHold.BorderSizePixel = 0
	ServersHold.Position = UDim2.new(-0.000359333731, 0, 0, 40)
	ServersHold.Size = UDim2.new(0, 71, 0, 304)
	ServersHold.ClipsDescendants = true
	ServersHold.ScrollBarThickness = 1
	ServersHold.ScrollBarImageTransparency = 1
	ServersHold.CanvasSize = UDim2.new(0, 0, 0, 0)

	ServersHoldLayout.Name = "ServersHoldLayout"
	ServersHoldLayout.Parent = ServersHold
	ServersHoldLayout.SortOrder = Enum.SortOrder.LayoutOrder
	ServersHoldLayout.Padding = UDim.new(0, 7)

	ServersHoldPadding.Name = "ServersHoldPadding"
	ServersHoldPadding.Parent = ServersHold

CloseBtn.MouseButton1Click:Connect(
    function()
        MainFrame:TweenSize(UDim2.new(0, 0, 0, 0), Enum.EasingDirection.Out, Enum.EasingStyle.Quart, .3, true)
        wait(0.3)
        Discord:Destroy()
    end
)

	local function connectTopButtonHover(button, onEnter, onLeave)
		button.MouseEnter:Connect(function()
			setThemedColor(button, "BackgroundColor3", Color3.fromRGB(40, 43, 46))
			if onEnter then onEnter() end
		end)
		button.MouseLeave:Connect(function()
			setThemedColor(button, "BackgroundColor3", Color3.fromRGB(31, 33, 36))
			if onLeave then onLeave() end
		end)
	end

	CloseBtn.MouseEnter:Connect(
		function()
			setThemedColor(CloseBtn, "BackgroundColor3", Color3.fromRGB(240, 71, 71))
			setThemedColor(CloseIcon, "ImageColor3", Color3.fromRGB(255, 255, 255))
		end
	)

	CloseBtn.MouseLeave:Connect(
		function()
			setThemedColor(CloseBtn, "BackgroundColor3", Color3.fromRGB(31, 33, 36))
			setThemedColor(CloseIcon, "ImageColor3", Color3.fromRGB(184, 186, 189))
		end
	)

	connectTopButtonHover(
		MinimizeBtn,
		function()
			setThemedColor(MinimizeIcon, "ImageColor3", Color3.fromRGB(255, 255, 255))
		end,
		function()
			setThemedColor(MinimizeIcon, "ImageColor3", Color3.fromRGB(184, 186, 189))
		end
	)

	connectTopButtonHover(
		MaximizeBtn,
		function()
			setThemedColor(MaximizeIconStroke, "Color", Color3.fromRGB(255, 255, 255))
		end,
		function()
			setThemedColor(MaximizeIconStroke, "Color", Color3.fromRGB(184, 186, 189))
		end
	)

	MaximizeBtn.MouseButton1Click:Connect(
		function()
			if toggleWindowMaximized then toggleWindowMaximized() end
		end
	)

	MinimizeBtn.MouseButton1Click:Connect(
		function()
			if toggleWindowMinimized then toggleWindowMinimized() end
		end
	)
	
	local SettingsOpenBtn = Instance.new("TextButton")
	local SettingsOpenBtnIco = Instance.new("ImageLabel")
	
	SettingsOpenBtn.Name = "SettingsOpenBtn"
	SettingsOpenBtn.Parent = Userpad
	SettingsOpenBtn.BackgroundColor3 = Color3.fromRGB(53, 56, 62)
	SettingsOpenBtn.BackgroundTransparency = 1.000
	SettingsOpenBtn.Position = UDim2.new(1, -28, 0, 12)
	SettingsOpenBtn.Size = UDim2.new(0, 18, 0, 18)
	SettingsOpenBtn.Font = Enum.Font.SourceSans
	SettingsOpenBtn.Text = ""
	SettingsOpenBtn.TextColor3 = Color3.fromRGB(0, 0, 0)
	SettingsOpenBtn.TextSize = 14.000

	SettingsOpenBtnIco.Name = "SettingsOpenBtnIco"
	SettingsOpenBtnIco.Parent = SettingsOpenBtn
	SettingsOpenBtnIco.BackgroundColor3 = Color3.fromRGB(220, 220, 220)
	SettingsOpenBtnIco.BackgroundTransparency = 1.000
	SettingsOpenBtnIco.Size = UDim2.new(0, 18, 0, 18)
	SettingsOpenBtnIco.Image = "http://www.roblox.com/asset/?id=6031280882"
	SettingsOpenBtnIco.ImageColor3 = Color3.fromRGB(220, 220, 220)
	local SettingsFrame = Instance.new("Frame")
	local Settings = Instance.new("Frame")
	local SettingsHolder = Instance.new("Frame")
	local CloseSettingsBtn = Instance.new("TextButton")
	local CloseSettingsBtnCorner = Instance.new("UICorner")
	local CloseSettingsBtnCircle = Instance.new("Frame")
	local CloseSettingsBtnCircleCorner = Instance.new("UICorner")
	local CloseSettingsBtnIcon = Instance.new("Frame")
	local UserPanel = Instance.new("Frame")
	local UserSettingsPad = Instance.new("Frame")
	local UserSettingsPadCorner = Instance.new("UICorner")
	local UsernameText = Instance.new("TextLabel")
	local UserSettingsPadUserTag = Instance.new("Frame")
	local UserSettingsPadUser = Instance.new("TextLabel")
	local UserSettingsPadUserTagLayout = Instance.new("UIListLayout")
	local UserSettingsPadTag = Instance.new("TextLabel")
	local EditBtn = Instance.new("TextButton")
	local EditBtnCorner = Instance.new("UICorner")
	local UserPanelUserIcon = Instance.new("TextButton")
	local UserPanelUserImage = Instance.new("ImageLabel")
	local UserPanelUserCircle = Instance.new("ImageLabel")
	local BlackFrame = Instance.new("Frame")
	local BlackFrameCorner = Instance.new("UICorner")
	local ChangeAvatarText = Instance.new("TextLabel")
	local SearchIcoFrame = Instance.new("Frame")
	local SearchIcoFrameCorner = Instance.new("UICorner")
	local SearchIco = Instance.new("ImageLabel")
	local UserPanelUserTag = Instance.new("Frame")
	local UserPanelUser = Instance.new("TextLabel")
	local UserPanelUserTagLayout = Instance.new("UIListLayout")
	local UserPanelTag = Instance.new("TextLabel")
	local UserPanelCorner = Instance.new("UICorner")
	local LeftFrame = Instance.new("Frame")
	local MyAccountBtn = Instance.new("TextButton")
	local MyAccountBtnCorner = Instance.new("UICorner")
	local MyAccountBtnTitle = Instance.new("TextLabel")
	local AppearanceBtn = Instance.new("TextButton")
	local AppearanceBtnCorner = Instance.new("UICorner")
	local AppearanceBtnTitle = Instance.new("TextLabel")
	local AppearancePanel = Instance.new("Frame")
	local SettingsTitle = Instance.new("TextLabel")
	local DiscordInfo = Instance.new("TextLabel")
	local CurrentSettingOpen = Instance.new("TextLabel")

	SettingsFrame.Name = "SettingsFrame"
	SettingsFrame.Parent = MainFrame
	SettingsFrame.BackgroundColor3 = Color3.fromRGB(47, 49, 54)
	SettingsFrame.BackgroundTransparency = 1.000
	SettingsFrame.Position = UDim2.new(0, 0, 0, TOP_BAR_HEIGHT)
	SettingsFrame.Size = UDim2.new(0, 681, 0, 396 - TOP_BAR_HEIGHT)
	SettingsFrame.Visible = false

	Settings.Name = "Settings"
	Settings.Parent = SettingsFrame
	Settings.BackgroundColor3 = Color3.fromRGB(32, 34, 37)
	Settings.BorderSizePixel = 0
	Settings.Position = UDim2.new(0, 0, 0, 0)
	Settings.Size = UDim2.new(0, 681, 0, 396 - TOP_BAR_HEIGHT)

	SettingsHolder.Name = "SettingsHolder"
	SettingsHolder.Parent = Settings
	SettingsHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	SettingsHolder.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	SettingsHolder.BackgroundTransparency = 1.000
	SettingsHolder.ClipsDescendants = true
	SettingsHolder.Position = UDim2.new(0.5, 0, 0.5, 0)
	SettingsHolder.Size = UDim2.new(0, 0, 0, 0)

	registerLayoutUpdater = function(fn)
		layoutUpdaters[#layoutUpdaters + 1] = fn
		pcall(fn, targetW, targetH)
	end

	local sizeTween = nil
	local function tweenWindowSize(w, h, animate)
		if sizeTween then
			pcall(function() sizeTween:Cancel() end)
			sizeTween = nil
		end
		local target = UDim2.new(0, w, 0, h)
		if animate then
			sizeTween = TweenService:Create(
				MainFrame,
				TweenInfo.new(0.22, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
				{Size = target}
			)
			sizeTween:Play()
		else
			MainFrame.Size = target
		end
	end

	local function getWindowViewport()
		local camera = workspace.CurrentCamera
		return camera and camera.ViewportSize or Vector2.new(1280, 720)
	end

	local function clampMainFrameToViewport()
		local viewport = getWindowViewport()
		local anchor = MainFrame.AnchorPoint
		local pos = MainFrame.Position
		local w, h = targetW, targetH
		if minimized then h = TOP_BAR_HEIGHT end
		local centerX = pos.X.Scale * viewport.X + pos.X.Offset
		local centerY = pos.Y.Scale * viewport.Y + pos.Y.Offset
		local left = math.clamp(centerX - w * anchor.X, 0, math.max(0, viewport.X - w))
		local top = math.clamp(centerY - h * anchor.Y, 0, math.max(0, viewport.Y - h))
		MainFrame.Position = UDim2.new(0, left + w * anchor.X, 0, top + h * anchor.Y)
	end

	local function updateWindowLayout(w, h)
		targetW, targetH = w, h
		TopFrame.Size = UDim2.new(0, w, 0, TOP_BAR_HEIGHT)
		TopFrameHolder.Size = UDim2.new(0, w, 0, TOP_BAR_HEIGHT)
		local centeredLeft = math.max(42, (w - topGroupWidth) / 2)
		TopAvatar.Position = UDim2.new(0, centeredLeft, 0, TOP_BAR_HEIGHT / 2)
		Title.Position = UDim2.new(0, centeredLeft + 30, 0, 0)
		Title.Size = UDim2.new(0, topTitleWidth + 12, 0, TOP_BAR_HEIGHT)
		ServersHoldFrame.Size = UDim2.new(0, 71, 0, h)
		ServersHold.Size = UDim2.new(0, 71, 0, math.max(80, h - 89))
		Userpad.Position = UDim2.new(0, 4, 0, h - 48)
		SettingsFrame.Position = UDim2.new(0, 0, 0, TOP_BAR_HEIGHT)
		SettingsFrame.Size = UDim2.new(0, w, 0, h - TOP_BAR_HEIGHT)
		Settings.Size = UDim2.new(0, w, 0, h - TOP_BAR_HEIGHT)
		if LeftFrame then
			LeftFrame.Size = UDim2.new(0, 233, 0, math.max(120, h - TOP_BAR_HEIGHT))
		end
		if settingsopened and SettingsHolder then
			SettingsHolder.Size = UDim2.new(0, w, 0, math.max(60, h - TOP_BAR_HEIGHT))
		end
		for _, fn in ipairs(layoutUpdaters) do
			pcall(fn, w, h)
		end
	end

	setWindowTargetSize = function(w, h, animate)
		w = math.floor(w + 0.5)
		h = math.floor(h + 0.5)
		updateWindowLayout(w, h)
		tweenWindowSize(w, h, animate)
		clampMainFrameToViewport()
	end

	toggleWindowMinimized = function()
		if minimized then
			minimized = false
			tweenWindowSize(targetW, targetH, true)
		else
			minimized = true
			tweenWindowSize(targetW, TOP_BAR_HEIGHT, true)
		end
		clampMainFrameToViewport()
	end

	local function getMaximizedWindowSize()
		local viewport = getWindowViewport()
		local w = math.max(BASE_WIDTH, math.min(1100, math.floor(viewport.X * 0.86)))
		--// При развёрнутом окне карточки канала должны помещаться в две колонки.
		--// Минимальная ширина: 71 (rail) + 180 (sidebar) + 16 (отступы) +
		--// 401*2 (две карточки) + 10 (зазор) + 6 (скроллбар) = 1085.
		local TWO_COLUMN_MIN_WIDTH = 1085
		if viewport.X >= TWO_COLUMN_MIN_WIDTH then
			w = math.max(w, TWO_COLUMN_MIN_WIDTH)
		end
		w = math.min(w, math.max(BASE_WIDTH, math.floor(viewport.X)))
		local h = math.max(BASE_HEIGHT, math.min(700, math.floor(viewport.Y * 0.82)))
		return w, h
	end

	toggleWindowMaximized = function()
		maximized = not maximized
		minimized = false
		if maximized then
			local w, h = getMaximizedWindowSize()
			setWindowTargetSize(w, h, true)
		else
			setWindowTargetSize(BASE_WIDTH, BASE_HEIGHT, true)
		end
	end

	--// При смене разрешения/камеры окно не должно «уезжать» за экран и
	-- превращаться в узкую полоску (баг 8). Подписываемся на ViewportSize.
	local viewportConnection = nil
	local function refreshWindowForViewport()
		if maximized then
			local w, h = getMaximizedWindowSize()
			setWindowTargetSize(w, h, false)
		else
			clampMainFrameToViewport()
		end
	end

	local function bindViewportCamera()
		if viewportConnection then
			pcall(function() viewportConnection:Disconnect() end)
			viewportConnection = nil
		end
		local camera = workspace.CurrentCamera
		if camera then
			pcall(function()
				viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(refreshWindowForViewport)
			end)
		end
		refreshWindowForViewport()
	end
	pcall(function()
		workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindViewportCamera)
	end)
	bindViewportCamera()

	CloseSettingsBtn.Name = "CloseSettingsBtn"
	CloseSettingsBtn.Parent = SettingsHolder
	CloseSettingsBtn.AnchorPoint = Vector2.new(1, 0)
	CloseSettingsBtn.BackgroundColor3 = Color3.fromRGB(113, 117, 123)
	CloseSettingsBtn.Position = UDim2.new(1, -8, 0, 10)
	CloseSettingsBtn.Selectable = false
	CloseSettingsBtn.Size = UDim2.new(0, 30, 0, 30)
	CloseSettingsBtn.AutoButtonColor = false
	CloseSettingsBtn.Font = Enum.Font.SourceSans
	CloseSettingsBtn.Text = ""
	CloseSettingsBtn.TextColor3 = Color3.fromRGB(0, 0, 0)
	CloseSettingsBtn.TextSize = 14.000

	CloseSettingsBtnCorner.CornerRadius = UDim.new(1, 0)
	CloseSettingsBtnCorner.Name = "CloseSettingsBtnCorner"
	CloseSettingsBtnCorner.Parent = CloseSettingsBtn

	CloseSettingsBtnCircle.Name = "CloseSettingsBtnCircle"
	CloseSettingsBtnCircle.Parent = CloseSettingsBtn
	CloseSettingsBtnCircle.AnchorPoint = Vector2.new(0.5, 0.5)
	CloseSettingsBtnCircle.BackgroundColor3 = Color3.fromRGB(54, 57, 63)
	CloseSettingsBtnCircle.Position = UDim2.new(0.5, 0, 0.5, 0)
	CloseSettingsBtnCircle.Size = UDim2.new(0, 24, 0, 24)

	CloseSettingsBtnCircleCorner.CornerRadius = UDim.new(1, 0)
	CloseSettingsBtnCircleCorner.Name = "CloseSettingsBtnCircleCorner"
	CloseSettingsBtnCircleCorner.Parent = CloseSettingsBtnCircle

	CloseSettingsBtnIcon.Name = "CloseSettingsBtnIcon"
	CloseSettingsBtnIcon.Parent = CloseSettingsBtnCircle
	CloseSettingsBtnIcon.BackgroundTransparency = 1
	CloseSettingsBtnIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	CloseSettingsBtnIcon.Position = UDim2.new(0.5, 0, 0.5, 0)
	CloseSettingsBtnIcon.Size = UDim2.new(0, 14, 0, 14)

	for index, angle in ipairs({45, -45}) do
		local line = Instance.new("Frame")
		line.Name = "CloseSettingsBtnLine" .. index
		line.Parent = CloseSettingsBtnIcon
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.BackgroundColor3 = Color3.fromRGB(222, 222, 222)
		line.BorderSizePixel = 0
		line.Position = UDim2.new(0.5, 0, 0.5, 0)
		line.Rotation = angle
		line.Size = UDim2.new(0, 2, 0, 12)
		line.ZIndex = 5
		local lineCorner = Instance.new("UICorner")
		lineCorner.CornerRadius = UDim.new(1, 0)
		lineCorner.Parent = line
	end
	
	CloseSettingsBtn.MouseButton1Click:Connect(function()
		if closeSettings then closeSettings() end
	end)
	
	CloseSettingsBtn.MouseEnter:Connect(function()
		setThemedColor(CloseSettingsBtnCircle, "BackgroundColor3", Color3.fromRGB(72,76,82))
	end)

	CloseSettingsBtn.MouseLeave:Connect(function()
		setThemedColor(CloseSettingsBtnCircle, "BackgroundColor3", Color3.fromRGB(54, 57, 63))
	end)

	UserPanel.Name = "UserPanel"
	UserPanel.Parent = SettingsHolder
	UserPanel.BackgroundColor3 = Color3.fromRGB(47, 49, 54)
	UserPanel.Position = UDim2.new(0.365638763, 0, 0.130666673, 0)
	UserPanel.Size = UDim2.new(0, 362, 0, 164)

	UserSettingsPad.Name = "UserSettingsPad"
	UserSettingsPad.Parent = UserPanel
	UserSettingsPad.BackgroundColor3 = Color3.fromRGB(54, 57, 63)
	UserSettingsPad.Position = UDim2.new(0.0331491716, 0, 0.568140388, 0)
	UserSettingsPad.Size = UDim2.new(0, 337, 0, 56)

	UserSettingsPadCorner.Name = "UserSettingsPadCorner"
	UserSettingsPadCorner.Parent = UserSettingsPad

	UsernameText.Name = "UsernameText"
	UsernameText.Parent = UserSettingsPad
	UsernameText.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	UsernameText.BackgroundTransparency = 1.000
	UsernameText.Position = UDim2.new(0.0419999994, 0, 0.154714286, 0)
	UsernameText.Size = UDim2.new(0, 65, 0, 19)
	UsernameText.Font = Enum.Font.GothamBold
	UsernameText.Text = "USERNAME"
	UsernameText.TextColor3 = Color3.fromRGB(126, 130, 136)
	UsernameText.TextSize = 11.000
	UsernameText.TextXAlignment = Enum.TextXAlignment.Left

	UserSettingsPadUserTag.Name = "UserSettingsPadUserTag"
	UserSettingsPadUserTag.Parent = UserSettingsPad
	UserSettingsPadUserTag.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	UserSettingsPadUserTag.BackgroundTransparency = 1.000
	UserSettingsPadUserTag.Position = UDim2.new(0.0419999994, 0, 0.493999988, 0)
	UserSettingsPadUserTag.Size = UDim2.new(0, 65, 0, 19)

	UserSettingsPadUser.Name = "UserSettingsPadUser"
	UserSettingsPadUser.Parent = UserSettingsPadUserTag
	UserSettingsPadUser:SetAttribute("SpleIII_NoLang", true)
	UserSettingsPadUser.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	UserSettingsPadUser.BackgroundTransparency = 1.000
	UserSettingsPadUser.Font = Enum.Font.Gotham
	UserSettingsPadUser.TextColor3 = Color3.fromRGB(184, 186, 189)
	UserSettingsPadUser.TextSize = 13.000
	UserSettingsPadUser.TextXAlignment = Enum.TextXAlignment.Left
	UserSettingsPadUser.Text = "@" .. userid
	UserSettingsPadUser.Size = UDim2.new(0, UserSettingsPadUser.TextBounds.X + 2, 0, 19)

	UserSettingsPadUserTagLayout.Name = "UserSettingsPadUserTagLayout"
	UserSettingsPadUserTagLayout.Parent = UserSettingsPadUserTag
	UserSettingsPadUserTagLayout.FillDirection = Enum.FillDirection.Horizontal
	UserSettingsPadUserTagLayout.SortOrder = Enum.SortOrder.LayoutOrder

	UserSettingsPadTag.Name = "UserSettingsPadTag"
	UserSettingsPadTag.Parent = UserSettingsPadUserTag
	UserSettingsPadTag.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	UserSettingsPadTag.BackgroundTransparency = 1.000
	UserSettingsPadTag.Position = UDim2.new(0.0419999994, 0, 0.493999988, 0)
	UserSettingsPadTag.Size = UDim2.new(0, 65, 0, 19)
	UserSettingsPadTag.Font = Enum.Font.Gotham
	UserSettingsPadTag.Text = ""
	UserSettingsPadTag.TextColor3 = Color3.fromRGB(184, 186, 189)
	UserSettingsPadTag.TextSize = 13.000
	UserSettingsPadTag.TextXAlignment = Enum.TextXAlignment.Left

	EditBtn.Name = "EditBtn"
	EditBtn.Parent = UserSettingsPad
	EditBtn.BackgroundColor3 = Color3.fromRGB(116, 127, 141)
	EditBtn.Position = UDim2.new(0.797671914, 0, 0.232142866, 0)
	EditBtn.Size = UDim2.new(0, 55, 0, 30)
	EditBtn.Font = Enum.Font.Gotham
	EditBtn.Text = "Edit"
	EditBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	EditBtn.TextSize = 14.000
	EditBtn.AutoButtonColor = false
	EditBtn.Visible = false
	
	EditBtn.MouseEnter:Connect(function()
		TweenService:Create(
			EditBtn,
			TweenInfo.new(.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{BackgroundColor3 = themedTweenColor(EditBtn, "BackgroundColor3", Color3.fromRGB(104,114,127))}
		):Play()
	end)
	
	EditBtn.MouseLeave:Connect(function()
		TweenService:Create(
			EditBtn,
			TweenInfo.new(.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{BackgroundColor3 = themedTweenColor(EditBtn, "BackgroundColor3", Color3.fromRGB(116, 127, 141))}
		):Play()
	end)

	EditBtnCorner.CornerRadius = UDim.new(0, 8)
	EditBtnCorner.Name = "EditBtnCorner"
	EditBtnCorner.Parent = EditBtn

	UserPanelUserIcon.Name = "UserPanelUserIcon"
	UserPanelUserIcon.Parent = UserPanel
	UserPanelUserIcon.BackgroundColor3 = Color3.fromRGB(31, 33, 36)
	UserPanelUserIcon.BorderSizePixel = 0
	UserPanelUserIcon.Position = UDim2.new(0.0340000018, 0, 0.074000001, 0)
	UserPanelUserIcon.Size = UDim2.new(0, 71, 0, 71)
	UserPanelUserIcon.AutoButtonColor = false
	UserPanelUserIcon.Text = ""

	UserPanelUserImage.Name = "UserPanelUserImage"
	UserPanelUserImage.Parent = UserPanelUserIcon
	UserPanelUserImage.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	UserPanelUserImage.BackgroundTransparency = 1.000
	UserPanelUserImage.Size = UDim2.new(0, 71, 0, 71)
	UserPanelUserImage.Image = pfp

	UserPanelUserCircle.Name = "UserPanelUserCircle"
	UserPanelUserCircle.Parent = UserPanelUserImage
	UserPanelUserCircle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	UserPanelUserCircle.BackgroundTransparency = 1.000
	UserPanelUserCircle.Size = UDim2.new(0, 71, 0, 71)
	UserPanelUserCircle.Image = "rbxassetid://4031889928"
	UserPanelUserCircle.ImageColor3 = Color3.fromRGB(47, 49, 54)

	BlackFrame.Name = "BlackFrame"
	BlackFrame.Parent = UserPanelUserIcon
	BlackFrame.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	BlackFrame.BackgroundTransparency = 0.400
	BlackFrame.BorderSizePixel = 0
	BlackFrame.Size = UDim2.new(0, 71, 0, 71)
	BlackFrame.Visible = false

	BlackFrameCorner.CornerRadius = UDim.new(1, 8)
	BlackFrameCorner.Name = "BlackFrameCorner"
	BlackFrameCorner.Parent = BlackFrame

	ChangeAvatarText.Name = "ChangeAvatarText"
	ChangeAvatarText.Parent = BlackFrame
	ChangeAvatarText.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	ChangeAvatarText.BackgroundTransparency = 1.000
	ChangeAvatarText.Size = UDim2.new(0, 71, 0, 71)
	ChangeAvatarText.Font = Enum.Font.GothamBold
	ChangeAvatarText.Text = "CHAGNE    AVATAR"
	ChangeAvatarText.TextColor3 = Color3.fromRGB(255, 255, 255)
	ChangeAvatarText.TextSize = 11.000
	ChangeAvatarText.TextWrapped = true

	SearchIcoFrame.Name = "SearchIcoFrame"
	SearchIcoFrame.Parent = UserPanelUserIcon
	SearchIcoFrame.BackgroundColor3 = Color3.fromRGB(222, 222, 222)
	SearchIcoFrame.Position = UDim2.new(0.657999992, 0, 0, 0)
	SearchIcoFrame.Size = UDim2.new(0, 20, 0, 20)

	SearchIcoFrameCorner.CornerRadius = UDim.new(1, 8)
	SearchIcoFrameCorner.Name = "SearchIcoFrameCorner"
	SearchIcoFrameCorner.Parent = SearchIcoFrame

	SearchIco.Name = "SearchIco"
	SearchIco.Parent = SearchIcoFrame
	SearchIco.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	SearchIco.BackgroundTransparency = 1.000
	SearchIco.Position = UDim2.new(0.150000006, 0, 0.100000001, 0)
	SearchIco.Size = UDim2.new(0, 15, 0, 15)
	SearchIco.Image = "http://www.roblox.com/asset/?id=6034407084"
	SearchIco.ImageColor3 = Color3.fromRGB(114, 118, 125)
	
	UserPanelUserIcon.MouseEnter:Connect(function()
		BlackFrame.Visible = true
	end)
	
	UserPanelUserIcon.MouseLeave:Connect(function()
		BlackFrame.Visible = false
	end)
	
	UserPanelUserIcon.MouseButton1Click:Connect(function()
		local NotificationHolder = Instance.new("TextButton")
		NotificationHolder.Name = "NotificationHolder"
		NotificationHolder.Parent = SettingsHolder
		NotificationHolder.BackgroundColor3 = Color3.fromRGB(22,22,22)
		NotificationHolder.Position = UDim2.new(-0.00881057233, 0, -0.00266666664, 0)
		NotificationHolder.Size = UDim2.new(0, 687, 0, 375)
		NotificationHolder.AutoButtonColor = false
		NotificationHolder.Font = Enum.Font.SourceSans
		NotificationHolder.Text = ""
		NotificationHolder.TextColor3 = Color3.fromRGB(0, 0, 0)
		NotificationHolder.TextSize = 14.000
		NotificationHolder.BackgroundTransparency = 1
		NotificationHolder.Visible = true
		TweenService:Create(
			NotificationHolder,
			TweenInfo.new(.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{BackgroundTransparency = 0.2}
		):Play()



		local AvatarChange = Instance.new("Frame")
		local UserChangeCorner = Instance.new("UICorner")
		local UnderBar = Instance.new("Frame")
		local UnderBarCorner = Instance.new("UICorner")
		local UnderBarFrame = Instance.new("Frame")
		local Text1 = Instance.new("TextLabel")
		local Text2 = Instance.new("TextLabel")
		local TextBoxFrame = Instance.new("Frame")
		local TextBoxFrameCorner = Instance.new("UICorner")
		local TextBoxFrame1 = Instance.new("Frame")
		local TextBoxFrame1Corner = Instance.new("UICorner")
		local AvatarTextbox = Instance.new("TextBox")
		local ChangeBtn = Instance.new("TextButton")
		local ChangeCorner = Instance.new("UICorner")
		local CloseBtn2 = Instance.new("TextButton")
		local Close2Icon = Instance.new("ImageLabel")
		local CloseBtn1 = Instance.new("TextButton")
		local CloseBtn1Corner = Instance.new("UICorner")
		local ResetBtn = Instance.new("TextButton")
		local ResetCorner = Instance.new("UICorner")


		AvatarChange.Name = "AvatarChange"
		AvatarChange.Parent = NotificationHolder
		AvatarChange.AnchorPoint = Vector2.new(0.5, 0.5)
		AvatarChange.BackgroundColor3 = Color3.fromRGB(54, 57, 63)
		AvatarChange.ClipsDescendants = true
		AvatarChange.Position = UDim2.new(0.513071597, 0, 0.4746176, 0)
		AvatarChange.Size = UDim2.new(0, 0, 0, 0)
		AvatarChange.BackgroundTransparency = 1
		
		AvatarChange:TweenSize(UDim2.new(0, 346, 0, 198), Enum.EasingDirection.Out, Enum.EasingStyle.Quart, .2, true)
		TweenService:Create(
			AvatarChange,
			TweenInfo.new(.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{BackgroundTransparency = 0}
		):Play()


		UserChangeCorner.CornerRadius = UDim.new(0, 10)
		UserChangeCorner.Name = "UserChangeCorner"
		UserChangeCorner.Parent = AvatarChange

		UnderBar.Name = "UnderBar"
		UnderBar.Parent = AvatarChange
		UnderBar.BackgroundColor3 = Color3.fromRGB(47, 49, 54)
		UnderBar.Position = UDim2.new(-0.000297061284, 0, 0.945048928, 0)
		UnderBar.Size = UDim2.new(0, 346, 0, 13)

		UnderBarCorner.CornerRadius = UDim.new(0, 10)
		UnderBarCorner.Name = "UnderBarCorner"
		UnderBarCorner.Parent = UnderBar

		UnderBarFrame.Name = "UnderBarFrame"
		UnderBarFrame.Parent = UnderBar
		UnderBarFrame.BackgroundColor3 = Color3.fromRGB(47, 49, 54)
		UnderBarFrame.BorderSizePixel = 0
		UnderBarFrame.Position = UDim2.new(-0.000297061284, 0, -2.53846145, 0)
		UnderBarFrame.Size = UDim2.new(0, 346, 0, 39)

		Text1.Name = "Text1"
		Text1.Parent = AvatarChange
		Text1.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		Text1.BackgroundTransparency = 1.000
		Text1.Position = UDim2.new(-0.000594122568, 0, 0.0202020202, 0)
		Text1.Size = UDim2.new(0, 346, 0, 68)
		Text1.Font = Enum.Font.GothamSemibold
		Text1.Text = "Change your avatar"
		Text1.TextColor3 = Color3.fromRGB(255, 255, 255)
		Text1.TextSize = 20.000

		Text2.Name = "Text2"
		Text2.Parent = AvatarChange
		Text2.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		Text2.BackgroundTransparency = 1.000
		Text2.Position = UDim2.new(-0.000594122568, 0, 0.141587839, 0)
		Text2.Size = UDim2.new(0, 346, 0, 63)
		Text2.Font = Enum.Font.Gotham
		Text2.Text = "Enter your new profile in a Roblox decal link."
		Text2.TextColor3 = Color3.fromRGB(171, 172, 176)
		Text2.TextSize = 14.000

		TextBoxFrame.Name = "TextBoxFrame"
		TextBoxFrame.Parent = AvatarChange
		TextBoxFrame.AnchorPoint = Vector2.new(0.5, 0.5)
		TextBoxFrame.BackgroundColor3 = Color3.fromRGB(37, 40, 43)
		TextBoxFrame.Position = UDim2.new(0.49710983, 0, 0.560606062, 0)
		TextBoxFrame.Size = UDim2.new(0, 319, 0, 38)

		TextBoxFrameCorner.CornerRadius = UDim.new(0, 8)
		TextBoxFrameCorner.Name = "TextBoxFrameCorner"
		TextBoxFrameCorner.Parent = TextBoxFrame

		TextBoxFrame1.Name = "TextBoxFrame1"
		TextBoxFrame1.Parent = TextBoxFrame
		TextBoxFrame1.AnchorPoint = Vector2.new(0.5, 0.5)
		TextBoxFrame1.BackgroundColor3 = Color3.fromRGB(48, 51, 57)
		TextBoxFrame1.ClipsDescendants = true
		TextBoxFrame1.Position = UDim2.new(0.5, 0, 0.5, 0)
		TextBoxFrame1.Size = UDim2.new(0, 317, 0, 36)

		TextBoxFrame1Corner.CornerRadius = UDim.new(0, 8)
		TextBoxFrame1Corner.Name = "TextBoxFrame1Corner"
		TextBoxFrame1Corner.Parent = TextBoxFrame1

		AvatarTextbox.Name = "AvatarTextbox"
		AvatarTextbox.Parent = TextBoxFrame1
		AvatarTextbox.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		AvatarTextbox.BackgroundTransparency = 1.000
		AvatarTextbox.Position = UDim2.new(0.0378548913, 0, 0, 0)
		AvatarTextbox.Size = UDim2.new(0, 293, 0, 37)
		AvatarTextbox.Font = Enum.Font.Gotham
		AvatarTextbox.Text = ""
		AvatarTextbox.TextColor3 = Color3.fromRGB(193, 195, 197)
		AvatarTextbox.TextSize = 14.000
		AvatarTextbox.TextXAlignment = Enum.TextXAlignment.Left

		ChangeBtn.Name = "ChangeBtn"
		ChangeBtn.Parent = AvatarChange
		ChangeBtn.BackgroundColor3 = Color3.fromRGB(114, 137, 228)
		ChangeBtn.Position = UDim2.new(0.749670506, 0, 0.823232353, 0)
		ChangeBtn.Size = UDim2.new(0, 76, 0, 27)
		ChangeBtn.Font = Enum.Font.Gotham
		ChangeBtn.Text = "Change"
		ChangeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		ChangeBtn.TextSize = 13.000
		ChangeBtn.AutoButtonColor = false

		ChangeBtn.MouseEnter:Connect(function()
			TweenService:Create(
				ChangeBtn,
				TweenInfo.new(.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{BackgroundColor3 = themedTweenColor(ChangeBtn, "BackgroundColor3", Color3.fromRGB(103,123,196))}
			):Play()
		end)

		ChangeBtn.MouseLeave:Connect(function()
			TweenService:Create(
				ChangeBtn,
				TweenInfo.new(.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{BackgroundColor3 = themedTweenColor(ChangeBtn, "BackgroundColor3", Color3.fromRGB(114, 137, 228))}
			):Play()
		end)

		ChangeBtn.MouseButton1Click:Connect(function()
			pfp = tostring(AvatarTextbox.Text)
			UserImage.Image = pfp 
			UserPanelUserImage.Image = pfp
			SaveInfo()

			AvatarChange:TweenSize(UDim2.new(0, 0, 0, 0), Enum.EasingDirection.Out, Enum.EasingStyle.Quart, .2, true)
			TweenService:Create(
				AvatarChange,
				TweenInfo.new(.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{BackgroundTransparency = 1}
			):Play()
			TweenService:Create(
				NotificationHolder,
				TweenInfo.new(.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{BackgroundTransparency = 1}
			):Play()
			wait(.2)
			NotificationHolder:Destroy()
		end)

		

		ChangeCorner.CornerRadius = UDim.new(0, 8)
		ChangeCorner.Name = "ChangeCorner"
		ChangeCorner.Parent = ChangeBtn

		CloseBtn2.Name = "CloseBtn2"
		CloseBtn2.Parent = AvatarChange
		CloseBtn2.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		CloseBtn2.BackgroundTransparency = 1.000
		CloseBtn2.Position = UDim2.new(0.898000002, 0, 0, 0)
		CloseBtn2.Size = UDim2.new(0, 26, 0, 26)
		CloseBtn2.Font = Enum.Font.Gotham
		CloseBtn2.Text = ""
		CloseBtn2.TextColor3 = Color3.fromRGB(255, 255, 255)
		CloseBtn2.TextSize = 14.000

		Close2Icon.Name = "Close2Icon"
		Close2Icon.Parent = CloseBtn2
		Close2Icon.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		Close2Icon.BackgroundTransparency = 1.000
		Close2Icon.Position = UDim2.new(-0.0384615399, 0, 0.312910825, 0)
		Close2Icon.Size = UDim2.new(0, 25, 0, 25)
		Close2Icon.Image = "http://www.roblox.com/asset/?id=6035047409"
		Close2Icon.ImageColor3 = Color3.fromRGB(119, 122, 127)

		CloseBtn1.Name = "CloseBtn1"
		CloseBtn1.Parent = AvatarChange
		CloseBtn1.BackgroundColor3 = Color3.fromRGB(114, 137, 228)
		CloseBtn1.BackgroundTransparency = 1.000
		CloseBtn1.Position = UDim2.new(0.495000005, 0, 0.823000014, 0)
		CloseBtn1.Size = UDim2.new(0, 76, 0, 27)
		CloseBtn1.Font = Enum.Font.Gotham
		CloseBtn1.Text = "Close"
		CloseBtn1.TextColor3 = Color3.fromRGB(255, 255, 255)
		CloseBtn1.TextSize = 13.000

		CloseBtn1Corner.CornerRadius = UDim.new(0, 8)
		CloseBtn1Corner.Name = "CloseBtn1Corner"
		CloseBtn1Corner.Parent = CloseBtn1

		ResetBtn.Name = "ResetBtn"
		ResetBtn.Parent = AvatarChange
		ResetBtn.BackgroundColor3 = Color3.fromRGB(114, 137, 228)
		ResetBtn.BackgroundTransparency = 1.000
		ResetBtn.Position = UDim2.new(0.260895967, 0, 0.823000014, 0)
		ResetBtn.Size = UDim2.new(0, 76, 0, 27)
		ResetBtn.Font = Enum.Font.Gotham
		ResetBtn.Text = "Reset"
		ResetBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		ResetBtn.TextSize = 13.000
		
		ResetBtn.MouseButton1Click:Connect(function()
			pfp = "https://www.roblox.com/headshot-thumbnail/image?userId=".. game.Players.LocalPlayer.UserId .."&width=420&height=420&format=png"
			UserImage.Image = pfp 
			UserPanelUserImage.Image = pfp
			SaveInfo()

			AvatarChange:TweenSize(UDim2.new(0, 0, 0, 0), Enum.EasingDirection.Out, Enum.EasingStyle.Quart, .2, true)
			TweenService:Create(
				AvatarChange,
				TweenInfo.new(.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{BackgroundTransparency = 1}
			):Play()
			TweenService:Create(
				NotificationHolder,
				TweenInfo.new(.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{BackgroundTransparency = 1}
			):Play()
			wait(.2)
			NotificationHolder:Destroy()
		end)

		ResetCorner.CornerRadius = UDim.new(0, 8)
		ResetCorner.Name = "ResetCorner"
		ResetCorner.Parent = ResetBtn
		
		CloseBtn1.MouseButton1Click:Connect(function()
			AvatarChange:TweenSize(UDim2.new(0, 0, 0, 0), Enum.EasingDirection.Out, Enum.EasingStyle.Quart, .2, true)
			TweenService:Create(
				AvatarChange,
				TweenInfo.new(.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{BackgroundTransparency = 1}
			):Play()
			TweenService:Create(
				NotificationHolder,
				TweenInfo.new(.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{BackgroundTransparency = 1}
			):Play()
			wait(.2)
			NotificationHolder:Destroy()
		end)

		CloseBtn2.MouseButton1Click:Connect(function()
			AvatarChange:TweenSize(UDim2.new(0, 0, 0, 0), Enum.EasingDirection.Out, Enum.EasingStyle.Quart, .2, true)
			TweenService:Create(
				AvatarChange,
				TweenInfo.new(.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{BackgroundTransparency = 1}
			):Play()
			TweenService:Create(
				NotificationHolder,
				TweenInfo.new(.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{BackgroundTransparency = 1}
			):Play()
			wait(.2)
			NotificationHolder:Destroy()
		end)
		
		CloseBtn2.MouseEnter:Connect(function()
			TweenService:Create(
				Close2Icon,
				TweenInfo.new(.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ImageColor3 = themedTweenColor(Close2Icon, "ImageColor3", Color3.fromRGB(210,210,210))}
			):Play()
		end)

		CloseBtn2.MouseLeave:Connect(function()
			TweenService:Create(
				Close2Icon,
				TweenInfo.new(.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ImageColor3 = themedTweenColor(Close2Icon, "ImageColor3", Color3.fromRGB(119, 122, 127))}
			):Play()
		end)


		AvatarTextbox.Focused:Connect(function()
			TweenService:Create(
				TextBoxFrame,
				TweenInfo.new(.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{BackgroundColor3 = themedTweenColor(TextBoxFrame, "BackgroundColor3", Color3.fromRGB(114, 137, 228))}
			):Play()
		end)

		AvatarTextbox.FocusLost:Connect(function()
			TweenService:Create(
				TextBoxFrame,
				TweenInfo.new(.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{BackgroundColor3 = themedTweenColor(TextBoxFrame, "BackgroundColor3", Color3.fromRGB(37, 40, 43))}
			):Play()
		end)


	end)

	UserPanelUserTag.Name = "UserPanelUserTag"
	UserPanelUserTag.Parent = UserPanel
	UserPanelUserTag.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	UserPanelUserTag.BackgroundTransparency = 1.000
	UserPanelUserTag.Position = UDim2.new(0.271143615, 0, 0.231804818, 0)
	UserPanelUserTag.Size = UDim2.new(0, 113, 0, 19)

	UserPanelUser.Name = "UserPanelUser"
	UserPanelUser.Parent = UserPanelUserTag
	UserPanelUser:SetAttribute("SpleIII_NoLang", true)
	UserPanelUser.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	UserPanelUser.BackgroundTransparency = 1.000
	UserPanelUser.Font = Enum.Font.GothamSemibold
	UserPanelUser.TextColor3 = Color3.fromRGB(255, 255, 255)
	UserPanelUser.TextSize = 17.000
	UserPanelUser.TextXAlignment = Enum.TextXAlignment.Left
	UserPanelUser.Text = user
	UserPanelUser.Size = UDim2.new(0, UserPanelUser.TextBounds.X + 2, 0, 19)

	
	UserPanelUserTagLayout.Name = "UserPanelUserTagLayout"
	UserPanelUserTagLayout.Parent = UserPanelUserTag
	UserPanelUserTagLayout.FillDirection = Enum.FillDirection.Horizontal
	UserPanelUserTagLayout.SortOrder = Enum.SortOrder.LayoutOrder


	UserPanelCorner.Name = "UserPanelCorner"
	UserPanelCorner.Parent = UserPanel

	LeftFrame.Name = "LeftFrame"
	LeftFrame.Parent = SettingsHolder
	LeftFrame.BackgroundColor3 = Color3.fromRGB(47, 49, 54)
	LeftFrame.BorderSizePixel = 0
	LeftFrame.Position = UDim2.new(0, 0, 0, 0)
	LeftFrame.Size = UDim2.new(0, 233, 0, 364)

	--// Иконки бокового меню настроек и флаги для выбора языка.
	local ICON_INACTIVE = Color3.fromRGB(184, 186, 189)
	local ICON_ACTIVE = Color3.fromRGB(212, 212, 212)
	local ICON_HOLE = Color3.fromRGB(47, 49, 54)

	local function setSidebarIconActive(parts, active)
		if not parts then return end
		for _, part in ipairs(parts) do
			if part and part.Parent then
				if part:IsA("TextLabel") then
					if active then
						setThemedColor(part, "TextColor3", Color3.fromRGB(255, 255, 255))
					else
						setThemedColor(part, "TextColor3", Color3.fromRGB(184, 186, 189))
					end
				else
					if active then
						setThemedColor(part, "BackgroundColor3", Color3.fromRGB(212, 212, 212))
					else
						setThemedColor(part, "BackgroundColor3", Color3.fromRGB(184, 186, 189))
					end
				end
			end
		end
	end

	local function makeIconBox(parent)
		local box = Instance.new("Frame")
		box.Name = "SidebarIcon"
		box.Parent = parent
		box.BackgroundTransparency = 1
		box.AnchorPoint = Vector2.new(0, 0.5)
		box.Position = UDim2.new(0, 10, 0.5, 0)
		box.Size = UDim2.new(0, 18, 0, 18)
		box.ZIndex = 2
		return box
	end

	local function makeIconPart(parent, name, position, size, color, corner)
		local part = Instance.new("Frame")
		part.Name = name
		part.Parent = parent
		part.BackgroundColor3 = color
		part.BorderSizePixel = 0
		part.Position = position
		part.Size = size
		part.ZIndex = 3
		if corner then
			local c = Instance.new("UICorner")
			c.CornerRadius = corner
			c.Parent = part
		end
		return part
	end

	local function createAccountIcon(parent)
		local box = makeIconBox(parent)
		local parts = {}
		parts[#parts + 1] = makeIconPart(box, "Head", UDim2.new(0, 6, 0, 1), UDim2.new(0, 7, 0, 7), ICON_ACTIVE, UDim.new(1, 0))
		parts[#parts + 1] = makeIconPart(box, "Body", UDim2.new(0, 2, 0, 9), UDim2.new(0, 15, 0, 8), ICON_ACTIVE, UDim.new(0, 4))
		return parts
	end

	local function createPaletteIcon(parent)
		local box = makeIconBox(parent)
		local base = makeIconPart(box, "PaletteBase", UDim2.new(0, 1, 0, 1), UDim2.new(0, 16, 0, 15), ICON_ACTIVE, UDim.new(1, 0))
		local holes = {
			{ UDim2.new(0, 4, 0, 4), UDim2.new(0, 3, 0, 3) },
			{ UDim2.new(0, 9, 0, 3), UDim2.new(0, 3, 0, 3) },
			{ UDim2.new(0, 12, 0, 7), UDim2.new(0, 2, 0, 2) },
			{ UDim2.new(0, 5, 0, 9), UDim2.new(0, 3, 0, 3) },
		}
		for i, h in ipairs(holes) do
			local hole = Instance.new("Frame")
			hole.Name = "Hole" .. i
			hole.Parent = box
			hole.BackgroundColor3 = ICON_HOLE
			hole.BorderSizePixel = 0
			hole.Position = h[1]
			hole.Size = h[2]
			hole.ZIndex = 4
			local hc = Instance.new("UICorner")
			hc.CornerRadius = UDim.new(1, 0)
			hc.Parent = hole
		end
		local cutout = Instance.new("Frame")
		cutout.Name = "Cutout"
		cutout.Parent = box
		cutout.BackgroundColor3 = ICON_HOLE
		cutout.BorderSizePixel = 0
		cutout.Position = UDim2.new(0, 11, 0, 11)
		cutout.Size = UDim2.new(0, 4, 0, 4)
		cutout.ZIndex = 4
		local cc = Instance.new("UICorner")
		cc.CornerRadius = UDim.new(1, 0)
		cc.Parent = cutout
		return { base }
	end

	local function createLanguageIcon(parent)
		local box = makeIconBox(parent)
		local parts = {}
		local wen = Instance.new("TextLabel")
		wen.Name = "Wen"
		wen.Parent = box
		wen.BackgroundTransparency = 1
		wen.Position = UDim2.new(0, -1, 0, -2)
		wen.Size = UDim2.new(0, 12, 0, 12)
		wen.Font = Enum.Font.GothamBold
		wen.Text = "文"
		wen.TextSize = 10
		wen.TextColor3 = ICON_INACTIVE
		wen.TextXAlignment = Enum.TextXAlignment.Center
		wen.TextYAlignment = Enum.TextYAlignment.Center
		wen.ZIndex = 3
		parts[#parts + 1] = wen
		local a = Instance.new("TextLabel")
		a.Name = "A"
		a.Parent = box
		a.BackgroundTransparency = 1
		a.Position = UDim2.new(0, 6, 0, 5)
		a.Size = UDim2.new(0, 12, 0, 12)
		a.Font = Enum.Font.GothamBold
		a.Text = "A"
		a.TextSize = 9
		a.TextColor3 = ICON_INACTIVE
		a.TextXAlignment = Enum.TextXAlignment.Center
		a.TextYAlignment = Enum.TextYAlignment.Center
		a.ZIndex = 4
		parts[#parts + 1] = a
		return parts
	end

	local function buildLanguageFlag(parent, name, position)
		local holder = Instance.new("Frame")
		holder.Name = name
		holder.Parent = parent
		holder.BackgroundTransparency = 1
		holder.BorderSizePixel = 0
		holder.Position = position
		holder.Size = UDim2.new(0, 18, 0, 12)
		holder.ZIndex = 3
		holder:SetAttribute("SpleIII_NoTheme", true)
		holder:SetAttribute("SpleIII_NoLang", true)

		local us = Instance.new("Frame")
		us.Name = "US"
		us.Parent = holder
		us.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		us.BorderSizePixel = 0
		us.Size = UDim2.new(1, 0, 1, 0)
		us.ClipsDescendants = true
		local usCorner = Instance.new("UICorner")
		usCorner.CornerRadius = UDim.new(0, 2)
		usCorner.Parent = us
		for i = 0, 12 do
			if i % 2 == 0 then
				local stripe = Instance.new("Frame")
				stripe.Name = "Stripe" .. i
				stripe.Parent = us
				stripe.BackgroundColor3 = Color3.fromRGB(178, 34, 52)
				stripe.BorderSizePixel = 0
				stripe.Position = UDim2.new(0, 0, i / 13, 0)
				stripe.Size = UDim2.new(1, 0, 1 / 13, 0)
			end
		end
		local canton = Instance.new("Frame")
		canton.Name = "Canton"
		canton.Parent = us
		canton.BackgroundColor3 = Color3.fromRGB(60, 59, 110)
		canton.BorderSizePixel = 0
		canton.Position = UDim2.new(0, 0, 0, 0)
		canton.Size = UDim2.new(0, 8, 0, 6)
		for _, pos in ipairs({ {0.22, 0.18}, {0.55, 0.18}, {0.38, 0.46}, {0.22, 0.74}, {0.55, 0.74} }) do
			local star = Instance.new("Frame")
			star.Name = "Star"
			star.Parent = canton
			star.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			star.BorderSizePixel = 0
			star.AnchorPoint = Vector2.new(0.5, 0.5)
			star.Position = UDim2.new(pos[1], 0, pos[2], 0)
			star.Size = UDim2.new(0, 1.4, 0, 1.4)
			local sc = Instance.new("UICorner")
			sc.CornerRadius = UDim.new(1, 0)
			sc.Parent = star
		end

		local ru = Instance.new("Frame")
		ru.Name = "RU"
		ru.Parent = holder
		ru.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		ru.BorderSizePixel = 0
		ru.Size = UDim2.new(1, 0, 1, 0)
		ru.ClipsDescendants = true
		local ruCorner = Instance.new("UICorner")
		ruCorner.CornerRadius = UDim.new(0, 2)
		ruCorner.Parent = ru
		local blue = Instance.new("Frame")
		blue.Name = "Blue"
		blue.Parent = ru
		blue.BackgroundColor3 = Color3.fromRGB(59, 98, 181)
		blue.BorderSizePixel = 0
		blue.Position = UDim2.new(0, 0, 1 / 3, 0)
		blue.Size = UDim2.new(1, 0, 1 / 3, 0)
		local red = Instance.new("Frame")
		red.Name = "Red"
		red.Parent = ru
		red.BackgroundColor3 = Color3.fromRGB(209, 49, 54)
		red.BorderSizePixel = 0
		red.Position = UDim2.new(0, 0, 2 / 3, 0)
		red.Size = UDim2.new(1, 0, 1 / 3, 0)

		local uk = Instance.new("Frame")
		uk.Name = "UK"
		uk.Parent = holder
		uk.BackgroundColor3 = Color3.fromRGB(59, 98, 181)
		uk.BorderSizePixel = 0
		uk.Size = UDim2.new(1, 0, 1, 0)
		uk.ClipsDescendants = true
		local ukCorner = Instance.new("UICorner")
		ukCorner.CornerRadius = UDim.new(0, 2)
		ukCorner.Parent = uk
		local ukYellow = Instance.new("Frame")
		ukYellow.Name = "Yellow"
		ukYellow.Parent = uk
		ukYellow.BackgroundColor3 = Color3.fromRGB(255, 215, 0)
		ukYellow.BorderSizePixel = 0
		ukYellow.Position = UDim2.new(0, 0, 0.5, 0)
		ukYellow.Size = UDim2.new(1, 0, 0.5, 0)

		local pl = Instance.new("Frame")
		pl.Name = "PL"
		pl.Parent = holder
		pl.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		pl.BorderSizePixel = 0
		pl.Size = UDim2.new(1, 0, 1, 0)
		pl.ClipsDescendants = true
		local plCorner = Instance.new("UICorner")
		plCorner.CornerRadius = UDim.new(0, 2)
		plCorner.Parent = pl
		local plRed = Instance.new("Frame")
		plRed.Name = "Red"
		plRed.Parent = pl
		plRed.BackgroundColor3 = Color3.fromRGB(220, 20, 60)
		plRed.BorderSizePixel = 0
		plRed.Position = UDim2.new(0, 0, 0.5, 0)
		plRed.Size = UDim2.new(1, 0, 0.5, 0)

		local fr = Instance.new("Frame")
		fr.Name = "FR"
		fr.Parent = holder
		fr.BackgroundColor3 = Color3.fromRGB(0, 85, 164)
		fr.BorderSizePixel = 0
		fr.Size = UDim2.new(1, 0, 1, 0)
		fr.ClipsDescendants = true
		local frCorner = Instance.new("UICorner")
		frCorner.CornerRadius = UDim.new(0, 2)
		frCorner.Parent = fr
		local frWhite = Instance.new("Frame")
		frWhite.Name = "White"
		frWhite.Parent = fr
		frWhite.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		frWhite.BorderSizePixel = 0
		frWhite.Position = UDim2.new(1 / 3, 0, 0, 0)
		frWhite.Size = UDim2.new(1 / 3, 0, 1, 0)
		local frRed = Instance.new("Frame")
		frRed.Name = "Red"
		frRed.Parent = fr
		frRed.BackgroundColor3 = Color3.fromRGB(239, 65, 53)
		frRed.BorderSizePixel = 0
		frRed.Position = UDim2.new(2 / 3, 0, 0, 0)
		frRed.Size = UDim2.new(1 / 3, 0, 1, 0)

		local de = Instance.new("Frame")
		de.Name = "DE"
		de.Parent = holder
		de.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
		de.BorderSizePixel = 0
		de.Size = UDim2.new(1, 0, 1, 0)
		de.ClipsDescendants = true
		local deCorner = Instance.new("UICorner")
		deCorner.CornerRadius = UDim.new(0, 2)
		deCorner.Parent = de
		local deRed = Instance.new("Frame")
		deRed.Name = "Red"
		deRed.Parent = de
		deRed.BackgroundColor3 = Color3.fromRGB(221, 0, 0)
		deRed.BorderSizePixel = 0
		deRed.Position = UDim2.new(0, 0, 1 / 3, 0)
		deRed.Size = UDim2.new(1, 0, 1 / 3, 0)
		local deGold = Instance.new("Frame")
		deGold.Name = "Gold"
		deGold.Parent = de
		deGold.BackgroundColor3 = Color3.fromRGB(255, 206, 0)
		deGold.BorderSizePixel = 0
		deGold.Position = UDim2.new(0, 0, 2 / 3, 0)
		deGold.Size = UDim2.new(1, 0, 1 / 3, 0)

		local it = Instance.new("Frame")
		it.Name = "IT"
		it.Parent = holder
		it.BackgroundColor3 = Color3.fromRGB(0, 146, 70)
		it.BorderSizePixel = 0
		it.Size = UDim2.new(1, 0, 1, 0)
		it.ClipsDescendants = true
		local itCorner = Instance.new("UICorner")
		itCorner.CornerRadius = UDim.new(0, 2)
		itCorner.Parent = it
		local itWhite = Instance.new("Frame")
		itWhite.Name = "White"
		itWhite.Parent = it
		itWhite.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		itWhite.BorderSizePixel = 0
		itWhite.Position = UDim2.new(1 / 3, 0, 0, 0)
		itWhite.Size = UDim2.new(1 / 3, 0, 1, 0)
		local itRed = Instance.new("Frame")
		itRed.Name = "Red"
		itRed.Parent = it
		itRed.BackgroundColor3 = Color3.fromRGB(206, 43, 55)
		itRed.BorderSizePixel = 0
		itRed.Position = UDim2.new(2 / 3, 0, 0, 0)
		itRed.Size = UDim2.new(1 / 3, 0, 1, 0)

		local tr = Instance.new("Frame")
		tr.Name = "TR"
		tr.Parent = holder
		tr.BackgroundColor3 = Color3.fromRGB(227, 10, 23)
		tr.BorderSizePixel = 0
		tr.Size = UDim2.new(1, 0, 1, 0)
		tr.ClipsDescendants = true
		local trCorner = Instance.new("UICorner")
		trCorner.CornerRadius = UDim.new(0, 2)
		trCorner.Parent = tr
		local trMoon = Instance.new("Frame")
		trMoon.Name = "Moon"
		trMoon.Parent = tr
		trMoon.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		trMoon.BorderSizePixel = 0
		trMoon.Position = UDim2.new(0, 3, 0.5, -3)
		trMoon.Size = UDim2.new(0, 6, 0, 6)
		local trMoonCorner = Instance.new("UICorner")
		trMoonCorner.CornerRadius = UDim.new(1, 0)
		trMoonCorner.Parent = trMoon
		local trCut = Instance.new("Frame")
		trCut.Name = "Cut"
		trCut.Parent = trMoon
		trCut.BackgroundColor3 = Color3.fromRGB(227, 10, 23)
		trCut.BorderSizePixel = 0
		trCut.Position = UDim2.new(0, 1.5, 0, 0.7)
		trCut.Size = UDim2.new(0, 4.6, 0, 4.6)
		local trCutCorner = Instance.new("UICorner")
		trCutCorner.CornerRadius = UDim.new(1, 0)
		trCutCorner.Parent = trCut
		local trStar = Instance.new("Frame")
		trStar.Name = "Star"
		trStar.Parent = tr
		trStar.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		trStar.BorderSizePixel = 0
		trStar.Position = UDim2.new(0, 9, 0.5, -0.9)
		trStar.Size = UDim2.new(0, 1.8, 0, 1.8)
		local trStarCorner = Instance.new("UICorner")
		trStarCorner.CornerRadius = UDim.new(1, 0)
		trStarCorner.Parent = trStar

		local es = Instance.new("Frame")
		es.Name = "ES"
		es.Parent = holder
		es.BackgroundColor3 = Color3.fromRGB(170, 21, 27)
		es.BorderSizePixel = 0
		es.Size = UDim2.new(1, 0, 1, 0)
		es.ClipsDescendants = true
		local esCorner = Instance.new("UICorner")
		esCorner.CornerRadius = UDim.new(0, 2)
		esCorner.Parent = es
		local esYellow = Instance.new("Frame")
		esYellow.Name = "Yellow"
		esYellow.Parent = es
		esYellow.BackgroundColor3 = Color3.fromRGB(241, 191, 0)
		esYellow.BorderSizePixel = 0
		esYellow.Position = UDim2.new(0, 0, 0.25, 0)
		esYellow.Size = UDim2.new(1, 0, 0.5, 0)

		us.Visible = false
		ru.Visible = false
		uk.Visible = false
		pl.Visible = false
		fr.Visible = false
		de.Visible = false
		it.Visible = false
		tr.Visible = false
		es.Visible = false
		return { holder = holder, US = us, RU = ru, UK = uk, PL = pl, FR = fr, DE = de, IT = it, TR = tr, ES = es }
	end

	MyAccountBtn.Name = "MyAccountBtn"
	MyAccountBtn.Parent = LeftFrame
	MyAccountBtn.BackgroundColor3 = Color3.fromRGB(57, 60, 67)
	MyAccountBtn.BorderSizePixel = 0
	MyAccountBtn.Position = UDim2.new(0, 63, 0, 37)
	MyAccountBtn.Size = UDim2.new(0, 160, 0, 30)
	MyAccountBtn.AutoButtonColor = false
	MyAccountBtn.Font = Enum.Font.SourceSans
	MyAccountBtn.Text = ""
	MyAccountBtn.TextColor3 = Color3.fromRGB(0, 0, 0)
	MyAccountBtn.TextSize = 14.000

	MyAccountBtnCorner.CornerRadius = UDim.new(0, 8)
	MyAccountBtnCorner.Name = "MyAccountBtnCorner"
	MyAccountBtnCorner.Parent = MyAccountBtn

	MyAccountBtnTitle.Name = "MyAccountBtnTitle"
	MyAccountBtnTitle.Parent = MyAccountBtn
	MyAccountBtnTitle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	MyAccountBtnTitle.BackgroundTransparency = 1.000
	MyAccountBtnTitle.BorderSizePixel = 0
	MyAccountBtnTitle.Position = UDim2.new(0, 34, 0, -4.5)
	MyAccountBtnTitle.Size = UDim2.new(1, -40, 0, 39)
	MyAccountBtnTitle.Font = Enum.Font.GothamSemibold
	MyAccountBtnTitle.Text = "My Account"
	MyAccountBtnTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	MyAccountBtnTitle.TextSize = 14.000
	MyAccountBtnTitle.TextXAlignment = Enum.TextXAlignment.Left

	local accountIconParts = createAccountIcon(MyAccountBtn)
	setSidebarIconActive(accountIconParts, true)

	SettingsTitle.Name = "SettingsTitle"
	SettingsTitle.Parent = LeftFrame
	SettingsTitle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	SettingsTitle.BackgroundTransparency = 1.000
	SettingsTitle.Position = UDim2.new(0, 72, 0, 16)
	SettingsTitle.Size = UDim2.new(0, 65, 0, 19)
	SettingsTitle.Font = Enum.Font.GothamBlack
	SettingsTitle.Text = "SETTINGS"
	SettingsTitle.TextColor3 = Color3.fromRGB(142, 146, 152)
	SettingsTitle.TextSize = 11.000
	SettingsTitle.TextXAlignment = Enum.TextXAlignment.Left

	DiscordInfo.Name = "DiscordInfo"
	DiscordInfo.Parent = LeftFrame
	DiscordInfo.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	DiscordInfo.BackgroundTransparency = 1.000
	DiscordInfo.AnchorPoint = Vector2.new(0, 1)
	DiscordInfo.Position = UDim2.new(0, 72, 1, -21)
	DiscordInfo.Size = UDim2.new(0, 133, 0, 44)
	DiscordInfo.Font = Enum.Font.Gotham
	DiscordInfo.Text = "Stable 1.0.0 (00001)  Host 0.0.0.1                Roblox Lua Engine    "
	DiscordInfo.TextColor3 = Color3.fromRGB(101, 108, 116)
	DiscordInfo.TextSize = 13.000
	DiscordInfo.TextWrapped = true
	DiscordInfo.TextXAlignment = Enum.TextXAlignment.Left
	DiscordInfo.TextYAlignment = Enum.TextYAlignment.Top

	CurrentSettingOpen.Name = "CurrentSettingOpen"
	CurrentSettingOpen.Parent = LeftFrame
	CurrentSettingOpen.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	CurrentSettingOpen.BackgroundTransparency = 1.000
	CurrentSettingOpen.Position = UDim2.new(0, 249, 0, 16)
	CurrentSettingOpen.Size = UDim2.new(0, 220, 0, 19)
	CurrentSettingOpen.Font = Enum.Font.GothamBlack
	CurrentSettingOpen.Text = "MY ACCOUNT"
	CurrentSettingOpen.TextColor3 = Color3.fromRGB(255, 255, 255)
	CurrentSettingOpen.TextSize = 14.000
	CurrentSettingOpen.TextXAlignment = Enum.TextXAlignment.Left

	--// Вкладка «Внешний вид» в настройках: выбор темы с сохранением между запусками.
	AppearanceBtn.Name = "AppearanceBtn"
	AppearanceBtn.Parent = LeftFrame
	AppearanceBtn.BackgroundColor3 = Color3.fromRGB(47, 49, 54)
	AppearanceBtn.BorderSizePixel = 0
	AppearanceBtn.Position = UDim2.new(0, 63, 0, 76)
	AppearanceBtn.Size = UDim2.new(0, 160, 0, 30)
	AppearanceBtn.AutoButtonColor = false
	AppearanceBtn.Font = Enum.Font.SourceSans
	AppearanceBtn.Text = ""
	AppearanceBtn.TextColor3 = Color3.fromRGB(0, 0, 0)
	AppearanceBtn.TextSize = 14.000

	AppearanceBtnCorner.CornerRadius = UDim.new(0, 8)
	AppearanceBtnCorner.Name = "AppearanceBtnCorner"
	AppearanceBtnCorner.Parent = AppearanceBtn

	AppearanceBtnTitle.Name = "AppearanceBtnTitle"
	AppearanceBtnTitle.Parent = AppearanceBtn
	AppearanceBtnTitle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	AppearanceBtnTitle.BackgroundTransparency = 1.000
	AppearanceBtnTitle.BorderSizePixel = 0
	AppearanceBtnTitle.Position = UDim2.new(0, 34, 0, -4.5)
	AppearanceBtnTitle.Size = UDim2.new(1, -40, 0, 39)
	AppearanceBtnTitle.Font = Enum.Font.GothamSemibold
	AppearanceBtnTitle.Text = "Appearance"
	AppearanceBtnTitle.TextColor3 = Color3.fromRGB(150, 153, 158)
	AppearanceBtnTitle.TextSize = 14.000
	AppearanceBtnTitle.TextXAlignment = Enum.TextXAlignment.Left

	local appearanceIconParts = createPaletteIcon(AppearanceBtn)
	setSidebarIconActive(appearanceIconParts, false)

	local LanguageBtn = Instance.new("TextButton")
	local LanguageBtnCorner = Instance.new("UICorner")
	local LanguageBtnTitle = Instance.new("TextLabel")

	LanguageBtn.Name = "LanguageBtn"
	LanguageBtn.Parent = LeftFrame
	LanguageBtn.BackgroundColor3 = Color3.fromRGB(47, 49, 54)
	LanguageBtn.BorderSizePixel = 0
	LanguageBtn.Position = UDim2.new(0, 63, 0, 115)
	LanguageBtn.Size = UDim2.new(0, 160, 0, 30)
	LanguageBtn.AutoButtonColor = false
	LanguageBtn.Font = Enum.Font.SourceSans
	LanguageBtn.Text = ""
	LanguageBtn.TextColor3 = Color3.fromRGB(0, 0, 0)
	LanguageBtn.TextSize = 14.000

	LanguageBtnCorner.CornerRadius = UDim.new(0, 8)
	LanguageBtnCorner.Name = "LanguageBtnCorner"
	LanguageBtnCorner.Parent = LanguageBtn

	LanguageBtnTitle.Name = "LanguageBtnTitle"
	LanguageBtnTitle.Parent = LanguageBtn
	LanguageBtnTitle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	LanguageBtnTitle.BackgroundTransparency = 1.000
	LanguageBtnTitle.BorderSizePixel = 0
	LanguageBtnTitle.Position = UDim2.new(0, 34, 0, -4.5)
	LanguageBtnTitle.Size = UDim2.new(1, -40, 0, 39)
	LanguageBtnTitle.Font = Enum.Font.GothamSemibold
	LanguageBtnTitle.Text = "Language"
	LanguageBtnTitle.TextColor3 = Color3.fromRGB(150, 153, 158)
	LanguageBtnTitle.TextSize = 14.000
	LanguageBtnTitle.TextXAlignment = Enum.TextXAlignment.Left

	local languageIconParts = createLanguageIcon(LanguageBtn)
	setSidebarIconActive(languageIconParts, false)

	local function createKeyboardIcon(parent)
		local box = makeIconBox(parent)
		local parts = {}
		local body = makeIconPart(
			box,
			"KeyboardBody",
			UDim2.new(0, 0, 0, 3),
			UDim2.new(0, 18, 0, 12),
			ICON_ACTIVE,
			UDim.new(0, 3)
		)
		parts[#parts + 1] = body
		for row = 0, 1 do
			for col = 0, 4 do
				local key = Instance.new("Frame")
				key.Name = "Key" .. row .. "_" .. col
				key.Parent = body
				key.BackgroundColor3 = ICON_HOLE
				key.BorderSizePixel = 0
				key.Position = UDim2.new(0, 3 + col * 3, 0, 2 + row * 3)
				key.Size = UDim2.new(0, 2, 0, 2)
				key.ZIndex = 4
			end
		end
		local space = Instance.new("Frame")
		space.Name = "Space"
		space.Parent = body
		space.BackgroundColor3 = ICON_HOLE
		space.BorderSizePixel = 0
		space.Position = UDim2.new(0, 5, 0, 8)
		space.Size = UDim2.new(0, 8, 0, 2)
		space.ZIndex = 4
		return parts
	end

	local HotkeysBtn = Instance.new("TextButton")
	local HotkeysBtnCorner = Instance.new("UICorner")
	local HotkeysBtnTitle = Instance.new("TextLabel")

	HotkeysBtn.Name = "HotkeysBtn"
	HotkeysBtn.Parent = LeftFrame
	HotkeysBtn.BackgroundColor3 = Color3.fromRGB(47, 49, 54)
	HotkeysBtn.BorderSizePixel = 0
	HotkeysBtn.Position = UDim2.new(0, 63, 0, 154)
	HotkeysBtn.Size = UDim2.new(0, 160, 0, 30)
	HotkeysBtn.AutoButtonColor = false
	HotkeysBtn.Font = Enum.Font.SourceSans
	HotkeysBtn.Text = ""
	HotkeysBtn.TextColor3 = Color3.fromRGB(0, 0, 0)
	HotkeysBtn.TextSize = 14.000

	HotkeysBtnCorner.CornerRadius = UDim.new(0, 8)
	HotkeysBtnCorner.Name = "HotkeysBtnCorner"
	HotkeysBtnCorner.Parent = HotkeysBtn

	HotkeysBtnTitle.Name = "HotkeysBtnTitle"
	HotkeysBtnTitle.Parent = HotkeysBtn
	HotkeysBtnTitle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	HotkeysBtnTitle.BackgroundTransparency = 1.000
	HotkeysBtnTitle.BorderSizePixel = 0
	HotkeysBtnTitle.Position = UDim2.new(0, 34, 0, -4.5)
	HotkeysBtnTitle.Size = UDim2.new(1, -40, 0, 39)
	HotkeysBtnTitle.Font = Enum.Font.GothamSemibold
	HotkeysBtnTitle.Text = "Hotkeys"
	HotkeysBtnTitle.TextColor3 = Color3.fromRGB(150, 153, 158)
	HotkeysBtnTitle.TextSize = 14.000
	HotkeysBtnTitle.TextXAlignment = Enum.TextXAlignment.Left

	local hotkeysIconParts = createKeyboardIcon(HotkeysBtn)
	setSidebarIconActive(hotkeysIconParts, false)

	AppearancePanel.Name = "AppearancePanel"
	AppearancePanel.Parent = SettingsHolder
	AppearancePanel.BackgroundColor3 = Color3.fromRGB(47, 49, 54)
	AppearancePanel.BorderSizePixel = 0
	AppearancePanel.Position = UDim2.new(0.365638763, 0, 0.130666673, 0)
	AppearancePanel.Size = UDim2.new(0, 362, 0, 315)
	AppearancePanel.Visible = false

	local AppearancePanelCorner = Instance.new("UICorner")
	AppearancePanelCorner.CornerRadius = UDim.new(0, 10)
	AppearancePanelCorner.Parent = AppearancePanel

	local AppearancePadding = Instance.new("UIPadding")
	AppearancePadding.PaddingTop = UDim.new(0, 10)
	AppearancePadding.PaddingBottom = UDim.new(0, 10)
	AppearancePadding.PaddingLeft = UDim.new(0, 10)
	AppearancePadding.PaddingRight = UDim.new(0, 10)
	AppearancePadding.Parent = AppearancePanel

	local AppearanceLayout = Instance.new("UIListLayout")
	AppearanceLayout.SortOrder = Enum.SortOrder.LayoutOrder
	AppearanceLayout.Padding = UDim.new(0, 5)
	AppearanceLayout.Parent = AppearancePanel

	local AppearanceTitle = Instance.new("TextLabel")
	AppearanceTitle.Name = "AppearanceTitle"
	AppearanceTitle.Parent = AppearancePanel
	AppearanceTitle.BackgroundTransparency = 1
	AppearanceTitle.Size = UDim2.new(0, 342, 0, 24)
	AppearanceTitle.Font = Enum.Font.GothamSemibold
	AppearanceTitle.Text = "Appearance"
	AppearanceTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	AppearanceTitle.TextSize = 17
	AppearanceTitle.TextXAlignment = Enum.TextXAlignment.Left

	local AppearanceDesc = Instance.new("TextLabel")
	AppearanceDesc.Name = "AppearanceDesc"
	AppearanceDesc.Parent = AppearancePanel
	AppearanceDesc.BackgroundTransparency = 1
	AppearanceDesc.Size = UDim2.new(0, 342, 0, 30)
	AppearanceDesc.Font = Enum.Font.Gotham
	AppearanceDesc.Text = "Interface theme. Your choice is saved automatically."
	AppearanceDesc.TextColor3 = Color3.fromRGB(127, 131, 137)
	AppearanceDesc.TextSize = 13
	AppearanceDesc.TextWrapped = true
	AppearanceDesc.TextXAlignment = Enum.TextXAlignment.Left

	local themeButtons = {}
	local function updateThemeButtons()
		for _, theme in ipairs(THEME_DEFS) do
			local info = themeButtons[theme.id]
			if info then
				local selected = ThemeState.id == theme.id
				if selected then
					setThemedColor(info.button, "BackgroundColor3", Color3.fromRGB(114, 137, 228))
				elseif info.hovered then
					setThemedColor(info.button, "BackgroundColor3", Color3.fromRGB(57, 60, 67))
				else
					setThemedColor(info.button, "BackgroundColor3", Color3.fromRGB(54, 57, 63))
				end
				if selected then setThemedColor(info.label, "TextColor3", Color3.fromRGB(255, 255, 255)) else setThemedColor(info.label, "TextColor3", Color3.fromRGB(212, 212, 212)) end
				info.check.Visible = selected
			end
		end
	end
	windowThemeRefresh = updateThemeButtons

	for index, theme in ipairs(THEME_DEFS) do
		local btn = Instance.new("TextButton")
		btn.Name = "Theme_" .. theme.id
		btn.Parent = AppearancePanel
		btn.LayoutOrder = index + 1
		btn.BackgroundColor3 = Color3.fromRGB(54, 57, 63)
		btn.BorderSizePixel = 0
		btn.Size = UDim2.new(0, 342, 0, 31)
		btn.AutoButtonColor = false
		btn.Text = ""
		btn.TextColor3 = Color3.fromRGB(0, 0, 0)
		btn.TextSize = 14

		local btnCorner = Instance.new("UICorner")
		btnCorner.CornerRadius = UDim.new(0, 8)
		btnCorner.Parent = btn

		local swatch = Instance.new("Frame")
		swatch.Name = "ThemeSwatch"
		swatch:SetAttribute("SpleIII_NoTheme", true)
		swatch.BackgroundColor3 = theme.preview.bg
		swatch.BorderSizePixel = 0
		swatch.Position = UDim2.new(0, 8, 0, 7)
		swatch.Size = UDim2.new(0, 44, 0, 17)
		swatch.ClipsDescendants = true
		swatch.Parent = btn

		local swatchCorner = Instance.new("UICorner")
		swatchCorner.CornerRadius = UDim.new(0, 6)
		swatchCorner.Parent = swatch

		local swatchPanel = Instance.new("Frame")
		swatchPanel.Name = "SwatchPanel"
		swatchPanel.Parent = swatch
		swatchPanel.BackgroundColor3 = theme.preview.panel
		swatchPanel.BorderSizePixel = 0
		swatchPanel.Position = UDim2.new(0, 14, 0, 0)
		swatchPanel.Size = UDim2.new(0, 15, 1, 0)

		local swatchAccent = Instance.new("Frame")
		swatchAccent.Name = "SwatchAccent"
		swatchAccent.Parent = swatch
		swatchAccent.BackgroundColor3 = theme.preview.accent
		swatchAccent.BorderSizePixel = 0
		swatchAccent.Position = UDim2.new(0, 29, 0, 0)
		swatchAccent.Size = UDim2.new(0, 15, 1, 0)

		local label = Instance.new("TextLabel")
		label.Name = "ThemeName"
		label.Parent = btn
		label.BackgroundTransparency = 1
		label.Position = UDim2.new(0, 62, 0, 0)
		label.Size = UDim2.new(0, 230, 1, 0)
		label.Font = Enum.Font.GothamSemibold
		label.Text = theme.name
		label.TextColor3 = Color3.fromRGB(212, 212, 212)
		label.TextSize = 14
		label.TextXAlignment = Enum.TextXAlignment.Left

		local check = Instance.new("TextLabel")
		check.Name = "ThemeCheck"
		check.Parent = btn
		check.BackgroundTransparency = 1
		check.Position = UDim2.new(0, 300, 0, 0)
		check.Size = UDim2.new(0, 34, 1, 0)
		check.Font = Enum.Font.GothamSemibold
		check.Text = "✓"
		check.TextColor3 = Color3.fromRGB(255, 255, 255)
		check.TextSize = 14
		check.TextXAlignment = Enum.TextXAlignment.Right
		check.Visible = false

		local info = {
			button = btn,
			label = label,
			check = check,
			hovered = false,
		}
		themeButtons[theme.id] = info

		btn.MouseEnter:Connect(function()
			info.hovered = true
			updateThemeButtons()
		end)
		btn.MouseLeave:Connect(function()
			info.hovered = false
			updateThemeButtons()
		end)
		btn.MouseButton1Click:Connect(function()
			DiscordLib:SetTheme(theme.id)
		end)
	end

	--// Вкладка «Язык»: выбор из списка, справа название переводится на текущий язык.
	local LANGUAGE_PANEL_TEXTS = {
		en = {
			title = "Choose a language",
			desc = "Choose the language you want Discord to display in.",
		},
		ru = {
			title = "Выберите язык",
			desc = "Выберите язык, на котором будет отображаться Discord.",
		},
		uk = {
			title = "Оберіть мову",
			desc = "Оберіть мову, якою відображатиметься Discord.",
		},
		pl = {
			title = "Wybierz język",
			desc = "Wybierz język, w którym ma być wyświetlany Discord.",
		},
		fr = {
			title = "Choisir une langue",
			desc = "Choisissez la langue dans laquelle Discord doit s'afficher.",
		},
		de = {
			title = "Sprache auswählen",
			desc = "Wähle die Sprache, in der Discord angezeigt werden soll.",
		},
		it = {
			title = "Scegli una lingua",
			desc = "Scegli la lingua in cui visualizzare Discord.",
		},
		tr = {
			title = "Bir dil seçin",
			desc = "Discord'un görüntüleneceği dili seçin.",
		},
		es = {
			title = "Elige un idioma",
			desc = "Elige el idioma en el que se mostrará Discord.",
		},
	}

	local LanguagePanel = Instance.new("Frame")
	local LanguagePanelCorner = Instance.new("UICorner")
	local LanguageTitle = Instance.new("TextLabel")
	local LanguageDesc = Instance.new("TextLabel")
	local LanguageSelect = Instance.new("TextButton")
	local LanguageSelectCorner = Instance.new("UICorner")
	local LanguageSelectInner = Instance.new("Frame")
	local LanguageSelectInnerCorner = Instance.new("UICorner")
	local LanguageSelectNative = Instance.new("TextLabel")
	local LanguageSelectTranslated = Instance.new("TextLabel")
	local LanguageSelectArrow = Instance.new("ImageLabel")
	local LanguageOptions = Instance.new("ScrollingFrame")
	local LanguageOptionsLayout = Instance.new("UIListLayout")

	LanguagePanel.Name = "LanguagePanel"
	LanguagePanel:SetAttribute("SpleIII_NoLang", true)
	LanguagePanel.Parent = SettingsHolder
	LanguagePanel.BackgroundColor3 = Color3.fromRGB(47, 49, 54)
	LanguagePanel.BorderSizePixel = 0
	LanguagePanel.Position = UDim2.new(0.365638763, 0, 0.130666673, 0)
	LanguagePanel.Size = UDim2.new(0, 362, 0, 315)
	LanguagePanel.Visible = false

	LanguagePanelCorner.CornerRadius = UDim.new(0, 10)
	LanguagePanelCorner.Parent = LanguagePanel

	LanguageTitle.Name = "LanguageTitle"
	LanguageTitle.Parent = LanguagePanel
	LanguageTitle.BackgroundTransparency = 1
	LanguageTitle.Position = UDim2.new(0, 10, 0, 8)
	LanguageTitle.Size = UDim2.new(0, 342, 0, 24)
	LanguageTitle.Font = Enum.Font.GothamSemibold
	LanguageTitle.Text = "Choose a language"
	LanguageTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	LanguageTitle.TextSize = 17
	LanguageTitle.TextXAlignment = Enum.TextXAlignment.Left

	LanguageDesc.Name = "LanguageDesc"
	LanguageDesc.Parent = LanguagePanel
	LanguageDesc.BackgroundTransparency = 1
	LanguageDesc.Position = UDim2.new(0, 10, 0, 34)
	LanguageDesc.Size = UDim2.new(0, 342, 0, 20)
	LanguageDesc.Font = Enum.Font.Gotham
	LanguageDesc.Text = "Choose the language you want Discord to display in."
	LanguageDesc.TextColor3 = Color3.fromRGB(127, 131, 137)
	LanguageDesc.TextSize = 13
	LanguageDesc.TextWrapped = true
	LanguageDesc.TextXAlignment = Enum.TextXAlignment.Left

	LanguageSelect.Name = "LanguageSelect"
	LanguageSelect.Parent = LanguagePanel
	LanguageSelect.BackgroundColor3 = Color3.fromRGB(37, 40, 43)
	LanguageSelect.BorderSizePixel = 0
	LanguageSelect.Position = UDim2.new(0, 10, 0, 62)
	LanguageSelect.Size = UDim2.new(0, 342, 0, 40)
	LanguageSelect.AutoButtonColor = false
	LanguageSelect.Text = ""

	LanguageSelectCorner.CornerRadius = UDim.new(0, 8)
	LanguageSelectCorner.Parent = LanguageSelect

	LanguageSelectInner.Name = "LanguageSelectInner"
	LanguageSelectInner.Parent = LanguageSelect
	LanguageSelectInner.Active = false
	LanguageSelectInner.BackgroundColor3 = Color3.fromRGB(31, 33, 36)
	LanguageSelectInner.BorderSizePixel = 0
	LanguageSelectInner.Position = UDim2.new(0, 1, 0, 1)
	LanguageSelectInner.Size = UDim2.new(1, -2, 1, -2)

	LanguageSelectInnerCorner.CornerRadius = UDim.new(0, 7)
	LanguageSelectInnerCorner.Parent = LanguageSelectInner

	local languageSelectFlag = buildLanguageFlag(LanguageSelect, "LanguageFlag", UDim2.new(0, 12, 0, 14))

	LanguageSelectNative.Name = "LanguageSelectNative"
	LanguageSelectNative.Parent = LanguageSelect
	LanguageSelectNative.BackgroundTransparency = 1
	LanguageSelectNative.Position = UDim2.new(0, 38, 0, 0)
	LanguageSelectNative.Size = UDim2.new(0, 170, 1, 0)
	LanguageSelectNative.Font = Enum.Font.Gotham
	LanguageSelectNative.Text = "English, US"
	LanguageSelectNative.TextColor3 = Color3.fromRGB(255, 255, 255)
	LanguageSelectNative.TextSize = 14
	LanguageSelectNative.TextXAlignment = Enum.TextXAlignment.Left
	LanguageSelectNative.ZIndex = 4

	LanguageSelectTranslated.Name = "LanguageSelectTranslated"
	LanguageSelectTranslated.Parent = LanguageSelect
	LanguageSelectTranslated.BackgroundTransparency = 1
	LanguageSelectTranslated.Position = UDim2.new(1, -158, 0, 0)
	LanguageSelectTranslated.Size = UDim2.new(0, 122, 1, 0)
	LanguageSelectTranslated.Font = Enum.Font.Gotham
	LanguageSelectTranslated.Text = "English, US"
	LanguageSelectTranslated.TextColor3 = Color3.fromRGB(212, 212, 212)
	LanguageSelectTranslated.TextSize = 13
	LanguageSelectTranslated.TextXAlignment = Enum.TextXAlignment.Right
	LanguageSelectTranslated.ZIndex = 4

	LanguageSelectArrow.Name = "LanguageSelectArrow"
	LanguageSelectArrow.Parent = LanguageSelect
	LanguageSelectArrow.AnchorPoint = Vector2.new(0.5, 0.5)
	LanguageSelectArrow.BackgroundTransparency = 1
	LanguageSelectArrow.Position = UDim2.new(1, -24, 0.5, 0)
	LanguageSelectArrow.Size = UDim2.new(0, 16, 0, 16)
	LanguageSelectArrow.Image = "http://www.roblox.com/asset/?id=6034818372"
	LanguageSelectArrow.ImageColor3 = Color3.fromRGB(184, 186, 189)
	LanguageSelectArrow.ZIndex = 4

	LanguageOptions.Name = "LanguageOptions"
	LanguageOptions.Parent = LanguagePanel
	LanguageOptions.BackgroundColor3 = Color3.fromRGB(30, 31, 34)
	LanguageOptions.BackgroundTransparency = 0
	LanguageOptions.BorderSizePixel = 0
	LanguageOptions.Position = UDim2.new(0, 10, 0, 108)
	LanguageOptions.Size = UDim2.new(0, 342, 0, 158)
	LanguageOptions.Visible = false
	LanguageOptions.Active = true
	LanguageOptions.ZIndex = 25
	LanguageOptions.ClipsDescendants = true
	LanguageOptions.CanvasSize = UDim2.new(0, 0, 0, 0)
	LanguageOptions.AutomaticCanvasSize = Enum.AutomaticSize.Y
	LanguageOptions.ScrollBarThickness = 4
	LanguageOptions.ScrollBarImageColor3 = Color3.fromRGB(88, 92, 99)
	LanguageOptions.ScrollBarImageTransparency = 0.3

	local LanguageOptionsCorner = Instance.new("UICorner")
	LanguageOptionsCorner.CornerRadius = UDim.new(0, 8)
	LanguageOptionsCorner.Parent = LanguageOptions

	local LanguageOptionsStroke = Instance.new("UIStroke")
	LanguageOptionsStroke.Color = Color3.fromRGB(64, 68, 73)
	LanguageOptionsStroke.Transparency = 0.25
	LanguageOptionsStroke.Thickness = 1
	LanguageOptionsStroke.Parent = LanguageOptions

	local LanguageOptionsPadding = Instance.new("UIPadding")
	LanguageOptionsPadding.Parent = LanguageOptions
	LanguageOptionsPadding.PaddingTop = UDim.new(0, 4)
	LanguageOptionsPadding.PaddingBottom = UDim.new(0, 4)
	LanguageOptionsPadding.PaddingLeft = UDim.new(0, 4)
	LanguageOptionsPadding.PaddingRight = UDim.new(0, 4)

	LanguageOptionsLayout.Parent = LanguageOptions
	LanguageOptionsLayout.FillDirection = Enum.FillDirection.Vertical
	LanguageOptionsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	LanguageOptionsLayout.Padding = UDim.new(0, 2)

	local languageRows = {}
	local updateLanguagePanel

	for index, lang in ipairs(LANGUAGES) do
		local row = Instance.new("TextButton")
		row.Name = "Language_" .. lang.id
		row.Parent = LanguageOptions
		row.LayoutOrder = index
		row.BackgroundColor3 = Color3.fromRGB(57, 60, 67)
		row.BackgroundTransparency = 1
		row.BorderSizePixel = 0
		row.Size = UDim2.new(1, 0, 0, 36)
		row.AutoButtonColor = false
		row.Text = ""
		row.ZIndex = 26

		local rowCorner = Instance.new("UICorner")
		rowCorner.CornerRadius = UDim.new(0, 8)
		rowCorner.Parent = row

		local flag = buildLanguageFlag(row, "Flag", UDim2.new(0, 10, 0, 12))
		flag.holder.ZIndex = 27
		local rowFlags = { US = "en", RU = "ru", UK = "uk", PL = "pl", FR = "fr", DE = "de", IT = "it", TR = "tr", ES = "es" }
		for key, id in pairs(rowFlags) do
			flag[key].Visible = lang.id == id
		end

		local native = Instance.new("TextLabel")
		native.Name = "NativeName"
		native.Parent = row
		native.BackgroundTransparency = 1
		native.Position = UDim2.new(0, 36, 0, 0)
		native.Size = UDim2.new(0, 180, 0, 36)
		native.Font = Enum.Font.Gotham
		native.Text = lang.native
		native.TextColor3 = Color3.fromRGB(212, 212, 212)
		native.TextSize = 14
		native.TextXAlignment = Enum.TextXAlignment.Left
		native.ZIndex = 27

		local translated = Instance.new("TextLabel")
		translated.Name = "TranslatedName"
		translated.Parent = row
		translated.BackgroundTransparency = 1
		translated.Position = UDim2.new(1, -152, 0, 0)
		translated.Size = UDim2.new(0, 140, 0, 36)
		translated.Font = Enum.Font.Gotham
		translated.Text = lang.native
		translated.TextColor3 = Color3.fromRGB(127, 131, 137)
		translated.TextSize = 13
		translated.TextXAlignment = Enum.TextXAlignment.Right
		translated.ZIndex = 27

		local info = {
			lang = lang,
			row = row,
			native = native,
			translated = translated,
			hovered = false,
		}
		languageRows[#languageRows + 1] = info

		row.MouseEnter:Connect(function()
			info.hovered = true
			if updateLanguagePanel then updateLanguagePanel() end
		end)
		row.MouseLeave:Connect(function()
			info.hovered = false
			if updateLanguagePanel then updateLanguagePanel() end
		end)
		row.MouseButton1Click:Connect(function()
			pcall(function()
				DiscordLib:SetLanguage(lang.id)
			end)
			LanguageOptions.Visible = false
		end)
	end

	updateLanguagePanel = function()
		local texts = LANGUAGE_PANEL_TEXTS[LanguageState.id] or LANGUAGE_PANEL_TEXTS.en
		LanguageTitle.Text = texts.title
		LanguageDesc.Text = texts.desc

		local selected = getLanguage(LanguageState.id) or LANGUAGES[1]
		LanguageSelectNative.Text = selected.native
		LanguageSelectTranslated.Text = selected.names[LanguageState.id] or selected.native
		local selectFlags = { US = "en", RU = "ru", UK = "uk", PL = "pl", FR = "fr", DE = "de", IT = "it", TR = "tr", ES = "es" }
		for key, id in pairs(selectFlags) do
			languageSelectFlag[key].Visible = selected.id == id
		end

		for _, info in ipairs(languageRows) do
			local isSelected = info.lang.id == LanguageState.id
			info.translated.Text = info.lang.names[LanguageState.id] or info.lang.native
			if isSelected or info.hovered then
				info.row.BackgroundTransparency = 0
				if isSelected then
					setThemedColor(info.row, "BackgroundColor3", Color3.fromRGB(57, 60, 67))
				else
					setThemedColor(info.row, "BackgroundColor3", Color3.fromRGB(54, 57, 63))
				end
				setThemedColor(info.native, "TextColor3", Color3.fromRGB(255, 255, 255))
			else
				info.row.BackgroundTransparency = 1
				setThemedColor(info.native, "TextColor3", Color3.fromRGB(212, 212, 212))
			end
		end
	end

	LanguageSelect.MouseButton1Click:Connect(function()
		LanguageOptions.Visible = not LanguageOptions.Visible
		if LanguageOptions.Visible and updateLanguagePanel then
			updateLanguagePanel()
		end
	end)

	languageUiRefresh = updateLanguagePanel
	updateLanguagePanel()

	--// Вкладка «Горячие клавиши»: бинд скрытия UI (перенесён из сервера «Настройки»).
	local HotkeysPanel = Instance.new("Frame")
	local HotkeysPanelCorner = Instance.new("UICorner")
	local HotkeysTitle = Instance.new("TextLabel")
	local HotkeysDesc = Instance.new("TextLabel")
	local HideUiBindBtn = Instance.new("TextButton")
	local HideUiBindBtnCorner = Instance.new("UICorner")
	local HideUiBindTitle = Instance.new("TextLabel")
	local HideUiBindKey = Instance.new("TextLabel")

	HotkeysPanel.Name = "HotkeysPanel"
	HotkeysPanel.Parent = SettingsHolder
	HotkeysPanel.BackgroundColor3 = Color3.fromRGB(47, 49, 54)
	HotkeysPanel.BorderSizePixel = 0
	HotkeysPanel.Position = UDim2.new(0.365638763, 0, 0.130666673, 0)
	HotkeysPanel.Size = UDim2.new(0, 362, 0, 315)
	HotkeysPanel.Visible = false

	HotkeysPanelCorner.CornerRadius = UDim.new(0, 10)
	HotkeysPanelCorner.Parent = HotkeysPanel

	HotkeysTitle.Name = "HotkeysTitle"
	HotkeysTitle.Parent = HotkeysPanel
	HotkeysTitle.BackgroundTransparency = 1
	HotkeysTitle.Position = UDim2.new(0, 10, 0, 8)
	HotkeysTitle.Size = UDim2.new(0, 342, 0, 24)
	HotkeysTitle.Font = Enum.Font.GothamSemibold
	HotkeysTitle.Text = "Hotkeys"
	HotkeysTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	HotkeysTitle.TextSize = 17
	HotkeysTitle.TextXAlignment = Enum.TextXAlignment.Left

	HotkeysDesc.Name = "HotkeysDesc"
	HotkeysDesc.Parent = HotkeysPanel
	HotkeysDesc.BackgroundTransparency = 1
	HotkeysDesc.Position = UDim2.new(0, 10, 0, 34)
	HotkeysDesc.Size = UDim2.new(0, 342, 0, 40)
	HotkeysDesc.Font = Enum.Font.Gotham
	HotkeysDesc.Text = "Click the key below and press a new key to change the hide UI shortcut."
	HotkeysDesc.TextColor3 = Color3.fromRGB(127, 131, 137)
	HotkeysDesc.TextSize = 13
	HotkeysDesc.TextWrapped = true
	HotkeysDesc.TextXAlignment = Enum.TextXAlignment.Left

	HideUiBindBtn.Name = "HideUiBindBtn"
	HideUiBindBtn.Parent = HotkeysPanel
	HideUiBindBtn.BackgroundColor3 = Color3.fromRGB(54, 57, 63)
	HideUiBindBtn.BorderSizePixel = 0
	HideUiBindBtn.Position = UDim2.new(0, 10, 0, 86)
	HideUiBindBtn.Size = UDim2.new(0, 342, 0, 42)
	HideUiBindBtn.AutoButtonColor = false
	HideUiBindBtn.Text = ""

	HideUiBindBtnCorner.CornerRadius = UDim.new(0, 8)
	HideUiBindBtnCorner.Parent = HideUiBindBtn

	HideUiBindTitle.Name = "HideUiBindTitle"
	HideUiBindTitle.Parent = HideUiBindBtn
	HideUiBindTitle.BackgroundTransparency = 1
	HideUiBindTitle.Position = UDim2.new(0, 12, 0, 0)
	HideUiBindTitle.Size = UDim2.new(1, -124, 0, 42)
	HideUiBindTitle.Font = Enum.Font.Gotham
	HideUiBindTitle.Text = "Hide UI shortcut"
	HideUiBindTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	HideUiBindTitle.TextSize = 14
	HideUiBindTitle.TextXAlignment = Enum.TextXAlignment.Left

	HideUiBindKey.Name = "HideUiBindKey"
	HideUiBindKey.Parent = HideUiBindBtn
	HideUiBindKey:SetAttribute("SpleIII_NoLang", true)
	HideUiBindKey.BackgroundTransparency = 1
	HideUiBindKey.Position = UDim2.new(1, -108, 0, 0)
	HideUiBindKey.Size = UDim2.new(0, 96, 0, 42)
	HideUiBindKey.Font = Enum.Font.GothamSemibold
	HideUiBindKey.Text = "RightShift"
	HideUiBindKey.TextColor3 = Color3.fromRGB(212, 212, 212)
	HideUiBindKey.TextSize = 13
	HideUiBindKey.TextXAlignment = Enum.TextXAlignment.Right

	local HIDE_UI_DEFAULT_KEY = "RightShift"
	local hideUiKeyName = HIDE_UI_DEFAULT_KEY
	pcall(function()
		local saved = DiscordLib:GetSetting("hideUiKey", HIDE_UI_DEFAULT_KEY)
		if type(saved) == "string" and saved ~= "" then
			local okCode, code = pcall(function() return Enum.KeyCode[saved] end)
			if okCode and code then
				hideUiKeyName = saved
			end
		end
	end)

	local hideKeyCapturing = false
	local function updateHideUiBindText()
		HideUiBindKey.Text = hideKeyCapturing and "..." or formatBindName(hideUiKeyName)
	end
	updateHideUiBindText()

	HideUiBindBtn.MouseButton1Click:Connect(function()
		hideKeyCapturing = true
		updateHideUiBindText()
		local okWait, inputwait = pcall(function()
			return UserInputService.InputBegan:Wait()
		end)
		local newKey = okWait and getInputBindName(inputwait) or nil
		hideKeyCapturing = false
		if newKey and newKey ~= "Escape" then
			hideUiKeyName = newKey
			pcall(function()
				DiscordLib:SetSetting("hideUiKey", hideUiKeyName)
			end)
		end
		updateHideUiBindText()
	end)

	HideUiBindBtn.MouseEnter:Connect(function()
		setThemedColor(HideUiBindBtn, "BackgroundColor3", Color3.fromRGB(64, 66, 73))
	end)
	HideUiBindBtn.MouseLeave:Connect(function()
		setThemedColor(HideUiBindBtn, "BackgroundColor3", Color3.fromRGB(54, 57, 63))
	end)

	DiscordLib.HasBuiltinHideUiBind = true
	function DiscordLib:GetHideUiKeybind()
		return hideUiKeyName
	end
	function DiscordLib:SetHideUiKeybind(keyName)
		if type(keyName) ~= "string" then return false end
		local okCode, code = pcall(function() return Enum.KeyCode[keyName] end)
		if not okCode or not code then return false end
		hideUiKeyName = keyName
		updateHideUiBindText()
		pcall(function()
			DiscordLib:SetSetting("hideUiKey", hideUiKeyName)
		end)
		return true
	end

	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if hideKeyCapturing then return end
		if getInputBindName(input) ~= hideUiKeyName then return end
		local isKeyboard = input.UserInputType == Enum.UserInputType.Keyboard
		if not isKeyboard then
			if gameProcessed then return end
		elseif gameProcessed then
			local okFocused, focused = pcall(function()
				return UserInputService:GetFocusedTextBox() ~= nil
			end)
			if not okFocused or focused then return end
		end
		Discord.Enabled = not Discord.Enabled
	end)

	local activeSettingsSection = "account"
	local sidebarHovered = {}
	local sidebarItems = {
		{ section = "account", button = MyAccountBtn, title = MyAccountBtnTitle, iconParts = accountIconParts },
		{ section = "appearance", button = AppearanceBtn, title = AppearanceBtnTitle, iconParts = appearanceIconParts },
		{ section = "language", button = LanguageBtn, title = LanguageBtnTitle, iconParts = languageIconParts },
		{ section = "hotkeys", button = HotkeysBtn, title = HotkeysBtnTitle, iconParts = hotkeysIconParts },
	}
	local function applySidebarStyles()
		for _, item in ipairs(sidebarItems) do
			local active = activeSettingsSection == item.section
			local hovered = sidebarHovered[item.button]
			if active then
				setThemedColor(item.button, "BackgroundColor3", Color3.fromRGB(57, 60, 67))
				setThemedColor(item.title, "TextColor3", Color3.fromRGB(255, 255, 255))
				setSidebarIconActive(item.iconParts, true)
			elseif hovered then
				setThemedColor(item.button, "BackgroundColor3", Color3.fromRGB(54, 57, 63))
				setThemedColor(item.title, "TextColor3", Color3.fromRGB(184, 186, 189))
				setSidebarIconActive(item.iconParts, false)
			else
				setThemedColor(item.button, "BackgroundColor3", Color3.fromRGB(47, 49, 54))
				setThemedColor(item.title, "TextColor3", Color3.fromRGB(150, 153, 158))
				setSidebarIconActive(item.iconParts, false)
			end
		end
	end
	local function applySettingsSection()
		local showAccount = activeSettingsSection == "account"
		local showAppearance = activeSettingsSection == "appearance"
		local showLanguage = activeSettingsSection == "language"
		local showHotkeys = activeSettingsSection == "hotkeys"
		UserPanel.Visible = showAccount
		AppearancePanel.Visible = showAppearance
		LanguagePanel.Visible = showLanguage
		HotkeysPanel.Visible = showHotkeys
		if not showLanguage then
			LanguageOptions.Visible = false
		end
		if showAppearance then
			AppearancePanel.BackgroundTransparency = 0
		elseif showLanguage then
			LanguagePanel.BackgroundTransparency = 0
		elseif showHotkeys then
			HotkeysPanel.BackgroundTransparency = 0
		else
			UserPanel.BackgroundTransparency = 0
		end
		CurrentSettingOpen.Text = showHotkeys and "HOTKEYS"
			or (showAppearance and "APPEARANCE"
			or (showLanguage and "LANGUAGE" or "MY ACCOUNT"))
		applySidebarStyles()
	end

	for _, item in ipairs(sidebarItems) do
		item.button.MouseEnter:Connect(function()
			sidebarHovered[item.button] = true
			applySidebarStyles()
		end)
		item.button.MouseLeave:Connect(function()
			sidebarHovered[item.button] = nil
			applySidebarStyles()
		end)
	end

	MyAccountBtn.MouseButton1Click:Connect(function()
		activeSettingsSection = "account"
		applySettingsSection()
	end)
	AppearanceBtn.MouseButton1Click:Connect(function()
		activeSettingsSection = "appearance"
		applySettingsSection()
	end)
	LanguageBtn.MouseButton1Click:Connect(function()
		activeSettingsSection = "language"
		applySettingsSection()
	end)
	HotkeysBtn.MouseButton1Click:Connect(function()
		activeSettingsSection = "hotkeys"
		applySettingsSection()
	end)
	updateThemeButtons()
	applySettingsSection()

	local settingsPanels = { UserPanel, AppearancePanel, LanguagePanel, HotkeysPanel }
	registerLayoutUpdater(function(w, h)
		local availH = math.max(120, h - TOP_BAR_HEIGHT)
		local panelW = math.min(460, math.max(362, w - 249 - 64))
		local panelH = math.min(460, math.max(315, availH - 90))
		for _, panel in ipairs(settingsPanels) do
			panel.Position = UDim2.new(0, 249, 0, 48)
			if panel == UserPanel then
				panel.Size = UDim2.new(0, panelW, 0, 164)
			else
				panel.Size = UDim2.new(0, panelW, 0, panelH)
			end
		end
		local innerW = panelW - 20
		UserPanelUserIcon.Position = UDim2.new(0, 12, 0, 12)
		UserPanelUserTag.Position = UDim2.new(0, 98, 0, 38)
		UserSettingsPad.Position = UDim2.new(0, 12, 0, 93)
		UserSettingsPad.Size = UDim2.new(0, panelW - 25, 0, 56)
		EditBtn.Position = UDim2.new(1, -68, 0, 13)
		AppearanceTitle.Size = UDim2.new(0, innerW, 0, 24)
		AppearanceDesc.Size = UDim2.new(0, innerW, 0, 30)
		for _, info in pairs(themeButtons) do
			info.button.Size = UDim2.new(0, innerW, 0, 31)
			info.label.Size = UDim2.new(1, -112, 1, 0)
			info.check.Position = UDim2.new(1, -42, 0, 0)
			info.check.Size = UDim2.new(0, 34, 1, 0)
		end
		LanguageTitle.Size = UDim2.new(0, innerW, 0, 24)
		LanguageDesc.Size = UDim2.new(0, innerW, 0, 20)
		LanguageSelect.Size = UDim2.new(0, innerW, 0, 40)
		LanguageOptions.Size = UDim2.new(0, innerW, 0, 158)
		HotkeysTitle.Size = UDim2.new(0, innerW, 0, 24)
		HotkeysDesc.Size = UDim2.new(0, innerW, 0, 40)
		HideUiBindBtn.Size = UDim2.new(0, innerW, 0, 42)
		CloseSettingsBtn.Position = UDim2.new(1, -8, 0, 10)
	end)

	closeSettings = function()
		if not settingsopened then return end
		settingsopened = false
		LanguageOptions.Visible = false
		TopFrameHolder.Visible = true
		ServersHoldFrame.Visible = true
		SettingsHolder:TweenSize(
			UDim2.new(0, 0, 0, 0),
			Enum.EasingDirection.Out,
			Enum.EasingStyle.Quart,
			.3,
			true
		)
		TweenService:Create(
			Settings,
			TweenInfo.new(.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{BackgroundTransparency = 1}
		):Play()
		for i, v in next, SettingsHolder:GetChildren() do
			if v:IsA("GuiObject") then
				TweenService:Create(
					v,
					TweenInfo.new(.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{BackgroundTransparency = 1}
				):Play()
			end
		end
		task.delay(.3, function()
			if not settingsopened then
				SettingsFrame.Visible = false
			end
		end)
	end

	openSettings = function()
		settingsopened = true
		TopFrameHolder.Visible = false
		ServersHoldFrame.Visible = false
		LanguageOptions.Visible = false
		SettingsHolder.Size = UDim2.new(0, 0, 0, 0)
		SettingsFrame.Visible = true
		SettingsHolder:TweenSize(
			UDim2.new(0, targetW, 0, targetH - TOP_BAR_HEIGHT),
			Enum.EasingDirection.Out,
			Enum.EasingStyle.Quart,
			.3,
			true
		)
		Settings.BackgroundTransparency = 1
		TweenService:Create(
			Settings,
			TweenInfo.new(.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{BackgroundTransparency = 0}
		):Play()
		for i, v in next, SettingsHolder:GetChildren() do
			if v:IsA("GuiObject") then
				v.BackgroundTransparency = 1
				TweenService:Create(
					v,
					TweenInfo.new(.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{BackgroundTransparency = 0}
				):Play()
			end
		end
	end

	SettingsOpenBtn.MouseButton1Click:Connect(function()
		if openSettings then openSettings() end
	end)
	
	EditBtn.MouseButton1Click:Connect(function()
		local NotificationHolder = Instance.new("TextButton")
		NotificationHolder.Name = "NotificationHolder"
		NotificationHolder.Parent = SettingsHolder
		NotificationHolder.BackgroundColor3 = Color3.fromRGB(22,22,22)
		NotificationHolder.Position = UDim2.new(-0.00881057233, 0, -0.00266666664, 0)
		NotificationHolder.Size = UDim2.new(0, 687, 0, 375)
		NotificationHolder.AutoButtonColor = false
		NotificationHolder.Font = Enum.Font.SourceSans
		NotificationHolder.Text = ""
		NotificationHolder.TextColor3 = Color3.fromRGB(0, 0, 0)
		NotificationHolder.TextSize = 14.000
		NotificationHolder.BackgroundTransparency = 1
		NotificationHolder.Visible = true
		TweenService:Create(
			NotificationHolder,
			TweenInfo.new(.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{BackgroundTransparency = 0.2}
		):Play()

		local UserChange = Instance.new("Frame")
		local UserChangeCorner = Instance.new("UICorner")
		local UnderBar = Instance.new("Frame")
		local UnderBarCorner = Instance.new("UICorner")
		local UnderBarFrame = Instance.new("Frame")
		local Text1 = Instance.new("TextLabel")
		local Text2 = Instance.new("TextLabel")
		local TextBoxFrame = Instance.new("Frame")
		local TextBoxFrameCorner = Instance.new("UICorner")
		local TextBoxFrame1 = Instance.new("Frame")
		local TextBoxFrame1Corner = Instance.new("UICorner")
		local UsernameTextbox = Instance.new("TextBox")
		local Seperator = Instance.new("Frame")
		local HashtagLabel = Instance.new("TextLabel")
		local TagTextbox = Instance.new("TextBox")
		local ChangeBtn = Instance.new("TextButton")
		local ChangeCorner = Instance.new("UICorner")
		local CloseBtn2 = Instance.new("TextButton")
		local Close2Icon = Instance.new("ImageLabel")
		local CloseBtn1 = Instance.new("TextButton")
		local CloseBtn1Corner = Instance.new("UICorner")

		UserChange.Name = "UserChange"
		UserChange.Parent = NotificationHolder
		UserChange.AnchorPoint = Vector2.new(0.5, 0.5)
		UserChange.BackgroundColor3 = Color3.fromRGB(54, 57, 63)
		UserChange.ClipsDescendants = true
		UserChange.Position = UDim2.new(0.513071597, 0, 0.4746176, 0)
		UserChange.Size = UDim2.new(0, 0, 0, 0)
		UserChange.BackgroundTransparency = 1
		
		UserChange:TweenSize(UDim2.new(0, 346, 0, 198), Enum.EasingDirection.Out, Enum.EasingStyle.Quart, .2, true)
		TweenService:Create(
			UserChange,
			TweenInfo.new(.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{BackgroundTransparency = 0}
		):Play()
		
		UserChangeCorner.CornerRadius = UDim.new(0, 10)
		UserChangeCorner.Name = "UserChangeCorner"
		UserChangeCorner.Parent = UserChange

		UnderBar.Name = "UnderBar"
		UnderBar.Parent = UserChange
		UnderBar.BackgroundColor3 = Color3.fromRGB(47, 49, 54)
		UnderBar.Position = UDim2.new(-0.000297061284, 0, 0.945048928, 0)
		UnderBar.Size = UDim2.new(0, 346, 0, 13)

		UnderBarCorner.CornerRadius = UDim.new(0, 10)
		UnderBarCorner.Name = "UnderBarCorner"
		UnderBarCorner.Parent = UnderBar

		UnderBarFrame.Name = "UnderBarFrame"
		UnderBarFrame.Parent = UnderBar
		UnderBarFrame.BackgroundColor3 = Color3.fromRGB(47, 49, 54)
		UnderBarFrame.BorderSizePixel = 0
		UnderBarFrame.Position = UDim2.new(-0.000297061284, 0, -2.53846145, 0)
		UnderBarFrame.Size = UDim2.new(0, 346, 0, 39)

		Text1.Name = "Text1"
		Text1.Parent = UserChange
		Text1.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		Text1.BackgroundTransparency = 1.000
		Text1.Position = UDim2.new(-0.000594122568, 0, 0.0202020202, 0)
		Text1.Size = UDim2.new(0, 346, 0, 68)
		Text1.Font = Enum.Font.GothamSemibold
		Text1.Text = "Change your username"
		Text1.TextColor3 = Color3.fromRGB(255, 255, 255)
		Text1.TextSize = 20.000

		Text2.Name = "Text2"
		Text2.Parent = UserChange
		Text2.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		Text2.BackgroundTransparency = 1.000
		Text2.Position = UDim2.new(-0.000594122568, 0, 0.141587839, 0)
		Text2.Size = UDim2.new(0, 346, 0, 63)
		Text2.Font = Enum.Font.Gotham
		Text2.Text = "Enter your new username."
		Text2.TextColor3 = Color3.fromRGB(171, 172, 176)
		Text2.TextSize = 14.000

		TextBoxFrame.Name = "TextBoxFrame"
		TextBoxFrame.Parent = UserChange
		TextBoxFrame.AnchorPoint = Vector2.new(0.5, 0.5)
		TextBoxFrame.BackgroundColor3 = Color3.fromRGB(37, 40, 43)
		TextBoxFrame.Position = UDim2.new(0.49710983, 0, 0.560606062, 0)
		TextBoxFrame.Size = UDim2.new(0, 319, 0, 38)

		TextBoxFrameCorner.CornerRadius = UDim.new(0, 8)
		TextBoxFrameCorner.Name = "TextBoxFrameCorner"
		TextBoxFrameCorner.Parent = TextBoxFrame

		TextBoxFrame1.Name = "TextBoxFrame1"
		TextBoxFrame1.Parent = TextBoxFrame
		TextBoxFrame1.AnchorPoint = Vector2.new(0.5, 0.5)
		TextBoxFrame1.BackgroundColor3 = Color3.fromRGB(48, 51, 57)
		TextBoxFrame1.Position = UDim2.new(0.5, 0, 0.5, 0)
		TextBoxFrame1.Size = UDim2.new(0, 317, 0, 36)

		TextBoxFrame1Corner.CornerRadius = UDim.new(0, 8)
		TextBoxFrame1Corner.Name = "TextBoxFrame1Corner"
		TextBoxFrame1Corner.Parent = TextBoxFrame1

		UsernameTextbox.Name = "UsernameTextbox"
		UsernameTextbox.Parent = TextBoxFrame1
		UsernameTextbox.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		UsernameTextbox.BackgroundTransparency = 1.000
		UsernameTextbox.Position = UDim2.new(0.0378548913, 0, 0, 0)
		UsernameTextbox.Size = UDim2.new(0, 221, 0, 37)
		UsernameTextbox.Font = Enum.Font.Gotham
		UsernameTextbox.Text = user
		UsernameTextbox.TextColor3 = Color3.fromRGB(193, 195, 197)
		UsernameTextbox.TextSize = 14.000
		UsernameTextbox.TextXAlignment = Enum.TextXAlignment.Left

		Seperator.Name = "Seperator"
		Seperator.Parent = TextBoxFrame1
		Seperator.AnchorPoint = Vector2.new(0.5, 0.5)
		Seperator.BackgroundColor3 = Color3.fromRGB(64, 68, 73)
		Seperator.BorderSizePixel = 0
		Seperator.Position = UDim2.new(0.753000021, 0, 0.500999987, 0)
		Seperator.Size = UDim2.new(0, 1, 0, 25)

		HashtagLabel.Name = "HashtagLabel"
		HashtagLabel.Parent = TextBoxFrame1
		HashtagLabel.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		HashtagLabel.BackgroundTransparency = 1.000
		HashtagLabel.Position = UDim2.new(0.765877604, 0, -0.0546001866, 0)
		HashtagLabel.Size = UDim2.new(0, 23, 0, 37)
		HashtagLabel.Font = Enum.Font.Gotham
		HashtagLabel.Text = "#"
		HashtagLabel.TextColor3 = Color3.fromRGB(79, 82, 88)
		HashtagLabel.TextSize = 16.000

		TagTextbox.Name = "TagTextbox"
		TagTextbox.Parent = TextBoxFrame1
		TagTextbox.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		TagTextbox.BackgroundTransparency = 1.000
		TagTextbox.Position = UDim2.new(0.824999988, 0, -0.0280000009, 0)
		TagTextbox.Size = UDim2.new(0, 59, 0, 38)
		TagTextbox.Font = Enum.Font.Gotham
		TagTextbox.PlaceholderColor3 = Color3.fromRGB(210, 211, 212)
		TagTextbox.Text = tag
		TagTextbox.TextColor3 = Color3.fromRGB(193, 195, 197)
		TagTextbox.TextSize = 14.000
		TagTextbox.TextXAlignment = Enum.TextXAlignment.Left

		ChangeBtn.Name = "ChangeBtn"
		ChangeBtn.Parent = UserChange
		ChangeBtn.BackgroundColor3 = Color3.fromRGB(114, 137, 228)
		ChangeBtn.Position = UDim2.new(0.749670506, 0, 0.823232353, 0)
		ChangeBtn.Size = UDim2.new(0, 76, 0, 27)
		ChangeBtn.Font = Enum.Font.Gotham
		ChangeBtn.Text = "Change"
		ChangeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		ChangeBtn.TextSize = 13.000
		ChangeBtn.AutoButtonColor = false
		
		ChangeBtn.MouseEnter:Connect(function()
			TweenService:Create(
				ChangeBtn,
				TweenInfo.new(.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{BackgroundColor3 = themedTweenColor(ChangeBtn, "BackgroundColor3", Color3.fromRGB(103,123,196))}
			):Play()
		end)
		
		ChangeBtn.MouseLeave:Connect(function()
			TweenService:Create(
				ChangeBtn,
				TweenInfo.new(.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{BackgroundColor3 = themedTweenColor(ChangeBtn, "BackgroundColor3", Color3.fromRGB(114, 137, 228))}
			):Play()
		end)
		
		ChangeBtn.MouseButton1Click:Connect(function()
			user = UsernameTextbox.Text
			UserSettingsPadUser.Text = userid
			UserSettingsPadUser.Size = UDim2.new(0, UserSettingsPadUser.TextBounds.X + 2, 0, 19)
			UserPanelUser.Text = user
			UserPanelUser.Size = UDim2.new(0, UserPanelUser.TextBounds.X + 2, 0, 19)
			UserName.Text = user
			SaveInfo()

			UserChange:TweenSize(UDim2.new(0, 0, 0, 0), Enum.EasingDirection.Out, Enum.EasingStyle.Quart, .2, true)
			TweenService:Create(
				UserChange,
				TweenInfo.new(.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{BackgroundTransparency = 1}
			):Play()
			TweenService:Create(
				NotificationHolder,
				TweenInfo.new(.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{BackgroundTransparency = 1}
			):Play()
			wait(.2)
			NotificationHolder:Destroy()
		end)

		ChangeCorner.CornerRadius = UDim.new(0, 8)
		ChangeCorner.Name = "ChangeCorner"
		ChangeCorner.Parent = ChangeBtn

		CloseBtn2.Name = "CloseBtn2"
		CloseBtn2.Parent = UserChange
		CloseBtn2.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		CloseBtn2.BackgroundTransparency = 1.000
		CloseBtn2.Position = UDim2.new(0.898000002, 0, 0, 0)
		CloseBtn2.Size = UDim2.new(0, 26, 0, 26)
		CloseBtn2.Font = Enum.Font.Gotham
		CloseBtn2.Text = ""
		CloseBtn2.TextColor3 = Color3.fromRGB(255, 255, 255)
		CloseBtn2.TextSize = 14.000

		Close2Icon.Name = "Close2Icon"
		Close2Icon.Parent = CloseBtn2
		Close2Icon.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		Close2Icon.BackgroundTransparency = 1.000
		Close2Icon.Position = UDim2.new(-0.0384615399, 0, 0.312910825, 0)
		Close2Icon.Size = UDim2.new(0, 25, 0, 25)
		Close2Icon.Image = "http://www.roblox.com/asset/?id=6035047409"
		Close2Icon.ImageColor3 = Color3.fromRGB(119, 122, 127)

		CloseBtn1.Name = "CloseBtn1"
		CloseBtn1.Parent = UserChange
		CloseBtn1.BackgroundColor3 = Color3.fromRGB(114, 137, 228)
		CloseBtn1.BackgroundTransparency = 1.000
		CloseBtn1.Position = UDim2.new(0.495000005, 0, 0.823000014, 0)
		CloseBtn1.Size = UDim2.new(0, 76, 0, 27)
		CloseBtn1.Font = Enum.Font.Gotham
		CloseBtn1.Text = "Close"
		CloseBtn1.TextColor3 = Color3.fromRGB(255, 255, 255)
		CloseBtn1.TextSize = 13.000

		CloseBtn1Corner.CornerRadius = UDim.new(0, 8)
		CloseBtn1Corner.Name = "CloseBtn1Corner"
		CloseBtn1Corner.Parent = CloseBtn1
		
		CloseBtn1.MouseButton1Click:Connect(function()
			UserChange:TweenSize(UDim2.new(0, 0, 0, 0), Enum.EasingDirection.Out, Enum.EasingStyle.Quart, .2, true)
			TweenService:Create(
				UserChange,
				TweenInfo.new(.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{BackgroundTransparency = 1}
			):Play()
			TweenService:Create(
				NotificationHolder,
				TweenInfo.new(.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{BackgroundTransparency = 1}
			):Play()
			wait(.2)
			NotificationHolder:Destroy()
		end)
		
		CloseBtn2.MouseButton1Click:Connect(function()
			UserChange:TweenSize(UDim2.new(0, 0, 0, 0), Enum.EasingDirection.Out, Enum.EasingStyle.Quart, .2, true)
			TweenService:Create(
				UserChange,
				TweenInfo.new(.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{BackgroundTransparency = 1}
			):Play()
			TweenService:Create(
				NotificationHolder,
				TweenInfo.new(.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{BackgroundTransparency = 1}
			):Play()
			wait(.2)
			NotificationHolder:Destroy()
		end)
		
		CloseBtn2.MouseEnter:Connect(function()
			TweenService:Create(
				Close2Icon,
				TweenInfo.new(.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ImageColor3 = themedTweenColor(Close2Icon, "ImageColor3", Color3.fromRGB(210,210,210))}
			):Play()
		end)
		
		CloseBtn2.MouseLeave:Connect(function()
			TweenService:Create(
				Close2Icon,
				TweenInfo.new(.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ImageColor3 = themedTweenColor(Close2Icon, "ImageColor3", Color3.fromRGB(119, 122, 127))}
			):Play()
		end)
		
		TagTextbox.Changed:Connect(function()
			TagTextbox.Text = TagTextbox.Text:sub(1,4)	
		end)
		
		TagTextbox:GetPropertyChangedSignal("Text"):Connect(function()
			TagTextbox.Text = TagTextbox.Text:gsub('%D+', '');
		end)
		
		UsernameTextbox.Changed:Connect(function()
			UsernameTextbox.Text = UsernameTextbox.Text:sub(1,13)	
		end)
		
		TagTextbox.Focused:Connect(function()
			TweenService:Create(
				TextBoxFrame,
				TweenInfo.new(.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{BackgroundColor3 = themedTweenColor(TextBoxFrame, "BackgroundColor3", Color3.fromRGB(114, 137, 228))}
			):Play()
		end)
		
		TagTextbox.FocusLost:Connect(function()
			TweenService:Create(
				TextBoxFrame,
				TweenInfo.new(.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{BackgroundColor3 = themedTweenColor(TextBoxFrame, "BackgroundColor3", Color3.fromRGB(37, 40, 43))}
			):Play()
		end)
		
		UsernameTextbox.Focused:Connect(function()
			TweenService:Create(
				TextBoxFrame,
				TweenInfo.new(.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{BackgroundColor3 = themedTweenColor(TextBoxFrame, "BackgroundColor3", Color3.fromRGB(114, 137, 228))}
			):Play()
		end)

		UsernameTextbox.FocusLost:Connect(function()
			TweenService:Create(
				TextBoxFrame,
				TweenInfo.new(.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{BackgroundColor3 = themedTweenColor(TextBoxFrame, "BackgroundColor3", Color3.fromRGB(37, 40, 43))}
			):Play()
		end)
		
	end)
	
    function DiscordLib:Notification(titletext, desctext, btntext)
        -- Создаем ScreenGui для уведомлений (если еще нет)
        local NotifGui = game.CoreGui:FindFirstChild("SpleIII_Notifications")
        if not NotifGui then
            NotifGui = Instance.new("ScreenGui")
            NotifGui.Name = "SpleIII_Notifications"
            NotifGui.Parent = game.CoreGui
            NotifGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
            NotifGui.ResetOnSpawn = false
        end
        registerThemeRoot(NotifGui)

        -- Контейнер для стека уведомлений
        local NotifContainer = NotifGui:FindFirstChild("NotifContainer")
        if not NotifContainer then
            NotifContainer = Instance.new("Frame")
            NotifContainer.Name = "NotifContainer"
            NotifContainer.Parent = NotifGui
            NotifContainer.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
            NotifContainer.BackgroundTransparency = 1
            NotifContainer.Position = UDim2.new(1, -320, 1, -20)
            NotifContainer.AnchorPoint = Vector2.new(0, 1)
            NotifContainer.Size = UDim2.new(0, 300, 0, 0)
            NotifContainer.BorderSizePixel = 0
            NotifContainer.ClipsDescendants = false
        end

        local UIListLayout = NotifContainer:FindFirstChild("NotifLayout")
        if not UIListLayout then
            UIListLayout = Instance.new("UIListLayout")
            UIListLayout.Name = "NotifLayout"
            UIListLayout.Parent = NotifContainer
            UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
            UIListLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
            UIListLayout.Padding = UDim.new(0, 8)
        end

        -- Создаем само уведомление
        local Notification = Instance.new("Frame")
        Notification.Name = "Notification"
        Notification.Parent = NotifContainer
        Notification.BackgroundColor3 = Color3.fromRGB(54, 57, 63)
        Notification.BorderSizePixel = 0
        Notification.Size = UDim2.new(0, 300, 0, 70)
        Notification.ClipsDescendants = true
        Notification.AnchorPoint = Vector2.new(0, 1)
        Notification.Position = UDim2.new(0, 0, 0, -10)

        local NotifCorner = Instance.new("UICorner")
        NotifCorner.CornerRadius = UDim.new(0, 10)
        NotifCorner.Parent = Notification

        -- Серый кружок (аватар)
        local AvatarCircle = Instance.new("Frame")
        AvatarCircle.Name = "AvatarCircle"
        AvatarCircle.Parent = Notification
        AvatarCircle.BackgroundColor3 = Color3.fromRGB(80, 83, 88)
        AvatarCircle.BorderSizePixel = 0
        AvatarCircle.Position = UDim2.new(0.02, 0, 0.15, 0)
        AvatarCircle.Size = UDim2.new(0, 40, 0, 40)

        local AvatarCorner = Instance.new("UICorner")
        AvatarCorner.CornerRadius = UDim.new(1, 0)
        AvatarCorner.Parent = AvatarCircle

        -- Первая буква ника в кружке
        local AvatarText = Instance.new("TextLabel")
        AvatarText.Parent = AvatarCircle
        AvatarText:SetAttribute("SpleIII_NoLang", true)
        AvatarText.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        AvatarText.BackgroundTransparency = 1
        AvatarText.Size = UDim2.new(1, 0, 1, 0)
        AvatarText.Font = Enum.Font.GothamBold
        AvatarText.Text = string.sub(user, 1, 1):upper()
        AvatarText.TextColor3 = Color3.fromRGB(200, 200, 200)
        AvatarText.TextSize = 18

        -- Ник пользователя (сверху) - белый и жирный
        local TitleLabel = Instance.new("TextLabel")
        TitleLabel.Parent = Notification
        TitleLabel:SetAttribute("SpleIII_NoLang", true)
        TitleLabel.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        TitleLabel.BackgroundTransparency = 1
        TitleLabel.Position = UDim2.new(0.17, 0, 0.05, 0)
        TitleLabel.Size = UDim2.new(0, 210, 0, 20)
        TitleLabel.Font = Enum.Font.GothamBold
        TitleLabel.Text = user
        TitleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
        TitleLabel.TextSize = 14
        TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
        TitleLabel.TextTruncate = Enum.TextTruncate.AtEnd

        -- Текст уведомления (снизу) - обычный и меньше
        local DescLabel = Instance.new("TextLabel")
        DescLabel.Parent = Notification
        DescLabel.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        DescLabel.BackgroundTransparency = 1
        DescLabel.Position = UDim2.new(0.17, 0, 0.4, 0)
        DescLabel.Size = UDim2.new(0, 210, 0, 35)
        DescLabel.Font = Enum.Font.Gotham
        DescLabel.Text = desctext
        DescLabel.TextColor3 = Color3.fromRGB(171, 172, 176)
        DescLabel.TextSize = 12
        DescLabel.TextXAlignment = Enum.TextXAlignment.Left
        DescLabel.TextYAlignment = Enum.TextYAlignment.Top
        DescLabel.TextWrapped = true
        DescLabel.TextTruncate = Enum.TextTruncate.AtEnd

        -- Крестик (закрыть)
        local CloseBtn = Instance.new("TextButton")
        CloseBtn.Name = "CloseBtn"
        CloseBtn.Parent = Notification
        CloseBtn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        CloseBtn.BackgroundTransparency = 1
        CloseBtn.Position = UDim2.new(0.9, 0, 0.05, 0)
        CloseBtn.Size = UDim2.new(0, 20, 0, 20)
        CloseBtn.Font = Enum.Font.GothamBold
        CloseBtn.Text = "×"
        CloseBtn.TextColor3 = Color3.fromRGB(150, 153, 158)
        CloseBtn.TextSize = 18
        CloseBtn.AutoButtonColor = false

        -- Появление (анимация слева)
        Notification.Position = UDim2.new(0, 320, 0, -10)
        TweenService:Create(
            Notification,
            TweenInfo.new(0.3, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
            {Position = UDim2.new(0, 0, 0, -10)}
        ):Play()

        -- Функция закрытия
        local function CloseNotification()
            TweenService:Create(
                Notification,
                TweenInfo.new(0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.In),
                {Position = UDim2.new(0, 320, 0, -10)}
            ):Play()
            wait(0.2)
            Notification:Destroy()
        end

        CloseBtn.MouseButton1Click:Connect(CloseNotification)

        CloseBtn.MouseEnter:Connect(function()
			setThemedColor(CloseBtn, "TextColor3", Color3.fromRGB(255, 255, 255))
        end)

        CloseBtn.MouseLeave:Connect(function()
			setThemedColor(CloseBtn, "TextColor3", Color3.fromRGB(150, 153, 158))
        end)

        -- Авто-закрытие через 3 секунды
        task.spawn(function()
            wait(3)
            if Notification and Notification.Parent then
                CloseNotification()
            end
        end)
    end

    MakeDraggable(TopFrame, MainFrame)
	ServersHoldPadding.PaddingLeft = UDim.new(0, 14)

	local TextService = game:GetService("TextService")
	local serverTooltip = nil
	local serverTooltipLabel = nil
	local serverTooltipStroke = nil
	local serverTooltipArrow = nil

	local function hideServerTooltip()
		if serverTooltip then
			serverTooltip.Visible = false
		end
	end

	local function showServerTooltip(serverButton, title, noTranslate)
		if not serverTooltip or not serverTooltip.Parent then
			local tip = Instance.new("Frame")
			tip.Name = "SpleIIIServerTooltip"
			tip.Parent = Discord
			tip.BackgroundColor3 = Color3.fromRGB(32, 34, 37)
			tip.BorderSizePixel = 0
			tip.Visible = false
			tip.ZIndex = 10000
			setThemedColor(tip, "BackgroundColor3", Color3.fromRGB(32, 34, 37))

			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 8)
			corner.Parent = tip

			local stroke = Instance.new("UIStroke")
			stroke.Color = themedColor(Color3.fromRGB(64, 68, 73), "Color", tip)
			stroke.Transparency = 0.25
			stroke.Thickness = 1
			stroke.Parent = tip
			serverTooltipStroke = stroke

			local arrow = Instance.new("Frame")
			arrow.Name = "Arrow"
			arrow.Parent = tip
			arrow.AnchorPoint = Vector2.new(0.5, 0.5)
			arrow.BackgroundColor3 = Color3.fromRGB(32, 34, 37)
			arrow.BorderSizePixel = 0
			arrow.Position = UDim2.new(0, 0, 0.5, 0)
			arrow.Rotation = 45
			arrow.Size = UDim2.new(0, 10, 0, 10)
			arrow.ZIndex = 10001
			setThemedColor(arrow, "BackgroundColor3", Color3.fromRGB(32, 34, 37))
			local arrowCorner = Instance.new("UICorner")
			arrowCorner.CornerRadius = UDim.new(0, 2)
			arrowCorner.Parent = arrow
			serverTooltipArrow = arrow

			local label = Instance.new("TextLabel")
			label.Name = "Label"
			label.Parent = tip
			label.BackgroundTransparency = 1
			label.Position = UDim2.new(0, 12, 0, 0)
			label.Size = UDim2.new(1, -24, 1, 0)
			label.Font = Enum.Font.GothamSemibold
			label.TextColor3 = Color3.fromRGB(255, 255, 255)
			label.TextSize = 14
			label.TextXAlignment = Enum.TextXAlignment.Left
			label.ZIndex = 10001

			serverTooltip = tip
			serverTooltipLabel = label
			pcall(function()
				label:SetAttribute("SpleIII_NoLang", true)
			end)
		end

		local titleText = noTranslate and tostring(title or "") or translateText(tostring(title or ""))
		local textSize = TextService:GetTextSize(
			titleText,
			14,
			Enum.Font.GothamSemibold,
			Vector2.new(1000, 100)
		)
		local tipWidth = math.ceil(textSize.X) + 24
		local tipHeight = 34
		serverTooltipLabel.Text = titleText
		serverTooltip.Size = UDim2.new(0, tipWidth, 0, tipHeight)

		local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		local absPos = serverButton.AbsolutePosition
		local absSize = serverButton.AbsoluteSize
		local tipX = absPos.X + absSize.X + 10
		if tipX + tipWidth > viewport.X - 4 then
			tipX = math.max(4, absPos.X - tipWidth - 10)
		end
		local tipY = math.clamp(absPos.Y + (absSize.Y - tipHeight) / 2, 4, math.max(4, viewport.Y - tipHeight - 4))
		serverTooltip.Position = UDim2.new(0, tipX, 0, tipY)
		serverTooltip.Visible = true
	end

	local previousThemeRefresh = windowThemeRefresh
	windowThemeRefresh = function()
		if previousThemeRefresh then previousThemeRefresh() end
		if serverTooltip and serverTooltip.Parent then
			setThemedColor(serverTooltip, "BackgroundColor3", Color3.fromRGB(32, 34, 37))
			if serverTooltipStroke then
				serverTooltipStroke.Color = themedColor(Color3.fromRGB(64, 68, 73), "Color", serverTooltip)
			end
			if serverTooltipArrow then
				setThemedColor(serverTooltipArrow, "BackgroundColor3", Color3.fromRGB(32, 34, 37))
			end
		end
	end

	local ServerHold = {}
	local serverVisualUpdaters = setmetatable({}, { __mode = "k" })
	local CustomServers = {}
	CustomServers.stopSentinel = {}
	CustomServers.windowServers = {}
	CustomServers.serverList = {}
	CustomServers.customEntries = {}
	CustomServers.runs = {}
	CustomServers.channelContents = {}
	CustomServers.placeKey = tostring(game.PlaceId or 0)
	CustomServers.modal = nil
	CustomServers.menu = nil
	CustomServers.selectedEntry = nil

	CustomServers.notify = function(title, text)
		pcall(function()
			if DiscordLib and DiscordLib.Notification then
				local header = tostring(title or "Scripts")
				local body = tostring(text or "")
				--// Стандартное уведомление показывает в заголовке ник игрока,
				--// поэтому заголовок дублируем в начале текста сообщения.
				if header ~= "" then
					body = body ~= "" and (header .. ": " .. body) or header
				end
				DiscordLib:Notification(header, body, "OK")
			end
		end)
	end

	CustomServers.logScriptError = function(detail)
		pcall(function()
			print("======" .. translateText("Script error") .. "======")
			print(tostring(detail or ""))
			print("==========================")
		end)
	end

	CustomServers.reportScriptError = function(itemName, err)
		local detail = "«" .. tostring(itemName or "?") .. "»: " .. tostring(err)
		CustomServers.logScriptError(detail)
		CustomServers.notify(translateText("Script error"), detail)
	end

	CustomServers.trim = function(value)
		value = tostring(value or "")
		local result = string.match(value, "^%s*(.-)%s*$")
		return result or ""
	end

	CustomServers.generateId = function(prefix)
		prefix = prefix or "id"
		local ok, guid = pcall(function()
			return HttpService:GenerateGUID(false)
		end)
		if ok and type(guid) == "string" and guid ~= "" then
			return prefix .. "_" .. string.gsub(guid, "%-", "")
		end
		return prefix .. "_" .. tostring(os.time()) .. "_" .. tostring(math.random(100000, 999999)) .. "_" .. tostring(math.floor(os.clock() * 1000) % 1000000)
	end

	--// Конфигурация кастомных серверов хранится в общем DiscordConfig
	--// под ключом customServers и отдельно для каждого PlaceId.
	CustomServers.ensureConfig = function()
		if type(DiscordConfig.customServers) ~= "table" then
			DiscordConfig.customServers = {}
		end
		local places = DiscordConfig.customServers
		local key = CustomServers.placeKey
		if type(places[key]) ~= "table" then
			places[key] = {}
		end
		local list = places[key]
		local seenIds = {}
		local seenNames = {}
		local serverIndex = 1
		while serverIndex <= #list do
			local raw = list[serverIndex]
			local valid = false
			if type(raw) == "table" then
				if type(raw.id) ~= "string" or raw.id == "" then
					raw.id = CustomServers.generateId("server")
				end
				local name = CustomServers.trim(raw.name)
				raw.name = name
				if name ~= "" and #name <= 64 then
					local lowerName = string.lower(name)
					if not seenIds[raw.id] and not seenNames[lowerName] then
						if type(raw.items) ~= "table" then
							raw.items = {}
						end
						local seenItemIds = {}
						local seenItemNames = {}
						local itemIndex = 1
						while itemIndex <= #raw.items do
							local rawItem = raw.items[itemIndex]
							local itemValid = false
							if type(rawItem) == "table" then
								if type(rawItem.id) ~= "string" or rawItem.id == "" then
									rawItem.id = CustomServers.generateId("item")
								end
								local itemName = CustomServers.trim(rawItem.name)
								rawItem.name = itemName
								if type(rawItem.script) ~= "string" then
									rawItem.script = ""
								end
								rawItem.type = rawItem.type == "button" and "button" or "toggle"
								if type(rawItem.template) ~= "string" or rawItem.template == "" then
									rawItem.template = rawItem.type == "button" and "button" or "toggle_loop"
								end
								if itemName ~= "" and #itemName <= 64 then
									local itemLower = string.lower(itemName)
									if not seenItemIds[rawItem.id] and not seenItemNames[itemLower] then
										seenItemIds[rawItem.id] = true
										seenItemNames[itemLower] = true
										itemValid = true
									end
								end
							end
							if itemValid then
								itemIndex = itemIndex + 1
							else
								table.remove(raw.items, itemIndex)
							end
						end
						seenIds[raw.id] = true
						seenNames[lowerName] = true
						valid = true
					end
				end
			end
			if valid then
				serverIndex = serverIndex + 1
			else
				table.remove(list, serverIndex)
			end
		end
		return list
	end

	CustomServers.findServer = function(serverId)
		local list = CustomServers.ensureConfig()
		for _, server in ipairs(list) do
			if server.id == serverId then
				return server
			end
		end
		return nil
	end

	CustomServers.findItem = function(server, itemId)
		if not server or not server.items then
			return nil
		end
		for _, item in ipairs(server.items) do
			if item.id == itemId then
				return item
			end
		end
		return nil
	end

	CustomServers.nameExists = function(name, excludeId)
		local lower = string.lower(name)
		local translated = string.lower(translateText(name) or name)
		for _, server in ipairs(CustomServers.ensureConfig()) do
			local other = string.lower(server.name or "")
			if server.id ~= excludeId and (other == lower or other == translated) then
				return true
			end
		end
		for _, entry in ipairs(CustomServers.serverList) do
			if entry.builtin and entry.name and entry.name ~= "" then
				local raw = string.lower(entry.name)
				local loc = string.lower(translateText(entry.name) or entry.name)
				if raw == lower or raw == translated or loc == lower or loc == translated then
					return true
				end
			end
		end
		return false
	end

	CustomServers.updateRail = function()
		pcall(function()
			local height = math.max(0, math.ceil(ServersHoldLayout.AbsoluteContentSize.Y) + 6)
			ServersHold.CanvasSize = UDim2.new(0, 0, 0, height)
		end)
	end

	CustomServers.registerServer = function(button, entry)
		CustomServers.windowServers[button] = entry
		CustomServers.serverList[#CustomServers.serverList + 1] = entry
		if entry.custom and entry.id then
			CustomServers.customEntries[entry.id] = entry
		end
		if entry.initiallySelected then
			CustomServers.selectedEntry = entry
		elseif CustomServers.selectedEntry == nil then
			CustomServers.selectedEntry = entry
		end
		CustomServers.updateRail()
	end

	CustomServers.unregisterServer = function(entry)
		if not entry then
			return
		end
		if entry.button then
			CustomServers.windowServers[entry.button] = nil
		end
		for index, item in ipairs(CustomServers.serverList) do
			if item == entry then
				table.remove(CustomServers.serverList, index)
				break
			end
		end
		if entry.custom and entry.id then
			CustomServers.customEntries[entry.id] = nil
		end
		if CustomServers.selectedEntry == entry then
			CustomServers.selectedEntry = nil
		end
	end

	CustomServers.selectEntry = function(entry)
		if not entry or not entry.button or not entry.button.Parent then
			return
		end
		hideServerTooltip()
		if entry.frame and entry.frame.Parent then
			for _, frame in ipairs(ServersHolder:GetChildren()) do
				if frame.Name == "ServerFrame" then
					frame.Visible = false
				end
			end
			entry.frame.Visible = true
		end
		currentservertoggled = entry.button.Name
		for _, child in ipairs(ServersHold:GetChildren()) do
			if child.ClassName == "TextButton" then
				local updater = serverVisualUpdaters[child]
				if updater then
					updater(child == entry.button)
				end
			end
		end
		CustomServers.selectedEntry = entry
	end

	CustomServers.selectFallback = function()
		for _, entry in ipairs(CustomServers.serverList) do
			if entry.builtin then
				CustomServers.selectEntry(entry)
				return
			end
		end
		local first = CustomServers.serverList[1]
		if first then
			CustomServers.selectEntry(first)
		end
	end

	CustomServers.openServer = function(name)
		if type(name) ~= "string" then
			return false
		end
		local lower = string.lower(name)
		local translated = string.lower(translateText(name) or name)
		for _, entry in ipairs(CustomServers.serverList) do
			local raw = string.lower(entry.name or "")
			local loc = string.lower(translateText(entry.name or "") or entry.name or "")
			if entry.name == name or raw == lower or raw == translated or loc == lower or loc == translated then
				CustomServers.selectEntry(entry)
				return true
			end
		end
		return false
	end

	CustomServers.openChannel = function(channelName, serverName)
		if type(channelName) ~= "string" then
			return false
		end
		local channelLower = string.lower(channelName)
		local channelTranslated = string.lower(translateText(channelName) or channelName)
		local serverLower = type(serverName) == "string" and string.lower(serverName) or nil
		local serverTranslated = type(serverName) == "string" and string.lower(translateText(serverName) or serverName) or nil
		for _, entry in ipairs(CustomServers.serverList) do
			local serverMatch = true
			if type(serverName) == "string" then
				local entryRaw = string.lower(entry.name or "")
				local entryLoc = string.lower(translateText(entry.name or "") or entry.name or "")
				serverMatch = entry.name == serverName
					or entryRaw == serverLower
					or entryRaw == serverTranslated
					or entryLoc == serverLower
					or entryLoc == serverTranslated
			end
			if serverMatch and entry.channels then
				for channelKey, channelEntry in pairs(entry.channels) do
					local keyLower = string.lower(channelKey)
					local keyTranslated = string.lower(translateText(channelKey) or channelKey)
					if channelKey == channelName
						or keyLower == channelLower
						or keyLower == channelTranslated
						or keyTranslated == channelLower
						or keyTranslated == channelTranslated then
						CustomServers.selectEntry(entry)
						if channelEntry.select then
							pcall(channelEntry.select)
						end
						return true
					end
				end
			end
		end
		return false
	end

	--// Запуск пользовательских скриптов. Ожидания внутри скрипта
	--// обёрнуты проверкой активности, чтобы выключение тумблера
	--// останавливало цикл без правки самого скрипта.
	CustomServers.setToggleVisual = function(serverId, item, state)
		local content = CustomServers.channelContents[serverId]
		if content and content._toggleSetters and content._toggleSetters[item.name] then
			pcall(content._toggleSetters[item.name], state and true or false)
		end
	end

	CustomServers.stopRun = function(itemId)
		local run = CustomServers.runs[itemId]
		if not run or run.finished then
			return
		end
		run.stopping = true
		if run.active then
			run.stopRequestedAt = os.clock()
		end
		run.active = false
		if CustomServers.runs[itemId] == run then
			CustomServers.runs[itemId] = nil
		end
		local callbacks = run.stopCallbacks
		run.stopCallbacks = {}
		for _, callback in ipairs(callbacks or {}) do
			local okCallback, callbackErr = pcall(callback)
			if not okCallback then
				CustomServers.reportScriptError(run.itemName, callbackErr)
			end
		end
	end

	CustomServers.stopServerRuns = function(serverId)
		local ids = {}
		for itemId, run in pairs(CustomServers.runs) do
			if run.serverId == serverId then
				ids[#ids + 1] = itemId
			end
		end
		for _, itemId in ipairs(ids) do
			CustomServers.stopRun(itemId)
		end
	end

	CustomServers.finishRun = function(serverId, item, run, ok, err)
		if run.finished then
			return
		end
		run.finished = true
		run.active = false
		if CustomServers.runs[item.id] == run then
			CustomServers.runs[item.id] = nil
		end
		if run.stopping then
			if not ok and err ~= CustomServers.stopSentinel then
				CustomServers.reportScriptError(item.name, err)
			end
			return
		end
		if not ok and err ~= CustomServers.stopSentinel then
			CustomServers.reportScriptError(item.name, err)
		end
		if run.kind == "toggle" then
			CustomServers.setToggleVisual(serverId, item, false)
		end
		local callbacks = run.stopCallbacks
		run.stopCallbacks = {}
		for _, callback in ipairs(callbacks or {}) do
			local okCallback, callbackErr = pcall(callback)
			if not okCallback then
				CustomServers.reportScriptError(item.name, callbackErr)
			end
		end
	end

	CustomServers.startRun = function(serverId, item, kind)
		CustomServers.stopRun(item.id)
		local source = type(item.script) == "string" and item.script or ""
		if CustomServers.trim(source) == "" then
			CustomServers.reportScriptError(item.name, translateText("Empty script"))
			if kind == "toggle" then
				CustomServers.setToggleVisual(serverId, item, false)
			end
			return false
		end
		local loader = nil
		pcall(function()
			loader = loadstring
		end)
		if type(loader) ~= "function" then
			CustomServers.notify(translateText("Scripts unavailable"), translateText("This executor does not support loadstring, Lua scripts cannot run."))
			if kind == "toggle" then
				CustomServers.setToggleVisual(serverId, item, false)
			end
			return false
		end

		local run = {
			active = true,
			itemId = item.id,
			itemName = item.name,
			serverId = serverId,
			kind = kind,
			cooperative = string.find(source, "isActive", 1, true) ~= nil,
			stopCallbacks = {},
			startedAt = os.clock(),
		}
		CustomServers.runs[item.id] = run

		local stopSentinel = CustomServers.stopSentinel
		local baseTask = task
		local baseWait = baseTask.wait
		local COOPERATIVE_STOP_GRACE = 5

		local function ensureCanContinue()
			if run.active then
				return true
			end
			if not run.cooperative then
				error(stopSentinel, 0)
			end
			local stoppedAt = run.stopRequestedAt
			if not stoppedAt then
				stoppedAt = os.clock()
				run.stopRequestedAt = stoppedAt
			end
			if os.clock() - stoppedAt > COOPERATIVE_STOP_GRACE then
				error(stopSentinel, 0)
			end
			return true
		end

		local function cancelWait(seconds)
			local duration = tonumber(seconds)
			if duration == nil or duration < 0 then
				duration = 0
			end
			if not run.active then
				--// Ожидание уже в коде после цикла. Даём ему выполниться,
				--// но ограничиваем общее время на остановку.
				ensureCanContinue()
				if duration <= 0 then
					baseWait()
					ensureCanContinue()
					return 0
				end
				local started = os.clock()
				while true do
					local remaining = duration - (os.clock() - started)
					if remaining <= 0 then
						break
					end
					baseWait(math.min(0.1, remaining))
					ensureCanContinue()
				end
				ensureCanContinue()
				return duration
			end
			if duration <= 0 then
				local elapsed = baseWait()
				if not run.active then
					ensureCanContinue()
				end
				return elapsed or 0
			end
			local started = os.clock()
			while true do
				local remaining = duration - (os.clock() - started)
				if remaining <= 0 then
					break
				end
				baseWait(math.min(0.1, remaining))
				if not run.active then
					--// Для скриптов с SpleIII.isActive() не прерываем поток ошибкой:
					--// цикл сам завершится, и код после него (очистка) выполнится.
					ensureCanContinue()
					if run.cooperative then
						return os.clock() - started
					end
				end
			end
			if not run.active then
				ensureCanContinue()
			end
			return duration
		end

		local function guardThread(fn, ...)
			if not run.active then
				return
			end
			local args = table.pack(...)
			local ok, err = pcall(fn, table.unpack(args, 1, args.n))
			if not ok and err ~= stopSentinel then
				CustomServers.reportScriptError(item.name, err)
			end
		end

		local taskProxy = setmetatable({
			wait = cancelWait,
			spawn = function(fn, ...)
				if type(fn) ~= "function" then
					return baseTask.spawn(fn, ...)
				end
				return baseTask.spawn(guardThread, fn, ...)
			end,
			defer = function(fn, ...)
				if type(fn) ~= "function" then
					return baseTask.defer(fn, ...)
				end
				return baseTask.defer(guardThread, fn, ...)
			end,
			delay = function(seconds, fn, ...)
				if type(fn) ~= "function" then
					return baseTask.delay(seconds, fn, ...)
				end
				return baseTask.delay(seconds, guardThread, fn, ...)
			end,
		}, { __index = baseTask })

		local spawnProxy = function(fn, ...)
			if type(fn) ~= "function" then
				return baseTask.spawn(fn, ...)
			end
			return baseTask.spawn(guardThread, fn, ...)
		end
		local delayProxy = function(seconds, fn, ...)
			if type(fn) ~= "function" then
				return baseTask.delay(seconds, fn, ...)
			end
			return baseTask.delay(seconds, guardThread, fn, ...)
		end

		local api = {}
		api.notify = function(title, text)
			CustomServers.notify(title or "Script", text or "")
		end
		api.isActive = function()
			return run.active
		end
		api.onStop = function(callback)
			if type(callback) ~= "function" then
				return
			end
			if run.active then
				run.stopCallbacks[#run.stopCallbacks + 1] = callback
			else
				local okCallback, callbackErr = pcall(callback)
				if not okCallback then
					CustomServers.reportScriptError(item.name, callbackErr)
				end
			end
		end
		api.openServer = function(name)
			return CustomServers.openServer(name)
		end
		api.openChannel = function(channelName, serverName)
			return CustomServers.openChannel(channelName, serverName)
		end

		local wrapperPrefix = "local SpleIII,task,wait,sleep,spawn,delay=...;"
		local okCompile, compiled, compileErr = pcall(loader, wrapperPrefix .. source, "=SpleIII_CustomScript")
		if not okCompile then
			compileErr = compiled
			compiled = nil
		end
		if type(compiled) ~= "function" then
			run.active = false
			run.finished = true
			CustomServers.runs[item.id] = nil
			CustomServers.reportScriptError(item.name, compileErr or translateText("Compilation failed"))
			if kind == "toggle" then
				CustomServers.setToggleVisual(serverId, item, false)
			end
			return false
		end

		run.thread = baseTask.spawn(function()
			local ok, err = pcall(compiled, api, taskProxy, cancelWait, cancelWait, spawnProxy, delayProxy)
			CustomServers.finishRun(serverId, item, run, ok, err)
		end)
		return true
	end

	CustomServers.onToggle = function(serverId, item, state)
		if state then
			CustomServers.startRun(serverId, item, "toggle")
		else
			CustomServers.stopRun(item.id)
		end
	end

	CustomServers.onButton = function(serverId, item)
		local current = CustomServers.runs[item.id]
		if current and current.active then
			return
		end
		CustomServers.startRun(serverId, item, "button")
	end

	CustomServers.closeModal = function()
		if CustomServers.modal then
			CustomServers.modal.close()
		end
	end

	CustomServers.closeServerMenu = function()
		if CustomServers.menu then
			local menu = CustomServers.menu
			CustomServers.menu = nil
			pcall(function()
				if menu.overlay then
					menu.overlay:Destroy()
				end
				if menu.frame then
					menu.frame:Destroy()
				end
			end)
		end
	end

	CustomServers.createModal = function(title, width, height)
		CustomServers.closeServerMenu()
		CustomServers.closeModal()
		local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		local overlay = Instance.new("Frame")
		overlay.Name = "SpleIIICustomModalOverlay"
		overlay.Parent = Discord
		overlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
		overlay.BackgroundTransparency = 0.5
		overlay.BorderSizePixel = 0
		overlay.Position = UDim2.new(0, 0, 0, 0)
		overlay.Size = UDim2.new(1, 0, 1, 0)
		overlay.Active = true
		overlay.ZIndex = 50000
		pcall(function()
			overlay:SetAttribute("SpleIII_NoTheme", true)
		end)

		local dialog = Instance.new("Frame")
		dialog.Name = "Dialog"
		dialog.Parent = overlay
		dialog.AnchorPoint = Vector2.new(0.5, 0.5)
		dialog.Position = UDim2.new(0.5, 0, 0.5, 0)
		dialog.Size = UDim2.new(0, width, 0, height)
		dialog.BackgroundColor3 = Color3.fromRGB(47, 49, 54)
		dialog.BorderSizePixel = 0
		dialog.ZIndex = 50001
		setThemedColor(dialog, "BackgroundColor3", Color3.fromRGB(47, 49, 54))
		local dialogCorner = Instance.new("UICorner")
		dialogCorner.CornerRadius = UDim.new(0, 12)
		dialogCorner.Parent = dialog

		local scale = math.min(1, (viewport.X - 24) / width, (viewport.Y - 24) / height)
		if scale < 1 then
			local uiScale = Instance.new("UIScale")
			uiScale.Scale = math.max(0.35, scale)
			uiScale.Parent = dialog
		end

		local titleLabel = Instance.new("TextLabel")
		titleLabel.Name = "Title"
		titleLabel.Parent = dialog
		titleLabel.BackgroundTransparency = 1
		titleLabel.Position = UDim2.new(0, 16, 0, 10)
		titleLabel.Size = UDim2.new(1, -58, 0, 26)
		titleLabel.Font = Enum.Font.GothamSemibold
		titleLabel.Text = title
		titleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
		titleLabel.TextSize = 16
		titleLabel.TextXAlignment = Enum.TextXAlignment.Left
		setThemedColor(titleLabel, "TextColor3", Color3.fromRGB(255, 255, 255))

		local closeBtn = CustomServers.makeButton(dialog, "×", "ghost")
		closeBtn.Position = UDim2.new(1, -40, 0, 8)
		closeBtn.Size = UDim2.new(0, 28, 0, 28)
		closeBtn.TextSize = 18

		local modal = {
			overlay = overlay,
			dialog = dialog,
			titleLabel = titleLabel,
			width = width,
			height = height,
		}
		modal.close = function()
			if CustomServers.modal == modal then
				CustomServers.modal = nil
			end
			pcall(function()
				overlay:Destroy()
			end)
		end
		modal.setError = function(text)
			if modal.errorLabel and modal.errorLabel.Parent then
				modal.errorLabel.Text = text or ""
			end
		end
		closeBtn.MouseButton1Click:Connect(function()
			modal.close()
		end)
		CustomServers.modal = modal
		return modal
	end

	CustomServers.makeButton = function(parent, text, kind)
		local btn = Instance.new("TextButton")
		btn.Parent = parent
		btn.AutoButtonColor = false
		btn.BorderSizePixel = 0
		btn.Font = Enum.Font.Gotham
		btn.Text = text
		btn.TextSize = 14
		btn.TextColor3 = Color3.fromRGB(255, 255, 255)
		btn.BackgroundColor3 = Color3.fromRGB(54, 57, 63)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = btn
		local palettes = {
			primary = { Color3.fromRGB(114, 137, 228), Color3.fromRGB(103, 123, 196) },
			secondary = { Color3.fromRGB(54, 57, 63), Color3.fromRGB(64, 68, 73) },
			danger = { Color3.fromRGB(240, 71, 71), Color3.fromRGB(210, 58, 58) },
			ghost = { Color3.fromRGB(47, 49, 54), Color3.fromRGB(57, 60, 67) },
		}
		local palette = palettes[kind] or palettes.secondary
		setThemedColor(btn, "BackgroundColor3", palette[1])
		setThemedColor(btn, "TextColor3", Color3.fromRGB(255, 255, 255))
		btn.MouseEnter:Connect(function()
			setThemedColor(btn, "BackgroundColor3", palette[2])
		end)
		btn.MouseLeave:Connect(function()
			setThemedColor(btn, "BackgroundColor3", palette[1])
		end)
		return btn
	end

	CustomServers.makeInput = function(parent, x, y, width, height, placeholder, multiline)
		local outer = Instance.new("Frame")
		outer.Name = "InputFrame"
		outer.Parent = parent
		outer.Position = UDim2.new(0, x, 0, y)
		outer.Size = UDim2.new(0, width, 0, height)
		outer.BackgroundColor3 = Color3.fromRGB(37, 40, 43)
		outer.BorderSizePixel = 0
		setThemedColor(outer, "BackgroundColor3", Color3.fromRGB(37, 40, 43))
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = outer
		local box = Instance.new("TextBox")
		box.Name = "Input"
		box.Parent = outer
		box.BackgroundTransparency = 1
		box.BorderSizePixel = 0
		box.ClearTextOnFocus = false
		box.Font = multiline and Enum.Font.Code or Enum.Font.Gotham
		box.PlaceholderColor3 = Color3.fromRGB(114, 118, 125)
		box.PlaceholderText = translateText(placeholder or "")
		box.Text = ""
		box.TextColor3 = Color3.fromRGB(255, 255, 255)
		box.TextSize = multiline and 13 or 14
		box.TextXAlignment = Enum.TextXAlignment.Left
		box.TextYAlignment = multiline and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center
		if multiline then
			pcall(function()
				box.MultiLine = true
			end)
			pcall(function()
				box.TextWrapped = true
			end)
			box.Position = UDim2.new(0, 10, 0, 8)
			box.Size = UDim2.new(1, -20, 1, -16)
		else
			box.Position = UDim2.new(0, 10, 0, 0)
			box.Size = UDim2.new(1, -20, 1, 0)
		end
		pcall(function()
			box:SetAttribute("SpleIII_NoLang", true)
		end)
		setThemedColor(box, "TextColor3", Color3.fromRGB(255, 255, 255))
		box.Focused:Connect(function()
			setThemedColor(outer, "BackgroundColor3", Color3.fromRGB(48, 51, 57))
		end)
		box.FocusLost:Connect(function()
			setThemedColor(outer, "BackgroundColor3", Color3.fromRGB(37, 40, 43))
		end)
		return box, outer
	end

	CustomServers.addTextLabel = function(parent, x, y, width, height, text, size, alignment)
		local label = Instance.new("TextLabel")
		label.Parent = parent
		label.BackgroundTransparency = 1
		label.Position = UDim2.new(0, x, 0, y)
		label.Size = UDim2.new(0, width, 0, height)
		label.Font = Enum.Font.Gotham
		label.Text = text or ""
		label.TextColor3 = Color3.fromRGB(255, 255, 255)
		label.TextSize = size or 14
		label.TextXAlignment = alignment or Enum.TextXAlignment.Left
		label.TextYAlignment = Enum.TextYAlignment.Center
		setThemedColor(label, "TextColor3", Color3.fromRGB(255, 255, 255))
		return label
	end

	CustomServers.openConfirmModal = function(title, message, confirmText, onConfirm)
		local modal = CustomServers.createModal(title, 440, 210)
		local messageLabel = Instance.new("TextLabel")
		messageLabel.Parent = modal.dialog
		messageLabel.BackgroundTransparency = 1
		messageLabel.Position = UDim2.new(0, 16, 0, 52)
		messageLabel.Size = UDim2.new(1, -32, 0, 56)
		messageLabel.Font = Enum.Font.Gotham
		messageLabel.Text = message
		messageLabel.TextColor3 = Color3.fromRGB(184, 186, 189)
		messageLabel.TextSize = 14
		messageLabel.TextWrapped = true
		messageLabel.TextXAlignment = Enum.TextXAlignment.Left
		messageLabel.TextYAlignment = Enum.TextYAlignment.Top
		setThemedColor(messageLabel, "TextColor3", Color3.fromRGB(184, 186, 189))
		local cancelBtn = CustomServers.makeButton(modal.dialog, "Cancel", "secondary")
		cancelBtn.Position = UDim2.new(1, -16 - 130 - 10 - 120, 0, 160)
		cancelBtn.Size = UDim2.new(0, 120, 0, 34)
		cancelBtn.MouseButton1Click:Connect(function()
			modal.close()
		end)
		local confirmBtn = CustomServers.makeButton(modal.dialog, confirmText or "Delete", "danger")
		confirmBtn.Position = UDim2.new(1, -16 - 130, 0, 160)
		confirmBtn.Size = UDim2.new(0, 130, 0, 34)
		confirmBtn.MouseButton1Click:Connect(function()
			modal.close()
			if onConfirm then
				onConfirm()
			end
		end)
		return modal
	end

	CustomServers.openCreateServerModal = function()
		local modal = CustomServers.createModal("New server", 440, 228)
		CustomServers.addTextLabel(modal.dialog, 16, 50, 408, 20, "Server name", 13)
		local nameBox = CustomServers.makeInput(modal.dialog, 16, 76, 408, 38, "e.g. Auto-farm", false)
		local errorLabel = Instance.new("TextLabel")
		errorLabel.Parent = modal.dialog
		errorLabel.BackgroundTransparency = 1
		errorLabel.Position = UDim2.new(0, 16, 0, 120)
		errorLabel.Size = UDim2.new(1, -32, 0, 20)
		errorLabel.Font = Enum.Font.Gotham
		errorLabel.Text = ""
		errorLabel.TextColor3 = Color3.fromRGB(240, 71, 71)
		errorLabel.TextSize = 13
		errorLabel.TextXAlignment = Enum.TextXAlignment.Left
		setThemedColor(errorLabel, "TextColor3", Color3.fromRGB(240, 71, 71))
		modal.errorLabel = errorLabel
		if type(writefile) ~= "function" then
			local warnLabel = CustomServers.addTextLabel(modal.dialog, 16, 142, 408, 18, "File saving is unavailable: servers will reset after restart.", 12)
			warnLabel.TextColor3 = Color3.fromRGB(184, 186, 189)
			setThemedColor(warnLabel, "TextColor3", Color3.fromRGB(184, 186, 189))
		end
		local cancelBtn = CustomServers.makeButton(modal.dialog, "Cancel", "secondary")
		cancelBtn.Position = UDim2.new(1, -16 - 110 - 10 - 140, 0, 178)
		cancelBtn.Size = UDim2.new(0, 110, 0, 34)
		cancelBtn.MouseButton1Click:Connect(function()
			modal.close()
		end)
		local createBtn = CustomServers.makeButton(modal.dialog, "Create", "primary")
		createBtn.Position = UDim2.new(1, -16 - 140, 0, 178)
		createBtn.Size = UDim2.new(0, 140, 0, 34)
		local function submit()
			local name = CustomServers.trim(nameBox.Text)
			if name == "" then
				modal.setError("Enter server name")
				return
			end
			if #name > 48 then
				modal.setError("Server name is too long")
				return
			end
			if CustomServers.nameExists(name, nil) then
				modal.setError("Server with this name already exists")
				return
			end
			local list = CustomServers.ensureConfig()
			local cfg = {
				id = CustomServers.generateId("server"),
				name = name,
				items = {},
			}
			list[#list + 1] = cfg
			saveConfig()
			modal.close()
			local ok, err = pcall(CustomServers.buildCustomServer, cfg, #list)
			if not ok then
				CustomServers.notify(translateText("Script error"), tostring(err))
				return
			end
			local entry = CustomServers.customEntries[cfg.id]
			if entry then
				CustomServers.selectEntry(entry)
			end
			CustomServers.updateRail()
		end
		createBtn.MouseButton1Click:Connect(submit)
		nameBox.FocusLost:Connect(function(enterPressed)
			if enterPressed then
				submit()
			end
		end)
		return modal
	end

	CustomServers.openRenameServerModal = function(serverId)
		local cfg = CustomServers.findServer(serverId)
		if not cfg then
			return
		end
		local modal = CustomServers.createModal("Rename server", 440, 228)
		CustomServers.addTextLabel(modal.dialog, 16, 50, 408, 20, "Server name", 13)
		local nameBox = CustomServers.makeInput(modal.dialog, 16, 76, 408, 38, "Server name", false)
		nameBox.Text = cfg.name
		local errorLabel = Instance.new("TextLabel")
		errorLabel.Parent = modal.dialog
		errorLabel.BackgroundTransparency = 1
		errorLabel.Position = UDim2.new(0, 16, 0, 120)
		errorLabel.Size = UDim2.new(1, -32, 0, 20)
		errorLabel.Font = Enum.Font.Gotham
		errorLabel.Text = ""
		errorLabel.TextColor3 = Color3.fromRGB(240, 71, 71)
		errorLabel.TextSize = 13
		errorLabel.TextXAlignment = Enum.TextXAlignment.Left
		setThemedColor(errorLabel, "TextColor3", Color3.fromRGB(240, 71, 71))
		modal.errorLabel = errorLabel
		local cancelBtn = CustomServers.makeButton(modal.dialog, "Cancel", "secondary")
		cancelBtn.Position = UDim2.new(1, -16 - 110 - 10 - 140, 0, 178)
		cancelBtn.Size = UDim2.new(0, 110, 0, 34)
		cancelBtn.MouseButton1Click:Connect(function()
			modal.close()
		end)
		local saveBtn = CustomServers.makeButton(modal.dialog, "Save", "primary")
		saveBtn.Position = UDim2.new(1, -16 - 140, 0, 178)
		saveBtn.Size = UDim2.new(0, 140, 0, 34)
		local function submit()
			local name = CustomServers.trim(nameBox.Text)
			if name == "" then
				modal.setError("Enter server name")
				return
			end
			if #name > 48 then
				modal.setError("Server name is too long")
				return
			end
			if CustomServers.nameExists(name, serverId) then
				modal.setError("Server with this name already exists")
				return
			end
			cfg.name = name
			saveConfig()
			modal.close()
			CustomServers.rebuildCustomServer(serverId)
		end
		saveBtn.MouseButton1Click:Connect(submit)
		nameBox.FocusLost:Connect(function(enterPressed)
			if enterPressed then
				submit()
			end
		end)
		return modal
	end

	CustomServers.deleteServer = function(serverId)
		local cfg = CustomServers.findServer(serverId)
		if not cfg then
			return
		end
		CustomServers.stopServerRuns(serverId)
		local list = CustomServers.ensureConfig()
		for index, item in ipairs(list) do
			if item.id == serverId then
				table.remove(list, index)
				break
			end
		end
		saveConfig()
		local entry = CustomServers.customEntries[serverId]
		if entry then
			CustomServers.stopServerRuns(serverId)
			CustomServers.channelContents[serverId] = nil
			CustomServers.unregisterServer(entry)
			if entry.button then
				entry.button:Destroy()
			end
			if entry.frame then
				entry.frame:Destroy()
			end
		end
		if CustomServers.selectedEntry == nil then
			CustomServers.selectFallback()
		end
		CustomServers.updateRail()
	end

	CustomServers.openServerMenu = function(entry)
		if not entry or not entry.button or not entry.button.Parent then
			return
		end
		hideServerTooltip()
		CustomServers.closeModal()
		CustomServers.closeServerMenu()
		local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		local overlay = Instance.new("TextButton")
		overlay.Name = "SpleIIIServerMenuCatcher"
		overlay.Parent = Discord
		overlay.BackgroundTransparency = 1
		overlay.Text = ""
		overlay.AutoButtonColor = false
		overlay.Size = UDim2.new(1, 0, 1, 0)
		overlay.Position = UDim2.new(0, 0, 0, 0)
		overlay.ZIndex = 49990
		overlay.Active = true
		pcall(function()
			overlay:SetAttribute("SpleIII_NoTheme", true)
		end)

		local menuWidth = 196
		local custom = entry.custom and entry.id ~= nil
		local menuHeight = custom and 82 or 68
		local menu = Instance.new("Frame")
		menu.Name = "SpleIIIServerMenu"
		menu.Parent = Discord
		menu.BackgroundColor3 = Color3.fromRGB(32, 34, 37)
		menu.BorderSizePixel = 0
		menu.ZIndex = 49991
		menu.Size = UDim2.new(0, menuWidth, 0, menuHeight)
		setThemedColor(menu, "BackgroundColor3", Color3.fromRGB(32, 34, 37))
		local menuCorner = Instance.new("UICorner")
		menuCorner.CornerRadius = UDim.new(0, 8)
		menuCorner.Parent = menu

		local serverButton = entry.button
		local absPos = serverButton.AbsolutePosition
		local absSize = serverButton.AbsoluteSize
		local posX = absPos.X + absSize.X + 8
		local posY = absPos.Y
		if posX + menuWidth > viewport.X - 4 then
			posX = math.max(4, absPos.X - menuWidth - 8)
		end
		posY = math.clamp(posY, 4, math.max(4, viewport.Y - menuHeight - 4))
		menu.Position = UDim2.new(0, posX, 0, posY)

		overlay.MouseButton1Click:Connect(function()
			CustomServers.closeServerMenu()
		end)
		pcall(function()
			overlay.MouseButton2Click:Connect(function()
				CustomServers.closeServerMenu()
			end)
		end)

		if custom then
			local renameBtn = CustomServers.makeButton(menu, "Rename", "ghost")
			renameBtn.Position = UDim2.new(0, 6, 0, 6)
			renameBtn.Size = UDim2.new(1, -12, 0, 32)
			renameBtn.TextXAlignment = Enum.TextXAlignment.Left
			renameBtn.MouseButton1Click:Connect(function()
				CustomServers.closeServerMenu()
				CustomServers.openRenameServerModal(entry.id)
			end)
			local deleteBtn = CustomServers.makeButton(menu, "Delete server", "ghost")
			deleteBtn.Position = UDim2.new(0, 6, 0, 42)
			deleteBtn.Size = UDim2.new(1, -12, 0, 32)
			deleteBtn.TextColor3 = Color3.fromRGB(240, 71, 71)
			deleteBtn.TextXAlignment = Enum.TextXAlignment.Left
			setThemedColor(deleteBtn, "TextColor3", Color3.fromRGB(240, 71, 71))
			deleteBtn.MouseButton1Click:Connect(function()
				CustomServers.closeServerMenu()
				CustomServers.openConfirmModal(
					"Delete server?",
					"All elements and scripts of this server will be deleted.",
					"Delete",
					function()
						CustomServers.deleteServer(entry.id)
					end
				)
			end)
		else
			local titleLabel = CustomServers.addTextLabel(menu, 12, 8, menuWidth - 24, 20, "Built-in server", 13)
			titleLabel.Font = Enum.Font.GothamSemibold
			local hintLabel = CustomServers.addTextLabel(menu, 12, 30, menuWidth - 24, 28, "Cannot be changed or deleted", 11)
			hintLabel.TextColor3 = Color3.fromRGB(114, 118, 125)
			hintLabel.TextWrapped = true
			setThemedColor(hintLabel, "TextColor3", Color3.fromRGB(114, 118, 125))
		end

		CustomServers.menu = {
			overlay = overlay,
			frame = menu,
		}
	end

	CustomServers.presets = {
		{
			id = "toggle_loop",
			label = "Toggle: loop",
			type = "toggle",
			script = [=[-- Код переключателя: работает, пока тумблер включён.
while SpleIII.isActive() do
	-- действие каждый тик
	task.wait()
end
-- Код после цикла выполнится при выключении тумблера:
-- здесь можно вернуть объект, отключить соединения и т.п.]=],
		},
		{
			id = "toggle_delay",
			label = "Toggle: delay",
			type = "toggle",
			script = [=[-- Код переключателя с задержкой: действие раз в 0.5 сек.
while SpleIII.isActive() do
	-- действие
	task.wait(0.5)
end]=],
		},
		{
			id = "bind_key",
			label = "Bind: key",
			type = "toggle",
			script = [=[-- Бинд на клавишу: замени KeyCode.E на нужную клавишу.
local UserInputService = game:GetService("UserInputService")
local keybind = Enum.KeyCode.E
local connection = UserInputService.InputBegan:Connect(function(input, processed)
	if processed or input.KeyCode ~= keybind then
		return
	end
	-- действие при нажатии клавиши
end)

SpleIII.onStop(function()
	connection:Disconnect()
end)

while SpleIII.isActive() do
	task.wait()
end]=],
		},
		{
			id = "bind_mouse",
			label = "Bind: mouse",
			type = "toggle",
			script = [=[-- Бинд на кнопку мыши: MouseButton1 — ЛКМ, MouseButton2 — ПКМ.
local UserInputService = game:GetService("UserInputService")
local mouseButton = Enum.UserInputType.MouseButton2
local connection = UserInputService.InputBegan:Connect(function(input, processed)
	if processed or input.UserInputType ~= mouseButton then
		return
	end
	-- действие при нажатии кнопки мыши
end)

SpleIII.onStop(function()
	connection:Disconnect()
end)

while SpleIII.isActive() do
	task.wait()
end]=],
		},
		{
			id = "button",
			label = "Button: one-shot",
			type = "button",
			script = [=[-- Код кнопки: выполняется один раз по нажатию.
print("Кнопка нажата")]=],
		},
		{
			id = "notify",
			label = "UI notification",
			type = "button",
			script = [=[-- Показать уведомление интерфейса.
SpleIII.notify("Готово", "Действие выполнено")]=],
		},
		{
			id = "open_channel",
			label = "Open UI channel",
			type = "button",
			script = [=[-- Открыть вкладку UI по названию. Второй аргумент — имя сервера (необязательно).
SpleIII.openChannel("WallHack")]=],
		},
		{
			id = "cleanup",
			label = "Cleanup on stop",
			type = "toggle",
			script = [=[-- Очистка при выключении тумблера или остановке скрипта.
local connection = game:GetService("RunService").Heartbeat:Connect(function()
	-- действие каждый кадр
end)

SpleIII.onStop(function()
	connection:Disconnect()
end)

while SpleIII.isActive() do
	task.wait()
end]=],
		},
	}

	CustomServers.findPreset = function(presetId)
		for _, preset in ipairs(CustomServers.presets) do
			if preset.id == presetId then
				return preset
			end
		end
		return nil
	end

	CustomServers.defaultTemplateForType = function(moduleType)
		return moduleType == "button" and "button" or "toggle_loop"
	end

	CustomServers.openChooseModuleModal = function(serverId, returnToEditor)
		local cfg = CustomServers.findServer(serverId)
		if not cfg then
			return
		end
		local modal = CustomServers.createModal("Choose module", 520, 440)
		local hint = CustomServers.addTextLabel(modal.dialog, 16, 46, 488, 20, "Select a module type — base code will be inserted.", 12)
		hint.TextColor3 = Color3.fromRGB(184, 186, 189)
		setThemedColor(hint, "TextColor3", Color3.fromRGB(184, 186, 189))

		local list = Instance.new("ScrollingFrame")
		list.Name = "ModuleList"
		list.Parent = modal.dialog
		list.Position = UDim2.new(0, 16, 0, 76)
		list.Size = UDim2.new(0, 488, 0, 292)
		list.BackgroundTransparency = 1
		list.BorderSizePixel = 0
		list.CanvasSize = UDim2.new(0, 0, 0, 0)
		list.ScrollBarThickness = 4
		list.ScrollBarImageColor3 = Color3.fromRGB(114, 118, 125)
		local listLayout = Instance.new("UIListLayout")
		listLayout.Parent = list
		listLayout.SortOrder = Enum.SortOrder.LayoutOrder
		listLayout.Padding = UDim.new(0, 6)
		local function refreshListCanvas()
			list.CanvasSize = UDim2.new(0, 0, 0, math.max(0, math.ceil(listLayout.AbsoluteContentSize.Y) + 4))
		end
		listLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(refreshListCanvas)

		for index, preset in ipairs(CustomServers.presets) do
			local row = Instance.new("TextButton")
			row.Name = "ModuleOption"
			row.Parent = list
			row.LayoutOrder = index
			row.AutoButtonColor = false
			row.BorderSizePixel = 0
			row.Text = ""
			row.Size = UDim2.new(1, -8, 0, 42)
			row.BackgroundColor3 = Color3.fromRGB(37, 40, 43)
			setThemedColor(row, "BackgroundColor3", Color3.fromRGB(37, 40, 43))
			local rowCorner = Instance.new("UICorner")
			rowCorner.CornerRadius = UDim.new(0, 6)
			rowCorner.Parent = row

			local label = Instance.new("TextLabel")
			label.Parent = row
			label.BackgroundTransparency = 1
			label.Position = UDim2.new(0, 12, 0, 0)
			label.Size = UDim2.new(1, -130, 1, 0)
			label.Font = Enum.Font.Gotham
			label.Text = preset.label
			label.TextColor3 = Color3.fromRGB(255, 255, 255)
			label.TextSize = 13
			label.TextXAlignment = Enum.TextXAlignment.Left
			setThemedColor(label, "TextColor3", Color3.fromRGB(255, 255, 255))

			local typeLabel = Instance.new("TextLabel")
			typeLabel.Parent = row
			typeLabel.BackgroundTransparency = 1
			typeLabel.Position = UDim2.new(1, -110, 0, 0)
			typeLabel.Size = UDim2.new(0, 98, 1, 0)
			typeLabel.Font = Enum.Font.Gotham
			typeLabel.Text = preset.type == "button" and "Button" or "Toggle"
			typeLabel.TextColor3 = Color3.fromRGB(114, 118, 125)
			typeLabel.TextSize = 12
			typeLabel.TextXAlignment = Enum.TextXAlignment.Right
			setThemedColor(typeLabel, "TextColor3", Color3.fromRGB(114, 118, 125))

			row.MouseEnter:Connect(function()
				setThemedColor(row, "BackgroundColor3", Color3.fromRGB(48, 51, 57))
			end)
			row.MouseLeave:Connect(function()
				setThemedColor(row, "BackgroundColor3", Color3.fromRGB(37, 40, 43))
			end)
			row.MouseButton1Click:Connect(function()
				modal.close()
				CustomServers.openItemEditor(serverId, nil, returnToEditor, preset)
			end)
		end
		refreshListCanvas()
		task.defer(refreshListCanvas)

		local cancelBtn = CustomServers.makeButton(modal.dialog, "Cancel", "secondary")
		cancelBtn.Position = UDim2.new(1, -16 - 120, 0, 382)
		cancelBtn.Size = UDim2.new(0, 120, 0, 34)
		cancelBtn.MouseButton1Click:Connect(function()
			modal.close()
			if returnToEditor then
				CustomServers.openServerEditor(serverId)
			end
		end)
		return modal
	end

	CustomServers.openItemEditor = function(serverId, itemId, returnToEditor, preset)
		local cfg = CustomServers.findServer(serverId)
		if not cfg then
			return
		end
		local existing = itemId and CustomServers.findItem(cfg, itemId) or nil
		local modal = CustomServers.createModal(existing and "Edit element" or "New element", 600, 432)

		local selectedType = existing and existing.type or (preset and preset.type) or "toggle"
		local activeTemplate = existing and (existing.template or CustomServers.defaultTemplateForType(existing.type))
			or (preset and preset.id)
			or CustomServers.defaultTemplateForType(selectedType)
		local typeLabel = CustomServers.addTextLabel(modal.dialog, 16, 44, 44, 28, "Type:", 14)
		local buttonTypeBtn = CustomServers.makeButton(modal.dialog, "Button", "secondary")
		buttonTypeBtn.Position = UDim2.new(0, 62, 0, 44)
		buttonTypeBtn.Size = UDim2.new(0, 100, 0, 28)
		buttonTypeBtn.TextSize = 13
		local toggleTypeBtn = CustomServers.makeButton(modal.dialog, "Toggle", "secondary")
		toggleTypeBtn.Position = UDim2.new(0, 170, 0, 44)
		toggleTypeBtn.Size = UDim2.new(0, 100, 0, 28)
		toggleTypeBtn.TextSize = 13

		local function refreshTypeButtons()
			if selectedType == "button" then
				setThemedColor(buttonTypeBtn, "BackgroundColor3", Color3.fromRGB(114, 137, 228))
				setThemedColor(toggleTypeBtn, "BackgroundColor3", Color3.fromRGB(54, 57, 63))
			else
				setThemedColor(buttonTypeBtn, "BackgroundColor3", Color3.fromRGB(54, 57, 63))
				setThemedColor(toggleTypeBtn, "BackgroundColor3", Color3.fromRGB(114, 137, 228))
			end
		end
		local function changeType(moduleType)
			selectedType = moduleType
			local currentPreset = CustomServers.findPreset(activeTemplate)
			if not currentPreset or currentPreset.type ~= selectedType then
				activeTemplate = CustomServers.defaultTemplateForType(selectedType)
			end
			refreshTypeButtons()
		end
		refreshTypeButtons()
		buttonTypeBtn.MouseButton1Click:Connect(function()
			changeType("button")
		end)
		toggleTypeBtn.MouseButton1Click:Connect(function()
			changeType("toggle")
		end)

		local nameBox = CustomServers.makeInput(modal.dialog, 16, 78, 568, 34, "Element name", false)
		nameBox.Text = existing and existing.name or ""

		CustomServers.addTextLabel(modal.dialog, 16, 118, 568, 18, "Code pieces (click to insert):", 12)

		--// Редактор кода со своей прокруткой: TextBox растягивается по высоте
		--// текста, а ScrollingFrame даёт листать длинный скрипт.
		local editorViewport = Instance.new("ScrollingFrame")
		editorViewport.Name = "ScriptEditor"
		editorViewport.Parent = modal.dialog
		editorViewport.Position = UDim2.new(0, 16, 0, 232)
		editorViewport.Size = UDim2.new(0, 568, 0, 118)
		editorViewport.BackgroundColor3 = Color3.fromRGB(37, 40, 43)
		editorViewport.BorderSizePixel = 0
		editorViewport.ClipsDescendants = true
		editorViewport.Active = true
		editorViewport.ScrollingEnabled = true
		editorViewport.ScrollBarThickness = 6
		editorViewport.ScrollBarImageColor3 = Color3.fromRGB(114, 118, 125)
		editorViewport.ScrollBarImageTransparency = 0
		editorViewport.CanvasSize = UDim2.new(0, 0, 0, 118)
		setThemedColor(editorViewport, "BackgroundColor3", Color3.fromRGB(37, 40, 43))
		local editorCorner = Instance.new("UICorner")
		editorCorner.CornerRadius = UDim.new(0, 8)
		editorCorner.Parent = editorViewport

		local scriptBox = Instance.new("TextBox")
		scriptBox.Name = "Input"
		scriptBox.Parent = editorViewport
		scriptBox.BackgroundTransparency = 1
		scriptBox.BorderSizePixel = 0
		scriptBox.ClearTextOnFocus = false
		scriptBox.Font = Enum.Font.Code
		scriptBox.PlaceholderColor3 = Color3.fromRGB(114, 118, 125)
		scriptBox.PlaceholderText = translateText("Write Lua code or insert a code piece above")
		scriptBox.Text = existing and existing.script or (preset and preset.script) or ""
		scriptBox.TextColor3 = Color3.fromRGB(255, 255, 255)
		scriptBox.TextSize = 13
		scriptBox.TextXAlignment = Enum.TextXAlignment.Left
		scriptBox.TextYAlignment = Enum.TextYAlignment.Top
		scriptBox.Position = UDim2.new(0, 10, 0, 8)
		scriptBox.Size = UDim2.new(1, -28, 0, 102)
		pcall(function()
			scriptBox.MultiLine = true
		end)
		pcall(function()
			scriptBox.TextWrapped = true
		end)
		pcall(function()
			scriptBox:SetAttribute("SpleIII_NoLang", true)
		end)
		setThemedColor(scriptBox, "TextColor3", Color3.fromRGB(255, 255, 255))

		local function updateEditorCanvas()
			local viewportWidth = editorViewport.AbsoluteSize.X
			if viewportWidth <= 0 then
				viewportWidth = 568
			end
			local viewportHeight = editorViewport.AbsoluteSize.Y
			if viewportHeight <= 0 then
				viewportHeight = 118
			end
			local textWidth = math.max(80, viewportWidth - 28)
			local text = scriptBox.Text or ""
			local measured = 0
			local ok, bounds = pcall(function()
				return TextService:GetTextBoundsAsync({
					Text = text ~= "" and text or " ",
					Font = Enum.Font.Code,
					Size = 13,
					Width = textWidth,
				})
			end)
			if ok and typeof(bounds) == "Vector2" then
				measured = bounds.Y
			else
				local lines = 1
				for _ in string.gmatch(text, "\n") do
					lines = lines + 1
				end
				measured = lines * 16
			end
			local contentHeight = math.max(viewportHeight, math.ceil(measured) + 20)
			local boxHeight = math.max(viewportHeight - 16, math.ceil(measured) + 4)
			scriptBox.Size = UDim2.new(1, -28, 0, boxHeight)
			editorViewport.CanvasSize = UDim2.new(0, 0, 0, contentHeight)
			local maxScroll = math.max(0, contentHeight - viewportHeight)
			if editorViewport.CanvasPosition.Y > maxScroll then
				editorViewport.CanvasPosition = Vector2.new(0, maxScroll)
			end
		end
		scriptBox:GetPropertyChangedSignal("Text"):Connect(updateEditorCanvas)
		editorViewport:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateEditorCanvas)
		scriptBox.Focused:Connect(function()
			setThemedColor(editorViewport, "BackgroundColor3", Color3.fromRGB(48, 51, 57))
		end)
		scriptBox.FocusLost:Connect(function()
			setThemedColor(editorViewport, "BackgroundColor3", Color3.fromRGB(37, 40, 43))
		end)
		updateEditorCanvas()
		task.defer(updateEditorCanvas)
		local function baseScriptText()
			local template = CustomServers.findPreset(activeTemplate)
				or CustomServers.findPreset(CustomServers.defaultTemplateForType(selectedType))
			return template and template.script or ""
		end
		local function insertSnippet(snippetText)
			local current = scriptBox.Text or ""
			local cursor = #current + 1
			pcall(function()
				local pos = scriptBox.CursorPosition
				if type(pos) == "number" then
					cursor = pos
				end
			end)
			if cursor < 1 then
				cursor = 1
			end
			if cursor > #current + 1 then
				cursor = #current + 1
			end
			local before = string.sub(current, 1, cursor - 1)
			local after = string.sub(current, cursor)
			local prefix = ""
			if before ~= "" and not string.match(before, "\n$") then
				prefix = "\n"
			end
			local suffix = ""
			if after ~= "" and not string.match(after, "^\n") then
				suffix = "\n"
			end
			local newText = before .. prefix .. snippetText .. suffix .. after
			scriptBox.Text = newText
			updateEditorCanvas()
			task.defer(updateEditorCanvas)
			pcall(function()
				scriptBox.CursorPosition = #before + #prefix + #snippetText + #suffix + 1
			end)
		end
		local snippetButtons = {}
		for index, codePiece in ipairs(CustomServers.presets) do
			local rowIndex = math.floor((index - 1) / 3)
			local columnIndex = (index - 1) % 3
			local snippetBtn = CustomServers.makeButton(modal.dialog, codePiece.label, "secondary")
			snippetBtn.Position = UDim2.new(0, 16 + columnIndex * 193, 0, 140 + rowIndex * 30)
			snippetBtn.Size = UDim2.new(0, 185, 0, 26)
			snippetBtn.TextSize = 12
			snippetBtn.MouseButton1Click:Connect(function()
				insertSnippet(codePiece.script)
			end)
			snippetButtons[#snippetButtons + 1] = snippetBtn
		end

		local errorLabel = Instance.new("TextLabel")
		errorLabel.Parent = modal.dialog
		errorLabel.BackgroundTransparency = 1
		errorLabel.Position = UDim2.new(0, 16, 0, 356)
		errorLabel.Size = UDim2.new(1, -32, 0, 18)
		errorLabel.Font = Enum.Font.Gotham
		errorLabel.Text = ""
		errorLabel.TextColor3 = Color3.fromRGB(240, 71, 71)
		errorLabel.TextSize = 13
		errorLabel.TextXAlignment = Enum.TextXAlignment.Left
		setThemedColor(errorLabel, "TextColor3", Color3.fromRGB(240, 71, 71))
		modal.errorLabel = errorLabel

		local resetBtn = CustomServers.makeButton(modal.dialog, "Reset", "secondary")
		resetBtn.Position = UDim2.new(0, 16, 0, 378)
		resetBtn.Size = UDim2.new(0, 120, 0, 34)
		resetBtn.MouseButton1Click:Connect(function()
			scriptBox.Text = baseScriptText()
			pcall(function()
				scriptBox.CursorPosition = 1
			end)
			editorViewport.CanvasPosition = Vector2.new(0, 0)
			updateEditorCanvas()
			modal.setError("")
		end)

		local cancelBtn = CustomServers.makeButton(modal.dialog, "Cancel", "secondary")
		cancelBtn.Position = UDim2.new(1, -16 - 100 - 10 - 130, 0, 378)
		cancelBtn.Size = UDim2.new(0, 100, 0, 34)
		cancelBtn.MouseButton1Click:Connect(function()
			modal.close()
			if returnToEditor then
				CustomServers.openServerEditor(serverId)
			end
		end)
		local saveBtn = CustomServers.makeButton(modal.dialog, "Save", "primary")
		saveBtn.Position = UDim2.new(1, -16 - 130, 0, 378)
		saveBtn.Size = UDim2.new(0, 130, 0, 34)
		local function submit()
			local name = CustomServers.trim(nameBox.Text)
			if name == "" then
				modal.setError("Enter element name")
				return
			end
			if #name > 48 then
				modal.setError("Element name is too long")
				return
			end
			for _, other in ipairs(cfg.items) do
				if other.id ~= itemId and string.lower(other.name) == string.lower(name) then
					modal.setError("Element with this name already exists")
					return
				end
			end
			local scriptText = scriptBox.Text or ""
			if CustomServers.trim(scriptText) == "" then
				modal.setError("Enter script code")
				return
			end
			if existing then
				existing.type = selectedType
				existing.name = name
				existing.script = scriptText
				existing.template = activeTemplate
			else
				cfg.items[#cfg.items + 1] = {
					id = CustomServers.generateId("item"),
					type = selectedType,
					name = name,
					script = scriptText,
					template = activeTemplate,
				}
			end
			saveConfig()
			modal.close()
			CustomServers.rebuildCustomServer(serverId)
			if returnToEditor then
				CustomServers.openServerEditor(serverId)
			end
		end
		saveBtn.MouseButton1Click:Connect(submit)
		return modal
	end

	CustomServers.openServerEditor = function(serverId)
		local cfg = CustomServers.findServer(serverId)
		if not cfg then
			return
		end
		local modal = CustomServers.createModal(translateText("Edit elements") .. ": " .. cfg.name, 560, 400)
		local addBtn = CustomServers.makeButton(modal.dialog, "Add element", "primary")
		addBtn.Position = UDim2.new(0, 16, 0, 48)
		addBtn.Size = UDim2.new(0, 200, 0, 32)
		addBtn.TextSize = 13
		addBtn.MouseButton1Click:Connect(function()
			CustomServers.openChooseModuleModal(serverId, true)
		end)

		local list = Instance.new("ScrollingFrame")
		list.Name = "ElementsList"
		list.Parent = modal.dialog
		list.Position = UDim2.new(0, 16, 0, 88)
		list.Size = UDim2.new(0, 528, 0, 242)
		list.BackgroundTransparency = 1
		list.BorderSizePixel = 0
		list.CanvasSize = UDim2.new(0, 0, 0, 0)
		list.ScrollBarThickness = 4
		list.ScrollBarImageColor3 = Color3.fromRGB(114, 118, 125)
		local listLayout = Instance.new("UIListLayout")
		listLayout.Parent = list
		listLayout.SortOrder = Enum.SortOrder.LayoutOrder
		listLayout.Padding = UDim.new(0, 6)
		local function refreshListCanvas()
			list.CanvasSize = UDim2.new(0, 0, 0, math.max(0, math.ceil(listLayout.AbsoluteContentSize.Y) + 4))
		end
		listLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(refreshListCanvas)

		if #cfg.items == 0 then
			local emptyLabel = CustomServers.addTextLabel(list, 8, 8, 500, 30, "No elements yet — add the first one.", 13)
			emptyLabel.TextColor3 = Color3.fromRGB(184, 186, 189)
			setThemedColor(emptyLabel, "TextColor3", Color3.fromRGB(184, 186, 189))
		else
			for _, item in ipairs(cfg.items) do
				local row = Instance.new("Frame")
				row.Name = "ElementRow"
				row.Parent = list
				row.BackgroundColor3 = Color3.fromRGB(37, 40, 43)
				row.BorderSizePixel = 0
				row.Size = UDim2.new(1, -8, 0, 42)
				setThemedColor(row, "BackgroundColor3", Color3.fromRGB(37, 40, 43))
				local rowCorner = Instance.new("UICorner")
				rowCorner.CornerRadius = UDim.new(0, 6)
				rowCorner.Parent = row
				local nameLabel = Instance.new("TextLabel")
				pcall(function()
					nameLabel:SetAttribute("SpleIII_NoLang", true)
				end)
				nameLabel.Parent = row
				nameLabel.BackgroundTransparency = 1
				nameLabel.Position = UDim2.new(0, 10, 0, 0)
				nameLabel.Size = UDim2.new(0, 220, 1, 0)
				nameLabel.Font = Enum.Font.Gotham
				nameLabel.Text = item.name
				nameLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
				nameLabel.TextSize = 13
				nameLabel.TextXAlignment = Enum.TextXAlignment.Left
				nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
				setThemedColor(nameLabel, "TextColor3", Color3.fromRGB(255, 255, 255))
				local typeText = item.type == "button" and "Button" or "Toggle"
				local typeLabel = CustomServers.addTextLabel(row, 236, 0, 80, 42, typeText, 12)
				typeLabel.TextColor3 = Color3.fromRGB(114, 118, 125)
				setThemedColor(typeLabel, "TextColor3", Color3.fromRGB(114, 118, 125))
				local editBtn = CustomServers.makeButton(row, "Edit", "secondary")
				editBtn.Position = UDim2.new(1, -172, 0, 7)
				editBtn.Size = UDim2.new(0, 76, 0, 28)
				editBtn.TextSize = 12
				editBtn.MouseButton1Click:Connect(function()
					CustomServers.openItemEditor(serverId, item.id, true)
				end)
				local deleteBtn = CustomServers.makeButton(row, "Delete", "danger")
				deleteBtn.Position = UDim2.new(1, -88, 0, 7)
				deleteBtn.Size = UDim2.new(0, 78, 0, 28)
				deleteBtn.TextSize = 12
				deleteBtn.MouseButton1Click:Connect(function()
					for index, candidate in ipairs(cfg.items) do
						if candidate.id == item.id then
							table.remove(cfg.items, index)
							break
						end
					end
					CustomServers.stopRun(item.id)
					saveConfig()
					CustomServers.rebuildCustomServer(serverId)
					CustomServers.openServerEditor(serverId)
				end)
			end
		end
		refreshListCanvas()

		local doneBtn = CustomServers.makeButton(modal.dialog, "Done", "primary")
		doneBtn.Position = UDim2.new(1, -16 - 120, 0, 350)
		doneBtn.Size = UDim2.new(0, 120, 0, 34)
		doneBtn.MouseButton1Click:Connect(function()
			modal.close()
		end)
		return modal
	end

	CustomServers.buildCustomServer = function(serverCfg, orderIndex)
		local channelHold = ServerHold:Server(serverCfg.name, "", {
			custom = true,
			id = serverCfg.id,
			order = orderIndex,
		})
		if not channelHold then
			return
		end
		local entry = CustomServers.customEntries[serverCfg.id]
		if not entry then
			return
		end
		entry.cfg = serverCfg
		local channel = channelHold:Channel("Scripts")
		CustomServers.channelContents[serverCfg.id] = channel
		local panel = channel:Panel("Server scripts")
		panel:Label("Toggle: runs while enabled. Button: runs once.")
		panel:Label("Infinite loops must call task.wait(), otherwise the script cannot be stopped.")
		panel:Button("Add element", function()
			CustomServers.openChooseModuleModal(serverCfg.id, false)
		end)
		panel:Button("Edit elements", function()
			CustomServers.openServerEditor(serverCfg.id)
		end)
		local items = serverCfg.items or {}
		if #items == 0 then
			panel:Label("No elements yet — add the first one.")
		else
			channel:Seperator()
			for _, item in ipairs(items) do
				if item.type == "toggle" then
					channel:Toggle(item.name, false, function(state)
						CustomServers.onToggle(serverCfg.id, item, state)
					end, true)
				else
					channel:Button(item.name, function()
						CustomServers.onButton(serverCfg.id, item)
					end, true)
				end
			end
		end
	end

	CustomServers.rebuildCustomServer = function(serverId)
		local cfg = CustomServers.findServer(serverId)
		if not cfg then
			return
		end
		local oldEntry = CustomServers.customEntries[serverId]
		local wasSelected = oldEntry ~= nil and CustomServers.selectedEntry == oldEntry
		CustomServers.stopServerRuns(serverId)
		CustomServers.channelContents[serverId] = nil
		if oldEntry then
			CustomServers.unregisterServer(oldEntry)
			if oldEntry.button then
				oldEntry.button:Destroy()
			end
			if oldEntry.frame then
				oldEntry.frame:Destroy()
			end
		end
		local list = CustomServers.ensureConfig()
		local orderIndex = 1
		for index, server in ipairs(list) do
			if server.id == serverId then
				orderIndex = index
				break
			end
		end
		local ok, err = pcall(CustomServers.buildCustomServer, cfg, orderIndex)
		if not ok then
			CustomServers.notify(translateText("Script error"), tostring(err))
		end
		local newEntry = CustomServers.customEntries[serverId]
		if wasSelected and newEntry then
			CustomServers.selectEntry(newEntry)
		elseif CustomServers.selectedEntry == nil then
			CustomServers.selectFallback()
		end
		CustomServers.updateRail()
	end

	CustomServers.loadAll = function()
		local okList, list = pcall(CustomServers.ensureConfig)
		if not okList then
			warn("[SpleIII] Failed to read custom servers: " .. tostring(list))
			return
		end
		local firstCustom = nil
		for index, cfg in ipairs(list) do
			local ok, err = pcall(CustomServers.buildCustomServer, cfg, index)
			if ok then
				local entry = CustomServers.customEntries[cfg.id]
				if entry and not firstCustom then
					firstCustom = entry
				end
			else
				warn("[SpleIII] Failed to restore custom server: " .. tostring(err))
				CustomServers.notify(translateText("Script error"), tostring(cfg.name or "?") .. ": " .. tostring(err))
			end
		end
		CustomServers.updateRail()
		if firstCustom then
			CustomServers.selectEntry(firstCustom)
		elseif CustomServers.selectedEntry == nil then
			CustomServers.selectFallback()
		end
	end

	CustomServers.init = function()
		local plusBtn = Instance.new("TextButton")
		plusBtn.Name = "AddServerButton"
		plusBtn.Parent = ServersHold
		plusBtn.LayoutOrder = 2000000000
		plusBtn.Position = UDim2.new(0.125, 0, 0, 0)
		plusBtn.Size = UDim2.new(0, 47, 0, 47)
		plusBtn.BackgroundColor3 = Color3.fromRGB(52, 55, 60)
		plusBtn.BorderSizePixel = 0
		plusBtn.AutoButtonColor = false
		plusBtn.Font = Enum.Font.GothamSemibold
		plusBtn.Text = "+"
		plusBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		plusBtn.TextSize = 24
		setThemedColor(plusBtn, "BackgroundColor3", Color3.fromRGB(52, 55, 60))
		setThemedColor(plusBtn, "TextColor3", Color3.fromRGB(255, 255, 255))
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 14)
		corner.Parent = plusBtn
		plusBtn.MouseEnter:Connect(function()
			setThemedColor(plusBtn, "BackgroundColor3", Color3.fromRGB(57, 60, 67))
			showServerTooltip(plusBtn, "New server")
		end)
		plusBtn.MouseLeave:Connect(function()
			setThemedColor(plusBtn, "BackgroundColor3", Color3.fromRGB(52, 55, 60))
			hideServerTooltip()
		end)
		plusBtn.MouseButton1Click:Connect(function()
			hideServerTooltip()
			CustomServers.openCreateServerModal()
		end)
		ServersHoldLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
			CustomServers.updateRail()
		end)
		pcall(function()
			Discord.Destroying:Connect(function()
				for itemId in pairs(CustomServers.runs) do
					CustomServers.stopRun(itemId)
				end
			end)
		end)
		task.defer(function()
			CustomServers.loadAll()
		end)
	end
	function ServerHold:Server(text, img, opts)
		opts = opts or {}
		local serverEntry = {
			name = text,
			custom = opts.custom and true or false,
			builtin = not opts.custom,
			id = opts.id,
			channels = {},
		}
		local displayText = serverEntry.custom and tostring(text) or translateText(text)
		local fc = false
		local currentchanneltoggled = ""
		local Server = Instance.new("TextButton")
		local ServerBtnCorner = Instance.new("UICorner")
		local ServerIco = Instance.new("ImageLabel")
		local ServerWhiteFrame = Instance.new("Frame")
		local ServerWhiteFrameCorner = Instance.new("UICorner")

		Server.Name = text .. "Server"
		if serverEntry.custom then
			pcall(function()
				Server:SetAttribute("SpleIII_NoLang", true)
			end)
		end
		Server.Parent = ServersHold
		if serverEntry.custom then
			Server.LayoutOrder = 1000000 + (tonumber(opts.order) or 0)
		end
		Server.BackgroundColor3 = Color3.fromRGB(31, 33, 36)
		Server.Position = UDim2.new(0.125, 0, 0, 0)
		Server.Size = UDim2.new(0, 47, 0, 47)
		Server.AutoButtonColor = false
		Server.Font = Enum.Font.Gotham
		Server.Text = ""
		Server.TextColor3 = Color3.fromRGB(255, 255, 255)
		Server.TextSize = 18.000

		ServerBtnCorner.CornerRadius = UDim.new(1, 0)
		ServerBtnCorner.Name = "ServerCorner"
		ServerBtnCorner.Parent = Server

		ServerIco.Name = "ServerIco"
		ServerIco.Parent = Server
		ServerIco.AnchorPoint = Vector2.new(0.5, 0.5)
		ServerIco.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		ServerIco.BackgroundTransparency = 1.000
		ServerIco.Position = UDim2.new(0.489361703, 0, 0.489361703, 0)
		ServerIco.Size = UDim2.new(0, 26, 0, 26)
		ServerIco.Image = ""

		ServerWhiteFrame.Name = "ServerWhiteFrame"
		ServerWhiteFrame.Parent = Server
		ServerWhiteFrame.AnchorPoint = Vector2.new(0.5, 0.5)
		ServerWhiteFrame.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		ServerWhiteFrame.Position = UDim2.new(0, -12, 0.5, 0)
		ServerWhiteFrame.Size = UDim2.new(0, 4, 0, 0)
		ServerWhiteFrame.Visible = false
		setThemedColor(ServerWhiteFrame, "BackgroundColor3", Color3.fromRGB(255, 255, 255))
		ServerWhiteFrameCorner.CornerRadius = UDim.new(1, 0)
		ServerWhiteFrameCorner.Name = "ServerWhiteFrameCorner"
		ServerWhiteFrameCorner.Parent = ServerWhiteFrame

		--// Появление/скрытие индикатора анимируем масштабом, чтобы он
		--// вырастал пропорционально, а не растягивался по высоте из центра.
		local ServerWhiteFrameScale = Instance.new("UIScale")
		ServerWhiteFrameScale.Name = "ServerWhiteFrameScale"
		ServerWhiteFrameScale.Scale = 0
		ServerWhiteFrameScale.Parent = ServerWhiteFrame

		local serverSelected = false
		local serverHovered = false
		local serverIndicatorTween = nil
		local serverIndicatorScaleTween = nil

		local function cancelServerIndicatorTweens()
			if serverIndicatorTween then
				pcall(function() serverIndicatorTween:Cancel() end)
				serverIndicatorTween = nil
			end
			if serverIndicatorScaleTween then
				pcall(function() serverIndicatorScaleTween:Cancel() end)
				serverIndicatorScaleTween = nil
			end
		end

		local function updateServerVisuals(animate)
			if serverSelected then
				setThemedColor(Server, "BackgroundColor3", Color3.fromRGB(57, 60, 67))
				ServerBtnCorner.CornerRadius = UDim.new(0, 14)
			elseif serverHovered then
				setThemedColor(Server, "BackgroundColor3", Color3.fromRGB(52, 55, 60))
				ServerBtnCorner.CornerRadius = UDim.new(0, 14)
			else
				setThemedColor(Server, "BackgroundColor3", Color3.fromRGB(31, 33, 36))
				ServerBtnCorner.CornerRadius = UDim.new(1, 0)
			end

			local targetHeight = 0
			if serverSelected then
				targetHeight = 44
			elseif serverHovered then
				targetHeight = 22
			end
			local goal = UDim2.new(0, 4, 0, targetHeight)
			cancelServerIndicatorTweens()
			if targetHeight > 0 then
				ServerWhiteFrame.Visible = true
			end
			if animate then
				if targetHeight > 0 then
					if ServerWhiteFrameScale.Scale < 0.999 then
						ServerWhiteFrame.Size = goal
						serverIndicatorScaleTween = TweenService:Create(
							ServerWhiteFrameScale,
							TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
							{Scale = 1}
						)
						serverIndicatorScaleTween:Play()
					else
						serverIndicatorTween = TweenService:Create(
							ServerWhiteFrame,
							TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
							{Size = goal}
						)
						serverIndicatorTween:Play()
					end
				else
					serverIndicatorScaleTween = TweenService:Create(
						ServerWhiteFrameScale,
						TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
						{Scale = 0}
					)
					serverIndicatorScaleTween:Play()
					task.delay(0.16, function()
						if ServerWhiteFrame and ServerWhiteFrame.Parent and not serverSelected and not serverHovered then
							ServerWhiteFrame.Visible = false
						end
					end)
				end
			else
				ServerWhiteFrame.Size = goal
				ServerWhiteFrameScale.Scale = targetHeight > 0 and 1 or 0
				ServerWhiteFrame.Visible = targetHeight > 0
			end
		end

		serverVisualUpdaters[Server] = function(selected)
			serverSelected = selected and true or false
			updateServerVisuals(true)
		end
		ServersHold.CanvasSize = UDim2.new(0, 0, 0, ServersHoldLayout.AbsoluteContentSize.Y)

		local ServerFrame = Instance.new("Frame")
		local ServerFrame1 = Instance.new("Frame")
		local ServerFrame2 = Instance.new("Frame")
		local ServerTitleFrame = Instance.new("Frame")
		local ServerTitle = Instance.new("TextLabel")
		local GlowFrame = Instance.new("Frame")
		local Glow = Instance.new("ImageLabel")
		local ServerContentFrame = Instance.new("Frame")
		local ServerCorner = Instance.new("UICorner")
		local ChannelTitleFrame = Instance.new("Frame")
		local Hashtag = Instance.new("TextLabel")
		local ChannelTitle = Instance.new("TextLabel")
		local ChannelContentFrame = Instance.new("Frame")
		local GlowChannel = Instance.new("ImageLabel")
		local ServerChannelHolder = Instance.new("ScrollingFrame")
		local ServerChannelHolderLayout = Instance.new("UIListLayout")
		local ServerChannelHolderPadding = Instance.new("UIPadding")


		ServerFrame.Name = "ServerFrame"
		ServerFrame.Parent = ServersHolder
		ServerFrame.BackgroundColor3 = Color3.fromRGB(47, 49, 54)
		ServerFrame.BorderSizePixel = 0
		ServerFrame.ClipsDescendants = true
		ServerFrame.Position = UDim2.new(0.105726875, 0, 0, 32)
		ServerFrame.Size = UDim2.new(0, 609, 0, 364)
		ServerFrame.Visible = false
		serverEntry.button = Server
		serverEntry.frame = ServerFrame

		ServerFrame1.Name = "ServerFrame1"
		ServerFrame1.Parent = ServerFrame
		ServerFrame1.BackgroundColor3 = Color3.fromRGB(47, 49, 54)
		ServerFrame1.BorderSizePixel = 0
		ServerFrame1.Position = UDim2.new(0, 0, 0.972290039, 0)
		ServerFrame1.Size = UDim2.new(0, 12, 0, 10)

		ServerFrame2.Name = "ServerFrame2"
		ServerFrame2.Parent = ServerFrame
		ServerFrame2.BackgroundColor3 = Color3.fromRGB(47, 49, 54)
		ServerFrame2.BorderSizePixel = 0
		ServerFrame2.Position = UDim2.new(0.980295539, 0, 0.972290039, 0)
		ServerFrame2.Size = UDim2.new(0, 12, 0, 9)

		ServerTitleFrame.Name = "ServerTitleFrame"
		ServerTitleFrame.Parent = ServerFrame
		ServerTitleFrame.BackgroundColor3 = Color3.fromRGB(47, 49, 54)
		ServerTitleFrame.BackgroundTransparency = 1.000
		ServerTitleFrame.BorderSizePixel = 0
		ServerTitleFrame.Position = UDim2.new(-0.0010054264, 0, 0, 0)
		ServerTitleFrame.Size = UDim2.new(0, 180, 0, 48)

		ServerTitle.Name = "ServerTitle"
		ServerTitle.Parent = ServerTitleFrame
		if serverEntry.custom then
			pcall(function()
				ServerTitle:SetAttribute("SpleIII_NoLang", true)
			end)
		end
		ServerTitle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		ServerTitle.BackgroundTransparency = 1.000
		ServerTitle.BorderSizePixel = 0
		ServerTitle.Position = UDim2.new(0.0751359761, 0, 0, 0)
		ServerTitle.Size = UDim2.new(0, 120, 0, 48)
		ServerTitle.Font = Enum.Font.GothamSemibold
		ServerTitle.Text = text
		ServerTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
		ServerTitle.TextSize = 16.000
		ServerTitle.TextXAlignment = Enum.TextXAlignment.Left

		GlowFrame.Name = "GlowFrame"
		GlowFrame.Parent = ServerFrame
		GlowFrame.BackgroundColor3 = Color3.fromRGB(47, 49, 54)
		GlowFrame.BackgroundTransparency = 1.000
		GlowFrame.BorderSizePixel = 0
		GlowFrame.Position = UDim2.new(-0.0010054264, 0, 0, 0)
		GlowFrame.Size = UDim2.new(0, 609, 0, 48)

		Glow.Name = "Glow"
		Glow.Parent = GlowFrame
		Glow.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		Glow.BackgroundTransparency = 1.000
		Glow.BorderSizePixel = 0
		Glow.Position = UDim2.new(0, -15, 0, -15)
		Glow.Size = UDim2.new(1, 30, 1, 30)
		Glow.ZIndex = 0
		Glow.Image = "rbxassetid://4996891970"
		Glow.ImageColor3 = Color3.fromRGB(15, 15, 15)
		Glow.ScaleType = Enum.ScaleType.Slice
		Glow.SliceCenter = Rect.new(20, 20, 280, 280)

		ServerContentFrame.Name = "ServerContentFrame"
		ServerContentFrame.Parent = ServerFrame
		ServerContentFrame.BackgroundColor3 = Color3.fromRGB(47, 49, 54)
		ServerContentFrame.BackgroundTransparency = 1.000
		ServerContentFrame.BorderSizePixel = 0
		ServerContentFrame.Position = UDim2.new(-0.0010054264, 0, 0, 48)
		ServerContentFrame.Size = UDim2.new(0, 180, 0, 316)

		ServerCorner.CornerRadius = UDim.new(0, 0)
		ServerCorner.Name = "ServerCorner"
		ServerCorner.Parent = ServerFrame

		ChannelTitleFrame.Name = "ChannelTitleFrame"
		ChannelTitleFrame.Parent = ServerFrame
		ChannelTitleFrame.BackgroundColor3 = Color3.fromRGB(32, 34, 37)
		ChannelTitleFrame.BorderSizePixel = 0
		ChannelTitleFrame.Position = UDim2.new(0.294561088, 0, 0, 0)
		ChannelTitleFrame.Size = UDim2.new(0, 429, 0, 48)

		Hashtag.Name = "Hashtag"
		Hashtag.Parent = ChannelTitleFrame
		Hashtag.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		Hashtag.BackgroundTransparency = 1.000
		Hashtag.BorderSizePixel = 0
		Hashtag.Position = UDim2.new(0.0279720277, 0, 0, 0)
		Hashtag.Size = UDim2.new(0, 19, 0, 48)
		Hashtag.Font = Enum.Font.Gotham
		Hashtag.Text = "#"
		Hashtag.TextColor3 = Color3.fromRGB(114, 118, 125)
		Hashtag.TextSize = 25.000

		ChannelTitle.Name = "ChannelTitle"
		ChannelTitle.Parent = ChannelTitleFrame
		ChannelTitle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		ChannelTitle.BackgroundTransparency = 1.000
		ChannelTitle.BorderSizePixel = 0
		ChannelTitle.Position = UDim2.new(0.0862470865, 0, 0, 0)
		ChannelTitle.Size = UDim2.new(0, 160, 0, 48)
		ChannelTitle.Font = Enum.Font.GothamSemibold
		ChannelTitle.Text = ""
		ChannelTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
		ChannelTitle.TextSize = 16.000
		ChannelTitle.TextXAlignment = Enum.TextXAlignment.Left

		ChannelContentFrame.Name = "ChannelContentFrame"
		ChannelContentFrame.Parent = ServerFrame
		ChannelContentFrame.BackgroundColor3 = Color3.fromRGB(32, 34, 37)
		ChannelContentFrame.BorderSizePixel = 0
		ChannelContentFrame.ClipsDescendants = true
		ChannelContentFrame.Position = UDim2.new(0.294561088, 0, 0, 48)
		ChannelContentFrame.Size = UDim2.new(0, 429, 0, 316)

		GlowChannel.Name = "GlowChannel"
		GlowChannel.Parent = ChannelContentFrame
		GlowChannel.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		GlowChannel.BackgroundTransparency = 1.000
		GlowChannel.BorderSizePixel = 0
		GlowChannel.Position = UDim2.new(0, -33, 0, -91)
		GlowChannel.Size = UDim2.new(1.06396091, 30, 0, 102)
		GlowChannel.ZIndex = 0
		GlowChannel.Image = "rbxassetid://4996891970"
		GlowChannel.ImageColor3 = Color3.fromRGB(15, 15, 15)
		GlowChannel.ScaleType = Enum.ScaleType.Slice
		GlowChannel.SliceCenter = Rect.new(20, 20, 280, 280)

		ServerChannelHolder.Name = "ServerChannelHolder"
		ServerChannelHolder.Parent = ServerContentFrame
		ServerChannelHolder.Active = true
		ServerChannelHolder.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		ServerChannelHolder.BackgroundTransparency = 1.000
		ServerChannelHolder.BorderSizePixel = 0
		ServerChannelHolder.Position = UDim2.new(0.00535549596, 0, 0, 6)
		ServerChannelHolder.Selectable = false
		ServerChannelHolder.Size = UDim2.new(0, 179, 0, 258)
		ServerChannelHolder.ClipsDescendants = true
		ServerChannelHolder.CanvasSize = UDim2.new(0, 0, 0, 0)
		ServerChannelHolder.ScrollBarThickness = 4
		ServerChannelHolder.ScrollBarImageColor3 = Color3.fromRGB(18, 19, 21)
		ServerChannelHolder.ScrollBarImageTransparency = 1

		ServerChannelHolderLayout.Name = "ServerChannelHolderLayout"
		ServerChannelHolderLayout.Parent = ServerChannelHolder
		ServerChannelHolderLayout.SortOrder = Enum.SortOrder.LayoutOrder
		ServerChannelHolderLayout.Padding = UDim.new(0, 4)

		ServerChannelHolderPadding.Name = "ServerChannelHolderPadding"
		ServerChannelHolderPadding.Parent = ServerChannelHolder
		ServerChannelHolderPadding.PaddingLeft = UDim.new(0, 9)
		
		ServerChannelHolder.MouseEnter:Connect(function()
			ServerChannelHolder.ScrollBarImageTransparency = 0
		end)
		
		ServerChannelHolder.MouseLeave:Connect(function()
			ServerChannelHolder.ScrollBarImageTransparency = 1
		end)

		registerLayoutUpdater(function(w, h)
			local contentW = math.max(200, w - 71)
			local contentH = math.max(100, h - TOP_BAR_HEIGHT)
			local sidebarW = 180
			ServerFrame.Position = UDim2.new(0, 71, 0, TOP_BAR_HEIGHT)
			ServerFrame.Size = UDim2.new(0, contentW, 0, contentH)
			ServerTitleFrame.Position = UDim2.new(0, 0, 0, 0)
			ServerTitleFrame.Size = UDim2.new(0, sidebarW, 0, 48)
			ServerContentFrame.Position = UDim2.new(0, 0, 0, 48)
			ServerContentFrame.Size = UDim2.new(0, sidebarW, 0, math.max(60, contentH - 48))
			ChannelTitleFrame.Position = UDim2.new(0, sidebarW, 0, 0)
			ChannelTitleFrame.Size = UDim2.new(0, math.max(120, contentW - sidebarW), 0, 48)
			ChannelContentFrame.Position = UDim2.new(0, sidebarW, 0, 48)
			ChannelContentFrame.Size = UDim2.new(0, math.max(120, contentW - sidebarW), 0, math.max(60, contentH - 48))
			ServerChannelHolder.Position = UDim2.new(0, 1, 0, 6)
			ServerChannelHolder.Size = UDim2.new(0, sidebarW - 1, 0, math.max(40, contentH - 60))
			GlowFrame.Position = UDim2.new(0, 0, 0, 0)
			GlowFrame.Size = UDim2.new(0, contentW, 0, 48)
			ServerFrame1.Position = UDim2.new(0, 0, 1, -10)
			ServerFrame2.Position = UDim2.new(1, -12, 1, -9)
		end)

		Server.MouseEnter:Connect(function()
			serverHovered = true
			updateServerVisuals(true)
			showServerTooltip(Server, text, serverEntry.custom)
		end)

		Server.MouseLeave:Connect(function()
			serverHovered = false
			updateServerVisuals(true)
			hideServerTooltip()
		end)

		Server.MouseButton1Click:Connect(function()
			CustomServers.selectEntry(serverEntry)
		end)
		Server.MouseButton2Click:Connect(function()
			CustomServers.openServerMenu(serverEntry)
		end)

		if img == "" then
			-- Берём первый UTF-8 символ целиком: string.sub(text, 1, 1) режет кириллицу
			-- по байтам и выдаёт битый символ (ромб с вопросом).
			local firstChar = string.match(displayText, "^[%z\1-\127\194-\244][\128-\191]*") or ""
			if firstChar == "" then
				firstChar = string.sub(displayText, 1, 1)
			end
			Server.Text = firstChar
			
			if firstChar:byte() and firstChar:byte() > 127 then
				-- Source Sans корректно отображает кириллицу.
				Server.Font = Enum.Font.SourceSans
			else
				Server.Font = Enum.Font.Gotham
			end
		else
			ServerIco.Image = img
		end

		if fs == false then
			serverSelected = true
			updateServerVisuals(false)
			ServerFrame.Visible = true
			Server.Name = text .. "Server"
			currentservertoggled = Server.Name
			fs = true
			serverEntry.initiallySelected = true
		end
		local ChannelHold = {}
		serverEntry.channelHold = ChannelHold
		function ChannelHold:Channel(text)
			local ChannelBtn = Instance.new("TextButton")
			local ChannelBtnCorner = Instance.new("UICorner")
			local ChannelBtnHashtag = Instance.new("TextLabel")
			local ChannelBtnTitle = Instance.new("TextLabel")
			local channelEntry = { name = text }

			ChannelBtn.Name = text .. "ChannelBtn"
			ChannelBtn.Parent = ServerChannelHolder
			ChannelBtn.BackgroundColor3 = Color3.fromRGB(47, 49, 54)
			ChannelBtn.BorderSizePixel = 0
			ChannelBtn.Position = UDim2.new(0.24118948, 0, 0.578947365, 0)
			ChannelBtn.Size = UDim2.new(0, 160, 0, 30)
			ChannelBtn.AutoButtonColor = false
			ChannelBtn.Font = Enum.Font.SourceSans
			ChannelBtn.Text = ""
			ChannelBtn.TextColor3 = Color3.fromRGB(0, 0, 0)
			ChannelBtn.TextSize = 14.000

			ChannelBtnCorner.CornerRadius = UDim.new(0, 8)
			ChannelBtnCorner.Name = "ChannelBtnCorner"
			ChannelBtnCorner.Parent = ChannelBtn

			ChannelBtnHashtag.Name = "ChannelBtnHashtag"
			ChannelBtnHashtag.Parent = ChannelBtn
			ChannelBtnHashtag.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			ChannelBtnHashtag.BackgroundTransparency = 1.000
			ChannelBtnHashtag.BorderSizePixel = 0
			ChannelBtnHashtag.Position = UDim2.new(0.0279720314, 0, 0, 0)
			ChannelBtnHashtag.Size = UDim2.new(0, 24, 0, 30)
			ChannelBtnHashtag.Font = Enum.Font.Gotham
			ChannelBtnHashtag.Text = "#"
			ChannelBtnHashtag.TextColor3 = Color3.fromRGB(114, 118, 125)
			ChannelBtnHashtag.TextSize = 21.000

			ChannelBtnTitle.Name = "ChannelBtnTitle"
			ChannelBtnTitle.Parent = ChannelBtn
			ChannelBtnTitle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			ChannelBtnTitle.BackgroundTransparency = 1.000
			ChannelBtnTitle.BorderSizePixel = 0
			ChannelBtnTitle.Position = UDim2.new(0.173747092, 0, -0.166666672, 0)
			ChannelBtnTitle.Size = UDim2.new(0, 95, 0, 39)
			ChannelBtnTitle.Font = Enum.Font.Gotham
			ChannelBtnTitle.Text = text
			ChannelBtnTitle.TextColor3 = Color3.fromRGB(114, 118, 125)
			ChannelBtnTitle.TextSize = 14.000
			ChannelBtnTitle.TextXAlignment = Enum.TextXAlignment.Left
			ServerChannelHolder.CanvasSize = UDim2.new(0, 0, 0, ServerChannelHolderLayout.AbsoluteContentSize.Y)

			local ChannelHolder = Instance.new("ScrollingFrame")

			ChannelHolder.Name = "ChannelHolder"
			ChannelHolder.Parent = ChannelContentFrame
			ChannelHolder.Active = true
			ChannelHolder.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			ChannelHolder.BackgroundTransparency = 1.000
			ChannelHolder.BorderSizePixel = 0
			ChannelHolder.Position = UDim2.new(0.0360843192, 0, 0, 8)
			ChannelHolder.Size = UDim2.new(0, 412, 0, 298)
			ChannelHolder.ScrollBarThickness = 6
			ChannelHolder.CanvasSize = UDim2.new(0,0,0,0)
			ChannelHolder.ScrollBarImageTransparency = 0
			ChannelHolder.ScrollBarImageColor3 = Color3.fromRGB(18, 19, 21)
			ChannelHolder.Visible = false
			ChannelHolder.ClipsDescendants = false

			--// Карточки канала раскладываем по двум колонкам, когда окно достаточно
			--// широкое (развёрнутое). В обычном окне остаётся одна колонка.
			local CHANNEL_CARD_WIDTH = 401
			local CHANNEL_CARD_GAP = 10

			local ChannelColumnLeft = Instance.new("Frame")
			local ChannelColumnLeftLayout = Instance.new("UIListLayout")
			local ChannelColumnRight = Instance.new("Frame")
			local ChannelColumnRightLayout = Instance.new("UIListLayout")

			local function setupChannelColumn(column, layout, columnName, xOffset)
				column.Name = columnName
				column.Parent = ChannelHolder
				column.BackgroundTransparency = 1
				column.BorderSizePixel = 0
				column.Position = UDim2.new(0, xOffset, 0, 0)
				column.Size = UDim2.new(0, CHANNEL_CARD_WIDTH, 0, 0)
				column.AutomaticSize = Enum.AutomaticSize.Y
				layout.Name = columnName .. "Layout"
				layout.Parent = column
				layout.FillDirection = Enum.FillDirection.Vertical
				layout.SortOrder = Enum.SortOrder.LayoutOrder
				layout.Padding = UDim.new(0, CHANNEL_CARD_GAP)
			end
			setupChannelColumn(ChannelColumnLeft, ChannelColumnLeftLayout, "ChannelColumnLeft", 0)
			setupChannelColumn(ChannelColumnRight, ChannelColumnRightLayout, "ChannelColumnRight", CHANNEL_CARD_WIDTH + CHANNEL_CARD_GAP)

			local channelCards = {}
			local channelLayoutScheduled = false

			local function applyChannelLayout()
				channelLayoutScheduled = false
				if not ChannelHolder or not ChannelHolder.Parent then return end
				local availW = ChannelHolder.AbsoluteSize.X
				local twoColumns = availW >= (CHANNEL_CARD_WIDTH * 2 + CHANNEL_CARD_GAP)
				local columnHeights = { 0, 0 }
				local columnCounts = { 0, 0 }

				local liveCards = {}
				for _, card in ipairs(channelCards) do
					if card and card.Parent then
						liveCards[#liveCards + 1] = card
					end
				end
				channelCards = liveCards

				for order, card in ipairs(channelCards) do
					local targetIndex = 1
					if twoColumns then
						local cardH = card.AbsoluteSize.Y
						if cardH <= 0 then
							cardH = card.Size.Y.Offset
						end
						if columnHeights[2] < columnHeights[1] - 0.5 then
							targetIndex = 2
						elseif math.abs(columnHeights[2] - columnHeights[1]) <= 0.5 and columnCounts[1] > columnCounts[2] then
							targetIndex = 2
						end
						if columnCounts[targetIndex] > 0 then
							columnHeights[targetIndex] = columnHeights[targetIndex] + CHANNEL_CARD_GAP
						end
						columnHeights[targetIndex] = columnHeights[targetIndex] + cardH
						columnCounts[targetIndex] = columnCounts[targetIndex] + 1
					end
					local targetColumn = targetIndex == 2 and ChannelColumnRight or ChannelColumnLeft
					card.LayoutOrder = order
					if card.Parent ~= targetColumn then
						card.Parent = targetColumn
					end
					if card.Size.X.Scale ~= 0 or card.Size.X.Offset ~= CHANNEL_CARD_WIDTH then
						card.Size = UDim2.new(0, CHANNEL_CARD_WIDTH, card.Size.Y.Scale, card.Size.Y.Offset)
					end
				end

				local canvasH = math.max(ChannelColumnLeftLayout.AbsoluteContentSize.Y, ChannelColumnRightLayout.AbsoluteContentSize.Y)
				ChannelHolder.CanvasSize = UDim2.new(0, 0, 0, canvasH)
			end

			local function scheduleChannelLayout()
				if channelLayoutScheduled then return end
				channelLayoutScheduled = true
				task.defer(applyChannelLayout)
			end

			local function refreshChannelCanvas()
				local function apply()
					if not ChannelHolder or not ChannelHolder.Parent then return end
					local canvasH = math.max(ChannelColumnLeftLayout.AbsoluteContentSize.Y, ChannelColumnRightLayout.AbsoluteContentSize.Y)
					ChannelHolder.CanvasSize = UDim2.new(0, 0, 0, canvasH)
				end
				apply()
				task.defer(apply)
			end

			ChannelHolder.ChildAdded:Connect(function(child)
				if child == ChannelColumnLeft or child == ChannelColumnRight then return end
				if child:IsA("GuiObject") then
					channelCards[#channelCards + 1] = child
				end
				scheduleChannelLayout()
			end)

			pcall(function()
				ChannelColumnLeftLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(refreshChannelCanvas)
				ChannelColumnRightLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(refreshChannelCanvas)
			end)

			registerLayoutUpdater(function(w, h)
				local contentW = math.max(200, w - 71)
				local channelW = math.max(120, contentW - 180)
				local channelH = math.max(60, h - TOP_BAR_HEIGHT - 48)
				ChannelHolder.Position = UDim2.new(0, 14, 0, 8)
				ChannelHolder.Size = UDim2.new(0, math.max(120, channelW - 16), 0, math.max(40, channelH - 16))
				scheduleChannelLayout()
			end)

			--// Группы (панельки) внутри канала: элементы модуля складываются в отдельную
			-- карточку цвета панели категорий.
			local TargetHolder = ChannelHolder
			local panelFrames = {}
			local PANEL_CONTENT_WIDTH = 381
			local function targetWidth(directWidth)
				if TargetHolder == ChannelHolder then
					return directWidth or 401
				end
				return PANEL_CONTENT_WIDTH
			end
			
			ChannelBtn.MouseEnter:Connect(function()
				if currentchanneltoggled ~= ChannelBtn.Name then
				setThemedColor(ChannelBtn, "BackgroundColor3", Color3.fromRGB(52,55,60))
				setThemedColor(ChannelBtnTitle, "TextColor3", Color3.fromRGB(220,221,222))
				end
			end)
			
			ChannelBtn.MouseLeave:Connect(function()
				if currentchanneltoggled ~= ChannelBtn.Name then
				setThemedColor(ChannelBtn, "BackgroundColor3", Color3.fromRGB(47, 49, 54))
				setThemedColor(ChannelBtnTitle, "TextColor3", Color3.fromRGB(114, 118, 125))
				end
			end)
			
			local function selectThisChannel()
				for i, v in next, ChannelContentFrame:GetChildren() do
					if v.Name == "ChannelHolder" then
						v.Visible = false
					end
				end
				ChannelHolder.Visible = true
				for i, v in next, ServerChannelHolder:GetChildren() do
					if v.ClassName == "TextButton" then
						setThemedColor(v, "BackgroundColor3", Color3.fromRGB(47, 49, 54))
						setThemedColor(v.ChannelBtnTitle, "TextColor3", Color3.fromRGB(114, 118, 125))
					end
					ServerFrame.Visible = true
				end
				ChannelTitle.Text = text
				setThemedColor(ChannelBtn, "BackgroundColor3", Color3.fromRGB(57,60,67))
				setThemedColor(ChannelBtnTitle, "TextColor3", Color3.fromRGB(255,255,255))
				currentchanneltoggled = ChannelBtn.Name
			end
			channelEntry.select = selectThisChannel
			ChannelBtn.MouseButton1Click:Connect(function()
				selectThisChannel()
			end)
			
			if fc == false then
				fc = true
				ChannelTitle.Text = text
				setThemedColor(ChannelBtn, "BackgroundColor3", Color3.fromRGB(57,60,67))
				setThemedColor(ChannelBtnTitle, "TextColor3", Color3.fromRGB(255,255,255))
				currentchanneltoggled = ChannelBtn.Name
				ChannelHolder.Visible = true
			end
			local ChannelContent = {}
			function ChannelContent:Button(text,callback,noTranslate)
				local Button = Instance.new("TextButton")
				local ButtonCorner = Instance.new("UICorner")
				if noTranslate then
					pcall(function()
						Button:SetAttribute("SpleIII_NoLang", true)
					end)
				end

				Button.Name = "Button"
				Button.Parent = TargetHolder
				Button.BackgroundColor3 = Color3.fromRGB(114, 137, 228)
				Button.Size = UDim2.new(0, targetWidth(401), 0, 36)
				Button.AutoButtonColor = false
				Button.Font = Enum.Font.Gotham
				Button.TextColor3 = Color3.fromRGB(255, 255, 255)
				Button.TextSize = 14.000
				Button.Text = text

				ButtonCorner.CornerRadius = UDim.new(0, 8)
				ButtonCorner.Name = "ButtonCorner"
				ButtonCorner.Parent = Button
				
				Button.MouseEnter:Connect(function()
					TweenService:Create(
						Button,
						TweenInfo.new(.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{BackgroundColor3 = themedTweenColor(Button, "BackgroundColor3", Color3.fromRGB(103,123,196))}
					):Play()
				end)
				
				Button.MouseButton1Click:Connect(function()
					pcall(callback)
					Button.TextSize = 0
					TweenService:Create(
						Button,
						TweenInfo.new(.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
						{TextSize = 14}
					):Play()
				end)
				
				Button.MouseLeave:Connect(function()
					TweenService:Create(
						Button,
						TweenInfo.new(.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{BackgroundColor3 = themedTweenColor(Button, "BackgroundColor3", Color3.fromRGB(114, 137, 228))}
					):Play()
				end)
				refreshChannelCanvas()
			end
			function ChannelContent:Toggle(text,default,callback,noTranslate)
				local toggled = default and true or false
				local Toggle = Instance.new("TextButton")
				local ToggleCorner = Instance.new("UICorner")
				local ToggleTitle = Instance.new("TextLabel")
				local ToggleFrame = Instance.new("Frame")
				local ToggleFrameCorner = Instance.new("UICorner")
				local ToggleFrameCircle = Instance.new("Frame")
				local ToggleFrameCircleCorner = Instance.new("UICorner")
				local Icon = Instance.new("ImageLabel")
				if noTranslate then
					pcall(function()
						Toggle:SetAttribute("SpleIII_NoLang", true)
					end)
				end

				Toggle.Name = "Toggle"
				Toggle.Parent = TargetHolder
				Toggle.BackgroundColor3 = Color3.fromRGB(54, 57, 63)
				Toggle.BorderSizePixel = 0
				Toggle.Position = UDim2.new(0.261979163, 0, 0.190789461, 0)
				Toggle.Size = UDim2.new(0, targetWidth(401), 0, 36)
				Toggle.AutoButtonColor = false
				Toggle.Font = Enum.Font.Gotham
				Toggle.Text = ""
				Toggle.TextColor3 = Color3.fromRGB(255, 255, 255)
				Toggle.TextSize = 14.000

				ToggleCorner.CornerRadius = UDim.new(0, 8)
				ToggleCorner.Name = "ToggleCorner"
				ToggleCorner.Parent = Toggle

				ToggleTitle.Name = "ToggleTitle"
				ToggleTitle.Parent = Toggle
				ToggleTitle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				ToggleTitle.BackgroundTransparency = 1.000
				ToggleTitle.Position = UDim2.new(0, 10, 0, 0)
				ToggleTitle.Size = UDim2.new(1, -70, 0, 36)
				ToggleTitle.Font = Enum.Font.Gotham
				ToggleTitle.Text = text
				ToggleTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
				ToggleTitle.TextSize = 14.000
				ToggleTitle.TextXAlignment = Enum.TextXAlignment.Left

				ToggleFrame.Name = "ToggleFrame"
				ToggleFrame.Parent = Toggle
				ToggleFrame.BackgroundColor3 = Color3.fromRGB(114, 118, 125)
				ToggleFrame.Position = UDim2.new(1, -52, 0, 8)
				ToggleFrame.Size = UDim2.new(0, 40, 0, 21)

				ToggleFrameCorner.CornerRadius = UDim.new(1, 8)
				ToggleFrameCorner.Name = "ToggleFrameCorner"
				ToggleFrameCorner.Parent = ToggleFrame

				ToggleFrameCircle.Name = "ToggleFrameCircle"
				ToggleFrameCircle.Parent = ToggleFrame
				ToggleFrameCircle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				ToggleFrameCircle.Position = UDim2.new(0.234999999, -5, 0.133000001, 0)
				ToggleFrameCircle.Size = UDim2.new(0, 15, 0, 15)

				ToggleFrameCircleCorner.CornerRadius = UDim.new(1, 0)
				ToggleFrameCircleCorner.Name = "ToggleFrameCircleCorner"
				ToggleFrameCircleCorner.Parent = ToggleFrameCircle

				Icon.Name = "Icon"
				Icon.Parent = ToggleFrameCircle
				Icon.AnchorPoint = Vector2.new(0.5, 0.5)
				Icon.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				Icon.BackgroundTransparency = 1.000
				Icon.BorderColor3 = Color3.fromRGB(27, 42, 53)
				Icon.Position = UDim2.new(0, 8, 0, 8)
				Icon.Size = UDim2.new(0, 13, 0, 13)
				Icon.Image = "http://www.roblox.com/asset/?id=6035047409"
				Icon.ImageColor3 = Color3.fromRGB(114, 118, 125)
				
				local function setToggleVisual(newState)
					if newState then
						TweenService:Create(
							Icon,
							TweenInfo.new(.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
							{ImageColor3 = themedTweenColor(Icon, "ImageColor3", Color3.fromRGB(67,181,129))}
						):Play()
						TweenService:Create(
							ToggleFrame,
							TweenInfo.new(.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
							{BackgroundColor3 = themedTweenColor(ToggleFrame, "BackgroundColor3", Color3.fromRGB(67,181,129))}
						):Play()
						ToggleFrameCircle:TweenPosition(UDim2.new(0.655, -5, 0.133000001, 0), Enum.EasingDirection.Out, Enum.EasingStyle.Quart, .3, true)
						TweenService:Create(
							Icon,
							TweenInfo.new(.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
							{ImageTransparency = 1}
						):Play()
						Icon.Image = "http://www.roblox.com/asset/?id=6023426926"
						task.delay(.1, function()
							TweenService:Create(
								Icon,
								TweenInfo.new(.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
								{ImageTransparency = 0}
							):Play()
						end)
					else
						TweenService:Create(
							Icon,
							TweenInfo.new(.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
							{ImageColor3 = themedTweenColor(Icon, "ImageColor3", Color3.fromRGB(114, 118, 125))}
						):Play()
						TweenService:Create(
							ToggleFrame,
							TweenInfo.new(.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
							{BackgroundColor3 = themedTweenColor(ToggleFrame, "BackgroundColor3", Color3.fromRGB(114, 118, 125))}
						):Play()
						ToggleFrameCircle:TweenPosition(UDim2.new(0.234999999, -5, 0.133000001, 0), Enum.EasingDirection.Out, Enum.EasingStyle.Quart, .3, true)
						TweenService:Create(
							Icon,
							TweenInfo.new(.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
							{ImageTransparency = 1}
						):Play()
						Icon.Image = "http://www.roblox.com/asset/?id=6035047409"
						task.delay(.1, function()
							TweenService:Create(
								Icon,
								TweenInfo.new(.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
								{ImageTransparency = 0}
							):Play()
						end)
					end
				end

				if toggled then
					setToggleVisual(true)
				end

				Toggle.MouseButton1Click:Connect(function()
					toggled = not toggled
					setToggleVisual(toggled)
					pcall(callback, toggled)
				end)

				-- Другие бинды/код могут синхронизировать положение переключателя.
				ChannelContent._toggleSetters = ChannelContent._toggleSetters or {}
				ChannelContent._toggleSetters[text] = function(state)
					state = state and true or false
					if toggled ~= state then
						toggled = state
						setToggleVisual(toggled)
					end
				end
				
				refreshChannelCanvas()
			end
			
			function ChannelContent:Slider(text, min, max, start, callback)
				local SliderFunc = {}
				local dragging = false
				local Slider = Instance.new("TextButton")
				local SliderCorner = Instance.new("UICorner")
				local SliderTitle = Instance.new("TextLabel")
				local SliderFrame = Instance.new("Frame")
				local SliderFrameCorner = Instance.new("UICorner")
				local CurrentValueFrame = Instance.new("Frame")
				local CurrentValueFrameCorner = Instance.new("UICorner")
				local Zip = Instance.new("Frame")
				local ZipCorner = Instance.new("UICorner")
				local ValueBubble = Instance.new("Frame")
				local ValueBubbleCorner = Instance.new("UICorner")
				local SquareBubble = Instance.new("Frame")
				local GlowBubble = Instance.new("ImageLabel")
				local ValueLabel = Instance.new("TextLabel")


				Slider.Name = "Slider"
				Slider.Parent = TargetHolder
				Slider.BackgroundColor3 = Color3.fromRGB(54, 57, 63)
				Slider.BorderSizePixel = 0
				Slider.Position = UDim2.new(0, 0, 0.216560602, 0)
				Slider.Size = UDim2.new(0, targetWidth(401), 0, 44)
				Slider.AutoButtonColor = false
				Slider.Font = Enum.Font.Gotham
				Slider.Text = ""
				Slider.TextColor3 = Color3.fromRGB(255, 255, 255)
				Slider.TextSize = 14.000

				SliderCorner.CornerRadius = UDim.new(0, 8)
				SliderCorner.Name = "SliderCorner"
				SliderCorner.Parent = Slider

				SliderTitle.Name = "SliderTitle"
				SliderTitle.Parent = Slider
				SliderTitle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				SliderTitle.BackgroundTransparency = 1.000
				SliderTitle.Position = UDim2.new(0, 10, 0, 0)
				SliderTitle.Size = UDim2.new(1, -20, 0, 26)
				SliderTitle.Font = Enum.Font.Gotham
				SliderTitle.Text = text
				SliderTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
				SliderTitle.TextSize = 14.000
				SliderTitle.TextXAlignment = Enum.TextXAlignment.Left

				SliderFrame.Name = "SliderFrame"
				SliderFrame.Parent = Slider
				SliderFrame.AnchorPoint = Vector2.new(0.5, 0.5)
				SliderFrame.BackgroundColor3 = Color3.fromRGB(79, 84, 92)
				SliderFrame.Position = UDim2.new(0.5, 0, 0, 33)
				SliderFrame.Size = UDim2.new(1, -20, 0, 8)

				SliderFrameCorner.Name = "SliderFrameCorner"
				SliderFrameCorner.Parent = SliderFrame

				CurrentValueFrame.Name = "CurrentValueFrame"
				CurrentValueFrame.Parent = SliderFrame
				CurrentValueFrame.BackgroundColor3 = Color3.fromRGB(114, 137, 218)
				CurrentValueFrame.Size = UDim2.new((start or 0) / max, 0, 0, 8)

				CurrentValueFrameCorner.Name = "CurrentValueFrameCorner"
				CurrentValueFrameCorner.Parent = CurrentValueFrame

				Zip.Name = "Zip"
				Zip.Parent = SliderFrame
				Zip.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				Zip.Position = UDim2.new((start or 0)/max, -6,-0.644999981, 0)
				Zip.Size = UDim2.new(0, 10, 0, 18)
				ZipCorner.CornerRadius = UDim.new(0, 4)
				ZipCorner.Name = "ZipCorner"
				ZipCorner.Parent = Zip

				ValueBubble.Name = "ValueBubble"
				ValueBubble.Parent = Zip
				ValueBubble.AnchorPoint = Vector2.new(0.5, 0.5)
				ValueBubble.BackgroundColor3 = Color3.fromRGB(38, 38, 38)
				ValueBubble.Position = UDim2.new(0.5, 0, -1.00800002, 0)
				ValueBubble.Size = UDim2.new(0, 36, 0, 21)
				ValueBubble.Visible = false
				
	
				Zip.MouseEnter:Connect(function()
					if dragging == false then
						ValueBubble.Visible = true
					end
				end)
				
				Zip.MouseLeave:Connect(function()
					if dragging == false then
						ValueBubble.Visible = false
					end
				end)
	

				ValueBubbleCorner.CornerRadius = UDim.new(0, 6)
				ValueBubbleCorner.Name = "ValueBubbleCorner"
				ValueBubbleCorner.Parent = ValueBubble

				SquareBubble.Name = "SquareBubble"
				SquareBubble.Parent = ValueBubble
				SquareBubble.AnchorPoint = Vector2.new(0.5, 0.5)
				SquareBubble.BackgroundColor3 = Color3.fromRGB(38, 38, 38)
				SquareBubble.BorderSizePixel = 0
				SquareBubble.Position = UDim2.new(0.493000001, 0, 0.637999971, 0)
				SquareBubble.Rotation = 45.000
				SquareBubble.Size = UDim2.new(0, 19, 0, 19)

				GlowBubble.Name = "GlowBubble"
				GlowBubble.Parent = ValueBubble
				GlowBubble.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				GlowBubble.BackgroundTransparency = 1.000
				GlowBubble.BorderSizePixel = 0
				GlowBubble.Position = UDim2.new(0, -15, 0, -15)
				GlowBubble.Size = UDim2.new(1, 30, 1, 30)
				GlowBubble.ZIndex = 0
				GlowBubble.Image = "rbxassetid://4996891970"
				GlowBubble.ImageColor3 = Color3.fromRGB(15, 15, 15)
				GlowBubble.ScaleType = Enum.ScaleType.Slice
				GlowBubble.SliceCenter = Rect.new(20, 20, 280, 280)

				ValueLabel.Name = "ValueLabel"
				ValueLabel.Parent = ValueBubble
				ValueLabel.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				ValueLabel.BackgroundTransparency = 1.000
				ValueLabel.Size = UDim2.new(0, 36, 0, 21)
				ValueLabel.Font = Enum.Font.Gotham
				ValueLabel.Text = tostring(start and math.floor((start / max) * (max - min) + min) or 0)
				ValueLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
				ValueLabel.TextSize = 10.000
				local function move(input)
					local pos =
						UDim2.new(
							math.clamp((input.Position.X - SliderFrame.AbsolutePosition.X) / SliderFrame.AbsoluteSize.X, 0, 1),
							-6,
							-0.644999981,
							0
						)
					local pos1 =
						UDim2.new(
							math.clamp((input.Position.X - SliderFrame.AbsolutePosition.X) / SliderFrame.AbsoluteSize.X, 0, 1),
							0,
							0,
							8
						)
					CurrentValueFrame.Size = pos1
					Zip.Position = pos
					local value = math.floor(((pos.X.Scale * max) / max) * (max - min) + min)
					ValueLabel.Text = tostring(value)
					pcall(callback, value)
				end
				Zip.InputBegan:Connect(
					function(input)
						if input.UserInputType == Enum.UserInputType.MouseButton1 then
							dragging = true
							ValueBubble.Visible = true
						end
					end
				)
				Zip.InputEnded:Connect(
					function(input)
						if input.UserInputType == Enum.UserInputType.MouseButton1 then
							dragging = false
							ValueBubble.Visible = false
						end
					end
				)
				game:GetService("UserInputService").InputChanged:Connect(
				function(input)
					if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
						move(input)
					end
				end
				)
				
				function SliderFunc:Change(tochange)
					CurrentValueFrame.Size = UDim2.new((tochange or 0) / max, 0, 0, 8)
					Zip.Position = UDim2.new((tochange or 0)/max, -6,-0.644999981, 0)
					ValueLabel.Text = tostring(tochange and math.floor((tochange / max) * (max - min) + min) or 0)
					pcall(callback, tochange)
				end
				
				refreshChannelCanvas()
				return SliderFunc
			end
			function ChannelContent:Seperator()
				local Seperator1 = Instance.new("Frame")
				local Seperator2 = Instance.new("Frame")

				Seperator1.Name = "Seperator1"
				Seperator1.Parent = TargetHolder
				Seperator1.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				Seperator1.BackgroundTransparency = 1.000
				Seperator1.Position = UDim2.new(0, 0, 0.350318581, 0)
				Seperator1.Size = UDim2.new(0, targetWidth(401), 0, 8)

				Seperator2.Name = "Seperator2"
				Seperator2.Parent = Seperator1
				Seperator2.BackgroundColor3 = Color3.fromRGB(66, 69, 74)
				Seperator2.BorderSizePixel = 0
				Seperator2.Position = UDim2.new(0, 0, 0, 4)
				Seperator2.Size = UDim2.new(1, 0, 0, 1)
				refreshChannelCanvas()
			end
			function ChannelContent:Dropdown(text, list, callback)
				local DropFunc = {}
				local itemcount = 0
				local framesize = 0
				local DropTog = false
				local Dropdown = Instance.new("Frame")
				local DropdownTitle = Instance.new("TextLabel")
				local DropdownFrameOutline = Instance.new("Frame")
				local DropdownFrameOutlineCorner = Instance.new("UICorner")
				local DropdownFrame = Instance.new("Frame")
				local DropdownFrameCorner = Instance.new("UICorner")
				local CurrentSelectedText = Instance.new("TextLabel")
				local ArrowImg = Instance.new("ImageLabel")
				local DropdownFrameBtn = Instance.new("TextButton")
				local W = targetWidth(401)
				local mainW = W - 4
				local outlineW = W

				Dropdown.Name = "Dropdown"
				Dropdown.Parent = TargetHolder
				Dropdown.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				Dropdown.BackgroundTransparency = 1.000
				Dropdown.Position = UDim2.new(0.0796874985, 0, 0.445175439, 0)
				Dropdown.Size = UDim2.new(0, W, 0, 73)

				DropdownTitle.Name = "DropdownTitle"
				DropdownTitle.Parent = Dropdown
				DropdownTitle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				DropdownTitle.BackgroundTransparency = 1.000
				DropdownTitle.Position = UDim2.new(0, 10, 0, 0)
				DropdownTitle.Size = UDim2.new(0, W - 20, 0, 29)
				DropdownTitle.Font = Enum.Font.Gotham
				DropdownTitle.Text = text
				DropdownTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
				DropdownTitle.TextSize = 14.000
				DropdownTitle.TextXAlignment = Enum.TextXAlignment.Left

				DropdownFrameOutline.Name = "DropdownFrameOutline"
				DropdownFrameOutline.Parent = Dropdown
				DropdownFrameOutline.BackgroundColor3 = Color3.fromRGB(37, 40, 43)
				DropdownFrameOutline.Position = UDim2.new(0, 0, 0, 29)
				DropdownFrameOutline.Size = UDim2.new(0, outlineW, 0, 36)

				DropdownFrameOutlineCorner.CornerRadius = UDim.new(0, 8)
				DropdownFrameOutlineCorner.Name = "DropdownFrameOutlineCorner"
				DropdownFrameOutlineCorner.Parent = DropdownFrameOutline

				DropdownFrame.Name = "DropdownFrame"
				DropdownFrame.Parent = Dropdown
				DropdownFrame.BackgroundColor3 = Color3.fromRGB(48, 51, 57)
				DropdownFrame.ClipsDescendants = true
				DropdownFrame.Position = UDim2.new(0, 2, 0, 31)
				DropdownFrame.Selectable = true
				DropdownFrame.Size = UDim2.new(0, mainW, 0, 32)

				DropdownFrameCorner.CornerRadius = UDim.new(0, 8)
				DropdownFrameCorner.Name = "DropdownFrameCorner"
				DropdownFrameCorner.Parent = DropdownFrame

				CurrentSelectedText.Name = "CurrentSelectedText"
				CurrentSelectedText.Parent = DropdownFrame
				CurrentSelectedText.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				CurrentSelectedText.BackgroundTransparency = 1.000
				CurrentSelectedText.Position = UDim2.new(0, 7, 0, 0)
				CurrentSelectedText.Size = UDim2.new(1, -46, 0, 32)
				CurrentSelectedText.Font = Enum.Font.Gotham
				CurrentSelectedText.Text = "..."
				CurrentSelectedText.TextColor3 = Color3.fromRGB(212, 212, 212)
				CurrentSelectedText.TextSize = 14.000
				CurrentSelectedText.TextXAlignment = Enum.TextXAlignment.Left

				ArrowImg.Name = "ArrowImg"
				ArrowImg.Parent = DropdownFrame
				ArrowImg.AnchorPoint = Vector2.new(0, 0.5)
				ArrowImg.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				ArrowImg.BackgroundTransparency = 1.000
				ArrowImg.Position = UDim2.new(1, -30, 0.5, 0)
				ArrowImg.Size = UDim2.new(0, 22, 0, 22)
				ArrowImg.Image = "http://www.roblox.com/asset/?id=6034818372"
				ArrowImg.ImageColor3 = Color3.fromRGB(212, 212, 212)

				DropdownFrameBtn.Name = "DropdownFrameBtn"
				DropdownFrameBtn.Parent = DropdownFrame
				DropdownFrameBtn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				DropdownFrameBtn.BackgroundTransparency = 1.000
				DropdownFrameBtn.Size = UDim2.new(1, 0, 0, 32)
				DropdownFrameBtn.Font = Enum.Font.SourceSans
				DropdownFrameBtn.Text = ""
				DropdownFrameBtn.TextColor3 = Color3.fromRGB(0, 0, 0)
				DropdownFrameBtn.TextSize = 14.000

				local DropdownFrameMainOutline = Instance.new("Frame")
				local DropdownFrameMainOutlineCorner = Instance.new("UICorner")
				local DropdownFrameMain = Instance.new("Frame")
				local DropdownFrameMainCorner = Instance.new("UICorner")
				local DropItemHolderLabel = Instance.new("TextLabel")
				local DropItemHolder = Instance.new("ScrollingFrame")
				local DropItemHolderLayout = Instance.new("UIListLayout")

				DropdownFrameMainOutline.Name = "DropdownFrameMainOutline"
				DropdownFrameMainOutline.Parent = Dropdown
				DropdownFrameMainOutline.BackgroundColor3 = Color3.fromRGB(37, 40, 43)
				DropdownFrameMainOutline.Position = UDim2.new(0, 0, 0, 64)
				DropdownFrameMainOutline.Size = UDim2.new(0, outlineW, 0, 0)
				DropdownFrameMainOutline.Visible = false

				DropdownFrameMainOutlineCorner.CornerRadius = UDim.new(0, 8)
				DropdownFrameMainOutlineCorner.Name = "DropdownFrameMainOutlineCorner"
				DropdownFrameMainOutlineCorner.Parent = DropdownFrameMainOutline

				DropdownFrameMain.Name = "DropdownFrameMain"
				DropdownFrameMain.Parent = Dropdown
				DropdownFrameMain.BackgroundColor3 = Color3.fromRGB(47, 49, 54)
				DropdownFrameMain.ClipsDescendants = true
				DropdownFrameMain.Position = UDim2.new(0, 2, 0, 66)
				DropdownFrameMain.Selectable = true
				DropdownFrameMain.Size = UDim2.new(0, mainW, 0, 0)
				DropdownFrameMain.Visible = false

				DropdownFrameMainCorner.CornerRadius = UDim.new(0, 8)
				DropdownFrameMainCorner.Name = "DropdownFrameMainCorner"
				DropdownFrameMainCorner.Parent = DropdownFrameMain

				DropItemHolderLabel.Name = "ItemHolderLabel"
				DropItemHolderLabel.Parent = DropdownFrameMain
				DropItemHolderLabel.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				DropItemHolderLabel.BackgroundTransparency = 1.000
				DropItemHolderLabel.Position = UDim2.new(0, 7, 0, 0)
				DropItemHolderLabel.Size = UDim2.new(1, -7, 0, 13)
				DropItemHolderLabel.Font = Enum.Font.Gotham
				DropItemHolderLabel.Text = ""
				DropItemHolderLabel.TextColor3 = Color3.fromRGB(212, 212, 212)
				DropItemHolderLabel.TextSize = 14.000
				DropItemHolderLabel.TextXAlignment = Enum.TextXAlignment.Left

				DropItemHolder.Name = "ItemHolder"
				DropItemHolder.Parent = DropItemHolderLabel
				DropItemHolder.Active = true
				DropItemHolder.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				DropItemHolder.BackgroundTransparency = 1.000
				DropItemHolder.Position = UDim2.new(0, 0, 0.215384638, 0)
				DropItemHolder.Size = UDim2.new(1, 0, 0, 0)
				DropItemHolder.CanvasSize = UDim2.new(0, 0, 0, 0)
				DropItemHolder.ScrollBarThickness = 6
				DropItemHolder.BorderSizePixel = 0
				DropItemHolder.ScrollBarImageColor3 = Color3.fromRGB(28, 29, 32)

				DropItemHolderLayout.Name = "ItemHolderLayout"
				DropItemHolderLayout.Parent = DropItemHolder
				DropItemHolderLayout.SortOrder = Enum.SortOrder.LayoutOrder
				DropItemHolderLayout.Padding = UDim.new(0, 0)
				
				DropdownFrameBtn.MouseButton1Click:Connect(function()
					if DropTog == false then
						DropdownFrameMain.Visible = true
						DropdownFrameMainOutline.Visible = true
						Dropdown.Size = UDim2.new(0, W, 0, 73 + DropdownFrameMainOutline.AbsoluteSize.Y)
						refreshChannelCanvas()
						
					else
						Dropdown.Size = UDim2.new(0, W, 0, 73)
						DropdownFrameMain.Visible = false
						DropdownFrameMainOutline.Visible = false
						refreshChannelCanvas()
					end
					DropTog = not DropTog
				end)
				
				
				for i,v in next, list do
					itemcount = itemcount + 1
					
					if itemcount == 1 then
						framesize = 29
					elseif itemcount == 2 then
						framesize = 58
					elseif itemcount >= 3 then
						framesize = 87
					end
					
					local Item = Instance.new("TextButton")
					local ItemCorner = Instance.new("UICorner")
					local ItemText = Instance.new("TextLabel")

					Item.Name = "Item"
					Item.Parent = DropItemHolder
					Item.BackgroundColor3 = Color3.fromRGB(42, 44, 48)
					Item.Size = UDim2.new(1, -6, 0, 29)
					Item.AutoButtonColor = false
					Item.Font = Enum.Font.SourceSans
					Item.Text = ""
					Item.TextColor3 = Color3.fromRGB(0, 0, 0)
					Item.TextSize = 14.000
					Item.BackgroundTransparency = 1

					ItemCorner.CornerRadius = UDim.new(0, 6)
					ItemCorner.Name = "ItemCorner"
					ItemCorner.Parent = Item

					ItemText.Name = "ItemText"
					ItemText.Parent = Item
					ItemText.BackgroundColor3 = Color3.fromRGB(42, 44, 48)
					ItemText.BackgroundTransparency = 1.000
					ItemText.Position = UDim2.new(0, 10, 0, 0)
					ItemText.Size = UDim2.new(1, -20, 0, 29)
					ItemText.Font = Enum.Font.Gotham
					ItemText.TextColor3 = Color3.fromRGB(212, 212, 212)
					ItemText.TextSize = 14.000
					ItemText.TextXAlignment = Enum.TextXAlignment.Left
					ItemText.Text = v
					
					Item.MouseEnter:Connect(function()
						setThemedColor(ItemText, "TextColor3", Color3.fromRGB(255,255,255))
						Item.BackgroundTransparency = 0
					end)
					
					Item.MouseLeave:Connect(function()
						setThemedColor(ItemText, "TextColor3", Color3.fromRGB(212, 212, 212))
						Item.BackgroundTransparency = 1
					end)
					
					Item.MouseButton1Click:Connect(function()
						CurrentSelectedText.Text = v
						pcall(callback, v)
						Dropdown.Size = UDim2.new(0, W, 0, 73)
						DropdownFrameMain.Visible = false
						DropdownFrameMainOutline.Visible = false
						refreshChannelCanvas()
						DropTog = not DropTog
					end)
					
					DropItemHolder.CanvasSize = UDim2.new(0,0,0,DropItemHolderLayout.AbsoluteContentSize.Y)
					
					DropItemHolder.Size = UDim2.new(1, 0, 0, framesize)
					DropdownFrameMain.Size = UDim2.new(0, mainW, 0, framesize + 6)
					DropdownFrameMainOutline.Size = UDim2.new(0, outlineW, 0, framesize + 10)
				end
				
				refreshChannelCanvas()
				
				function DropFunc:Clear()
					for i,v in next, DropItemHolder:GetChildren() do
						if v.Name == "Item" then
							v:Destroy()
						end
                    end						
					
					CurrentSelectedText.Text = "..."
					
					itemcount = 0
					framesize = 0
					DropItemHolder.Size = UDim2.new(1, 0, 0, 0)
					DropdownFrameMain.Size = UDim2.new(0, mainW, 0, 0)
					DropdownFrameMainOutline.Size = UDim2.new(0, outlineW, 0, 0)
					Dropdown.Size = UDim2.new(0, W, 0, 73)
					DropdownFrameMain.Visible = false
					DropdownFrameMainOutline.Visible = false
					refreshChannelCanvas()
				end
				
				function DropFunc:Add(textadd)
					itemcount = itemcount + 1

					if itemcount == 1 then
						framesize = 29
					elseif itemcount == 2 then
						framesize = 58
					elseif itemcount >= 3 then
						framesize = 87
					end

					local Item = Instance.new("TextButton")
					local ItemCorner = Instance.new("UICorner")
					local ItemText = Instance.new("TextLabel")

					Item.Name = "Item"
					Item.Parent = DropItemHolder
					Item.BackgroundColor3 = Color3.fromRGB(42, 44, 48)
					Item.Size = UDim2.new(1, -6, 0, 29)
					Item.AutoButtonColor = false
					Item.Font = Enum.Font.SourceSans
					Item.Text = ""
					Item.TextColor3 = Color3.fromRGB(0, 0, 0)
					Item.TextSize = 14.000
					Item.BackgroundTransparency = 1

					ItemCorner.CornerRadius = UDim.new(0, 6)
					ItemCorner.Name = "ItemCorner"
					ItemCorner.Parent = Item

					ItemText.Name = "ItemText"
					ItemText.Parent = Item
					ItemText.BackgroundColor3 = Color3.fromRGB(42, 44, 48)
					ItemText.BackgroundTransparency = 1.000
					ItemText.Position = UDim2.new(0, 10, 0, 0)
					ItemText.Size = UDim2.new(1, -20, 0, 29)
					ItemText.Font = Enum.Font.Gotham
					ItemText.TextColor3 = Color3.fromRGB(212, 212, 212)
					ItemText.TextSize = 14.000
					ItemText.TextXAlignment = Enum.TextXAlignment.Left
					ItemText.Text = textadd

					Item.MouseEnter:Connect(function()
						setThemedColor(ItemText, "TextColor3", Color3.fromRGB(255,255,255))
						Item.BackgroundTransparency = 0
					end)

					Item.MouseLeave:Connect(function()
						setThemedColor(ItemText, "TextColor3", Color3.fromRGB(212, 212, 212))
						Item.BackgroundTransparency = 1
					end)

					Item.MouseButton1Click:Connect(function()
						CurrentSelectedText.Text = textadd
						pcall(callback, textadd)
						Dropdown.Size = UDim2.new(0, W, 0, 73)
						DropdownFrameMain.Visible = false
						DropdownFrameMainOutline.Visible = false
						refreshChannelCanvas()
						DropTog = not DropTog
					end)

					DropItemHolder.CanvasSize = UDim2.new(0,0,0,DropItemHolderLayout.AbsoluteContentSize.Y)

					DropItemHolder.Size = UDim2.new(1, 0, 0, framesize)
					DropdownFrameMain.Size = UDim2.new(0, mainW, 0, framesize + 6)
					DropdownFrameMainOutline.Size = UDim2.new(0, outlineW, 0, framesize + 10)
				end

				function DropFunc:Set(textadd)
					CurrentSelectedText.Text = textadd or "..."
				end

				return DropFunc
			end

			--// Multi-select список: остаётся открытым при выборе, пункты можно
			--// отмечать/снимать независимо. Подходит для списка команд.
			function ChannelContent:MultiSelect(text, list, callback)
				local MultiFunc = {}
				local selected = {}
				local itemValues = {}
				local rowWidgets = {}
				local dropOpen = false
				local W = targetWidth(401)
				local mainW = W - 4
				local outlineW = W
				local ROW_HEIGHT = 29
				local MAX_VISIBLE_ROWS = 5

				local Multi = Instance.new("Frame")
				local MultiTitle = Instance.new("TextLabel")
				local MultiFrameOutline = Instance.new("Frame")
				local MultiFrameOutlineCorner = Instance.new("UICorner")
				local MultiFrame = Instance.new("Frame")
				local MultiFrameCorner = Instance.new("UICorner")
				local CurrentSelectedText = Instance.new("TextLabel")
				local ArrowImg = Instance.new("ImageLabel")
				local MultiFrameBtn = Instance.new("TextButton")
				local ListOutline = Instance.new("Frame")
				local ListOutlineCorner = Instance.new("UICorner")
				local ListFrame = Instance.new("Frame")
				local ListFrameCorner = Instance.new("UICorner")
				local ListHolder = Instance.new("ScrollingFrame")
				local ListLayout = Instance.new("UIListLayout")
				local EmptyLabel = Instance.new("TextLabel")

				Multi.Name = "MultiSelect"
				Multi.Parent = TargetHolder
				Multi.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				Multi.BackgroundTransparency = 1
				Multi.Position = UDim2.new(0.0796874985, 0, 0.445175439, 0)
				Multi.Size = UDim2.new(0, W, 0, 73)

				MultiTitle.Name = "MultiSelectTitle"
				MultiTitle.Parent = Multi
				MultiTitle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				MultiTitle.BackgroundTransparency = 1
				MultiTitle.Position = UDim2.new(0, 10, 0, 0)
				MultiTitle.Size = UDim2.new(0, W - 20, 0, 29)
				MultiTitle.Font = Enum.Font.Gotham
				MultiTitle.Text = text
				MultiTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
				MultiTitle.TextSize = 14
				MultiTitle.TextXAlignment = Enum.TextXAlignment.Left

				MultiFrameOutline.Name = "MultiSelectFrameOutline"
				MultiFrameOutline.Parent = Multi
				MultiFrameOutline.BackgroundColor3 = Color3.fromRGB(37, 40, 43)
				MultiFrameOutline.Position = UDim2.new(0, 0, 0, 29)
				MultiFrameOutline.Size = UDim2.new(0, outlineW, 0, 36)

				MultiFrameOutlineCorner.CornerRadius = UDim.new(0, 8)
				MultiFrameOutlineCorner.Parent = MultiFrameOutline

				MultiFrame.Name = "MultiSelectFrame"
				MultiFrame.Parent = Multi
				MultiFrame.BackgroundColor3 = Color3.fromRGB(48, 51, 57)
				MultiFrame.ClipsDescendants = true
				MultiFrame.Position = UDim2.new(0, 2, 0, 31)
				MultiFrame.Selectable = true
				MultiFrame.Size = UDim2.new(0, mainW, 0, 32)

				MultiFrameCorner.CornerRadius = UDim.new(0, 8)
				MultiFrameCorner.Parent = MultiFrame

				CurrentSelectedText.Name = "CurrentSelectedText"
				CurrentSelectedText.Parent = MultiFrame
				CurrentSelectedText.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				CurrentSelectedText.BackgroundTransparency = 1
				CurrentSelectedText.Position = UDim2.new(0, 7, 0, 0)
				CurrentSelectedText.Size = UDim2.new(1, -46, 0, 32)
				CurrentSelectedText.Font = Enum.Font.Gotham
				CurrentSelectedText.Text = "..."
				CurrentSelectedText.TextColor3 = Color3.fromRGB(212, 212, 212)
				CurrentSelectedText.TextSize = 14
				CurrentSelectedText.TextXAlignment = Enum.TextXAlignment.Left
				CurrentSelectedText.TextTruncate = Enum.TextTruncate.AtEnd

				ArrowImg.Name = "ArrowImg"
				ArrowImg.Parent = MultiFrame
				ArrowImg.AnchorPoint = Vector2.new(0, 0.5)
				ArrowImg.BackgroundTransparency = 1
				ArrowImg.Position = UDim2.new(1, -30, 0.5, 0)
				ArrowImg.Size = UDim2.new(0, 22, 0, 22)
				ArrowImg.Image = "http://www.roblox.com/asset/?id=6034818372"
				ArrowImg.ImageColor3 = Color3.fromRGB(212, 212, 212)

				MultiFrameBtn.Name = "MultiSelectFrameBtn"
				MultiFrameBtn.Parent = MultiFrame
				MultiFrameBtn.BackgroundTransparency = 1
				MultiFrameBtn.Size = UDim2.new(1, 0, 0, 32)
				MultiFrameBtn.AutoButtonColor = false
				MultiFrameBtn.Font = Enum.Font.SourceSans
				MultiFrameBtn.Text = ""
				MultiFrameBtn.TextSize = 14

				ListOutline.Name = "MultiSelectListOutline"
				ListOutline.Parent = Multi
				ListOutline.BackgroundColor3 = Color3.fromRGB(37, 40, 43)
				ListOutline.Position = UDim2.new(0, 0, 0, 64)
				ListOutline.Size = UDim2.new(0, outlineW, 0, 0)
				ListOutline.Visible = false

				ListOutlineCorner.CornerRadius = UDim.new(0, 8)
				ListOutlineCorner.Parent = ListOutline

				ListFrame.Name = "MultiSelectListFrame"
				ListFrame.Parent = Multi
				ListFrame.BackgroundColor3 = Color3.fromRGB(47, 49, 54)
				ListFrame.ClipsDescendants = true
				ListFrame.Position = UDim2.new(0, 2, 0, 66)
				ListFrame.Selectable = true
				ListFrame.Size = UDim2.new(0, mainW, 0, 0)
				ListFrame.Visible = false

				ListFrameCorner.CornerRadius = UDim.new(0, 8)
				ListFrameCorner.Parent = ListFrame

				ListHolder.Name = "MultiSelectList"
				ListHolder.Parent = ListFrame
				ListHolder.Active = true
				ListHolder.BackgroundTransparency = 1
				ListHolder.BorderSizePixel = 0
				ListHolder.Position = UDim2.new(0, 0, 0, 2)
				ListHolder.Size = UDim2.new(1, 0, 0, 0)
				ListHolder.CanvasSize = UDim2.new(0, 0, 0, 0)
				ListHolder.AutomaticCanvasSize = Enum.AutomaticSize.Y
				ListHolder.ScrollBarThickness = 4
				ListHolder.ScrollBarImageColor3 = Color3.fromRGB(88, 92, 99)
				ListHolder.ScrollBarImageTransparency = 0.3

				ListLayout.Name = "MultiSelectListLayout"
				ListLayout.Parent = ListHolder
				ListLayout.FillDirection = Enum.FillDirection.Vertical
				ListLayout.SortOrder = Enum.SortOrder.LayoutOrder
				ListLayout.Padding = UDim.new(0, 0)

				EmptyLabel.Name = "MultiSelectEmpty"
				EmptyLabel.Parent = ListFrame
				EmptyLabel.BackgroundTransparency = 1
				EmptyLabel.Position = UDim2.new(0, 0, 0, 0)
				EmptyLabel.Size = UDim2.new(1, 0, 0, ROW_HEIGHT)
				EmptyLabel.Font = Enum.Font.Gotham
				EmptyLabel.Text = "Нет команд"
				EmptyLabel.TextColor3 = Color3.fromRGB(127, 131, 137)
				EmptyLabel.TextSize = 13
				EmptyLabel.TextXAlignment = Enum.TextXAlignment.Center
				EmptyLabel.Visible = false

				local function getSelectedList()
					local result = {}
					for _, value in ipairs(itemValues) do
						if selected[value] then
							result[#result + 1] = value
						end
					end
					return result
				end

				local function updateSummary()
					local chosen = getSelectedList()
					if #chosen == 0 then
						CurrentSelectedText.Text = #itemValues == 0 and "Нет команд" or "..."
					elseif #chosen <= 2 then
						CurrentSelectedText.Text = table.concat(chosen, ", ")
					else
						CurrentSelectedText.Text = table.concat(chosen, ", ", 1, 2) .. " +" .. tostring(#chosen - 2)
					end
				end

				local function applyLayout()
					local count = #itemValues
					local listH = 0
					if count == 0 then
						EmptyLabel.Visible = dropOpen
						ListHolder.Visible = false
						if dropOpen then listH = ROW_HEIGHT end
					else
						EmptyLabel.Visible = false
						ListHolder.Visible = dropOpen
						listH = math.min(count, MAX_VISIBLE_ROWS) * ROW_HEIGHT
						ListHolder.Size = UDim2.new(1, 0, 0, listH)
						ListHolder.CanvasSize = UDim2.new(0, 0, 0, count * ROW_HEIGHT)
					end
					ListOutline.Visible = dropOpen
					ListFrame.Visible = dropOpen
					if dropOpen then
						ListOutline.Size = UDim2.new(0, outlineW, 0, listH + 10)
						ListFrame.Size = UDim2.new(0, mainW, 0, listH + 6)
						Multi.Size = UDim2.new(0, W, 0, 73 + listH + 10)
					else
						ListOutline.Size = UDim2.new(0, outlineW, 0, 0)
						ListFrame.Size = UDim2.new(0, mainW, 0, 0)
						Multi.Size = UDim2.new(0, W, 0, 73)
					end
					refreshChannelCanvas()
					task.defer(refreshChannelCanvas)
				end

				local function updateRowVisual(value)
					local widget = rowWidgets[value]
					if not widget then return end
					local isSelected = selected[value] == true
					widget.check.Visible = isSelected
					if isSelected then
						setThemedColor(widget.text, "TextColor3", Color3.fromRGB(255, 255, 255))
					else
						setThemedColor(widget.text, "TextColor3", Color3.fromRGB(212, 212, 212))
					end
				end

				local function rebuildRows(newList)
					for _, child in ipairs(ListHolder:GetChildren()) do
						if child:IsA("TextButton") then
							child:Destroy()
						end
					end
					itemValues = {}
					rowWidgets = {}
					local seen = {}
					local source = type(newList) == "table" and newList or {}
					for _, raw in ipairs(source) do
						local value = tostring(raw)
						if value ~= "" and not seen[value] then
							seen[value] = true
							itemValues[#itemValues + 1] = value
							local order = #itemValues
							local Item = Instance.new("TextButton")
							local ItemCorner = Instance.new("UICorner")
							local ItemText = Instance.new("TextLabel")
							local Check = Instance.new("TextLabel")

							Item.Name = "Item"
							Item.Parent = ListHolder
							Item.LayoutOrder = order
							Item.BackgroundColor3 = Color3.fromRGB(42, 44, 48)
							Item.BackgroundTransparency = 1
							Item.BorderSizePixel = 0
							Item.Size = UDim2.new(1, -4, 0, ROW_HEIGHT)
							Item.AutoButtonColor = false
							Item.Font = Enum.Font.SourceSans
							Item.Text = ""
							Item.TextSize = 14

							ItemCorner.CornerRadius = UDim.new(0, 6)
							ItemCorner.Parent = Item

							Check.Name = "Check"
							Check.Parent = Item
							Check.BackgroundTransparency = 1
							Check.Position = UDim2.new(0, 8, 0, 0)
							Check.Size = UDim2.new(0, 18, 0, ROW_HEIGHT)
							Check.Font = Enum.Font.GothamBold
							Check.Text = "✓"
							Check.TextColor3 = Color3.fromRGB(67, 181, 129)
							Check.TextSize = 14
							Check.TextXAlignment = Enum.TextXAlignment.Left
							Check.Visible = false

							ItemText.Name = "ItemText"
							ItemText.Parent = Item
							ItemText.BackgroundTransparency = 1
							ItemText.Position = UDim2.new(0, 28, 0, 0)
							ItemText.Size = UDim2.new(1, -36, 0, ROW_HEIGHT)
							ItemText.Font = Enum.Font.Gotham
							ItemText.Text = value
							ItemText.TextColor3 = Color3.fromRGB(212, 212, 212)
							ItemText.TextSize = 14
							ItemText.TextXAlignment = Enum.TextXAlignment.Left
							ItemText.TextTruncate = Enum.TextTruncate.AtEnd

							rowWidgets[value] = {button = Item, text = ItemText, check = Check}

							Item.MouseEnter:Connect(function()
								Item.BackgroundTransparency = 0
								setThemedColor(ItemText, "TextColor3", Color3.fromRGB(255, 255, 255))
							end)
							Item.MouseLeave:Connect(function()
								Item.BackgroundTransparency = 1
								if selected[value] then
									setThemedColor(ItemText, "TextColor3", Color3.fromRGB(255, 255, 255))
								else
									setThemedColor(ItemText, "TextColor3", Color3.fromRGB(212, 212, 212))
								end
							end)
							Item.MouseButton1Click:Connect(function()
								selected[value] = not selected[value] and true or nil
								updateRowVisual(value)
								updateSummary()
								pcall(callback, getSelectedList())
							end)
						end
					end

					local removed = false
					for value in pairs(selected) do
						if not seen[value] then
							selected[value] = nil
							removed = true
						end
					end
					for _, value in ipairs(itemValues) do
						updateRowVisual(value)
					end
					updateSummary()
					applyLayout()
					if removed then
						pcall(callback, getSelectedList())
					end
				end

				MultiFrameBtn.MouseButton1Click:Connect(function()
					dropOpen = not dropOpen
					if dropOpen then
						ListHolder.CanvasPosition = Vector2.new(0, 0)
					end
					applyLayout()
				end)

				function MultiFunc:Clear()
					selected = {}
					rebuildRows({})
				end

				function MultiFunc:Add(value)
					if value == nil then return end
					local nextList = {}
					for _, existing in ipairs(itemValues) do
						nextList[#nextList + 1] = existing
					end
					nextList[#nextList + 1] = tostring(value)
					rebuildRows(nextList)
				end

				function MultiFunc:SetList(newList)
					rebuildRows(newList)
				end

				function MultiFunc:GetSelected()
					return getSelectedList()
				end

				function MultiFunc:SetSelected(value, state)
					value = tostring(value)
					if not rowWidgets[value] then return end
					local nextState = state and true or false
					local oldState = selected[value] == true
					if oldState == nextState then return end
					selected[value] = nextState and true or nil
					updateRowVisual(value)
					updateSummary()
					pcall(callback, getSelectedList())
				end

				function MultiFunc:Close()
					if not dropOpen then return end
					dropOpen = false
					applyLayout()
				end

				rebuildRows(list)
				return MultiFunc
			end
			function ChannelContent:Colorpicker(text, preset, callback)
				local OldToggleColor = Color3.fromRGB(0, 0, 0)
				local OldColor = Color3.fromRGB(0, 0, 0)
				local OldColorSelectionPosition = nil
				local OldHueSelectionPosition = nil
				local ColorH, ColorS, ColorV = 1, 1, 1
				local RainbowColorPicker = false
				local ColorPickerInput = nil
				local ColorInput = nil
				local HueInput = nil
				
				local Colorpicker = Instance.new("Frame")
				local ColorpickerTitle = Instance.new("TextLabel")
				local ColorpickerFrameOutline = Instance.new("Frame")
				local ColorpickerFrameOutlineCorner = Instance.new("UICorner")
				local ColorpickerFrame = Instance.new("Frame")
				local ColorpickerFrameCorner = Instance.new("UICorner")
				local Color = Instance.new("ImageLabel")
				local ColorCorner = Instance.new("UICorner")
				local ColorSelection = Instance.new("ImageLabel")
				local Hue = Instance.new("ImageLabel")
				local HueCorner = Instance.new("UICorner")
				local HueGradient = Instance.new("UIGradient")
				local HueSelection = Instance.new("ImageLabel")
				local PresetClr = Instance.new("Frame")
				local PresetClrCorner = Instance.new("UICorner")

				Colorpicker.Name = "Colorpicker"
				Colorpicker.Parent = TargetHolder
				Colorpicker.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				Colorpicker.BackgroundTransparency = 1.000
				Colorpicker.Position = UDim2.new(0.0895741582, 0, 0.474232763, 0)
				Colorpicker.Size = UDim2.new(0, targetWidth(403), 0, 175)

				ColorpickerTitle.Name = "ColorpickerTitle"
				ColorpickerTitle.Parent = Colorpicker
				ColorpickerTitle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				ColorpickerTitle.BackgroundTransparency = 1.000
				ColorpickerTitle.Position = UDim2.new(0, 10, 0, 0)
				ColorpickerTitle.Size = UDim2.new(0, 200, 0, 29)
				ColorpickerTitle.Font = Enum.Font.Gotham
				ColorpickerTitle.Text = text or "Colorpicker"
				ColorpickerTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
				ColorpickerTitle.TextSize = 14.000
				ColorpickerTitle.TextXAlignment = Enum.TextXAlignment.Left

				ColorpickerFrameOutline.Name = "ColorpickerFrameOutline"
				ColorpickerFrameOutline.Parent = ColorpickerTitle
				ColorpickerFrameOutline.BackgroundColor3 = Color3.fromRGB(37, 40, 43)
				ColorpickerFrameOutline.Position = UDim2.new(0, 0, 0.991999984, 0)
				ColorpickerFrameOutline.Size = UDim2.new(0, 238, 0, 139)

				ColorpickerFrameOutlineCorner.CornerRadius = UDim.new(0, 8)
				ColorpickerFrameOutlineCorner.Name = "ColorpickerFrameOutlineCorner"
				ColorpickerFrameOutlineCorner.Parent = ColorpickerFrameOutline

				ColorpickerFrame.Name = "ColorpickerFrame"
				ColorpickerFrame.Parent = ColorpickerTitle
				ColorpickerFrame.BackgroundColor3 = Color3.fromRGB(54, 57, 63)
				ColorpickerFrame.ClipsDescendants = true
				ColorpickerFrame.Position = UDim2.new(0.00999999978, 0, 1.06638515, 0)
				ColorpickerFrame.Selectable = true
				ColorpickerFrame.Size = UDim2.new(0, 234, 0, 135)

				ColorpickerFrameCorner.CornerRadius = UDim.new(0, 8)
				ColorpickerFrameCorner.Name = "ColorpickerFrameCorner"
				ColorpickerFrameCorner.Parent = ColorpickerFrame

				Color.Name = "Color"
				Color.Parent = ColorpickerFrame
				Color.BackgroundColor3 = Color3.fromRGB(255, 0, 4)
				Color.Position = UDim2.new(0, 10, 0, 10)
				Color.Size = UDim2.new(0, 154, 0, 118)
				Color.ZIndex = 10
				Color.Image = "rbxassetid://4155801252"

				ColorCorner.CornerRadius = UDim.new(0, 6)
				ColorCorner.Name = "ColorCorner"
				ColorCorner.Parent = Color

				ColorSelection.Name = "ColorSelection"
				ColorSelection.Parent = Color
				ColorSelection.AnchorPoint = Vector2.new(0.5, 0.5)
				ColorSelection.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				ColorSelection.BackgroundTransparency = 1.000
				ColorSelection.Position = UDim2.new(preset and select(3, Color3.toHSV(preset)))
				ColorSelection.Size = UDim2.new(0, 18, 0, 18)
				ColorSelection.Image = "http://www.roblox.com/asset/?id=4805639000"
				ColorSelection.ScaleType = Enum.ScaleType.Fit

				Hue.Name = "Hue"
				Hue.Parent = ColorpickerFrame
				Hue.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				Hue.Position = UDim2.new(0, 171, 0, 10)
				Hue.Size = UDim2.new(0, 18, 0, 118)

				HueCorner.CornerRadius = UDim.new(0, 6)
				HueCorner.Name = "HueCorner"
				HueCorner.Parent = Hue

				HueGradient.Color = ColorSequence.new {
					ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 0, 4)),
					ColorSequenceKeypoint.new(0.20, Color3.fromRGB(234, 255, 0)),
					ColorSequenceKeypoint.new(0.40, Color3.fromRGB(21, 255, 0)),
					ColorSequenceKeypoint.new(0.60, Color3.fromRGB(0, 255, 255)),
					ColorSequenceKeypoint.new(0.80, Color3.fromRGB(0, 17, 255)),
					ColorSequenceKeypoint.new(0.90, Color3.fromRGB(255, 0, 251)),
					ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 0, 4))
				}				
				HueGradient.Rotation = 270
				HueGradient.Name = "HueGradient"
				HueGradient.Parent = Hue

				HueSelection.Name = "HueSelection"
				HueSelection.Parent = Hue
				HueSelection.AnchorPoint = Vector2.new(0.5, 0.5)
				HueSelection.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				HueSelection.BackgroundTransparency = 1.000
				HueSelection.Position = UDim2.new(0.48, 0, 1 - select(1, Color3.toHSV(preset)))
				HueSelection.Size = UDim2.new(0, 18, 0, 18)
				HueSelection.Image = "http://www.roblox.com/asset/?id=4805639000"

				PresetClr.Name = "PresetClr"
				PresetClr.Parent = ColorpickerFrame
				PresetClr.BackgroundColor3 = preset
				PresetClr.Position = UDim2.new(0.846153855, 0, 0.0740740746, 0)
				PresetClr.Size = UDim2.new(0, 25, 0, 25)

				PresetClrCorner.CornerRadius = UDim.new(0, 6)
				PresetClrCorner.Name = "PresetClrCorner"
				PresetClrCorner.Parent = PresetClr
				
				local function UpdateColorPicker(nope)
					PresetClr.BackgroundColor3 = Color3.fromHSV(ColorH, ColorS, ColorV)
					Color.BackgroundColor3 = Color3.fromHSV(ColorH, 1, 1)

					pcall(callback, PresetClr.BackgroundColor3)
				end

				ColorH =
					1 -
					(math.clamp(HueSelection.AbsolutePosition.Y - Hue.AbsolutePosition.Y, 0, Hue.AbsoluteSize.Y) /
						Hue.AbsoluteSize.Y)
				ColorS =
					(math.clamp(ColorSelection.AbsolutePosition.X - Color.AbsolutePosition.X, 0, Color.AbsoluteSize.X) /
						Color.AbsoluteSize.X)
				ColorV =
					1 -
					(math.clamp(ColorSelection.AbsolutePosition.Y - Color.AbsolutePosition.Y, 0, Color.AbsoluteSize.Y) /
						Color.AbsoluteSize.Y)

				PresetClr.BackgroundColor3 = preset
				Color.BackgroundColor3 = preset
				pcall(callback, PresetClr.BackgroundColor3)

				Color.InputBegan:Connect(
					function(input)
						if input.UserInputType == Enum.UserInputType.MouseButton1 then

							if ColorInput then
								ColorInput:Disconnect()
							end

							ColorInput =
								RunService.RenderStepped:Connect(
									function()
									local ColorX =
										(math.clamp(Mouse.X - Color.AbsolutePosition.X, 0, Color.AbsoluteSize.X) /
											Color.AbsoluteSize.X)
									local ColorY =
										(math.clamp(Mouse.Y - Color.AbsolutePosition.Y, 0, Color.AbsoluteSize.Y) /
											Color.AbsoluteSize.Y)

									ColorSelection.Position = UDim2.new(ColorX, 0, ColorY, 0)
									ColorS = ColorX
									ColorV = 1 - ColorY

									UpdateColorPicker(true)
								end
								)
						end
					end
				)

				Color.InputEnded:Connect(
					function(input)
						if input.UserInputType == Enum.UserInputType.MouseButton1 then
							if ColorInput then
								ColorInput:Disconnect()
							end
						end
					end
				)

				Hue.InputBegan:Connect(
					function(input)
						if input.UserInputType == Enum.UserInputType.MouseButton1 then


							if HueInput then
								HueInput:Disconnect()
							end

							HueInput =
								RunService.RenderStepped:Connect(
									function()
									local HueY =
										(math.clamp(Mouse.Y - Hue.AbsolutePosition.Y, 0, Hue.AbsoluteSize.Y) /
											Hue.AbsoluteSize.Y)

									HueSelection.Position = UDim2.new(0.48, 0, HueY, 0)
									ColorH = 1 - HueY

									UpdateColorPicker(true)
								end
								)
						end
					end
				)

				Hue.InputEnded:Connect(
					function(input)
						if input.UserInputType == Enum.UserInputType.MouseButton1 then
							if HueInput then
								HueInput:Disconnect()
							end
						end
					end
				)
				
				refreshChannelCanvas()
			end
			
			function ChannelContent:Textbox(text, placetext, disapper, callback)
				local Textbox = Instance.new("Frame")
				local TextboxTitle = Instance.new("TextLabel")
				local TextboxFrameOutline = Instance.new("Frame")
				local TextboxFrameOutlineCorner = Instance.new("UICorner")
				local TextboxFrame = Instance.new("Frame")
				local TextboxFrameCorner = Instance.new("UICorner")
				local TextBox = Instance.new("TextBox")
				local W = targetWidth(401)
				local mainW = W - 4
				local outlineW = W

				Textbox.Name = "Textbox"
				Textbox.Parent = TargetHolder
				Textbox.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				Textbox.BackgroundTransparency = 1.000
				Textbox.Position = UDim2.new(0.0796874985, 0, 0.445175439, 0)
				Textbox.Size = UDim2.new(0, W, 0, 73)

				TextboxTitle.Name = "TextboxTitle"
				TextboxTitle.Parent = Textbox
				TextboxTitle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				TextboxTitle.BackgroundTransparency = 1.000
				TextboxTitle.Position = UDim2.new(0, 10, 0, 0)
				TextboxTitle.Size = UDim2.new(0, W - 20, 0, 29)
				TextboxTitle.Font = Enum.Font.Gotham
				TextboxTitle.Text = text
				TextboxTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
				TextboxTitle.TextSize = 14.000
				TextboxTitle.TextXAlignment = Enum.TextXAlignment.Left

				TextboxFrameOutline.Name = "TextboxFrameOutline"
				TextboxFrameOutline.Parent = Textbox
				TextboxFrameOutline.BackgroundColor3 = Color3.fromRGB(37, 40, 43)
				TextboxFrameOutline.Position = UDim2.new(0, 0, 0, 29)
				TextboxFrameOutline.Size = UDim2.new(0, outlineW, 0, 36)

				TextboxFrameOutlineCorner.CornerRadius = UDim.new(0, 8)
				TextboxFrameOutlineCorner.Name = "TextboxFrameOutlineCorner"
				TextboxFrameOutlineCorner.Parent = TextboxFrameOutline

				TextboxFrame.Name = "TextboxFrame"
				TextboxFrame.Parent = Textbox
				TextboxFrame.BackgroundColor3 = Color3.fromRGB(48, 51, 57)
				TextboxFrame.ClipsDescendants = true
				TextboxFrame.Position = UDim2.new(0, 2, 0, 31)
				TextboxFrame.Selectable = true
				TextboxFrame.Size = UDim2.new(0, mainW, 0, 32)

				TextboxFrameCorner.CornerRadius = UDim.new(0, 8)
				TextboxFrameCorner.Name = "TextboxFrameCorner"
				TextboxFrameCorner.Parent = TextboxFrame

				TextBox.Parent = TextboxFrame
				TextBox.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				TextBox.BackgroundTransparency = 1.000
				TextBox.Position = UDim2.new(0, 7, 0, 0)
				TextBox.Size = UDim2.new(1, -14, 0, 32)
				TextBox.Font = Enum.Font.Gotham
				TextBox.PlaceholderColor3 = Color3.fromRGB(91, 95, 101)
				TextBox.PlaceholderText = placetext
				TextBox.Text = ""
				TextBox.TextColor3 = Color3.fromRGB(193, 195, 197)
				TextBox.TextSize = 14.000
				TextBox.TextXAlignment = Enum.TextXAlignment.Left
				
				TextBox.Focused:Connect(function()
					TweenService:Create(
						TextboxFrameOutline,
						TweenInfo.new(.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
						{BackgroundColor3 = themedTweenColor(TextboxFrameOutline, "BackgroundColor3", Color3.fromRGB(114, 137, 228))}
					):Play()
				end)
				
				TextBox.FocusLost:Connect(function(ep)
					TweenService:Create(
						TextboxFrameOutline,
						TweenInfo.new(.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
						{BackgroundColor3 = themedTweenColor(TextboxFrameOutline, "BackgroundColor3", Color3.fromRGB(37, 40, 43))}
					):Play()
					if ep then
						if #TextBox.Text > 0 then
							pcall(callback, TextBox.Text)
							if disapper then
								TextBox.Text = ""
							end
						end
					end
				end)
				
				refreshChannelCanvas()
			end
			
			function ChannelContent:Label(text)
				local Label = Instance.new("TextButton")
				local LabelCorner = Instance.new("UICorner")
				local LabelTitle = Instance.new("TextLabel")

				Label.Name = "Label"
				Label.Parent = TargetHolder
				Label.BackgroundColor3 = Color3.fromRGB(54, 57, 63)
				Label.BorderSizePixel = 0
				Label.Position = UDim2.new(0.261979163, 0, 0.190789461, 0)
				Label.Size = UDim2.new(0, targetWidth(401), 0, 36)
				Label.AutoButtonColor = false
				Label.Font = Enum.Font.Gotham
				Label.Text = ""
				Label.TextColor3 = Color3.fromRGB(255, 255, 255)
				Label.TextSize = 14.000

				LabelCorner.CornerRadius = UDim.new(0, 8)
				LabelCorner.Name = "LabelCorner"
				LabelCorner.Parent = Label

				LabelTitle.Name = "LabelTitle"
				LabelTitle.Parent = Label
				LabelTitle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				LabelTitle.BackgroundTransparency = 1.000
				LabelTitle.Position = UDim2.new(0, 10, 0, 0)
				LabelTitle.Size = UDim2.new(1, -20, 0, 36)
				LabelTitle.Font = Enum.Font.Gotham
				LabelTitle.Text = text
				LabelTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
				LabelTitle.TextSize = 14.000
				LabelTitle.TextXAlignment = Enum.TextXAlignment.Left
				
				refreshChannelCanvas()
			end
			
			function ChannelContent:Bind(text, presetbind, callback)
				local bindInputService = game:GetService("UserInputService")
				local Key = getBindPresetName(presetbind)
				local Keybind = Instance.new("TextButton")
				local KeybindCorner = Instance.new("UICorner")
				local KeybindTitle = Instance.new("TextLabel")
				local KeybindText = Instance.new("TextLabel")

				Keybind.Name = "Keybind"
				Keybind.Parent = TargetHolder
				Keybind.BackgroundColor3 = Color3.fromRGB(54, 57, 63)
				Keybind.BorderSizePixel = 0
				Keybind.Position = UDim2.new(0.261979163, 0, 0.190789461, 0)
				Keybind.Size = UDim2.new(0, targetWidth(401), 0, 36)
				Keybind.AutoButtonColor = false
				Keybind.Font = Enum.Font.Gotham
				Keybind.Text = ""
				Keybind.TextColor3 = Color3.fromRGB(255, 255, 255)
				Keybind.TextSize = 14.000

				KeybindCorner.CornerRadius = UDim.new(0, 8)
				KeybindCorner.Name = "KeybindCorner"
				KeybindCorner.Parent = Keybind

				KeybindTitle.Name = "KeybindTitle"
				KeybindTitle.Parent = Keybind
				KeybindTitle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				KeybindTitle.BackgroundTransparency = 1.000
				KeybindTitle.Position = UDim2.new(0, 10, 0, 0)
				KeybindTitle.Size = UDim2.new(1, -115, 0, 36)
				KeybindTitle.Font = Enum.Font.Gotham
				KeybindTitle.Text = text
				KeybindTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
				KeybindTitle.TextSize = 14.000
				KeybindTitle.TextXAlignment = Enum.TextXAlignment.Left

				KeybindText.Name = "KeybindText"
				KeybindText.Parent = Keybind
				KeybindText.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				KeybindText.BackgroundTransparency = 1.000
				KeybindText.Position = UDim2.new(1, -97, 0, 0)
				KeybindText.Size = UDim2.new(0, 85, 0, 36)
				KeybindText.Font = Enum.Font.Gotham
				KeybindText.Text = formatBindName(Key)
				KeybindText.TextColor3 = Color3.fromRGB(212, 212, 212)
				KeybindText.TextSize = 14.000
				KeybindText.TextXAlignment = Enum.TextXAlignment.Right
				
				local bindCapturing = false
				Keybind.MouseButton1Click:Connect(function()
					bindCapturing = true
					KeybindText.Text = "..."
					local okWait, inputwait = pcall(function()
						return bindInputService.InputBegan:wait()
					end)
					local newKey = okWait and getInputBindName(inputwait) or nil
					if newKey then
						Key = newKey
					end
					KeybindText.Text = formatBindName(Key)
					bindCapturing = false
				end)
				
				local function isBindKey(input)
					return not bindCapturing and KeybindText.Text ~= "..." and getInputBindName(input) == Key
				end
				local bindMouseDown = false
				bindInputService.InputBegan:Connect(function(input, gameProcessed)
					if not isBindKey(input) then return end
					-- Не блокируем клавиши из-за GUI: после клика по кнопкам Roblox может
					-- помечать ввод как gameProcessed. Блокируем только ввод текста.
					local ok, focused = pcall(function()
						return bindInputService:GetFocusedTextBox()
					end)
					if ok and focused then return end
					local isMouseBind = input.UserInputType ~= Enum.UserInputType.Keyboard
					if isMouseBind then
						-- Клики по интерфейсу не должны срабатывать как игровой бинд.
						if gameProcessed then return end
						bindMouseDown = true
					end
					pcall(callback, input, true)
				end)
				bindInputService.InputEnded:Connect(function(input, gameProcessed)
					if not isBindKey(input) then return end
					if input.UserInputType ~= Enum.UserInputType.Keyboard then
						if not bindMouseDown then return end
						bindMouseDown = false
					end
					pcall(callback, input, false)
				end)
				refreshChannelCanvas()
			end
			
			--// Создаёт отдельную панельку внутри канала и возвращает прокси с теми же
			-- методами добавления элементов (Toggle/Bind/Slider/...). Элементы,
			-- добавленные через панельку, лежат вместе в одном блоке.
			function ChannelContent:Panel(title)
				local Panel = Instance.new("Frame")
				local PanelCorner = Instance.new("UICorner")
				local PanelPadding = Instance.new("UIPadding")
				local PanelLayout = Instance.new("UIListLayout")

				Panel.Name = "Panel"
				Panel.Parent = ChannelHolder
				Panel.BackgroundColor3 = Color3.fromRGB(47, 49, 54)
				Panel.BorderSizePixel = 0
				Panel.Size = UDim2.new(0, PANEL_CONTENT_WIDTH + 20, 0, 0)
				Panel.AutomaticSize = Enum.AutomaticSize.Y
				Panel.ClipsDescendants = false

				PanelCorner.CornerRadius = UDim.new(0, 10)
				PanelCorner.Parent = Panel

				PanelPadding.PaddingTop = UDim.new(0, 10)
				PanelPadding.PaddingBottom = UDim.new(0, 10)
				PanelPadding.PaddingLeft = UDim.new(0, 10)
				PanelPadding.PaddingRight = UDim.new(0, 10)
				PanelPadding.Parent = Panel

				PanelLayout.Name = "PanelLayout"
				PanelLayout.Parent = Panel
				PanelLayout.SortOrder = Enum.SortOrder.LayoutOrder
				PanelLayout.Padding = UDim.new(0, 5)

				if title and title ~= "" then
					local PanelTitle = Instance.new("TextLabel")
					PanelTitle.Name = "PanelTitle"
					PanelTitle.Parent = Panel
					PanelTitle.BackgroundTransparency = 1
					PanelTitle.Size = UDim2.new(0, PANEL_CONTENT_WIDTH, 0, 24)
					PanelTitle.Font = Enum.Font.GothamSemibold
					PanelTitle.Text = title
					PanelTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
					PanelTitle.TextSize = 14
					PanelTitle.TextXAlignment = Enum.TextXAlignment.Left
				end

				local PanelContent = Instance.new("Frame")
				local PanelContentLayout = Instance.new("UIListLayout")

				PanelContent.Name = "PanelContent"
				PanelContent.Parent = Panel
				PanelContent.BackgroundTransparency = 1
				PanelContent.BorderSizePixel = 0
				PanelContent.Size = UDim2.new(0, PANEL_CONTENT_WIDTH, 0, 0)
				PanelContent.AutomaticSize = Enum.AutomaticSize.Y
				PanelContent.ClipsDescendants = false

				PanelContentLayout.Name = "PanelContentLayout"
				PanelContentLayout.Parent = PanelContent
				PanelContentLayout.SortOrder = Enum.SortOrder.LayoutOrder
				PanelContentLayout.Padding = UDim.new(0, 5)

				panelFrames[#panelFrames + 1] = Panel
				refreshChannelCanvas()

				local Proxy = {}
				local methods = {"Toggle", "Bind", "Button", "Slider", "Dropdown", "MultiSelect", "Colorpicker", "Textbox", "Label", "Seperator"}
				for _, methodName in ipairs(methods) do
					Proxy[methodName] = function(_, ...)
						local previous = TargetHolder
						TargetHolder = PanelContent
						local ok, result = pcall(ChannelContent[methodName], ChannelContent, ...)
						TargetHolder = previous
						refreshChannelCanvas()
						if not ok then
							error(result, 0)
						end
						return result
					end
				end
				Proxy.MultiDropdown = Proxy.MultiSelect
				Proxy._frame = Panel
				return Proxy
			end

			channelEntry.button = ChannelBtn
			channelEntry.content = ChannelContent
			serverEntry.channels[text] = channelEntry
			return ChannelContent
		end
		
		serverEntry.channelHold = ChannelHold
		CustomServers.registerServer(Server, serverEntry)
		return ChannelHold
	end
	CustomServers.init()
	return ServerHold
end
return DiscordLib
