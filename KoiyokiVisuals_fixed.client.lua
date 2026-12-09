-- LocalScript -> StarterPlayer > StarterPlayerScripts
-- koiyoki visuals: всё работает ТОЛЬКО на твоём клиенте.

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TS = game:GetService("TweenService")
local RS = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local MPS = game:GetService("MarketplaceService")
local Debris = game:GetService("Debris")
local player = Players.LocalPlayer

------------------------------------------------------------
-- ТЕМА И ХЕЛПЕРЫ
------------------------------------------------------------
local ACCENT0 = Color3.fromRGB(214, 32, 38)
local C = {
	bg = Color3.fromRGB(12, 12, 15),
	card = Color3.fromRGB(18, 18, 22),
	panel2 = Color3.fromRGB(40, 40, 48),
	text = Color3.fromRGB(242, 242, 247),
	sub = Color3.fromRGB(140, 140, 155),
	accent = ACCENT0,
	good = Color3.fromRGB(80, 200, 120),
	line = Color3.fromRGB(255, 255, 255),
}
local THEME_DEFAULT = {cardTr = 0.25, dim = 0.55, scale = 1, island = true, islandMusic = true}

local cardList, accentObjs = {}, {}
local function reg(o, prop) table.insert(accentObjs, {o, prop}) end

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in props do o[k] = v end
	o.Parent = parent
	return o
end
local function corner(o, r) new("UICorner", {CornerRadius = UDim.new(0, r or 14)}, o) end
local function px(x, y) return UDim2.fromOffset(x, y) end
local function stroke(o, tr) return new("UIStroke", {Color = C.line, Transparency = tr or 0.88, Thickness = 1.5}, o) end
local function isPointer(i)
	return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
end

local function fmtTime(sec)
	sec = math.max(0, math.floor(sec or 0))
	return string.format("%d:%02d", sec // 60, sec % 60)
end

-- Тап-шина: вместо Activated, который на телефоне срабатывает через раз.
-- Работает и мышью, и пальцем; свайп по списку не считается нажатием.
local tapCb, tapObj, tapMoved, tapPos = nil, nil, false, nil
local function insideObj(obj, pos)
	if not obj then return false end
	local a, s = obj.AbsolutePosition, obj.AbsoluteSize
	return pos.X >= a.X and pos.X <= a.X + s.X and pos.Y >= a.Y and pos.Y <= a.Y + s.Y
end
UIS.InputChanged:Connect(function(i)
	if tapCb and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
		if tapPos and (i.Position - tapPos).Magnitude > 10 then tapMoved = true end
	end
end)
UIS.InputEnded:Connect(function(i)
	if not tapCb or not isPointer(i) then return end
	local cb, obj, moved = tapCb, tapObj, tapMoved
	tapCb, tapObj, tapMoved, tapPos = nil, nil, false, nil
	if not moved and insideObj(obj, i.Position) then cb() end
end)
local function onTap(obj, cb)
	obj.InputBegan:Connect(function(i)
		if isPointer(i) then
			tapCb, tapObj, tapMoved, tapPos = cb, obj, false, i.Position
		end
	end)
end

local function card(parent, x, y, w, h)
	local f = new("Frame", {BackgroundColor3 = C.card, BackgroundTransparency = 0.25,
		Position = px(x, y), Size = px(w, h)}, parent)
	corner(f, 24)
	stroke(f)
	table.insert(cardList, f)
	return f
end

local function label(parent, str, x, y, w, h, size, color, bold, align)
	return new("TextLabel", {BackgroundTransparency = 1, Position = px(x, y), Size = px(w, h),
		Text = str, TextSize = size or 14, TextColor3 = color or C.text,
		Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham,
		TextXAlignment = align or Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd}, parent)
end

local function button(parent, str, x, y, w, h, cb, col)
	local b = new("TextButton", {Position = px(x, y), Size = px(w, h), Text = str,
		BackgroundColor3 = col or C.panel2, TextColor3 = C.text,
		Font = Enum.Font.GothamBold, TextSize = 13, AutoButtonColor = true}, parent)
	corner(b, 14)
	onTap(b, cb)
	if col == ACCENT0 then reg(b, "BackgroundColor3") end
	return b
end

local function bar(parent, x, y, w, h, color)
	local bg = new("Frame", {Position = px(x, y), Size = px(w, h), BackgroundColor3 = C.panel2}, parent)
	corner(bg, h)
	local fill = new("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = color or C.accent}, bg)
	corner(fill, h)
	if color == nil then reg(fill, "BackgroundColor3") end
	return bg, function(r) fill.Size = UDim2.fromScale(math.clamp(r, 0, 1), 1) end
end

local function textbox(parent, ph, x, y, w, h)
	local t = new("TextBox", {Position = px(x, y), Size = px(w, h), PlaceholderText = ph,
		Text = "", ClearTextOnFocus = false, BackgroundColor3 = C.panel2, TextColor3 = C.text,
		PlaceholderColor3 = C.sub, Font = Enum.Font.Gotham, TextSize = 14}, parent)
	corner(t, 14)
	return t
end

local refreshers = {}
local function onRefresh(f) table.insert(refreshers, f) f() end
local function refreshAll() for _, f in refreshers do f() end end

local function toggle(parent, x, y, get, set)
	local b = new("TextButton", {Position = px(x, y), Size = px(46, 26), Text = ""}, parent)
	corner(b, 13)
	local knob = new("Frame", {Size = px(20, 20), BackgroundColor3 = C.text}, b)
	corner(knob, 10)
	onTap(b, function() set(not get()) refreshAll() end)
	onRefresh(function()
		b.BackgroundColor3 = get() and C.accent or C.panel2
		knob.Position = px(get() and 23 or 3, 3)
	end)
end

local function slider(parent, x, y, w, min, max, get, set, int, onEnd)
	local bg = new("Frame", {Position = px(x, y), Size = px(w, 12), BackgroundColor3 = C.panel2}, parent)
	corner(bg, 6)
	local fill = new("Frame", {BackgroundColor3 = C.accent}, bg)
	corner(fill, 6)
	reg(fill, "BackgroundColor3")
	local val = label(parent, "", x + w + 10, y - 6, 60, 24, 13, C.sub)
	local function r()
		local v = get()
		fill.Size = UDim2.fromScale((v - min) / (max - min), 1)
		val.Text = int and tostring(v) or string.format("%.2f", v)
	end
	local dragging = false
	local function upd(posX)
		local a = math.clamp((posX - bg.AbsolutePosition.X) / bg.AbsoluteSize.X, 0, 1)
		local v = min + (max - min) * a
		if int then v = math.floor(v + 0.5) end
		set(v) r()
	end
	bg.InputBegan:Connect(function(i) if isPointer(i) then dragging = true upd(i.Position.X) end end)
	UIS.InputChanged:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			upd(i.Position.X)
		end
	end)
	UIS.InputEnded:Connect(function(i)
		if dragging and isPointer(i) then
			dragging = false
			if onEnd then onEnd() end
		end
	end)
	onRefresh(r)
end

------------------------------------------------------------
-- СОСТОЯНИЕ
------------------------------------------------------------
local S = {
	level = 1, xp = 0, title = "Новичок", color = Color3.fromRGB(255, 255, 255),
	stats = {studs = 0, jumps = 0, air = 0, deaths = 0, time = 0},
	settings = {intensity = 1, quality = 1, life = 1, maxFx = 20, auras = true, xpPerSec = 0.1,
		fpsCap = 60},
	binds = {menu = Enum.KeyCode.K, jumpFx = Enum.KeyCode.J, deathFx = Enum.KeyCode.L, skin = Enum.KeyCode.Y},
	jumpFx = {selected = "Искры", on = true, jumps = {}},
	deathFx = {selected = "Пепел", on = true},
	theme = table.clone(THEME_DEFAULT),
	skinUserId = nil,
}
local unlocked = {["jump:Искры"] = true, ["jump:Чёрная молния"] = true, ["jump:Сакура"] = true,
	["death:Пепел"] = true, ["death:Сакура"] = true}
local function need(l) return 100 + 50 * (l - 1) end

local REWARDS = {
	[2] = {text = "Титул «Боец» + зелёный ник", title = "Боец", color = Color3.fromRGB(80, 200, 120)},
	[3] = {text = "Эффект прыжка: Волна", unlock = "jump:Волна"},
	[4] = {text = "Эффект смерти: Распад", unlock = "death:Распад"},
	[5] = {text = "Титул «Ветеран» + синий ник", title = "Ветеран", color = Color3.fromRGB(80, 160, 255)},
	[6] = {text = "Эффект прыжка: Огонь", unlock = "jump:Огонь"},
	[7] = {text = "Эффект смерти: Лёд", unlock = "death:Лёд"},
	[8] = {text = "Титул «Мастер» + фиолетовый ник", title = "Мастер", color = Color3.fromRGB(170, 100, 255)},
	[9] = {text = "Эффект прыжка: Звёзды", unlock = "jump:Звёзды"},
	[10] = {text = "Титул «Легенда» + золотой ник", title = "Легенда", color = Color3.fromRGB(255, 190, 60)},
	[12] = {text = "Эффект прыжка: Космос", unlock = "jump:Космос"},
	[15] = {text = "Титул «Бог прыжков» + красный ник", title = "Бог прыжков", color = Color3.fromRGB(255, 70, 70)},
}
local JUMP = {
	{name = "Искры", color = Color3.fromRGB(255, 210, 90), speed = 20, size = 0.5, accel = Vector3.new(0, -25, 0)},
	{name = "Волна", color = Color3.fromRGB(90, 220, 255), speed = 6, size = 0.8, accel = Vector3.zero, ring = true},
	{name = "Огонь", color = Color3.fromRGB(255, 120, 40), speed = 10, size = 1.2, accel = Vector3.new(0, 15, 0), tex = "rbxasset://textures/particles/fire_main.dds"},
	{name = "Звёзды", kind = "stars", color = Color3.fromRGB(255, 160, 230), speed = 16, size = 0.7, accel = Vector3.new(0, -8, 0)},
	{name = "Космос", color = Color3.fromRGB(150, 80, 255), speed = 12, size = 1.4, accel = Vector3.new(0, 5, 0), ring = true},
	{name = "Чёрная молния", kind = "bolts", color = Color3.fromRGB(16, 16, 20), rim = Color3.fromRGB(255, 38, 40),
		glow = Color3.fromRGB(196, 14, 22), speed = 0, size = 0},
	{name = "Сакура", kind = "sakura", color = Color3.fromRGB(255, 172, 206), speed = 8, size = 0.5,
		accel = Vector3.new(0, -14, 0)},
}
local JUMPD = {}
for _, d in JUMP do JUMPD[d.name] = d end
local unlockLevelOf = {}
for lvl, r in REWARDS do if r.unlock then unlockLevelOf[r.unlock] = lvl end end
local DEATH = {
	{name = "Пепел", desc = "Тело рассыпается в серый дым"},
	{name = "Распад", desc = "Неоновый распад вверх"},
	{name = "Лёд", desc = "Заморозка и осколки"},
	{name = "Сакура", desc = "Вырастает сакура, лепестки по ветру"},
}
local AURA_TEXT = {"едва заметная", "лёгкое мерцание", "яркая", "мощная", "легендарная"}
local function fxLevel(n) return math.min(5, 1 + math.floor((S.jumpFx.jumps[n] or 0) / 20)) end
local function fxProg(n)
	local lv = fxLevel(n)
	if lv >= 5 then return 1, "MAX" end
	local j = (S.jumpFx.jumps[n] or 0) - (lv - 1) * 20
	return j / 20, j .. "/20"
end

local QUESTS = {
	{text = "Пройти студов", stat = "studs", goal = 500, xp = 80, start = 0},
	{text = "Сделать прыжков", stat = "jumps", goal = 25, xp = 60, start = 0},
	{text = "Секунд в воздухе", stat = "air", goal = 60, xp = 100, start = 0},
}
local ACHS = {
	{name = "Марафонец I", stat = "studs", goal = 1000, xp = 150},
	{name = "Марафонец II", stat = "studs", goal = 5000, xp = 400},
	{name = "Марафонец III", stat = "studs", goal = 20000, xp = 1200},
	{name = "Прыгун I", stat = "jumps", goal = 100, xp = 150},
	{name = "Прыгун II", stat = "jumps", goal = 500, xp = 400},
	{name = "Прыгун III", stat = "jumps", goal = 2000, xp = 1200},
	{name = "Летун I", stat = "air", goal = 300, xp = 200},
	{name = "Летун II", stat = "air", goal = 1800, xp = 800},
	{name = "Живучий", stat = "deaths", goal = 10, xp = 100},
}

------------------------------------------------------------
-- ОГРАНИЧЕНИЕ FPS
------------------------------------------------------------
local fpsNow, fpsCapApplied = 0, false
local function applyFpsCap(cap)
	local value = (cap and cap > 0) and math.floor(cap) or 1000
	local env = getfenv and getfenv(0) or nil
	local setter = env and rawget(env, "setfpscap")
	if type(setter) == "function" then
		if pcall(setter, value) then fpsCapApplied = true return true end
	end
	local hidden = env and rawget(env, "sethiddenproperty")
	if type(hidden) == "function" then
		local ok = pcall(function()
			local ugs = game:GetService("UserSettings"):GetService("UserGameSettings")
			hidden(ugs, "FramerateCap", value)
		end)
		if ok then fpsCapApplied = true return true end
	end
	fpsCapApplied = false
	return false
end
do
	local acc, frames = 0, 0
	RS.RenderStepped:Connect(function(dt)
		acc += dt
		frames += 1
		if acc >= 0.4 then
			fpsNow = math.max(1, math.floor(frames / acc + 0.5))
			acc, frames = 0, 0
		end
	end)
end

------------------------------------------------------------
-- КАРКАС GUI
------------------------------------------------------------
local gui = new("ScreenGui", {Name = "KoiyokiVisuals", ResetOnSpawn = false, IgnoreGuiInset = true}, player:WaitForChild("PlayerGui"))
local root = new("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 1, Visible = false}, gui)
local pop = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1}, root)
local popScale = new("UIScale", {}, pop)
local canvas = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	Size = px(1200, 620), BackgroundTransparency = 1}, pop)
local uiScale = new("UIScale", {}, canvas)
local function fit()
	local a = gui.AbsoluteSize
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(0, 0)
	-- на телефоне AbsoluteSize в первые кадры бывает 0: берём размер камеры
	local w = (a.X > 1) and a.X or vp.X
	local h = (a.Y > 1) and a.Y or vp.Y
	if w < 1 or h < 1 then return end
	uiScale.Scale = math.max(0.25, math.min(1.3, w / 1240, h / 660)) * S.theme.scale
