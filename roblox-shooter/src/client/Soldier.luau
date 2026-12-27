-- Zeigt andere Spieler als ein durchgehendes Menschenmodell (importierte Dateien aus modelle/).
-- Fehlt das Modell, bleibt die einfache Figur aus Uniform sichtbar.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rest = require(Shared:WaitForChild("SoldierRest"))
local Pose = require(Shared:WaitForChild("SoldierPose"))
local Uniform = require(Shared:WaitForChild("Uniform"))

local Soldier = {}

type Joint = { Bone: Bone, Name: string?, Rest: CFrame }
type Body = { Model: Model, Parts: { [string]: BasePart }, Joints: { Joint }, Character: Model }

local bodies: { [Player]: Body } = {}
local FAR = 160 -- weiter weg reicht jedes dritte Bild

-- Beim Import koennen Knochen umbenannt oder umhuellt werden, deshalb zaehlt nur das Namensende.
local function limbOf(bone: Bone): string?
	for name in Rest.Joints do
		if string.sub(bone.Name, -#name - 1) == "_" .. name then
			return name
		end
	end
	return nil
end

-- Lage des Modells aus den Knochen ablesen: so ist egal, wie herum und wie gross es importiert wurde.
local function measure(found: { [string]: Bone }): (CFrame, number)
	local low, head = found.LowerTorso.WorldPosition, found.Head.WorldPosition
	local up = (head - low).Unit
	local side = found.RightUpperArm.WorldPosition - found.LeftUpperArm.WorldPosition
	local right = (side - up * side:Dot(up)).Unit
	-- Die Wirbelsaeule steht nicht genau senkrecht, das gleicht dieselbe Rechnung an der Vorlage aus
	local frame = CFrame.fromMatrix(low, right, up, right:Cross(up))
	local a, b = Rest.Joints.LowerTorso, Rest.Joints.Head
	local restUp = (b - a).Unit
	local restSide = Rest.Joints.RightUpperArm - Rest.Joints.LeftUpperArm
	local restRight = (restSide - restUp * restSide:Dot(restUp)).Unit
	local size = (head - low).Magnitude / (b - a).Magnitude
	local rest = CFrame.fromMatrix(a * size, restRight, restUp, restRight:Cross(restUp))
	return frame * rest:Inverse(), size
end

local function bonesOf(model: Instance): ({ [string]: Bone }, { Bone })
	local found, all = {}, {}
	for _, bone in model:GetDescendants() do
		if bone:IsA("Bone") then
			table.insert(all, bone)
			local name = limbOf(bone)
			if name then
				found[name] = bone
			end
		end
	end
	return found, all
end

function Soldier.build(character: Model, team: string): Body?
	local source = Uniform.model(team)
	if not source then
		return nil
	end
	local parts = {}
	for name in Rest.Joints do
		local part = character:FindFirstChild(name)
		if not part or not part:IsA("BasePart") then
			return nil
		end
		parts[name] = part
	end
	local copy = source:Clone()
	local model: Model
	if copy:IsA("Model") then
		model = copy
	else
		model = Instance.new("Model")
		copy.Parent = model
	end
	model.Name = "Soldier"
	local look = character:GetAttribute("Look")
	local pattern = if type(look) == "string" then Uniform.sample(`Soldat_{look}_{if team == "Blue" then "Blau" else "Rot"}`) else nil
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide, item.CanQuery, item.CanTouch = false, false, false
			item.CastShadow = true
			Uniform.wear(item, pattern)
		elseif item:IsA("Humanoid") or item:IsA("AnimationController") then
			item:Destroy()
		end
	end
	local found, all = bonesOf(model)
	for name in Rest.Joints do
		if not found[name] then
			warn(`Soldatenmodell {source.Name}: Knochen {name} fehlt, bitte neu importieren`)
			model:Destroy()
			return nil
		end
	end
	local _, size = measure(found)
	model:ScaleTo(model:GetScale() * Pose.Scale / size)
	local frame = measure(found)
	local joints: { Joint } = {}
	for _, bone in all do -- Eltern kommen vor ihren Kindern
		table.insert(joints, { Bone = bone, Name = limbOf(bone), Rest = frame:ToObjectSpace(bone.WorldCFrame) })
	end
	model.Parent = character
	return { Model = model, Parts = parts, Joints = joints, Character = character }
end

function Soldier.update(body: Body)
	for _, part in body.Parts do
		if not part.Parent then
			return
		end
	end
	local gun = body.Character:FindFirstChild("Gun")
	local humanoid = body.Character:FindFirstChildOfClass("Humanoid")
	local grips = nil
	if gun and (not humanoid or humanoid.Health > 0) then
		grips = { Left = gun:FindFirstChild("HoldNear") :: BasePart?, Right = gun:FindFirstChild("HoldRight") :: BasePart? }
	end
	local pose = Pose.solve(body.Parts, grips)
	body.Model:PivotTo(CFrame.new(body.Parts.LowerTorso.Position))
	local world: { [Instance]: CFrame } = {}
	for _, joint in body.Joints do
		if joint.Name then
			local parent = joint.Bone.Parent :: Instance
			local base = world[parent]
			if not base then
				base = if parent:IsA("Bone") then parent.WorldCFrame else (parent :: BasePart).CFrame
			end
			local goal = pose[joint.Name] * joint.Rest
			world[joint.Bone] = goal
			joint.Bone.CFrame = base:ToObjectSpace(goal)
		end
	end
end

function Soldier.start()
	local player = Players.LocalPlayer
	local tried: { [Player]: Model } = {}
	local count = 0
	Players.PlayerRemoving:Connect(function(other)
		bodies[other], tried[other] = nil, nil
	end)
	RunService.PreRender:Connect(function()
		count += 1
		local eye = workspace.CurrentCamera.CFrame.Position
		for _, other in Players:GetPlayers() do
			local character = other.Character
			local body = bodies[other]
			if body and body.Character ~= character then
				body.Model:Destroy()
				bodies[other], body = nil, nil :: any
			end
			-- Das eigene Modell waere in der Ich-Ansicht nur im Weg
			if not body and other ~= player and character and tried[other] ~= character and character:GetAttribute("Dressed") then
				tried[other] = character
				body = Soldier.build(character, if other.Team then other.Team.Name else "Red") :: any
				bodies[other] = body
			end
			if body and body.Parts.LowerTorso.Parent then
				local far = (body.Parts.LowerTorso.Position - eye).Magnitude > FAR
				if not far or count % 3 == 0 then
					Soldier.update(body)
				end
			end
		end
	end)
end

return Soldier
