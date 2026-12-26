-- Punktestand, Zeit, Leben, Munition, Meldungen, Abstimmung und Ergebnis.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local State = ReplicatedStorage:WaitForChild("State")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Config = require(Shared:WaitForChild("Config"))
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

	-- Punktestand oben
	local top = Ui.make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(330, 54),
		BackgroundTransparency = 1,
	}, gui)
	local scores, flags = {}, {}
	for i, team in { "Red", "Blue" } do
		local box = Ui.make("Frame", {
			Position = UDim2.fromOffset(if i == 1 then 0 else 220, 0), Size = UDim2.fromOffset(110, 54),
			BackgroundColor3 = (Ui :: any)[team],
		}, top)
		Ui.round(box, 12)
		scores[team] = Ui.label({ TextSize = 38, Size = UDim2.fromScale(1, 1) }, box)
		flags[team] = Ui.label({
			TextSize = 16, Position = UDim2.fromOffset(-30, 56), Size = UDim2.fromOffset(170, 20),
		}, box)
	end
	local clock = Ui.label({ TextSize = 32, Position = UDim2.fromOffset(110, 0), Size = UDim2.fromOffset(110, 54) }, top)

	-- Leben und Munition unten
	local bar = Ui.make("Frame", {
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, -110, 1, -24), Size = UDim2.fromOffset(200, 30),
		BackgroundColor3 = Ui.Dark, BackgroundTransparency = 0.2,
	}, gui)
	Ui.round(bar, 10)
	local fill = Ui.make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(90, 210, 110) }, bar)
	Ui.round(fill, 10)
	local hp = Ui.label({ Size = UDim2.fromScale(1, 1), TextSize = 20 }, bar)
	local ammo = Ui.label({
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 110, 1, -22), Size = UDim2.fromOffset(200, 34), TextSize = 28,
	}, gui)

	-- Fadenkreuz und Trefferzeichen
	local cross = Ui.make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(26, 26),
		BackgroundTransparency = 1,
	}, gui)
	for _, d in { { 0, 10, 8, 2 }, { 18, 10, 8, 2 }, { 12, 0, 2, 8 }, { 12, 18, 2, 8 } } do
		Ui.make("Frame", { Position = UDim2.fromOffset(d[1], d[2]), Size = UDim2.fromOffset(d[3], d[4]), BackgroundColor3 = Ui.White }, cross)
	end
	local marker = Ui.label({
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(50, 50),
		Text = "X", TextSize = 34, Visible = false,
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
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.38), Size = UDim2.fromOffset(900, 80), TextSize = 52,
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
					button.BackgroundColor3 = Color3.fromRGB(70, 180, 110)
					Remotes.Vote:FireServer(id)
				end)
			end
		end
	end

	local lastPhase = nil
	RunService.RenderStepped:Connect(function()
		local phase = State:GetAttribute("Phase") or "Waiting"
		if phase ~= lastPhase then
			lastPhase = phase
			voteGui.Enabled = phase == "Voting"
			if phase == "Voting" then
				buildVote()
			end
		end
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
		cross.Visible = living and not Gun.MenuOpen
		fill.Size = UDim2.fromScale(math.clamp(health / Config.MaxHealth, 0, 1), 1)
		fill.BackgroundColor3 = if health > 35 then Color3.fromRGB(90, 210, 110) else Ui.Red
		hp.Text = math.ceil(health) .. " HP"
		if Gun.Stats then
			ammo.Text = if Gun.Reloading then Texts.Reloading else `{Gun.Ammo} / {Gun.Stats.MagSize}`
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

		-- Der eigene Umriss stoert in der Ich-Perspektive
		local outline = if character then character:FindFirstChild("TeamOutline") else nil
		if outline and outline:IsA("Highlight") then
			outline.Enabled = false
		end
	end)
end

return Hud