end
fit()
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	local cam = workspace.CurrentCamera
	if cam then cam:GetPropertyChangedSignal("ViewportSize"):Connect(fit) end
	fit()
end)
task.spawn(function()
	for _ = 1, 25 do
		fit()
		task.wait(0.1)
	end
end)

local menuOpen, menuTok = false, 0
local function setMenu(open)
	menuOpen = open
	menuTok += 1
	local my = menuTok
	if open then
		root.Visible = true
		popScale.Scale = 0.94
		root.BackgroundTransparency = 1
		TS:Create(popScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
		TS:Create(root, TweenInfo.new(0.25), {BackgroundTransparency = 1 - S.theme.dim}):Play()
	else
		TS:Create(popScale, TweenInfo.new(0.18), {Scale = 0.94}):Play()
		TS:Create(root, TweenInfo.new(0.18), {BackgroundTransparency = 1}):Play()
		task.delay(0.18, function() if menuTok == my then root.Visible = false end end)
	end
	refreshAll()
end

local titleL = label(canvas, "", 44, 22, 430, 46, 34, C.text, true)
local subL = label(canvas, "", 46, 72, 430, 22, 15, C.sub)

local function pill(x, y, w, h)
	local f = new("Frame", {Position = px(x, y), Size = px(w, h), BackgroundColor3 = C.card, BackgroundTransparency = 0.2}, canvas)
	corner(f, h // 2)
	stroke(f, 0.8)
	return f
end
local lvlPill = pill(850, 20, 140, 46)
local lvlPillBtn = new("TextButton", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "",
	TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 15}, lvlPill)
local timePill = pill(1000, 20, 160, 46)
local timeL = label(timePill, "", 0, 0, 160, 46, 15, C.text, true, Enum.TextXAlignment.Center)

local toastL = new("TextLabel", {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 74),
	Size = px(520, 40), BackgroundColor3 = C.card, BackgroundTransparency = 0.15, Text = "", TextColor3 = C.text,
	Font = Enum.Font.GothamBold, TextSize = 15, Visible = false}, gui)
corner(toastL, 20)
stroke(toastL, 0.8)
local toastId = 0
local function toast(msg)
	toastId += 1
	local my = toastId
	toastL.Text = msg
	toastL.Visible = true
	task.delay(3, function() if my == toastId then toastL.Visible = false end end)
end

local zone = new("Frame", {Position = px(40, 140), Size = px(1120, 380), BackgroundTransparency = 1}, canvas)
local pages = {}
local function makePage()
	local f = new("Frame", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false}, zone)
	table.insert(pages, f)
	return f
end
local pHome, pJump, pDeath, pMusic, pAcc, pSet = makePage(), makePage(), makePage(), makePage(), makePage(), makePage()
local RX = 690

local curPage = 1
local lvlFrame
local PAGE_INFO = {
	{"home"}, {"Эффекты прыжка", "Выбери эффект и прокачивай его ауру"},
	{"Смерть и скин", "Эффекты смерти и локальный скинченджер"},
	{"Музыка", "Твоя библиотека по ID"},
	{"Настройки", "Сделай koiyoki visuals под себя"},
}
local function greeting()
	local h = tonumber(os.date("%H"))
	if h < 5 then return "Глубокая ночь, сова" elseif h < 12 then return "Доброе утро"
	elseif h < 18 then return "Хорошего дня" else return "Добрый вечер" end
end

-- нижний док
local dock = new("Frame", {AnchorPoint = Vector2.new(0.5, 1), Position = px(600, 600), Size = px(0, 54),
	AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = C.card, BackgroundTransparency = 0.2}, canvas)
corner(dock, 27)
stroke(dock, 0.8)
new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6),
	HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center}, dock)
new("UIPadding", {PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8)}, dock)
local TABS = {{"🏠", "Главная"}, {"✨", "Прыжки"}, {"💀", "Смерть/Скин"}, {"🎵", "Музыка"}, {"👒", "Аксессуары"}, {"⚙️", "Настройки"}}
local tabBtns = {}
local function showPage(idx)
	curPage = idx
	for i, p in pages do p.Visible = (i == idx) end
	for i, b in tabBtns do
		local on = i == idx
		b.Size = on and px(150, 40) or px(48, 40)
		b.Text = on and (TABS[i][1] .. "  " .. TABS[i][2]) or TABS[i][1]
		b.BackgroundTransparency = on and 0 or 1
	end
	if lvlFrame then lvlFrame.Visible = false end
	refreshAll()
end
for i = 1, #TABS do
	tabBtns[i] = new("TextButton", {Size = px(48, 40), BackgroundColor3 = C.panel2, TextColor3 = C.text,
		Font = Enum.Font.GothamBold, TextSize = 14, Text = "", AutoButtonColor = false, LayoutOrder = i}, dock)
	corner(tabBtns[i], 20)
	onTap(tabBtns[i], function() showPage(i) end)
end

------------------------------------------------------------
-- ЭФФЕКТЫ
------------------------------------------------------------
local activeFx = 0
local fxTok = 0
local RIM = Color3.fromRGB(255, 34, 40)
local RIM_DARK = Color3.fromRGB(196, 14, 22)
local CORE = Color3.fromRGB(8, 8, 10)
local HEAT = Color3.fromRGB(255, 205, 205)
local MOBILE = UIS.TouchEnabled and not UIS.KeyboardEnabled

-- тонкий отрезок разряда
local function drawSeg(p1, p2, w, col, mat, tr, life)
	local d = p2 - p1
	if d.Magnitude < 0.03 then return end
	local part = new("Part", {Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false,
		CastShadow = false, Material = mat, Color = col, Transparency = tr,
		Size = Vector3.new(w, w, d.Magnitude + 0.04),
		CFrame = CFrame.lookAt((p1 + p2) * 0.5, p2)}, workspace)
	Debris:AddItem(part, life)
end

-- ломаная: настоящая молния идёт не по прямой
local function jag(a, b, chaos, segs)
	local pts = {a}
	for i = 1, segs - 1 do
		local t = i / segs
		local k = chaos * (0.35 + 0.65 * math.sin(t * math.pi))
		pts[#pts + 1] = a:Lerp(b, t) + Vector3.new((math.random() - 0.5) * 2 * k,
			(math.random() - 0.5) * 2 * k, (math.random() - 0.5) * 2 * k)
	end
	pts[#pts + 1] = b
	return pts
end

-- один разряд: свечение + окантовка + чёрное ядро (минимум партов)
local function bolt(a, b, o)
	o = o or {}
	local w = o.w or 0.085
	local life = o.life or 0.3
	local rim = o.rim or RIM
	local core = o.core or CORE
	local glowC = o.glow or RIM_DARK
	local segs = o.segs or 5
	local pts = jag(a, b, o.chaos or 1.1, segs)
	for i = 1, #pts - 1 do
		drawSeg(pts[i], pts[i + 1], w * 5, glowC, Enum.Material.Neon, 0.6, life)
		drawSeg(pts[i], pts[i + 1], w * 2.4, rim, Enum.Material.Neon, 0.08, life)
		drawSeg(pts[i], pts[i + 1], w, core, Enum.Material.SmoothPlastic, 0, life)
	end
end

-- короткая красная вспышка света
local function flash(pos, col, bright, life)
	local p = new("Part", {Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false,
		Transparency = 1, Size = Vector3.one * 0.2, Position = pos}, workspace)
	local l = new("PointLight", {Color = col or RIM, Brightness = bright or 6, Range = 20}, p)
	TS:Create(l, TweenInfo.new(life or 0.25), {Brightness = 0}):Play()
	Debris:AddItem(p, (life or 0.25) + 0.1)
end

-- веер разрядов вокруг персонажа (прыжок)
local function boltBurst(hrp, lv)
	local base = hrp.Position
	local q = S.settings.quality * S.settings.intensity
	-- радиальные разряды: минимум, без нитей и веток
	local n = math.clamp(math.floor((5 + lv) * q), 3, MOBILE and 5 or 7)
	for i = 1, n do
		local ang = (i / n) * math.pi * 2 + math.random() * 0.6
		local r0 = 0.8 + math.random() * 1.0
		local a = base + Vector3.new(math.cos(ang) * r0, -2.2 + math.random() * 1.5, math.sin(ang) * r0)
		local r1 = r0 + 1.5 + math.random() * 3.2
		local b = base + Vector3.new(math.cos(ang) * r1, 1.2 + math.random() * 4.0, math.sin(ang) * r1)
		bolt(a, b, {w = 0.08 + math.random() * 0.05, life = 0.26 + math.random() * 0.12,
			chaos = 1.2, segs = 5})
	end
	-- главный удар: сверху вниз сквозь игрока
	bolt(base + Vector3.new(0, 9, 0), base + Vector3.new(0, -3, 0),
		{w = 0.14, life = 0.4, chaos = 1.6, segs = MOBILE and 8 or 11})
	-- одна дуга сбоку, чтобы столб был плотнее
	if not MOBILE then
		local side = (math.random() < 0.5) and 1 or -1
		bolt(base + Vector3.new(side * 1.6, 7 + math.random(), 0.4), base + Vector3.new(side * 2.7, -1.5, -0.5),
			{w = 0.08, life = 0.3, chaos = 1.3, segs = 9})
	end
end

-- небольшая чёрная дыра: тёмная сфера с тянущимся красным ореолом
local function blackHole(pos, size)
	if activeFx >= S.settings.maxFx then return end
	activeFx += 1
	local h = new("Part", {Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false,
		CastShadow = false, Shape = Enum.PartType.Ball, Color = CORE, Material = Enum.Material.SmoothPlastic,
		Transparency = 0.05, Size = Vector3.one * size, Position = pos}, workspace)
	local glow = new("Part", {Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false,
		CastShadow = false, Shape = Enum.PartType.Ball, Color = RIM, Material = Enum.Material.Neon,
		Transparency = 0.4, Size = Vector3.one * (size * 2.2), Position = pos}, workspace)
	-- красная искра-кольцо на ореоле
	local pulse = new("Part", {Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false,
		CastShadow = false, Shape = Enum.PartType.Ball, Color = RIM_DARK, Material = Enum.Material.Neon,
		Transparency = 0.55, Size = Vector3.one * (size * 1.4), Position = pos}, workspace)
	TS:Create(pulse, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{Size = Vector3.one * (size * 3), Transparency = 1}):Play()
	Debris:AddItem(pulse, 0.6)
	Debris:AddItem(glow, 0.8)
	Debris:AddItem(h, 0.9)
	task.delay(0.85, function()
		TS:Create(h, TweenInfo.new(0.25), {Size = Vector3.one * 0.01}):Play()
		task.delay(0.26, function() activeFx -= 1 end)
	end)
	task.delay(0.1, function()
		TS:Create(glow, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{Size = Vector3.one * (size * 3.6), Transparency = 1}):Play()
	end)
	return h
end
-- небольшая чёрная дыра-вспышка при прыжке со звёздами
local function starBlackHoles(pos, count)
	for i = 1, count do
		local ang = math.random() * math.pi * 2
		local r = 0.5 + math.random() * 1.4
		blackHole(pos + Vector3.new(math.cos(ang) * r, math.random() * 1.2 + 0.3, math.sin(ang) * r),
			0.35 + math.random() * 0.4)
	end
end

local function burst(pos, color, count, def, life)
	if activeFx >= S.settings.maxFx or count < 1 then return end
	activeFx += 1
	local h = new("Part", {Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false,
		Transparency = 1, Size = Vector3.one * 0.2, Position = pos}, workspace)
	local em = new("ParticleEmitter", {Enabled = false, Texture = def.tex or "rbxasset://textures/particles/sparkles_main.dds",
		Color = ColorSequence.new(color), LightEmission = 1,
		Lifetime = NumberRange.new(life * 0.6, life), Speed = NumberRange.new(def.speed * 0.5, def.speed),
		SpreadAngle = def.spread or Vector2.new(180, 180), Acceleration = def.accel,
		Size = NumberSequence.new({NumberSequenceKeypoint.new(0, def.size), NumberSequenceKeypoint.new(1, 0)}),
		Transparency = NumberSequence.new(0, 1)}, h)
	em:Emit(count)
	task.delay(life + 0.5, function() h:Destroy() activeFx -= 1 end)
end
-- волна: тонкое кольцо на полу, расходится от персонажа
local function waveRing(pos, color, radius, life)
	local r = new("Part", {Shape = Enum.PartType.Cylinder, Anchored = true, CanCollide = false, CanTouch = false,
		CanQuery = false, Material = Enum.Material.Neon, Color = color, Transparency = 0.15,
		Size = Vector3.new(0.15, 2, 2), CFrame = CFrame.new(pos)}, workspace)
	TS:Create(r, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{Size = Vector3.new(0.15, radius * 2, radius * 2), Transparency = 0.9}):Play()
	Debris:AddItem(r, life + 0.1)
end
-- реалистичная водяная волна: ломаное кольцо, расходящееся от игрока
local function waterWaves(pos, color, radius, life)
	for ringIdx = 1, 2 do
		-- две волны запускаем с лёгкой задержкой, вторая чуть больше
		local st = (ringIdx - 1) * 0.12
		local rr = radius * (1 + (ringIdx - 1) * 0.5)
		task.delay(st, function()
			local n = 22
			for i = 1, n do
				local ang = (i / n) * math.pi * 2
				local nextAng = ((i + 1) / n) * math.pi * 2
				-- радиус слегка волнисто-неровный: гребни волны
				local wob = math.sin(ang * 6 + ringIdx) * (radius * 0.04)
				local p1 = pos + Vector3.new(math.cos(ang) * (rr + wob), 0.02 + math.sin(ang * 3 + ringIdx) * 0.1, math.sin(ang) * (rr + wob))
				local p2 = pos + Vector3.new(math.cos(nextAng) * (rr + wob), 0.02 + math.sin(nextAng * 3 + ringIdx) * 0.1, math.sin(nextAng) * (rr + wob))
				local thinSeg = new("Part", {Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false,
					CastShadow = false, Material = Enum.Material.Neon, Color = color, Transparency = 0.25,
					Size = Vector3.new(0.12, 0.06, (p2 - p1).Magnitude),
					CFrame = CFrame.lookAt((p1 + p2) * 0.5, p2)}, workspace)
				Debris:AddItem(thinSeg, life - st + 0.1)
			end
		end)
	end
end
-- лепестки сакуры
-- лепесток-аура: парит рядом и медленно дрейфует в сторону
local function auraPetal(p0, col, drift)
	local p = new("Part", {Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false,
		CastShadow = false, Material = Enum.Material.SmoothPlastic, Color = col,
		Size = Vector3.new(0.22, 0.02, 0.14),
		CFrame = CFrame.new(p0) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)}, workspace)
	local target = p0 + drift + Vector3.new((math.random() - 0.5) * 1.2, math.random() * 0.6, (math.random() - 0.5) * 1.2)
	TS:Create(p, TweenInfo.new(1.1 + math.random() * 0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{CFrame = CFrame.new(target) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6),
			Transparency = 1}):Play()
	Debris:AddItem(p, 2.2)
