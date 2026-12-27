-- Ablauf: Abstimmung -> Runde -> Ergebnis -> von vorn
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Teams = game:GetService("Teams")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local State = ReplicatedStorage:WaitForChild("State")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Config = require(Shared.Config)
local MatchRules = require(Shared.MatchRules)
local Uniform = require(Shared.Uniform)

-- Studio legt importierte Modelle in den Workspace. Von dort holt sie sich das Spiel selbst.
for _, name in { "SoldatRot", "SoldatBlau", "Waffen", "Uniformen" } do
	local model = workspace:FindFirstChild(name)
	if model then
		model.Parent = ReplicatedStorage
	end
end
local Combat = require(script.Parent.Combat)
local Flags = require(script.Parent.Flags)
local Profiles = require(script.Parent.Profiles)

local score = { Red = 0, Blue = 0 }
local votes: { [Player]: string } = {}
local options: { string } = {}
local round = 0 -- steigt bei jedem Phasenwechsel, damit alte Wartezeiten verfallen
local playing = false

local function setPhase(phase: string, seconds: number)
	State:SetAttribute("EndsAt", workspace:GetServerTimeNow() + seconds)
	State:SetAttribute("Phase", phase)
end

local function publishScore()
	State:SetAttribute("ScoreRed", score.Red)
	State:SetAttribute("ScoreBlue", score.Blue)
end

local function publishVotes()
	local counts = MatchRules.countVotes(options, votes)
	for i, id in options do -- Nummer statt Name: Attribute erlauben keine Leerzeichen oder Umlaute
		State:SetAttribute("Votes_" .. i, counts[id])
	end
end

local function addStat(player: Player, name: string)
	local stats = player:FindFirstChild("leaderstats")
	local value = if stats then stats:FindFirstChild(name) else nil
	if value and value:IsA("IntValue") then
		value.Value += 1
	end
end

local function teamOf(name: string): Team
	return (Teams :: any)[name]
end

-- Wer noch im Hauptmenue steht, spielt nicht mit
local function active(): { Player }
	local list = {}
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Ready") then
			table.insert(list, player)
		end
	end
	return list
end

