-- Die sichtbaren Flaggen auf der Map. Die Regeln stehen in FlagRules.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local State = ReplicatedStorage:WaitForChild("State")
local Config = require(Shared.Config)
local FlagRules = require(Shared.FlagRules)

local Flags = {
	-- kind: "Taken", "Returned", "Expired", "Dropped", "Captured"
	OnEvent = nil :: ((kind: string, flagTeam: string, player: Player?) -> ())?,
}

local COLORS = { Red = Color3.fromRGB(230, 60, 60), Blue = Color3.fromRGB(60, 120, 245) }
local TEAMS = { "Red", "Blue" }

local rules: FlagRules.Flags? = nil
local models: { [string]: Model } = {}
local homes: { [string]: Vector3 } = {}
local lastPosition: { [Player]: Vector3 } = {}

local function emit(kind: string, team: string, player: Player?)
	if Flags.OnEvent then
		Flags.OnEvent(kind, team, player)
	end
end

local function buildFlag(team: string): Model
	local model = Instance.new("Model")
	model.Name = team
	local function part(name: string, size: Vector3, offset: Vector3, color: Color3): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Color = name, size, CFrame.new(offset), color
		p.Material = Enum.Material.SmoothPlastic
		p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, true
		p.Parent = model
		return p
	end
	local pole = part("Pole", Vector3.new(0.4, 9, 0.4), Vector3.zero, Color3.fromRGB(240, 240, 240))
	local cloth = part("Cloth", Vector3.new(4, 2.6, 0.2), Vector3.new(2.2, 3, 0), COLORS[team])
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = pole, cloth
	weld.Parent = pole
	pole.Anchored = true
	model.PrimaryPart = pole

	local marker = Instance.new("BillboardGui")
	marker.Name = "Marker"
	marker.Size = UDim2.fromOffset(22, 22)
	marker.StudsOffset = Vector3.new(0, 6, 0)
	marker.AlwaysOnTop = true
	marker.Adornee = pole
	local dot = Instance.new("Frame")
	dot.Size = UDim2.fromScale(0.7, 0.7)
	dot.Position = UDim2.fromScale(0.15, 0.15)
	dot.Rotation = 45
	dot.BackgroundColor3 = COLORS[team]
	dot.Parent = marker
	marker.Parent = model
	return model
end

local function detach(team: string, position: Vector3)
	local pole = models[team].PrimaryPart :: BasePart
	local weld = pole:FindFirstChild("Carry")
	if weld then
		weld:Destroy()
	end
	pole.Anchored = true
	models[team]:PivotTo(CFrame.new(position + Vector3.new(0, 4.5, 0)))
end

local function attach(team: string, root: BasePart)
	local pole = models[team].PrimaryPart :: BasePart
	local weld = Instance.new("Weld")
	weld.Name = "Carry"
	weld.Part0, weld.Part1 = root, pole
	weld.C0 = CFrame.new(0, 2.5, 1.2)
	weld.Parent = pole
	pole.Anchored = false
end

local function publish()
	if rules then
		State:SetAttribute("FlagRed", rules.Red.Status)
		State:SetAttribute("FlagBlue", rules.Blue.Status)
	end
end

local function groundBelow(position: Vector3): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Map }
	local result = workspace:Raycast(position + Vector3.new(0, 2, 0), Vector3.new(0, -200, 0), params)
	return if result then result.Position else nil
end

function Flags.setup(map: Instance)
	rules = FlagRules.new()
	for _, team in TEAMS do
		local pad = map:FindFirstChild(team .. "Flag")
		assert(pad and pad:IsA("BasePart"), `Der Map {map.Name} fehlt ein Teil namens {team}Flag`)
		homes[team] = pad.Position + Vector3.new(0, pad.Size.Y / 2, 0)
		models[team] = buildFlag(team)
		models[team].Parent = workspace.Flags
		detach(team, homes[team])
	end
	publish()
end

function Flags.clear()
	rules = nil
	for _, model in models do
		model:Destroy()
	end
	table.clear(models)
	table.clear(lastPosition)
end

function Flags.drop(player: Player)
	local current = rules
	local team = if current then FlagRules.drop(current, player, os.clock()) else nil
	local position = lastPosition[player]
	lastPosition[player] = nil
	if not current or not team then
		return
	end
	local ground = if position then groundBelow(position) else nil
	if ground then
		detach(team, ground)
		emit("Dropped", team, player)
	else -- ueber dem Abgrund verloren: direkt nach Hause
		FlagRules.sendHome(current, team)
		detach(team, homes[team])
		emit("Expired", team)
	end
	publish()
end

local function near(a: Vector3, b: Vector3): boolean
	local d = a - b
	return math.abs(d.Y) < 7 and Vector3.new(d.X, 0, d.Z).Magnitude < Config.FlagTouchDistance
end

-- Wird mehrmals pro Sekunde aufgerufen.
function Flags.step()
	local current = rules
	if not current then
		return
	end
	for _, team in FlagRules.expire(current, os.clock(), Config.FlagReturnTime) do
		detach(team, homes[team])
		emit("Expired", team)
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		local own = if player.Team then player.Team.Name else nil
		if own and root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
			lastPosition[player] = root.Position
			for _, team in TEAMS do
				local pole = models[team].PrimaryPart :: BasePart
				if current[team].Status ~= "Carried" and near(root.Position, pole.Position - Vector3.new(0, 2, 0)) then
					local result = FlagRules.touchFlag(current, team, player, own)
					if result == "Taken" then
						attach(team, root)
						emit("Taken", team, player)
					elseif result == "Returned" then
						detach(team, homes[team])
						emit("Returned", team, player)
					end
				end
			end
			if near(root.Position, homes[own] + Vector3.new(0, 3, 0)) then
				local captured = FlagRules.touchBase(current, player, own)
				if captured then
					detach(captured, homes[captured])
					emit("Captured", captured, player)
				end
			end
		end
	end
	publish()
end

return Flags