end
local function petal(p0, col, dir)
	local p = new("Part", {Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false,
		CastShadow = false, Material = Enum.Material.SmoothPlastic, Color = col,
		Size = Vector3.new(0.26, 0.03, 0.17),
		CFrame = CFrame.new(p0) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)}, workspace)
	local target = p0 + dir + Vector3.new((math.random() - 0.5) * 3, -2.5 - math.random() * 3.5, (math.random() - 0.5) * 3)
	TS:Create(p, TweenInfo.new(0.9 + math.random() * 0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{CFrame = CFrame.new(target) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6),
			Transparency = 1}):Play()
	Debris:AddItem(p, 2.2)
end
local function petalBurst(pos, count, spread)
	for i = 1, count do
		local ang = math.random() * math.pi * 2
		-- компактная кучка: лепестки поднимаются вверх из одной точки
		petal(pos + Vector3.new((math.random() - 0.5) * 1.2, math.random() * 0.8, (math.random() - 0.5) * 1.2),
			Color3.fromRGB(255, 168 + math.random(0, 34), 200 + math.random(0, 40)),
			Vector3.new(math.cos(ang) * (spread and spread * 0.5 or 1.1), 2.2 + math.random() * 2.0, math.sin(ang) * (spread and spread * 0.5 or 1.1)))
	end
end

-- дерево сакуры, вырастает на месте смерти
local function sakuraTree(pos, col)
	local model = new("Model", {Name = "KoiyokiSakura"}, workspace)
	local function part(size, cf, color, mat, tr, shape)
		local p = new("Part", {Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false,
			CastShadow = false, Size = size, CFrame = cf, Color = color, Material = mat,
			Transparency = tr or 0, Shape = shape or Enum.PartType.Block}, model)
		return p
	end
	local bark = Color3.fromRGB(84, 58, 52)
	local bloom = col or Color3.fromRGB(255, 168, 205)
	local trunk = part(Vector3.new(1.3, 0.2, 1.3), CFrame.new(pos + Vector3.new(0, 0.1, 0)), bark, Enum.Material.Wood)
	TS:Create(trunk, TweenInfo.new(0.7, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{Size = Vector3.new(1.3, 8.5, 1.3), CFrame = CFrame.new(pos + Vector3.new(0, 4.25, 0))}):Play()
	-- ветки: длиннее, с наклоном наружу/вниз — раскидистая крона
	for i = 1, 6 do
		local ang = (i / 6) * math.pi * 2 + math.random() * 0.5
		local len = 3.0 + math.random() * 2.2
		local up = 0.35 + math.random() * 0.7
		local dir = Vector3.new(math.cos(ang), up, math.sin(ang)).Unit
		local from = pos + Vector3.new(0, 4.6 + math.random() * 2.0, 0)
		local bp = part(Vector3.new(0.5, 0.5, len),
			CFrame.lookAt(from + dir * len * 0.5, from + dir * len), bark, Enum.Material.Wood)
		-- небольшая веточка-второй уровень
		if i % 2 == 0 then
			local sub = part(Vector3.new(0.25, 0.25, len * 0.5),
				CFrame.lookAt(from + dir * len, from + dir * len * 1.4 + Vector3.new(0, 0.4, 0)),
				bark, Enum.Material.Wood)
			local s = 0.8 + math.random() * 0.6
			local blob = part(Vector3.one * 0.2, CFrame.new((from + dir * len * 1.5) * Vector3.new(1, 1, 1)),
				bloom, Enum.Material.SmoothPlastic, 0.1, Enum.PartType.Ball)
			TS:Create(blob, TweenInfo.new(0.7 + math.random() * 0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{Size = Vector3.new(s, s * 0.85, s)}):Play()
		end
	end
	-- густая крона: много цветущих шаров
	for i = 1, 12 do
		local ang = (i / 12) * math.pi * 2
		local r = 1.4 + math.random() * 2.6
		local p = part(Vector3.new(0.2, 0.2, 0.2),
			CFrame.new(pos + Vector3.new(math.cos(ang) * r, 4.8 + math.random() * 2.6, math.sin(ang) * r)),
			bloom, Enum.Material.SmoothPlastic, 0.1, Enum.PartType.Ball)
		local s = 2.6 + math.random() * 2.2
		local stt = math.random() * 0.25
		task.delay(stt, function()
			TS:Create(p, TweenInfo.new(0.6 + math.random() * 0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{Size = Vector3.new(s, s * 0.85, s)}):Play()
		end)
	end
	-- сильная вспышка и ворох лепестков
	petalBurst(pos + Vector3.new(0, 5.5, 0), 34, 3.2)
	flash(pos + Vector3.new(0, 4, 0), Color3.fromRGB(255, 160, 200), 5, 0.6)
	-- лепестки непрерывно осыпаются с кроны, пока дерево стоит
	task.spawn(function()
		local t0 = 0
		while model.Parent == workspace and t0 < 2.2 * 1 do
			if activeFx < S.settings.maxFx then
				local ang = math.random() * math.pi * 2
				petal(pos + Vector3.new(math.cos(ang) * 2.2 + (math.random() - 0.5) * 2,
					5.2 + math.random() * 1.4, math.sin(ang) * 2.2 + (math.random() - 0.5) * 2),
					Color3.fromRGB(255, 170 + math.random(0, 34), 202 + math.random(0, 40)),
					Vector3.new((math.random() - 0.5) * 2, -3.0 - math.random() * 2.5, (math.random() - 0.5) * 2))
			end
			t0 += 0.14
			task.wait(0.14)
		end
	end)
	return model
end

local function doJump(hrp)
	if not S.jumpFx.on or not hrp then return end
	local st, def = S.settings, JUMPD[S.jumpFx.selected]
	local lv = fxLevel(def.name)
	local pos = hrp.Position - Vector3.new(0, 3, 0)
	local life = 0.8 * st.life
	if def.kind == "bolts" then
		boltBurst(hrp, lv)
		flash(pos + Vector3.new(0, 1.5, 0), def.rim or RIM, 6 * st.intensity, 0.25 * st.life)
		return
	end
	if def.kind == "sakura" then
		-- компактный ворох лепестков, разлетается кверху, не оседает пачкой у ног
		local cnt = math.floor((8 + lv * 3) * st.quality * st.intensity)
		for i = 1, cnt do
			local ang = math.random() * math.pi * 2
			auraPetal(pos + Vector3.new((math.random() - 0.5) * 1.2, 2.2 + math.random() * 0.8, (math.random() - 0.5) * 1.2),
				Color3.fromRGB(255, 172 + math.random(0, 34), 204 + math.random(0, 40)),
				Vector3.new(math.cos(ang) * 1.6, 2.4 + math.random() * 1.8, math.sin(ang) * 1.6))
		end
		return
	end
	if def.kind == "stars" then
		-- только чёрные дыры + вспышка, без расплыва частиц
		starBlackHoles(pos, math.clamp(2 + lv, 2, 4))
		flash(pos + Vector3.new(0, 1.5, 0), Color3.fromRGB(255, 120, 220), 3 * st.intensity, 0.25)
		return
	end
	-- волна: несколько расходящихся колец от игрока
	if def.ring then
		local base = hrp.Position - Vector3.new(0, 2.9, 0)
		local maxR = (4 + lv * 2) * st.intensity
		if activeFx < st.maxFx then
			-- вода: реалистичные ломаные волны с гребнями
			if def.name == "Волна" then
				waterWaves(base, def.color, maxR, life)
				flash(base + Vector3.new(0, 0.3, 0), def.color, 5 * st.intensity, 0.3)
			else
				-- космос: гладкие кольца
				for w = 1, 3 do
					local stt = (w - 1) * 0.09
					task.delay(stt, function()
						if activeFx >= st.maxFx then return end
						waveRing(base, def.color, maxR * (1 + (w - 1) * 0.25), life - stt)
					end)
				end
			end
		end
		-- лёгкий конус вверх, чтобы не было "расплыва по земле"
		burst(pos + Vector3.new(0, 0.5, 0), def.color, math.floor((5 + lv * 2) * st.quality * st.intensity),
			{speed = 9 * st.intensity, size = 0.5, accel = Vector3.new(0, 12, 0),
				spread = Vector2.new(30, 30)}, life * 0.7)
		return
	end
	-- обычные частицы: направленное вверх облако, а не расплыв
	burst(pos + Vector3.new(0, 0.4, 0), def.color, math.floor((6 + lv * 4) * st.quality * st.intensity),
		{speed = (def.speed or 10) * st.intensity, size = def.size or 0.7,
			accel = Vector3.new(0, def.accel and def.accel.Y or 10, 0),
			spread = Vector2.new(35, 45)}, life * 0.7)
end

local aura, auraTok = nil, 0
local function bodyPoint(hrp, k)
	return (hrp.CFrame * CFrame.new((math.random() - 0.5) * 1.5 * k, (math.random() - 0.25) * 2.5 * k,
		(math.random() - 0.5) * 1.0 * k)).Position
end
local function updateAura()
	auraTok += 1
	local my = auraTok
	if aura then aura:Destroy() aura = nil end
	local ch = player.Character
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
	local st = S.settings
	if not hrp or not st.auras or not S.jumpFx.on then return end
	local def = JUMPD[S.jumpFx.selected]
	local lv = fxLevel(def.name)
	if def.kind == "bolts" then
		-- аура молний: постоянно бьющие по телу разряды
		task.spawn(function()
			while auraTok == my do
				local c = player.Character
				local r = c and c:FindFirstChild("HumanoidRootPart")
				if r then
					-- по одной тонкой молнии за тик, самая лёгкая
					bolt(bodyPoint(r, 1), bodyPoint(r, 1), {w = 0.05, life = 0.12 + math.random() * 0.12,
						chaos = 0.8, segs = 4})
				end
				task.wait(math.max(0.08, 0.18 / math.max(0.3, st.quality)))
			end
		end)
		return
	end
	if def.kind == "sakura" then
		-- аура сакуры: лепестки плавно кружат вокруг персонажа в воздухе
		task.spawn(function()
			local t = 0
			while auraTok == my do
				local c = player.Character
				local r0 = c and c:FindFirstChild("HumanoidRootPart")
				if r0 then
					t += 0.5
					local n = math.clamp(math.floor((2 + lv) * st.intensity), 1, MOBILE and 2 or 3)
					for _ = 1, n do
						local ang = math.random() * math.pi * 2
						local rad = 1.2 + math.random() * 1.8
						-- лепесток появляется на уровне груди и парит, слегка разлетаясь
						auraPetal((r0.CFrame * CFrame.new(math.cos(ang) * rad, math.random() * 1.6, math.sin(ang) * rad)).Position,
							Color3.fromRGB(255, 172 + math.random(0, 30), 204 + math.random(0, 40)),
							Vector3.new(math.cos(ang) * 1.2, math.random() - 0.6, math.sin(ang) * 1.2))
					end
				end
				task.wait(math.max(0.25, 0.45 / math.max(0.3, st.quality)))
			end
		end)
		return
	end
	if def.name == "Волна" then
		-- аура воды: капли стекают по телу вниз, как после дождя
		aura = new("ParticleEmitter", {Texture = "rbxasset://textures/particles/sparkles_main.dds",
			Color = ColorSequence.new(Color3.fromRGB(120, 200, 255)), LightEmission = 1,
			Rate = math.min(90, (4 + lv * 4) * st.quality * st.intensity),
			Lifetime = NumberRange.new(0.4 * st.life, 0.8 * st.life),
			Speed = NumberRange.new(2, 5), SpreadAngle = Vector2.new(0, 0),
			Acceleration = Vector3.new(0, -20, 0),
			Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.14 + 0.06 * lv), NumberSequenceKeypoint.new(1, 0.08)}),
			Transparency = NumberSequence.new(0, 0.6)}, hrp)
		return
	end
	aura = new("ParticleEmitter", {Texture = def.tex or "rbxasset://textures/particles/sparkles_main.dds",
		Color = ColorSequence.new(def.color), LightEmission = 1,
		Rate = math.min(200, (2 + lv * lv * 3) * st.quality * st.intensity),
		Lifetime = NumberRange.new(0.6 * st.life, 1.1 * st.life), Speed = NumberRange.new(0.5, 1 + lv),
		SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, 2, 0),
		Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.15 + 0.12 * lv), NumberSequenceKeypoint.new(1, 0)}),
		Transparency = NumberSequence.new(0.9 - 0.12 * lv, 1)}, hrp)