-- Muenzen und Rangliste zaehlen nur, wenn es Gegner gibt. In Studio immer, damit du allein testen kannst.
local function earn(player: Player, stat: string)
	if RunService:IsStudio() or (#teamOf("Red"):GetPlayers() > 0 and #teamOf("Blue"):GetPlayers() > 0) then
		Profiles.earn(player, stat)
	end
end

local spawnPlayer: (Player, number) -> ()

local function onDeath(player: Player, character: Model, id: number)
	if player.Character ~= character then
		return
	end
	Flags.drop(player)
	Combat.removed(player)
	if playing and round == id then
		player:SetAttribute("RespawnAt", workspace:GetServerTimeNow() + Config.RespawnTime)
		task.delay(Config.RespawnTime, spawnPlayer, player, id)
	end
end

function spawnPlayer(player: Player, id: number)
	if not playing or round ~= id or player.Parent ~= Players then
		return
	end
	local look = player:GetAttribute("Look")
	local ok, err = pcall(function()
		local team = if player.Team then player.Team.Name else "Red"
		player:LoadCharacterWithHumanoidDescriptionAsync(Uniform.description(team, look))
	end)
	local character = player.Character
	if not ok or not character then
		warn(`{player.Name} konnte nicht einsteigen: {err}`)
		if player.Parent == Players then
			task.delay(2, spawnPlayer, player, id)
		end
		return
	end
	if not playing or round ~= id then -- Runde ging waehrend des Ladens zu Ende
		character:Destroy()
		return
	end
	player:SetAttribute("RespawnAt", nil)
	local humanoid = character:WaitForChild("Humanoid", 5)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	humanoid.MaxHealth = Config.MaxHealth
	humanoid.Health = Config.MaxHealth
	humanoid.WalkSpeed = Config.WalkSpeed
	humanoid.NameOcclusion = Enum.NameOcclusion.OccludeAll -- keine Namen durch Waende
	humanoid.BreakJointsOnDeath = false
	Uniform.dress(character, if player.Team then player.Team.Name else "Red", look)

	local outline = Instance.new("Highlight")
	outline.Name = "TeamOutline"
	outline.FillTransparency = 1
	outline.OutlineColor = player.TeamColor.Color
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.Parent = character

	humanoid.Died:Once(function()
		Uniform.ragdoll(character)
		onDeath(player, character, id)
	end)
	Combat.spawned(player, character)
end

local function onPlayer(player: Player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, name in { "Flaggen", "Abschüsse" } do
		local value = Instance.new("IntValue")
		value.Name = name
		value.Parent = stats
	end
	stats.Parent = player

	player.CharacterRemoving:Connect(function()
		Flags.drop(player)
	end)
	Profiles.load(player)
end

-- "Spielen" im Hauptmenue: erst jetzt gibt es ein Team und den Einstieg
local function onPlay(player: Player)
	if player:GetAttribute("Ready") then
		return
	end
	player:SetAttribute("Ready", true)
	player.Team = teamOf(MatchRules.pickTeam(#teamOf("Red"):GetPlayers(), #teamOf("Blue"):GetPlayers()))
	if playing then
		spawnPlayer(player, round)
	end
end

local function balanceTeams()
	local red, blue = teamOf("Red"), teamOf("Blue")
	local extra = MatchRules.surplus(#red:GetPlayers(), #blue:GetPlayers())
	local from, to = red:GetPlayers(), blue
	if extra < 0 then
		from, to = blue:GetPlayers(), red
	end
	for i = 1, math.abs(extra) do
		from[i].Team = to
	end
end

local function vote(): string
	table.clear(votes)
	options = {}
	for _, map in ServerStorage.Maps:GetChildren() do
		table.insert(options, map.Name)
	end
	table.sort(options)
	assert(#options > 0, "In ServerStorage/Maps liegt keine Map")
	State:SetAttribute("Options", table.concat(options, ","))
	publishVotes()
	setPhase("Voting", Config.VoteTime)
	task.wait(Config.VoteTime)
	return MatchRules.voteWinner(options, votes, function(n)
		return math.random(n)
	end)
end

local function playRound(mapName: string): string
	local map = ServerStorage.Maps[mapName]:Clone()
	map.Parent = workspace.Map
	Flags.setup(map)
	score.Red, score.Blue = 0, 0
	publishScore()
	balanceTeams()
	round += 1
	playing = true
	Combat.Active = true
	setPhase("Playing", Config.RoundLength)
	for _, player in Players:GetPlayers() do
		local stats = player:FindFirstChild("leaderstats")
		for _, value in if stats then stats:GetChildren() else {} do
			if value:IsA("IntValue") then
				value.Value = 0
			end
		end
		if player:GetAttribute("Ready") then
			task.spawn(spawnPlayer, player, round)
		end
	end

	local ends = os.clock() + Config.RoundLength
	local winner: string? = nil
	repeat
		task.wait(0.1)
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
			local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
			if humanoid and root and root:IsA("BasePart") and root.Position.Y < Config.KillHeight then
				humanoid.Health = 0
			end
		end
		Flags.step()
		winner = MatchRules.winner(score.Red, score.Blue, Config.FlagsToWin, os.clock() >= ends)
		if #active() == 0 then
			winner = winner or "Draw"
		end
	until winner
	return winner :: string
end

local function finishRound(winner: string)
	playing = false
	Combat.Active = false
	round += 1
	State:SetAttribute("Winner", winner)
	setPhase("Result", Config.ResultTime)
	for _, player in active() do
		if player.Team and player.Team.Name == winner then
			earn(player, "Wins")
		end
	end
	task.wait(Config.ResultTime)
	Flags.clear()
	for _, player in Players:GetPlayers() do
		player:SetAttribute("RespawnAt", nil)
		Combat.removed(player)
		if player.Character then
			player.Character:Destroy()
			player.Character = nil
		end
	end
	workspace.Map:ClearAllChildren()
end

Combat.OnKill = function(attacker, victim)
	addStat(attacker, "Abschüsse")
	earn(attacker, "Kills")
	Remotes.Feed:FireAllClients("Killed", attacker.DisplayName, victim.DisplayName)
end

Flags.OnEvent = function(kind, flagTeam, player)
	if kind == "Captured" and player and player.Team then
		local own = player.Team.Name
		score[own] += 1
		addStat(player, "Flaggen")
		earn(player, "Flags")
		publishScore()
		Remotes.Feed:FireAllClients(kind, player.DisplayName, own)
	else
		Remotes.Feed:FireAllClients(kind, if player then player.DisplayName else "", flagTeam)
	end
end

Remotes.Vote.OnServerEvent:Connect(function(player: Player, id: any)
	if State:GetAttribute("Phase") == "Voting" and type(id) == "string" and table.find(options, id) then
		votes[player] = id
		publishVotes()
	end
end)

Players.PlayerRemoving:Connect(function(player)
	Flags.drop(player)
	Combat.left(player)
	votes[player] = nil
	Profiles.left(player)
end)
Remotes.Play.OnServerEvent:Connect(onPlay)

Combat.start()
Profiles.start()
publishScore()
Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end

while true do
	if #active() < Config.MinPlayers then
		setPhase("Waiting", 0)
		repeat
			task.wait(1)
		until #active() >= Config.MinPlayers
	end
	finishRound(playRound(vote()))
end
