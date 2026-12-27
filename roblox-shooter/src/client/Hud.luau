-- Punktestand, Zeit, Leben, Munition, Meldungen, Abstimmung und Ergebnis.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local State = ReplicatedStorage:WaitForChild("State")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Config = require(Shared:WaitForChild("Config"))
local Weapons = require(Shared:WaitForChild("Weapons"))
local Texts = require(Shared:WaitForChild("Texts"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local Gun = require(script.Parent:WaitForChild("Gun"))

local Hud = {}
local player = Players.LocalPlayer

local function sound(id: string, volume: number): Sound
	return Ui.make("Sound", { SoundId = id, Volume = volume }, SoundService)
end

local function timeLeft(): number
	return math.max(0, (State:GetAttribute("EndsAt") or 0) - workspace:GetServerTimeNow())
end

function Hud.start()
	task.spawn(function()
		pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
		end)
	end)
	local hitSound = sound(Config.Sounds.Hit, 0.5)
	local eventSound = sound(Config.Sounds.Event, 0.5)
	local clickSound = sound(Config.Sounds.Click, 0.5)

	local gui = Ui.screen("Hud", 1)
	-- Ohne Skalierung, damit die Raender genau bis zum Bildrand gehen
	local damageGui = Ui.make("ScreenGui", { Name = "Damage", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 0 }, player:WaitForChild("PlayerGui"))
	local touch = UserInputService.TouchEnabled

	-- Punktestand oben
	local top = Ui.make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(330, 54),
		BackgroundTransparency = 1,
	}, gui)
	local scores, flags = {}, {}
	for i, team in { "Red", "Blue" } do
		local box = Ui.make("Frame", {
			Position = UDim2.fromOffset(if i == 1 then 0 else 220, 0), Size = UDim2.fromOffset(110, 54),
			BackgroundColor3 = Ui.Dark, BackgroundTransparency = 0.35,
		}, top)
		Ui.make("Frame", {
			Position = UDim2.new(0, 0, 1, -4), Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = (Ui :: any)[team],
		}, box)
		scores[team] = Ui.label({ TextSize = 32, Size = UDim2.fromScale(1, 1) }, box)
		flags[team] = Ui.label({
			TextSize = 13, Position = UDim2.fromOffset(-30, 58), Size = UDim2.fromOffset(170, 20),
		}, box)
	end
	Ui.make("Frame", {
		Position = UDim2.fromOffset(112, 0), Size = UDim2.fromOffset(106, 54), BackgroundColor3 = Ui.Dark, BackgroundTransparency = 0.35,
	}, top)
	local clock = Ui.label({ TextSize = 26, Position = UDim2.fromOffset(110, 0), Size = UDim2.fromOffset(110, 54) }, top)

	-- Leben und Munition unten
	local bar = Ui.make("Frame", {
		AnchorPoint = Vector2.new(touch and 0.5 or 0, 1), Position = if touch then UDim2.new(0.5, -120, 1, -24) else UDim2.new(0, 28, 1, -30),
		Size = UDim2.fromOffset(220, 8), BackgroundColor3 = Ui.Dark, BackgroundTransparency = 0.35,
	}, gui)
	local fill = Ui.make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.White }, bar)
	local hp = Ui.label({
		Position = UDim2.fromOffset(0, -34), Size = UDim2.fromOffset(220, 30), TextSize = 26, TextXAlignment = Enum.TextXAlignment.Left,
	}, bar)
	local ammo = Ui.make("Frame", {
		AnchorPoint = Vector2.new(touch and 0.5 or 1, 1), Position = if touch then UDim2.new(0.5, 130, 1, -20) else UDim2.new(1, -28, 1, -22),
		Size = UDim2.fromOffset(240, 64), BackgroundTransparency = 1,
	}, gui)
	local ammoCount = Ui.label({ Size = UDim2.new(1, 0, 0, 42), TextSize = 38, TextXAlignment = Enum.TextXAlignment.Right }, ammo)
	local weaponName = Ui.label({
		Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 0, 20), TextSize = 14, TextTransparency = 0.25,
		TextXAlignment = Enum.TextXAlignment.Right,
	}, ammo)

	-- Roter Rand bei Schaden: vier Flaechen, die nach innen auslaufen
	local edges: { any } = {}
	for _, e in {
		{ UDim2.fromScale(0, 0), UDim2.fromScale(0.22, 1), 0 }, { UDim2.fromScale(0.78, 0), UDim2.fromScale(0.22, 1), 180 },
		{ UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.25), 90 }, { UDim2.fromScale(0, 0.75), UDim2.fromScale(1, 0.25), 270 },
	} do
		local edge = Ui.make("Frame", { Position = e[1], Size = e[2], BackgroundColor3 = Color3.fromRGB(130, 12, 8), BackgroundTransparency = 1, ZIndex = 0 }, damageGui)
		Ui.make("UIGradient", {
			Rotation = e[3],
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
		}, edge)
		table.insert(edges, edge)
	end

	-- Dreht sich um die Bildmitte, der Balken sitzt am Rand
	local hurt = Ui.make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(300, 300),
		BackgroundTransparency = 1, Visible = false,
	}, gui)
	local hurtBar = Ui.make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(90, 7), BackgroundColor3 = Ui.Red,
	}, hurt)
	Ui.round(hurtBar, 4)
	local hurtFrom, hurtAt = Vector3.zero, -10
	Remotes.Hurt.OnClientEvent:Connect(function(from: Vector3)
		hurtFrom, hurtAt = from, os.clock()
	end)

	-- Zielfernrohr: runde Oeffnung, ein sehr dicker Rand deckt den Rest des Bildes ab
	local scope = Ui.make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(600, 600),
		BackgroundTransparency = 1, Visible = false,
	}, gui)
	Ui.make("UICorner", { CornerRadius = UDim.new(1, 0) }, scope)
	Ui.make("UIStroke", { Thickness = 1200, Color = Color3.new(0, 0, 0) }, scope)
	for _, line in {
		{ 0, 299, 270, 2 }, { 330, 299, 270, 2 }, { 299, 0, 2, 270 }, { 299, 330, 2, 270 }, { 285, 300, 30, 1 }, { 300, 285, 1, 30 },
	} do
		Ui.make("Frame", { Position = UDim2.fromOffset(line[1], line[2]), Size = UDim2.fromOffset(line[3], line[4]), BackgroundColor3 = Color3.new(0, 0, 0) }, scope)
	end

	-- Fadenkreuz und Trefferzeichen
	local cross = Ui.make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(26, 26),
		BackgroundTransparency = 1,
	}, gui)
	local ticks: { { any } } = {}
	for _, d in { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } } do
		local tick = Ui.make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Size = if d[1] == 0 then UDim2.fromOffset(2, 9) else UDim2.fromOffset(9, 2),
			BackgroundColor3 = Ui.White, BackgroundTransparency = 0.15,
		}, cross)
		table.insert(ticks, { tick, d[1], d[2] })
	end
	local marker = Ui.label({
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(50, 50),
		Text = "×", TextSize = 40, Visible = false,
	}, gui)
	local markerUntil = 0
	Remotes.HitMarker.OnClientEvent:Connect(function(killed: boolean)
		marker.TextColor3 = if killed then Ui.Red else Ui.White
		markerUntil = os.clock() + (if killed then 0.35 else 0.12)
		hitSound:Play()
	end)

	-- Meldungen
	local feed = Ui.make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 96), Size = UDim2.fromOffset(600, 130),
		BackgroundTransparency = 1,
	}, gui)
	Ui.make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }, feed)
	local count = 0
	Remotes.Feed.OnClientEvent:Connect(function(kind: string, name: string, other: string)
		count += 1
		local second = (Texts.Team :: any)[other] or other
		local pattern = (Texts :: any)[kind]
		local text = if kind == "Expired" then string.format(pattern, second) else string.format(pattern, name, second)
		local line = Ui.label({
			Text = text, LayoutOrder = -count, Size = UDim2.fromOffset(600, 26),
			TextSize = if kind == "Killed" then 18 else 23,
			TextColor3 = if kind == "Captured" then Ui.Accent else Ui.White,
		}, feed)
		task.delay(5, line.Destroy, line)
		if kind ~= "Killed" then
			eventSound:Play()
		end
	end)

	local big = Ui.label({
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.38), Size = UDim2.fromOffset(900, 80), TextSize = 40,
	}, gui)

	-- Abstimmung
	local voteGui = Ui.screen("Vote", 10)
	local shade = Ui.make("Frame", { Size = UDim2.fromScale(3, 3), Position = UDim2.fromScale(-1, -1), BackgroundColor3 = Ui.Dark, BackgroundTransparency = 0.15 }, voteGui)
	Ui.label({ Text = Texts.VoteTitle, TextSize = 42, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.25), Size = UDim2.fromOffset(800, 60) }, voteGui)
	local voteTime = Ui.label({ TextSize = 30, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.34), Size = UDim2.fromOffset(200, 40) }, voteGui)
	local list = Ui.make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromOffset(1000, 130), BackgroundTransparency = 1 }, voteGui)
	Ui.make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 18), SortOrder = Enum.SortOrder.LayoutOrder,
	}, list)
	shade.ZIndex = 0
	local voteButtons: { [string]: any } = {}
	local function buildVote()
		for _, button in voteButtons do
			button:Destroy()
		end
		table.clear(voteButtons)
		for i, id in string.split(State:GetAttribute("Options") or "", ",") do
			if id ~= "" then
				local button = Ui.button({ Size = UDim2.fromOffset(230, 120), TextSize = 28, Modal = true }, list)
				voteButtons[id] = button
				button.LayoutOrder = i
				button.Activated:Connect(function()
					clickSound:Play()
					for _, other in voteButtons do
						other.BackgroundColor3 = Ui.Panel
					end
					button.BackgroundColor3 = Color3.fromRGB(82, 104, 66)
					Remotes.Vote:FireServer(id)
				end)
			end
		end
	end

	local lastPhase = nil
	local lastHealth, pain = 0, 0
	RunService.RenderStepped:Connect(function(dt)
		local phase = State:GetAttribute("Phase") or "Waiting"
		if phase ~= lastPhase then
			lastPhase = phase
			if phase == "Voting" then
				buildVote()
			end
		end
		gui.Enabled, damageGui.Enabled = not Gun.MenuOpen, not Gun.MenuOpen
		voteGui.Enabled = phase == "Voting" and not Gun.MenuOpen
		local seconds = math.ceil(timeLeft())
		if phase == "Voting" then
			voteTime.Text = tostring(seconds)
			for id, button in voteButtons do
				button.Text = id .. "\n" .. string.format(Texts.Votes, State:GetAttribute("Votes_" .. button.LayoutOrder) or 0)
			end
		end

		local inRound = phase == "Playing" or phase == "Result"
		top.Visible = inRound
		clock.Text = if phase == "Playing" then string.format("%d:%02d", seconds // 60, seconds % 60) else ""
		for _, team in { "Red", "Blue" } do
			scores[team].Text = tostring(State:GetAttribute("Score" .. team) or 0)
			local status = State:GetAttribute("Flag" .. team) or "Home"
			flags[team].Text = (Texts.Flag :: any)[status]
			flags[team].TextColor3 = if status == "Home" then Ui.White else Ui.Accent
		end

		local character = player.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		local health = if humanoid then humanoid.Health else 0
		local living = inRound and health > 0
		bar.Visible, ammo.Visible = living, living and Gun.Stats ~= nil
		scope.Visible = living and Gun.Scoped
		cross.Visible = living and not Gun.MenuOpen and not Gun.Aiming
		local gap = 9 + Gun.Bloom * 16 + (if Gun.Stats then Gun.Stats.Spread * 2 else 0)
		for _, t in ticks do
			t[1].Position = UDim2.new(0.5, t[2] * gap, 0.5, t[3] * gap)
		end
		if health < lastHealth then
			pain = math.min(1, pain + (lastHealth - health) / 40)
		end
		lastHealth = health
		pain = math.max(0, pain - dt * 0.9)
		-- Unter 35 HP bleibt ein schwacher Rand stehen
		local red = math.max(pain, if living and health <= 35 then 0.35 else 0)
		for _, edge in edges do
			edge.BackgroundTransparency = 1 - red * 0.75
		end
		fill.Size = UDim2.fromScale(math.clamp(health / Config.MaxHealth, 0, 1), 1)
		fill.BackgroundColor3 = if health > 35 then Ui.White else Ui.Red
		hp.Text = tostring(math.ceil(health))
		if Gun.Stats then
			ammoCount.Text = `{Gun.Ammo} / {Gun.Stats.MagSize}`
			ammoCount.TextColor3 = if Gun.Ammo <= Gun.Stats.MagSize * 0.25 then Ui.Red else Ui.White
			weaponName.Text = if Gun.Reloading then Texts.Reloading else (Weapons.List :: any)[Gun.Weapon].Name
		end
		marker.Visible = os.clock() < markerUntil

		big.TextColor3 = Ui.White
		local respawnAt = player:GetAttribute("RespawnAt")
		if phase == "Result" then
			local winner = State:GetAttribute("Winner")
			big.Text = if winner == "Draw" then Texts.Draw else string.format(Texts.Win, (Texts.Team :: any)[winner] or "")
			big.TextColor3 = (Ui :: any)[winner] or Ui.White
		elseif phase == "Waiting" then
			big.Text = Texts.Waiting
		elseif phase == "Playing" and respawnAt and not living then
			big.Text = string.format(Texts.Respawn, math.max(0, math.ceil(respawnAt - workspace:GetServerTimeNow())))
		else
			big.Text = ""
		end

		local outline = if character then character:FindFirstChild("TeamOutline") else nil
		if outline and outline:IsA("Highlight") then
			outline.Enabled = false
		end
		-- Umriss nur fuer Mitspieler, Gegner erkennt man an der Armbinde
		for _, other in Players:GetPlayers() do
			local mark = if other.Character then other.Character:FindFirstChild("TeamOutline") else nil
			if mark and mark:IsA("Highlight") then
				mark.Enabled = other ~= player and other.Team == player.Team
			end
		end

		-- Bogen in Richtung des Schuetzen
		local age = os.clock() - hurtAt
		hurt.Visible = living and age < 1.2
		if hurt.Visible then
			local to = workspace.CurrentCamera.CFrame:PointToObjectSpace(hurtFrom)
			hurt.Rotation = math.deg(math.atan2(to.X, -to.Z))
			hurtBar.BackgroundTransparency = 0.2 + age / 1.2 * 0.8
		end
	end)
end

return Hud