end
local function playDeath(ch)
	if not S.deathFx.on then return end
	local st, name = S.settings, S.deathFx.selected
	if name == "Сакура" then
		local hrp = ch:FindFirstChild("HumanoidRootPart")
		local pos = hrp and hrp.Position or Vector3.new(0, 3, 0)
		for _, p in ch:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored = true
				TS:Create(p, TweenInfo.new(0.55 * st.life), {Transparency = 1}):Play()
			end
		end
		local tree = sakuraTree(pos)
		petalBurst(pos + Vector3.new(0, 2, 0), math.floor(24 * st.quality * st.intensity), 2.8)
		-- через 2 секунды сакура осыпается и убирается
		task.delay(2 * st.life, function()
			for _, d in tree:GetDescendants() do
				if d:IsA("BasePart") then
					TS:Create(d, TweenInfo.new(1.1), {Transparency = 1}):Play()
				end
			end
			petalBurst(pos + Vector3.new(0, 3, 0), math.floor(14 * st.quality), 3.6)
			Debris:AddItem(tree, 1.4)
		end)
		return
	end
	local t = 1.4 * st.life
	local col = (name == "Распад" and Color3.fromRGB(150, 90, 255))
		or (name == "Лёд" and Color3.fromRGB(150, 220, 255)) or Color3.fromRGB(120, 120, 120)
	for _, p in ch:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.Color = col
			if name == "Распад" then p.Material = Enum.Material.Neon
			elseif name == "Лёд" then p.Material = Enum.Material.Ice end
			local goal = {Transparency = 1}
			if name == "Распад" then goal.CFrame = p.CFrame + Vector3.new(0, 6, 0) end
			task.delay(name == "Лёд" and 0.8 or 0, function() TS:Create(p, TweenInfo.new(t), goal):Play() end)
		end
	end
	local hrp = ch:FindFirstChild("HumanoidRootPart")
	if hrp then
		burst(hrp.Position, col, math.floor(50 * st.quality * st.intensity),
			{speed = 14, size = 0.9, accel = Vector3.new(0, name == "Пепел" and 6 or -10, 0),
				tex = name == "Пепел" and "rbxasset://textures/particles/smoke_main.dds" or nil}, t)
	end
end

------------------------------------------------------------
-- ПРОГРЕСС
------------------------------------------------------------
local function gainXP(n)
	S.xp += n
	while S.xp >= need(S.level) do
		S.xp -= need(S.level)
		S.level += 1
		local r = REWARDS[S.level]
		if r then
			if r.title then S.title = r.title end
			if r.color then S.color = r.color end
			if r.unlock then unlocked[r.unlock] = true end
		end
		toast("Уровень " .. S.level .. "!" .. (r and (" · " .. r.text) or ""))
	end
end
local function checkProgress()
	for _, q in QUESTS do
		if S.stats[q.stat] - q.start >= q.goal then
			gainXP(q.xp)
			toast("Задание выполнено: +" .. q.xp .. " XP")
			q.start = S.stats[q.stat]
			q.goal = math.floor(q.goal * 1.5)
		end
	end
	for _, a in ACHS do
		if not a.done and S.stats[a.stat] >= a.goal then
			a.done = true
			gainXP(a.xp)
			toast("Достижение «" .. a.name .. "»: +" .. a.xp .. " XP")
		end
	end
end

------------------------------------------------------------
-- МУЗЫКА (состояние)
------------------------------------------------------------
local sound = new("Sound", {Name = "KoiyokiMusic", Volume = 0.5}, SoundService)
local playlist, cur = {}, 0
local rebuildList
local function playIdx(i)
	if not playlist[i] then return end
	cur = i
	sound.SoundId = "rbxassetid://" .. playlist[i].id
	sound:Play()
	refreshAll()
end
local function nextTrack() if #playlist > 0 then playIdx(cur % #playlist + 1) end end
local function prevTrack()
	if #playlist == 0 then return end
	if sound.TimePosition > 3 then sound.TimePosition = 0 else playIdx((cur - 2) % #playlist + 1) end
end
local function playPause()
	if sound.IsPlaying then sound:Pause()
	elseif cur == 0 then playIdx(1)
	else sound:Resume() end
	refreshAll()
end
sound.Ended:Connect(nextTrack)
local function addTrack(str)
	local id = tonumber(str:match("%d+"))
	if not id then toast("Введи числовой ID") return end
	local name = "Трек " .. id
	local ok, info = pcall(function() return MPS:GetProductInfo(id) end)
	if ok and info and info.Name then name = info.Name end
	table.insert(playlist, {id = id, name = name})
	rebuildList()
	if cur == 0 then playIdx(#playlist) end
end
local function curName() return cur > 0 and playlist[cur].name or "Ничего не играет" end
local function fmt(t) return string.format("%d:%02d", t // 60, t % 60) end

------------------------------------------------------------
-- ПЛАВАЮЩИЙ ОСТРОВ
------------------------------------------------------------
local ISLAND_POS = UDim2.new(0.5, 0, 0, (UIS.TouchEnabled and not UIS.KeyboardEnabled) and 54 or 14)
local island = new("Frame", {AnchorPoint = Vector2.new(0.5, 0), Position = ISLAND_POS, Size = px(200, 40),
	BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.05}, gui)
corner(island, 20)
stroke(island, 0.75)
local islandText = new("TextLabel", {BackgroundTransparency = 1, Position = px(18, 0), Size = UDim2.new(1, -36, 1, 0),
	Text = "", TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 14,
	TextTruncate = Enum.TextTruncate.AtEnd}, island)
local eq = new("Frame", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -18, 0.5, 0),
	Size = px(18, 18), BackgroundTransparency = 1, Visible = false}, island)
local eqBars = {}
for i = 1, 3 do
	local b = new("Frame", {AnchorPoint = Vector2.new(0, 1), Position = px((i - 1) * 7, 18), Size = px(4, 6),
		BackgroundColor3 = C.text}, eq)
	corner(b, 2)
	eqBars[i] = b
end
local islandBtn = new("TextButton", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = ""}, island)

local islandW = 200
local function setIslandW(w)
	if w ~= islandW then
		islandW = w
		TS:Create(island, TweenInfo.new(0.3, Enum.EasingStyle.Quint), {Size = px(w, 40)}):Play()
	end
end
onRefresh(function()
	local playing = sound.IsPlaying and S.theme.islandMusic and not menuOpen
	local txt, w
	if menuOpen then txt, w = "✕   Закрыть", 170
	elseif playing then txt, w = "♪  " .. curName(), 280
	else txt, w = "◆  koiyoki visuals", 210 end
	islandText.Text = txt
	islandText.TextXAlignment = playing and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center
	islandText.Size = UDim2.new(1, playing and -64 or -36, 1, 0)
	eq.Visible = playing
	setIslandW(w)
end)

-- перетаскивание / тап
do
	local dragging, moved, dragStart, startPos = false, false, nil, nil
	islandBtn.InputBegan:Connect(function(i)
		if isPointer(i) then
			dragging, moved = true, false
			dragStart, startPos = i.Position, island.Position
		end
	end)
	UIS.InputChanged:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - dragStart
			if d.Magnitude > 6 then moved = true end
			if moved then
				local a = gui.AbsoluteSize
				local nx = math.clamp(startPos.X.Offset + d.X, -a.X / 2 + islandW / 2, a.X / 2 - islandW / 2)
				local ny = math.clamp(startPos.Y.Offset + d.Y, 0, a.Y - 40)
				island.Position = UDim2.new(startPos.X.Scale, nx, startPos.Y.Scale, ny)
			end
		end
	end)
	UIS.InputEnded:Connect(function(i)
		if dragging and isPointer(i) then
			dragging = false
			if not moved then setMenu(not menuOpen) end
		end
	end)
end

------------------------------------------------------------
-- ПРИМЕНЕНИЕ ТЕМЫ
------------------------------------------------------------
local function applyTheme()
	local t = S.theme
	fit()
	if menuOpen then root.BackgroundTransparency = 1 - t.dim end
	for _, f in cardList do
		if f ~= lvlFrame then f.BackgroundTransparency = t.cardTr end
	end
	for _, a in accentObjs do a[1][a[2]] = C.accent end
	island.Visible = t.island
end

------------------------------------------------------------
-- СКИН: применение
------------------------------------------------------------
local HOOK_CHAR


------------------------------------------------------------------
-- ЛОКАЛЬНЫЙ СКИНЧЕНДЖЕР (как в novoline): клон + зеркало анимаций
------------------------------------------------------------------
local tryOn = {model = nil, conns = {}, parts = {}, decals = {}, tracks = {},
	root = nil, realRoot = nil, offset = Vector3.zero, sync = nil,
	hiddenConn = nil, cloneParts = nil, fpHidden = false}

local function tryOnDisconnect()
	for _, c in tryOn.conns do pcall(function() c:Disconnect() end) end
	tryOn.conns = {}
	tryOn.sync = nil
end

local function tryOnRestoreReal()
	for part, tr in tryOn.parts do
		if part and part.Parent then pcall(function() part.LocalTransparencyModifier = tr end) end
	end
	for d, tr in tryOn.decals do
		if d and d.Parent then pcall(function() d.Transparency = tr end) end
	end
	tryOn.parts, tryOn.decals = {}, {}
end

local function tryOnHideReal(ch)
	for _, d in ch:GetDescendants() do
		if d:IsA("BasePart") then
			if tryOn.parts[d] == nil then tryOn.parts[d] = d.LocalTransparencyModifier end
			d.LocalTransparencyModifier = 1
		elseif d:IsA("Decal") or d:IsA("Texture") then
			if tryOn.decals[d] == nil then tryOn.decals[d] = d.Transparency end
			d.Transparency = 1
		end
	end
	if tryOn.hiddenConn then pcall(function() tryOn.hiddenConn:Disconnect() end) end
	tryOn.hiddenConn = ch.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then
			tryOn.parts[d] = d.LocalTransparencyModifier
			d.LocalTransparencyModifier = 1
		elseif d:IsA("Decal") or d:IsA("Texture") then
			tryOn.decals[d] = d.Transparency
			d.Transparency = 1
		end
	end)
end

local function tryOnStop()
	tryOnDisconnect()
	if tryOn.hiddenConn then pcall(function() tryOn.hiddenConn:Disconnect() end) tryOn.hiddenConn = nil end
	for _, t in tryOn.tracks do pcall(function() t:Stop(0) end) end
	tryOn.tracks = {}
	if tryOn.model then pcall(function() tryOn.model:Destroy() end) end
	tryOn.model, tryOn.root, tryOn.realRoot, tryOn.cloneParts = nil, nil, nil, nil
	tryOnRestoreReal()
end

local function partBottomY(part)
	local h = part.Size / 2
	local lowest = math.huge
	for _, x in {-h.X, h.X} do
		for _, y in {-h.Y, h.Y} do
			for _, z in {-h.Z, h.Z} do
				lowest = math.min(lowest, part.CFrame:PointToWorldSpace(Vector3.new(x, y, z)).Y)
			end
		end
	end
	return lowest
end

local function feetBottomY(model)
	local names = {"LeftFoot", "RightFoot", "Left Leg", "Right Leg"}
	local lowest, found = math.huge, false
	for _, n in names do
		local f = model:FindFirstChild(n, true)
		if f and f:IsA("BasePart") then
			found = true
			lowest = math.min(lowest, partBottomY(f))
		end
	end
	return found and lowest or nil
end

local function tryOnPrepare(model)
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.RequiresNeck = false
		hum.BreakJointsOnDeath = false
		pcall(function() hum.AutomaticScalingEnabled = false end)
		pcall(function() hum.EvaluateStateMachine = false end)
		pcall(function()
			for _, st in Enum.HumanoidStateType:GetEnumItems() do
				if st ~= Enum.HumanoidStateType.None then hum:SetStateEnabled(st, false) end
			end
			hum:ChangeState(Enum.HumanoidStateType.None)
		end)
	end
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = (d == root)
			d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
			d.Massless = true
		elseif d:IsA("Decal") or d:IsA("Texture") then
			pcall(function() d.LocalTransparencyModifier = 0 end)
		elseif d:IsA("Script") or d:IsA("LocalScript") then
			pcall(function() d.Disabled = true end)
		end
	end
	return root
end

local function tryOnMirrorAnim(ch, model)
	local hum = ch:FindFirstChildOfClass("Humanoid")
	local realAnimator = hum and hum:FindFirstChildOfClass("Animator")
	if not realAnimator then
		realAnimator = Instance.new("Animator")
		realAnimator.Parent = hum
	end
	local cloneHum = model:FindFirstChildOfClass("Humanoid")
	local cloneAnimator = cloneHum and cloneHum:FindFirstChildOfClass("Animator")
	if not cloneAnimator and cloneHum then
		cloneAnimator = Instance.new("Animator")
		cloneAnimator.Parent = cloneHum
	end
	if not realAnimator or not cloneAnimator then return end

	-- копируем id анимаций в Animate клона и глушим его
	local realAnimate = ch:FindFirstChild("Animate")
	local cloneAnimate = model:FindFirstChild("Animate")
	if cloneAnimate then
		cloneAnimate.Disabled = true
		if realAnimate then
			for _, folder in realAnimate:GetChildren() do
				local mine = cloneAnimate:FindFirstChild(folder.Name)
				if mine then
					for _, anim in folder:GetChildren() do
						if anim:IsA("Animation") then
							local twin = mine:FindFirstChild(anim.Name)
							if twin and twin:IsA("Animation") then twin.AnimationId = anim.AnimationId end
						end
					end
				end
			end
		end
	end

	local loaded = {}
	local function mirror(track)
		if tryOn.tracks[track] then return end
		local src = track.Animation
		local id = src and src.AnimationId
		if not id or id == "" then return end
		local anim = loaded[id]
		if not anim then anim = Instance.new("Animation") anim.AnimationId = id loaded[id] = anim end
		local ok, ct = pcall(function() return cloneAnimator:LoadAnimation(anim) end)
		if not ok or not ct then return end
		pcall(function()
			ct.Priority = track.Priority
			ct.Looped = track.Looped
		end)
		pcall(function() ct:Play(0.1, math.max(track.WeightTarget, 0.001), track.Speed) end)
		tryOn.tracks[track] = ct
		tryOn.conns[#tryOn.conns + 1] = track.Stopped:Connect(function()
			local active = tryOn.tracks[track]
			tryOn.tracks[track] = nil
			if active then pcall(function() active:Stop(0) end) end
		end)
	end
	for _, t in realAnimator:GetPlayingAnimationTracks() do mirror(t) end
	tryOn.conns[#tryOn.conns + 1] = realAnimator.AnimationPlayed:Connect(mirror)

	tryOn.sync = function()
		for playerTrack, cloneTrack in tryOn.tracks do
			if not playerTrack.IsPlaying then
				tryOn.tracks[playerTrack] = nil
				pcall(function() cloneTrack:Stop(0.15) end)
			else
				pcall(function()
					if math.abs(cloneTrack.WeightTarget - playerTrack.WeightTarget) > 0.01 then
						cloneTrack:AdjustWeight(math.max(playerTrack.WeightTarget, 0.001), 0.1)
					end
					if math.abs(cloneTrack.Speed - playerTrack.Speed) > 0.01 then
						cloneTrack:AdjustSpeed(playerTrack.Speed)
					end
					local len = playerTrack.Length
					local drift = math.abs(cloneTrack.TimePosition - playerTrack.TimePosition)
					if len > 0 and drift > 0.12 and drift < len - 0.12 then
						cloneTrack.TimePosition = playerTrack.TimePosition
					end
				end)
			end
		end
	end
end

local function tryOnBuild(desc)
	tryOnStop()
	local ch = player.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if not ch or not hum then return false, "Персонаж не найден" end

	local okB, model = pcall(Players.CreateHumanoidModelFromDescription, Players, desc, hum.RigType)
	if not okB or not model then return false, "Не удалось собрать модель" end
	for _, d in model:GetDescendants() do
		if d:IsA("Script") or d:IsA("LocalScript") then d:Destroy() end
	end
	model.Name = "KOI_LocalTryOn"

	local realRoot = ch:FindFirstChild("HumanoidRootPart") or ch.PrimaryPart
	if not realRoot then model:Destroy() return false, "Нет HumanoidRootPart" end
	local cloneRoot = tryOnPrepare(model)
	if not cloneRoot then model:Destroy() return false, "Нет корня модели" end

	cloneRoot.CFrame = realRoot.CFrame
	model.Parent = workspace
	cloneRoot.CFrame = realRoot.CFrame

	-- выравнивание по полу (как в novoline)
	local chFeet, clFeet = feetBottomY(ch), feetBottomY(model)
	tryOn.offset = (chFeet and clFeet) and Vector3.new(0, chFeet - clFeet, 0) or Vector3.zero
	cloneRoot.CFrame = realRoot.CFrame + tryOn.offset

	tryOn.model = model
	tryOn.root = cloneRoot
	tryOn.realRoot = realRoot
	tryOn.cloneParts = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then tryOn.cloneParts[#tryOn.cloneParts + 1] = d end
	end

	-- после первого кадра суставы встают на место — довыравниваем по полу
	task.defer(function()
		if tryOn.model ~= model then return end
		local cf, mf = feetBottomY(ch), feetBottomY(model)
		if cf and mf then
			tryOn.offset = tryOn.offset + Vector3.new(0, cf - mf, 0)
		end
	end)

	tryOnMirrorAnim(ch, model)
	tryOnHideReal(ch)

	-- КЛЮЧЕВОЕ (как в novoline): каждый кадр копируем позу суставов реального
	-- персонажа в клон. Тогда анимации совпадают 1:1 при любом раскладе.
	local joints = {}
	local byKey = {}
	for _, m in model:GetDescendants() do
		if m:IsA("Motor6D") and m.Part1 then
			byKey[m.Name .. "|" .. m.Part1.Name] = m
		end
	end
	for _, m in ch:GetDescendants() do
		if m:IsA("Motor6D") and m.Part1 then
			local twin = byKey[m.Name .. "|" .. m.Part1.Name]
			if twin then
				joints[#joints + 1] = {m, twin, m.C0}
			end
		end
	end
	if #joints > 0 then
		tryOn.conns[#tryOn.conns + 1] = RS.PreSimulation:Connect(function()
			for i = 1, #joints do
				local s = joints[i]
				local src, dst, c0 = s[1], s[2], s[3]
				local p0, p1 = src.Part0, src.Part1
				if p0 and p1 and dst.Parent then
					pcall(function()
						dst.Transform = (p0.CFrame * c0):Inverse() * (p1.CFrame * src.C1)
					end)
				end
			end
		end)
	end

	-- следование за игроком + синхронизация анимаций
	tryOn.conns[#tryOn.conns + 1] = RS.RenderStepped:Connect(function()
		local m = tryOn.model
		if not m or not m.Parent then
			-- игру удалила клон — возвращаем настоящего, чтобы не остаться невидимым
			tryOnStop()
			return
		end
		if not tryOn.root or not tryOn.root.Parent then return end
		local c = player.Character
		local rr = c and (c:FindFirstChild("HumanoidRootPart") or c.PrimaryPart)
		if rr then tryOn.root.CFrame = rr.CFrame + tryOn.offset end
		if tryOn.sync then tryOn.sync() end
		-- прячем клон в первом лице, чтобы не заслонял камеру
		local cam = workspace.CurrentCamera
		local hide = cam and (cam.CFrame.Position - tryOn.root.Position).Magnitude < 1.2
		if hide ~= tryOn.fpHidden then
			tryOn.fpHidden = hide
			for _, p in tryOn.cloneParts do
				pcall(function() p.LocalTransparencyModifier = hide and 1 or 0 end)
			end
		end
	end)
	return true, "Скин надет"
end

local function wearSkin(desc, model)
	-- КАК В NOVOLINE: локальный клон скин-модели + зеркало анимаций и суставов.
	-- Реальный персонаж скрыт, но управление/анимации остаются родными.
	local okT, tRes, tMsg = pcall(tryOnBuild, desc)
	if okT and tRes then
		if type(HOOK_AVATAR) == "function" then task.delay(0.4, HOOK_AVATAR) end
		return true, tMsg
	end
	return false, tMsg or "Не удалось надеть скин"
end

------------------------------------------------------------
-- ГЛАВНАЯ
------------------------------------------------------------
do
	local prof = card(pHome, 0, 0, 205, 380)
	local av = new("ImageLabel", {Position = px(52, 16), Size = px(100, 100), BackgroundColor3 = C.panel2}, prof)
	corner(av, 50)
	task.spawn(function()
		local ok, img = pcall(Players.GetUserThumbnailAsync, Players, player.UserId,
			Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
		if ok then av.Image = img end
	end)
	local nameL = label(prof, "", 0, 124, 205, 26, 19, C.text, true, Enum.TextXAlignment.Center)
	label(prof, "@" .. player.Name, 0, 150, 205, 18, 12, C.sub, false, Enum.TextXAlignment.Center)
	local titleP = label(prof, "", 0, 174, 205, 20, 13, C.text, true, Enum.TextXAlignment.Center)
	local lvlBtn = button(prof, "", 22, 206, 161, 34, function() lvlFrame.Visible = true end, ACCENT0)
	local _, setXp = bar(prof, 22, 252, 161, 8)
	local xpL = label(prof, "", 0, 266, 205, 18, 12, C.sub, false, Enum.TextXAlignment.Center)
	label(prof, "Аккаунт: " .. player.AccountAge .. " дн.", 0, 336, 205, 18, 12, C.sub, false, Enum.TextXAlignment.Center)
	local playTimeL = label(prof, "", 0, 300, 205, 18, 12, C.sub, false, Enum.TextXAlignment.Center)

	-- витрина: 3D-персонаж, как в лаунчере
	local show = card(pHome, 215, 0, 475, 236)
	local vpf = new("ViewportFrame", {Position = px(14, 8), Size = px(447, 186), BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(135, 135, 155), LightColor = Color3.fromRGB(255, 250, 240),
		LightDirection = Vector3.new(-0.4, -1, -0.7)}, show)
	local world = new("WorldModel", {}, vpf)
	local camV = new("Camera", {FieldOfView = 34}, vpf)
	vpf.CurrentCamera = camV
	local avatarModel, avatarCenter, avatarAng = nil, Vector3.new(0, 2.6, 0), 0
	local lastAvBuild = 0
	local function buildAvatar()
		avatarModel = nil
		for _, c in world:GetChildren() do c:Destroy() end
		local ch = player.Character
		if not ch or not ch:FindFirstChildOfClass("Humanoid") then return end
		local copy = ch:Clone()
		for _, d in copy:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true d.CanCollide = false d.CanTouch = false d.CanQuery = false
			elseif d:IsA("Script") or d:IsA("LocalScript") or d:IsA("ParticleEmitter") or d:IsA("Trail")
				or d:IsA("Fire") or d:IsA("Smoke") or d:IsA("Sparkles") or d:IsA("PointLight")
				or d:IsA("Sound") then
				d:Destroy()
			end
		end
		local h2 = copy:FindFirstChildOfClass("Humanoid")
		if h2 then
			h2.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			h2.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		end
		copy.Parent = world
		local ok, size = pcall(function() return copy:GetExtentsSize() end)
		local hgt = (ok and size and size.Y > 1) and size.Y or 5.4
		copy:PivotTo(CFrame.new(0, hgt * 0.5, 0))
		avatarCenter = Vector3.new(0, hgt * 0.5, 0)
		avatarModel = copy
	end
	task.spawn(buildAvatar)
	player.CharacterAdded:Connect(function()
		task.wait(0.7)
		buildAvatar()
	end)
	HOOK_AVATAR = buildAvatar
	RS.RenderStepped:Connect(function(dt)
		if not pHome.Visible then return end
		if not avatarModel then return end
		avatarAng += dt * 0.55
		local d = 13.5
		local eye = Vector3.new(math.sin(avatarAng) * d, avatarCenter.Y + 0.7, math.cos(avatarAng) * d)
		camV.CFrame = CFrame.lookAt(eye, avatarCenter)
	end)
	local avName = label(show, "", 255, 196, 206, 22, 17, C.text, true, Enum.TextXAlignment.Right)
	local avSub = label(show, "", 255, 218, 206, 16, 11, C.sub, false, Enum.TextXAlignment.Right)
	local statusL = label(show, "", 14, 196, 235, 38, 12, C.sub)
	statusL.TextWrapped = true
	statusL.TextYAlignment = Enum.TextYAlignment.Top
	-- быстрые действия поверх витрины
	for i, a in {{"✨", 2}, {"👤", 3}, {"🎵", 4}} do
		local b = new("TextButton", {Position = px(299 + (i - 1) * 52, 12), Size = px(44, 44),
			BackgroundColor3 = C.panel2, BackgroundTransparency = 0.15, Text = a[1], TextSize = 20,
			TextColor3 = C.text, AutoButtonColor = false}, show)
		corner(b, 22)
		new("UIStroke", {Color = C.text, Transparency = 0.85, Thickness = 1}, b)
		onTap(b, function() showPage(a[2]) end)
	end

	-- полка: сейчас играет
	local mc = card(pHome, 215, 246, 475, 134)
	label(mc, "Сейчас играет", 18, 10, 200, 18, 12, C.sub, true)
	local mName = label(mc, "", 18, 30, 310, 24, 17, C.text, true)
	local mSub = label(mc, "", 18, 58, 310, 18, 12, C.sub)
	bar(mc, 18, 88, 300, 6)
	local mBtn = button(mc, "Play", 340, 74, 118, 42, playPause, ACCENT0)

	-- быстрые действия: кнопки поверх витрины

	-- правая колонка
	local sc = card(pHome, RX, 0, 430, 150)
	label(sc, "Статистика", 20, 12, 200, 22, 15, C.text, true)
	local stT = {}
	local caps = {"студов", "прыжков", "сек в воздухе", "смертей"}
	for i = 1, 4 do
		local cx = 20 + ((i - 1) % 2) * 205
		local cy = 42 + ((i - 1) // 2) * 56
		stT[i] = label(sc, "", cx, cy, 110, 22, 19, C.text, true)
		label(sc, caps[i], cx, cy + 22, 130, 14, 10, C.sub)
	end
	local qc = card(pHome, RX, 160, 430, 110)
	label(qc, "Задания", 20, 10, 200, 22, 15, C.text, true)
	local qRows = {}
	for i = 1, 3 do
		local y = 38 + (i - 1) * 24
		local t = label(qc, "", 20, y, 390, 16, 11, C.text)
		local _, set = bar(qc, 20, y + 17, 390, 5, C.good)
		qRows[i] = {t, set}
	end
	local ac = card(pHome, RX, 280, 430, 100)
	label(ac, "Ближайшие достижения", 20, 8, 300, 20, 14, C.text, true)
	local aRows = {}
	for i = 1, 4 do
		local y = 32 + (i - 1) * 17
		local t = label(ac, "", 20, y, 190, 14, 10, C.text)
		local _, set = bar(ac, 215, y + 4, 195, 5)
		aRows[i] = {t, set}
	end

	-- меню уровня
	lvlFrame = card(canvas, 40, 140, 1120, 380)
	lvlFrame.BackgroundTransparency = 0.05
	lvlFrame.Visible = false
	lvlFrame.ZIndex = 5
	local function z(o) o.ZIndex = 6 return o end
	z(label(lvlFrame, "Награды за уровни", 28, 18, 500, 30, 22, C.text, true))
	local lvlInfo = z(label(lvlFrame, "", 28, 52, 800, 22, 14, C.sub))
	local lb, setLvlBar = bar(lvlFrame, 28, 82, 1064, 12)
	z(lb)
	z(button(lvlFrame, "Закрыть", 990, 16, 100, 34, function() lvlFrame.Visible = false end))
	local list = new("ScrollingFrame", {Position = px(28, 108), Size = px(1064, 258), BackgroundTransparency = 1, ZIndex = 6,
		BorderSizePixel = 0, ScrollBarThickness = 4, CanvasSize = px(0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y}, lvlFrame)
	new("UIListLayout", {Padding = UDim.new(0, 6)}, list)
	local rows, keys = {}, {}
	for l in REWARDS do table.insert(keys, l) end
	table.sort(keys)
	for _, l in keys do
		local row = new("Frame", {Size = px(1050, 38), BackgroundColor3 = C.panel2, ZIndex = 6}, list)
		corner(row, 12)
		rows[l] = z(label(row, "", 16, 0, 900, 38, 14, C.text))
	end

	onRefresh(function()
		nameL.Text = player.DisplayName
		nameL.TextColor3 = S.color
		titleP.Text = "Титул: " .. S.title
		titleP.TextColor3 = S.color
		lvlBtn.Text = "Уровень " .. S.level .. "  ›"
		lvlPillBtn.Text = "Ур. " .. S.level .. "  ›"
		setXp(S.xp / need(S.level))
		xpL.Text = math.floor(S.xp) .. " / " .. need(S.level) .. " XP"
		playTimeL.Text = "В игре: " .. fmtTime(S.stats.time) .. "  ·  +0.1 XP/сек"
		timeL.Text = os.date("%H:%M") .. "   " .. os.date("%d.%m")
		mName.Text = curName()
		mSub.Text = cur > 0 and ("ID " .. playlist[cur].id) or "Добавь трек во вкладке «Музыка»"
		mBtn.Text = sound.IsPlaying and "Pause" or "Play"
		avName.Text = player.DisplayName
		avName.TextColor3 = S.color
		avSub.Text = "Ур. " .. S.level .. "  ·  " .. S.title
		if os.clock() - lastAvBuild > 1.2 then
			lastAvBuild = os.clock()
			task.spawn(buildAvatar)
		end
		local okp, ping = pcall(function() return player:GetNetworkPing() end)
		statusL.Text = ("FPS %d  ·  PING %d мс\nИгроков на сервере: %d"):format(fpsNow,
			math.floor(((okp and ping or 0) * 1000) + 0.5), #Players:GetPlayers())
		stT[1].Text = tostring(math.floor(S.stats.studs))
		stT[2].Text = tostring(S.stats.jumps)
		stT[3].Text = tostring(math.floor(S.stats.air))
		stT[4].Text = tostring(S.stats.deaths)
		lvlInfo.Text = ("Уровень %d · до следующего осталось %d XP"):format(S.level, math.ceil(need(S.level) - S.xp))
		setLvlBar(S.xp / need(S.level))
		for l, t in rows do
			local got = S.level >= l
			t.Text = ("Ур. %d — %s%s"):format(l, REWARDS[l].text, got and "  ✓" or "")
			t.TextColor3 = got and C.good or C.sub
		end
		for i, q in QUESTS do
			local p = S.stats[q.stat] - q.start
			qRows[i][1].Text = ("%s: %d/%d  (+%d XP)"):format(q.text, math.floor(p), q.goal, q.xp)
			qRows[i][2](p / q.goal)
		end
		local open = {}
		for _, a in ACHS do if not a.done then table.insert(open, a) end end
		table.sort(open, function(a, b) return S.stats[a.stat] / a.goal > S.stats[b.stat] / b.goal end)
		for i = 1, 4 do
			local a = open[i]
			if a then
				aRows[i][1].Text = ("%s: %d/%d"):format(a.name, math.floor(S.stats[a.stat]), a.goal)
				aRows[i][2](S.stats[a.stat] / a.goal)
			else
				aRows[i][1].Text = ""
				aRows[i][2](0)
			end
		end
		if curPage == 1 then
			titleL.Text = "Привет, " .. player.DisplayName
			subL.Text = greeting()
		else
			titleL.Text = PAGE_INFO[curPage][1]
			subL.Text = PAGE_INFO[curPage][2]
		end
	end)
end
onTap(lvlPillBtn, function() showPage(1) lvlFrame.Visible = true end)

------------------------------------------------------------
-- ПРЫЖКИ
------------------------------------------------------------
do
	for i, def in JUMP do
		local c = card(pJump, 0, (i - 1) * 73, 430, 66)
		label(c, def.name, 18, 6, 180, 22, 16, def.color, true)
		local lvL = label(c, "", 230, 6, 186, 22, 12, C.sub, true, Enum.TextXAlignment.Right)
		local _, setB = bar(c, 18, 36, 230, 8, def.color)
		local pT = label(c, "", 256, 31, 60, 18, 11, C.sub)
		local aT = label(c, "", 18, 46, 300, 16, 11, C.sub)
		local btn
		btn = button(c, "", 322, 34, 94, 26, function()
			if unlocked["jump:" .. def.name] then
				S.jumpFx.selected = def.name
				updateAura()
				refreshAll()
			end
		end)
		btn.TextSize = 12
		onRefresh(function()
			local ok = unlocked["jump:" .. def.name]
			local lv = fxLevel(def.name)
			local r, txt = fxProg(def.name)
			lvL.Text = "Эффект Ур. " .. lv .. "/5"
			setB(r)
			pT.Text = txt
			aT.Text = "Аура: " .. AURA_TEXT[lv]
			if not ok then
				btn.Text = "🔒 Ур. " .. (unlockLevelOf["jump:" .. def.name] or "?")
				btn.BackgroundColor3 = C.panel2
				btn.TextColor3 = C.sub
			elseif S.jumpFx.selected == def.name then
				btn.Text = "Выбрано"
				btn.BackgroundColor3 = C.text
				btn.TextColor3 = C.bg
			else
				btn.Text = "Выбрать"
				btn.BackgroundColor3 = C.panel2
				btn.TextColor3 = C.text
			end
		end)
	end
	local right = card(pJump, RX, 0, 430, 380)
	label(right, "Управление", 20, 14, 300, 24, 16, C.text, true)
	label(right, "Эффект прыжка", 20, 60, 250, 24, 14)
	toggle(right, 364, 60, function() return S.jumpFx.on end, function(v) S.jumpFx.on = v updateAura() end)
	label(right, "Аура", 20, 100, 250, 24, 14)
	toggle(right, 364, 100, function() return S.settings.auras end, function(v) S.settings.auras = v updateAura() end)
	button(right, "Предпросмотр", 20, 148, 390, 38, function()
		local ch = player.Character
		doJump(ch and ch:FindFirstChild("HumanoidRootPart"))
	end, ACCENT0)
	local info = label(right, "Каждые 20 прыжков с эффектом поднимают его уровень (макс. 5). Чем выше уровень — тем ярче и мощнее аура.",
		20, 204, 390, 80, 13, C.sub)
	info.TextWrapped = true
	info.TextYAlignment = Enum.TextYAlignment.Top
	info.TextTruncate = Enum.TextTruncate.None
end

------------------------------------------------------------
-- СМЕРТЬ И СКИН
------------------------------------------------------------
do
	local left = card(pDeath, 0, 0, 430, 380)
	label(left, "Эффекты смерти", 20, 14, 260, 24, 16, C.text, true)
	toggle(left, 364, 14, function() return S.deathFx.on end, function(v) S.deathFx.on = v end)
	for i, def in DEATH do
		local c = new("Frame", {Position = px(18, 58 + (i - 1) * 78), Size = px(394, 68), BackgroundColor3 = C.panel2,
			BackgroundTransparency = 0.3}, left)
		corner(c, 16)
		label(c, def.name, 16, 8, 200, 22, 16, C.text, true)
		label(c, def.desc, 16, 36, 250, 20, 12, C.sub)
		local btn
		btn = button(c, "", 288, 20, 96, 28, function()
			if unlocked["death:" .. def.name] then S.deathFx.selected = def.name refreshAll() end
		end, C.card)
		btn.TextSize = 12
		onRefresh(function()
			if not unlocked["death:" .. def.name] then
				btn.Text = "🔒 Ур. " .. (unlockLevelOf["death:" .. def.name] or "?")
				btn.BackgroundColor3 = C.card
				btn.TextColor3 = C.sub
			elseif S.deathFx.selected == def.name then
				btn.Text = "Выбрано"
				btn.BackgroundColor3 = C.text
				btn.TextColor3 = C.bg
			else
				btn.Text = "Выбрать"
				btn.BackgroundColor3 = C.card
				btn.TextColor3 = C.text
			end
		end)
	end

	local right = card(pDeath, RX, 0, 430, 380)
	label(right, "Скинченджер · виден только тебе", 20, 14, 390, 24, 16, C.text, true)
	local box = textbox(right, "Ник игрока Roblox", 20, 50, 290, 38)
	local vp = new("ViewportFrame", {Position = px(20, 100), Size = px(190, 230), BackgroundColor3 = Color3.fromRGB(28, 28, 36),
		Ambient = Color3.fromRGB(170, 170, 185), LightColor = Color3.new(1, 1, 1), LightDirection = Vector3.new(-1, -1, 1)}, right)
	corner(vp, 18)
	local cam = new("Camera", {FieldOfView = 35}, vp)
	vp.CurrentCamera = cam
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 0.6, -11), Vector3.new(0, 0, 0))
	local pvName = label(right, "Предпросмотр пуст", 228, 104, 190, 40, 14, C.text, true)
	pvName.TextWrapped = true
	pvName.TextYAlignment = Enum.TextYAlignment.Top
	local status = label(right, "Введи ник и нажми «Показать»", 20, 340, 395, 28, 12, C.sub)
	status.TextWrapped = true
	status.TextTruncate = Enum.TextTruncate.None

	local pending
	local angle = 0
	local function clearPreview()
		if pending and pending.model then pending.model:Destroy() end
		pending = nil
		pvName.Text = "Предпросмотр пуст"
	end
	RS.RenderStepped:Connect(function(dt)
		if pending and pending.model and pending.model.Parent == vp and pDeath.Visible and root.Visible then
			angle += dt * 0.8
			pending.model:PivotTo(CFrame.Angles(0, angle, 0))
		end
	end)
	local function loadPreview()
		local name = box.Text:gsub("%s", "")
		if name == "" then return end
		status.Text = "Загрузка..."
		task.spawn(function()
			local ok, id = pcall(Players.GetUserIdFromNameAsync, Players, name)
			if not ok then status.Text = "Игрок не найден" return end
			local ok2, desc = pcall(Players.GetHumanoidDescriptionFromUserId, Players, id)
			if not ok2 then status.Text = "Не удалось загрузить скин: " .. tostring(desc) return end
			-- предпросмотр собираем в rig персонажа: что видно — то и наденется
			-- (у R6-аватара это всегда квадратные блоки)
			local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			local rig = (hum and hum.RigType) or Enum.HumanoidRigType.R6
			local ok3, model = pcall(Players.CreateHumanoidModelFromDescription, Players, desc, rig)
			if not ok3 then status.Text = "Не удалось собрать модель: " .. tostring(model) return end
			clearPreview()
			for _, d in model:GetDescendants() do
				if d:IsA("Script") or d:IsA("LocalScript") then d:Destroy() end
			end
			model.Parent = vp
			model:PivotTo(CFrame.new(0, 0, 0))
			pending = {userId = id, desc = desc, model = model}
			local okn, canon = pcall(Players.GetNameFromUserIdAsync, Players, id)
			pvName.Text = (okn and canon or name) .. "\nID " .. id
			status.Text = "Предпросмотр готов. Надеть или отменить?"
		end)
	end
	button(right, "Показать", 320, 50, 90, 38, loadPreview, ACCENT0)
	box.FocusLost:Connect(function(enter) if enter then loadPreview() end end)

	button(right, "Надеть", 228, 160, 182, 38, function()
		if not pending then status.Text = "Сначала сделай предпросмотр" return end
		status.Text = "Надеваю..."
		local pd = pending
		task.spawn(function()
			local ok, msg = wearSkin(pd.desc, pd.model)
			if ok then S.skinUserId = pd.userId end
			status.Text = msg
		end)
	end, C.good)
	button(right, "Не надевать", 228, 206, 182, 38, function()
		clearPreview()
		status.Text = "Предпросмотр отменён"
	end)
	button(right, "Вернуть свой скин", 228, 252, 182, 38, function()
		S.skinUserId = nil
		tryOnStop()
		status.Text = "Свой скин возвращён"
	end)
end

------------------------------------------------------------
-- МУЗЫКА
------------------------------------------------------------
do
	local left = card(pMusic, 0, 0, 430, 380)
	local nameL = label(left, "", 24, 24, 382, 28, 18, C.text, true)
	local progBg, setProg = bar(left, 24, 90, 382, 10)
	local tL = label(left, "0:00 / 0:00", 24, 106, 382, 18, 12, C.sub)
	progBg.InputBegan:Connect(function(i)
		if isPointer(i) and sound.TimeLength > 0 then
			sound.TimePosition = math.clamp((i.Position.X - progBg.AbsolutePosition.X) / progBg.AbsoluteSize.X, 0, 1) * sound.TimeLength
		end
	end)
	button(left, "<<", 24, 144, 80, 42, prevTrack)
	local pp = button(left, "Play", 116, 144, 130, 42, playPause, ACCENT0)
	button(left, ">>", 258, 144, 80, 42, nextTrack)
	label(left, "Громкость", 24, 214, 200, 20, 13, C.sub)
	slider(left, 24, 244, 290, 0, 1, function() return sound.Volume end, function(v) sound.Volume = v end)
	local hint = label(left, "Клик по полосе — перемотка. Трек должен быть доступен твоему аккаунту или игре.", 24, 300, 382, 40, 12, C.sub)
	hint.TextWrapped = true
	hint.TextTruncate = Enum.TextTruncate.None
	onRefresh(function()
		nameL.Text = curName()
		pp.Text = sound.IsPlaying and "Pause" or "Play"
	end)
	task.spawn(function()
		while true do
			task.wait(0.1)
			local len = sound.TimeLength
			setProg(len > 0 and sound.TimePosition / len or 0)
			tL.Text = fmt(math.floor(sound.TimePosition)) .. " / " .. fmt(math.floor(len))
			if eq.Visible then
				local loud = math.clamp(sound.PlaybackLoudness / 400, 0.25, 1)
				for i, b in eqBars do
					b.Size = px(4, 3 + math.floor(13 * loud * math.abs(math.sin(os.clock() * 5 + i * 1.7))))
				end
			end
		end
	end)

	local right = card(pMusic, RX, 0, 430, 380)
	local idBox = textbox(right, "ID трека (Roblox)", 20, 18, 270, 38)
	button(right, "Добавить", 300, 18, 110, 38, function() addTrack(idBox.Text) idBox.Text = "" end, ACCENT0)
	local list = new("ScrollingFrame", {Position = px(20, 68), Size = px(390, 296), BackgroundTransparency = 1,
		BorderSizePixel = 0, ScrollBarThickness = 4, CanvasSize = px(0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y}, right)
	new("UIListLayout", {Padding = UDim.new(0, 6)}, list)
	function rebuildList()
		for _, c in list:GetChildren() do if c:IsA("Frame") then c:Destroy() end end
		for i, tr in playlist do
			local row = new("Frame", {Size = px(380, 42), BackgroundColor3 = C.panel2, BackgroundTransparency = 0.3}, list)
			corner(row, 12)
			local b = new("TextButton", {Size = px(325, 42), BackgroundTransparency = 1,
				Text = i .. ". " .. tr.name, TextColor3 = C.text, Font = Enum.Font.Gotham, TextSize = 13,
				TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd}, row)
			new("UIPadding", {PaddingLeft = UDim.new(0, 14)}, b)
			onTap(b, function() playIdx(i) end)
			button(row, "✕", 340, 7, 30, 28, function()
				table.remove(playlist, i)
				if cur == i then sound:Stop() cur = 0 elseif cur > i then cur -= 1 end
				rebuildList() refreshAll()
			end)
		end
	end
end

------------------------------------------------------------
-- НАСТРОЙКИ (категории / содержимое / быстрые настройки)
------------------------------------------------------------
local rebinding
do
	-- левая полка: категории
	local catCard = card(pSet, 0, 0, 230, 380)
	label(catCard, "Категории", 20, 14, 190, 24, 16, C.text, true)
	local mid = card(pSet, 240, 0, 440, 380)
	local cats = {{"🎨", "Оформление"}, {"✨", "Эффекты"}, {"📱", "Остров"}, {"⚡", "FPS"}}
	local frames, btns = {}, {}
	local function selectCat(i)
		for k, f in frames do f.Visible = (k == i) end
		for k, b in btns do b.BackgroundTransparency = (k == i) and 0 or 1 end
	end
	for i, c in cats do
		frames[i] = new("Frame", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false}, mid)
		local b = new("TextButton", {Position = px(12, 54 + (i - 1) * 54), Size = px(206, 46), BackgroundColor3 = C.panel2,
			Text = "", AutoButtonColor = false}, catCard)
		corner(b, 14)
		label(b, c[1], 12, 0, 30, 46, 20, C.text, false, Enum.TextXAlignment.Center)
		label(b, c[2], 52, 0, 150, 46, 14, C.text, true)
		onTap(b, function() selectCat(i) end)
		btns[i] = b
	end

	-- 1) оформление
	do
		local f = frames[1]
		label(f, "Оформление", 20, 14, 300, 24, 16, C.text, true)
		label(f, "Акцентный цвет", 20, 50, 300, 20, 13, C.sub)
		local SW = {Color3.fromRGB(110, 90, 255), Color3.fromRGB(235, 60, 70), Color3.fromRGB(70, 140, 255),
			Color3.fromRGB(60, 200, 130), Color3.fromRGB(255, 150, 50), Color3.fromRGB(255, 100, 190)}
		for i, col in SW do
			local s = new("TextButton", {Position = px(20 + (i - 1) * 48, 76), Size = px(38, 38), BackgroundColor3 = col,
				Text = "", AutoButtonColor = false}, f)
			corner(s, 19)
			local st = new("UIStroke", {Color = C.text, Thickness = 2.5, Transparency = 1}, s)
			onTap(s, function() C.accent = col applyTheme() refreshAll() end)
			onRefresh(function() st.Transparency = (C.accent == col) and 0 or 1 end)
		end
		local rows = {
			{"Прозрачность карточек", "cardTr", 0, 0.8, true},
			{"Затемнение фона", "dim", 0, 0.9, true},
			{"Масштаб интерфейса (применяется при отпускании)", "scale", 0.6, 1.3, false},
		}
		for i, d in rows do
			local y = 126 + (i - 1) * 62
			label(f, d[1], 20, y, 400, 20, 13)
			slider(f, 20, y + 28, 300, d[3], d[4],
				function() return S.theme[d[2]] end,
				function(v) S.theme[d[2]] = v if d[5] then applyTheme() end end,
				false, function() applyTheme() end)
		end
		button(f, "Сбросить оформление", 20, 322, 400, 38, function()
			S.theme = table.clone(THEME_DEFAULT)
			C.accent = ACCENT0
			applyTheme()
			refreshAll()
		end)
	end

	-- 2) эффекты
	do
		local f = frames[2]
		label(f, "Оптимизация эффектов", 20, 14, 360, 24, 16, C.text, true)
		local defs = {
			{"Интенсивность", "intensity", 0.2, 2, false},
			{"Качество частиц", "quality", 0.2, 1.5, false},
			{"Время жизни", "life", 0.3, 2, false},
			{"Макс. эффектов одновременно", "maxFx", 1, 40, true},
		}
		for i, d in defs do
			local y = 54 + (i - 1) * 66
			label(f, d[1], 20, y, 380, 20, 14)
			slider(f, 20, y + 30, 300, d[3], d[4],
				function() return S.settings[d[2]] end,
				function(v) S.settings[d[2]] = v updateAura() end, d[5])
		end
		label(f, "Ниже значения — выше FPS.", 20, 330, 380, 20, 12, C.sub)
	end

	-- 3) остров
	do
		local f = frames[3]
		label(f, "Плавающий остров", 20, 14, 300, 24, 16, C.text, true)
		label(f, "Остров включён", 20, 58, 300, 24, 14)
		toggle(f, 372, 58, function() return S.theme.island end, function(v) S.theme.island = v applyTheme() end)
		label(f, "Показывать трек в острове", 20, 102, 330, 24, 14)
		toggle(f, 372, 102, function() return S.theme.islandMusic end, function(v) S.theme.islandMusic = v end)
		button(f, "Вернуть остров на место", 20, 150, 400, 38, function() island.Position = ISLAND_POS end)
		local info = label(f, "Тап по острову — открыть или закрыть меню. Зажми и перетащи, чтобы переместить его куда угодно. Когда играет музыка, остров расширяется и показывает трек.",
			20, 206, 400, 90, 13, C.sub)
		info.TextWrapped = true
		info.TextYAlignment = Enum.TextYAlignment.Top
		info.TextTruncate = Enum.TextTruncate.None
	end
	-- 4) FPS
	do
		local f = frames[4]
		label(f, "Ограничение FPS", 20, 14, 360, 24, 16, C.text, true)
		local big = label(f, "0 FPS", 20, 46, 300, 44, 30, C.text, true)
		local hint = label(f, "", 20, 92, 400, 38, 12, C.sub)
		hint.TextWrapped = true
		hint.TextYAlignment = Enum.TextYAlignment.Top
		local opts = {{"60", 60}, {"120", 120}, {"144", 144}, {"240", 240}, {"∞ без лимита", 0}}
		local btns = {}
		for i, o in opts do
			btns[i] = button(f, o[1], 20 + ((i - 1) % 3) * 134, 146 + ((i - 1) // 3) * 50, 124, 38, function()
				S.settings.fpsCap = o[2]
				if applyFpsCap(o[2]) then
					toast(o[2] == 0 and "Лимит снят" or ("Лимит " .. o[2] .. " FPS"))
				else
					toast("Лимит меняется в настройках Roblox")
				end
				refreshAll()
			end)
		end
		local note = label(f, "В Studio и в обычном LocalScript лимит кадров меняет только сам Roblox: Esc → шестерёнка → «Максимальная частота кадров» (или поле Frame rate cap). Выбери там 60 или «Без ограничения». В executor’е кнопки выше работают напрямую.",
			20, 252, 400, 96, 12, C.sub)
		note.TextWrapped = true
		note.TextYAlignment = Enum.TextYAlignment.Top
		note.TextTruncate = Enum.TextTruncate.None
		onRefresh(function()
			local cap = S.settings.fpsCap or 0
			big.Text = (cap == 0 and "∞ FPS" or (cap .. " FPS"))
			for i, o in opts do
				local on = (o[2] == cap)
				btns[i].BackgroundColor3 = on and C.accent or C.panel2
				btns[i].TextColor3 = on and Color3.new(1, 1, 1) or C.sub
			end
			hint.Text = (fpsCapApplied and ("Лимит применён: " .. (cap == 0 and "без ограничений" or (cap .. " FPS")))
				or "Сейчас лимит не применён скриптом — ниже написано, где его включить.") .. "  ·  Сейчас: " .. fpsNow .. " FPS"
		end)
	end
	selectCat(1)

	-- правая колонка: быстрые настройки
	local qk = card(pSet, RX, 0, 430, 150)
	label(qk, "Быстрые настройки", 20, 12, 300, 22, 15, C.text, true)
	local tiles = {
		{"✨", "Аура", function() return S.settings.auras end, function(v) S.settings.auras = v updateAura() end},
		{"🦘", "Прыжок", function() return S.jumpFx.on end, function(v) S.jumpFx.on = v updateAura() end},
		{"💀", "Смерть", function() return S.deathFx.on end, function(v) S.deathFx.on = v end},
	}
	for i, t in tiles do
		local b = new("TextButton", {Position = px(18 + (i - 1) * 134, 44), Size = px(126, 92), Text = "",
			AutoButtonColor = false, BackgroundColor3 = C.panel2}, qk)
		corner(b, 16)
		label(b, t[1], 14, 8, 40, 30, 22)
		label(b, t[2], 14, 48, 100, 18, 13, C.text, true)
		local st = label(b, "", 14, 68, 100, 16, 11, C.sub)
		onTap(b, function() t[4](not t[3]()) refreshAll() end)
		onRefresh(function()
			local on = t[3]()
			st.Text = on and "Вкл" or "Выкл"
			b.BackgroundColor3 = on and C.accent:Lerp(C.bg, 0.55) or C.panel2
		end)
	end

	-- шорткаты
	local sh = card(pSet, RX, 160, 430, 220)
	label(sh, "Шорткаты", 20, 12, 300, 22, 15, C.text, true)
	local binds = {
		{"menu", "Открыть/закрыть меню"},
		{"jumpFx", "Эффект прыжка вкл/выкл"},
		{"deathFx", "Эффект смерти вкл/выкл"},
		{"skin", "Сбросить скин"},
	}
	for i, b in binds do
		local y = 46 + (i - 1) * 40
		label(sh, b[2], 20, y + 5, 250, 22, 14)
		local btn
		btn = button(sh, S.binds[b[1]].Name, 290, y, 120, 32, function()
			rebinding = {key = b[1], btn = btn}
			btn.Text = "нажми клавишу"
		end)
		btn.TextSize = 12
	end
end

------------------------------------------------------------
-- ВВОД, ПЕРСОНАЖ, ЦИКЛЫ
------------------------------------------------------------
UIS.InputBegan:Connect(function(i, gp)
	if rebinding then
		if i.UserInputType == Enum.UserInputType.Keyboard then
			S.binds[rebinding.key] = i.KeyCode
			rebinding.btn.Text = i.KeyCode.Name
			rebinding = nil
		end
		return
	end
	if gp then return end
	local k = i.KeyCode
	if k == S.binds.menu then
		setMenu(not menuOpen)
	elseif k == S.binds.jumpFx then
		S.jumpFx.on = not S.jumpFx.on
		updateAura() refreshAll()
		toast("Эффект прыжка: " .. (S.jumpFx.on and "вкл" or "выкл"))
	elseif k == S.binds.deathFx then
		S.deathFx.on = not S.deathFx.on
		refreshAll()
		toast("Эффект смерти: " .. (S.deathFx.on and "вкл" or "выкл"))
	elseif k == S.binds.skin then
		S.skinUserId = nil
		tryOnStop()
		toast("Скин сброшен")
	end
end)

------------------------------------------------------------
-- АКСЕССУАРЫ: подгонка положения (видно только тебе)
------------------------------------------------------------
do
	local left = card(pAcc, 0, 0, 552, 380)
	label(left, "Аксессуары на персонаже", 22, 14, 380, 24, 16, C.text, true)
	label(left, "Выбери вещь слева — и двигай стрелками справа", 22, 40, 500, 18, 12, C.sub)

	local stepV = 0.1
	local selected = nil
	local offs = S.accOff or {}
	S.accOff = offs

	local function humNow()
		local ch = player.Character
		return ch and ch:FindFirstChildOfClass("Humanoid")
	end
	local function accs()
		local h = humNow()
		if not h then return {} end
		local ok, list = pcall(function() return h:GetAccessories() end)
		return (ok and list) or {}
	end
	local function weldOf(acc)
		local handle = acc:FindFirstChild("Handle")
		if not handle or not handle:IsA("BasePart") then return nil end
		for _, w in handle:GetChildren() do
			if w:IsA("Weld") then
				local other = (w.Part0 == handle) and w.Part1 or w.Part0
				if other and other.Name == "Head" then return w end
			end
		end
		for _, w in handle:GetChildren() do
			if w:IsA("Weld") then return w end
		end
		return nil
	end
	local function keyOf(a)
		return a.Name .. "|" .. tostring(a.AccessoryType and a.AccessoryType.Name or "?")
	end
	local function applyAccObj(acc)
		if not acc then return false end
		local w = weldOf(acc)
		if not w then return false end
		local base = w:GetAttribute("KOI_BASE")
		if not base then
			w:SetAttribute("KOI_BASE", w.C0)
			base = w.C0
		end
		local o = offs[keyOf(acc)]
		if o then
			w.C0 = base * CFrame.new(o.p) * CFrame.Angles(math.rad(o.r.X), math.rad(o.r.Y), math.rad(o.r.Z))
		else
			w.C0 = base
		end
		return true
	end
	local function applyAcc(i) return applyAccObj(accs()[i]) end
	local function reapplyAll()
		for _, a in ipairs(accs()) do applyAccObj(a) end
	end
	local function change(fn)
		if not selected then toast("Сначала выбери аксессуар") return end
		local a = accs()[selected]
		if not a then toast("Аксессуар не найден — открой список заново") return end
		local k = keyOf(a)
		local o = offs[k] or {p = Vector3.new(), r = Vector3.new()}
		fn(o)
		offs[k] = o
		if not applyAccObj(a) then toast("Эту вещь не сдвинуть — нет сварки с головой") end
	end

	-- список аксессуаров
	local btns = {}
	for i = 1, 10 do
		local col = (i - 1) % 2
		local row = (i - 1) // 2
		local b = button(left, "", 22 + col * 258, 70 + row * 46, 246, 40, function()
			selected = i
			refreshAll()
		end, C.panel2)
		b.TextSize = 12
		btns[i] = b
	end

	local right = card(pAcc, 552, 0, 568, 380)
	local selL = label(right, "Ничего не выбрано", 22, 14, 520, 24, 16, C.text, true)
	label(right, "Шаг сдвига (в стадах). Всё видно только тебе.", 22, 40, 520, 18, 12, C.sub)

	local steps = {0.05, 0.1, 0.25}
	local stepBtns = {}
	for i, v in ipairs(steps) do
		local b = button(right, tostring(v), 22 + (i - 1) * 68, 66, 60, 30, function()
			stepV = v
			refreshAll()
		end, C.panel2)
		b.TextSize = 12
		stepBtns[i] = b
	end

	local dirs = {
		{"▲ выше", 0, 1, 0}, {"▼ ниже", 0, -1, 0}, {"◀ левее", -1, 0, 0},
		{"▶ правее", 1, 0, 0}, {"⤺ назад", 0, 0, 1}, {"⤻ вперёд", 0, 0, -1},
	}
	for i, d in ipairs(dirs) do
		local c = (i - 1) % 3
		local r = (i - 1) // 3
		button(right, d[1], 22 + c * 172, 112 + r * 48, 160, 38, function()
			change(function(o) o.p = o.p + Vector3.new(d[2], d[3], d[4]) * stepV end)
		end, C.panel2)
	end
	button(right, "⟲ поворот", 22, 212, 160, 38, function()
		change(function(o) o.r = o.r + Vector3.new(0, -15, 0) end)
	end, C.panel2)
	button(right, "поворот ⟳", 194, 212, 160, 38, function()
		change(function(o) o.r = o.r + Vector3.new(0, 15, 0) end)
	end, C.panel2)
	button(right, "Сброс", 366, 212, 160, 38, function()
		if not selected then toast("Сначала выбери аксессуар") return end
		local a = accs()[selected]
		if not a then return end
		offs[keyOf(a)] = nil
		applyAccObj(a)
		toast("Положение сброшено")
	end, C.card)
	label(right, "Если корона и рога сидят в одной точке — Roblox ставит все шапки на один аттачмент. Подними/опусти одну из них здесь.",
		22, 262, 520, 60, 12, C.sub)
	label(right, "Сдвиг живёт до перезахода в игру.", 22, 330, 520, 18, 11, C.sub)

	onRefresh(function()
		local list = accs()
		for i, b in ipairs(btns) do
			local a = list[i]
			if a then
				local kind = a.AccessoryType and a.AccessoryType.Name or "?"
				b.Visible = true
				b.Text = "  " .. a.Name .. " · " .. kind
				b.TextXAlignment = Enum.TextXAlignment.Left
				local on = (selected == i)
				b.BackgroundColor3 = on and C.text or C.panel2
				b.TextColor3 = on and C.bg or C.text
			else
				b.Visible = false
			end
		end
		for i, b in ipairs(stepBtns) do
			local on = math.abs(stepV - steps[i]) < 1e-6
			b.BackgroundColor3 = on and C.text or C.panel2
			b.TextColor3 = on and C.bg or C.text
		end
		local a = selected and list[selected]
		selL.Text = a and ("Выбрано: " .. a.Name) or "Ничего не выбрано"
		reapplyAll()
	end)
end

local function onChar(ch, force)
	if not force and ch:GetAttribute("KOI_HOOKED") then return end
	ch:SetAttribute("KOI_HOOKED", true)
	local hum = ch:WaitForChild("Humanoid")
	local hrp = ch:WaitForChild("HumanoidRootPart")
	tryOnStop()
	updateAura()
	if S.skinUserId and not ch:GetAttribute("KOI_APPLIED") then
		task.spawn(function()
			local ok, desc = pcall(Players.GetHumanoidDescriptionFromUserId, Players, S.skinUserId)
			if ok then wearSkin(desc, nil) end
		end)
	end
	hum.StateChanged:Connect(function(_, new)
		if new == Enum.HumanoidStateType.Jumping then
			S.stats.jumps += 1
			gainXP(2)
			local n = S.jumpFx.selected
			local before = fxLevel(n)
			S.jumpFx.jumps[n] = (S.jumpFx.jumps[n] or 0) + 1
			if fxLevel(n) ~= before then
				toast("Эффект «" .. n .. "» достиг уровня " .. fxLevel(n))
				updateAura()
			end
			doJump(hrp)
		end
	end)
	hum.Died:Connect(function()
		S.stats.deaths += 1
		tryOnStop()
		if aura then aura:Destroy() aura = nil end
		playDeath(ch)
	end)
end
player.CharacterAdded:Connect(onChar)
HOOK_CHAR = onChar
if player.Character then task.spawn(onChar, player.Character) end

local lastPos
RS.Heartbeat:Connect(function(dt)
	local ch = player.Character
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum or hum.Health <= 0 then lastPos = nil return end
	if lastPos then
		local d = (Vector3.new(hrp.Position.X, 0, hrp.Position.Z) - Vector3.new(lastPos.X, 0, lastPos.Z)).Magnitude
		if d < 20 then
			S.stats.studs += d
			gainXP(d * 0.05)
		end
	end
	lastPos = hrp.Position
	if hum.FloorMaterial == Enum.Material.Air and hum:GetState() ~= Enum.HumanoidStateType.Seated then
		S.stats.air += dt
		gainXP(dt * 0.5)
	end
end)

task.spawn(function()
	while true do
		local dt = task.wait(0.5)
		-- опыт за время в игре: 0.1 XP за каждую секунду
		S.stats.time += dt
		gainXP(dt * (S.settings.xpPerSec or 0))
		checkProgress()
		refreshAll()
	end
end)

local okTheme, errTheme = pcall(applyTheme)
if not okTheme then warn("[koiyoki] applyTheme: " .. tostring(errTheme)) end
pcall(applyFpsCap, S.settings.fpsCap or 0)
local okPage, errPage = pcall(showPage, 1)
if not okPage then warn("[koiyoki] showPage: " .. tostring(errPage)) end
setMenu(true)
toast("koiyoki visuals · тап по острову или " .. S.binds.menu.Name)
