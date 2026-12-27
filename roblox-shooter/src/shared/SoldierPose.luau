-- Bewegt das Soldatenmodell: rechnet aus den unsichtbaren R15-Koerperteilen die Lage jedes Knochens aus.
-- Die Figur behaelt dabei menschliche Proportionen, die Fuesse bleiben am Boden, die Haende greifen die Waffe.
local Rest = require(script.Parent.SoldierRest)

local SoldierPose = {}
SoldierPose.Scale = 2.8 -- Studs pro Meter, passt zur Hoehe der R15-Figur

local v = Vector3.new
local DOWN = v(0, -1, 0)
local J: { [string]: Vector3 } = {}
for name, joint in Rest.Joints do
	J[name] = joint * SoldierPose.Scale
end

-- Kleinste Drehung, die eine Richtung in eine andere ueberfuehrt
local function swing(from: Vector3, to: Vector3): CFrame
	local a, b = from.Unit, to.Unit
	local axis, cos = a:Cross(b), a:Dot(b)
	if axis.Magnitude < 1e-4 then
		return if cos > 0 then CFrame.identity else CFrame.Angles(math.pi, 0, 0)
	end
	return CFrame.fromAxisAngle(axis.Unit, math.atan2(axis.Magnitude, cos))
end

local function basis(forward: Vector3, palm: Vector3): CFrame
	local f = forward.Unit
	local p = (palm - f * palm:Dot(f)).Unit
	return CFrame.fromMatrix(Vector3.zero, f, p, f:Cross(p))
end

-- Wie die Haende an der Waffe liegen, im Raum der Waffe (vorne ist -Z)
local GRASP = {
	Right = basis(v(-0.1, -0.35, -1), v(-1, 0, 0.1)),
	Left = basis(v(0.75, 0.1, -0.75), v(0, 1, 0)),
}

-- parts: R15-Koerperteile nach Namen. grips: Griffpunkte Left/Right oder nil.
-- Ergebnis: je Knochen die Bewegung aus der Ruhelage (Fuesse im Ursprung) in die Welt.
function SoldierPose.solve(parts: { [string]: BasePart }, grips: { Left: BasePart?, Right: BasePart? }?): { [string]: CFrame }
	local out: { [string]: CFrame } = {}
	local function set(name: string, at: Vector3, turn: CFrame)
		out[name] = CFrame.new(at) * turn * CFrame.new(-J[name])
	end
	local function turnOf(name: string): CFrame
		return parts[name].CFrame.Rotation
	end

	-- Huefte und Beine
	local function top(name: string): Vector3
		return parts[name].CFrame * v(0, parts[name].Size.Y / 2, 0)
	end
	local pelvis = turnOf("LowerTorso")
	local hips = top("LeftUpperLeg"):Lerp(top("RightUpperLeg"), 0.5)
	local legs = {}
	local lowest, floor = math.huge, math.huge
	for _, side in { "Left", "Right" } do
		local upper, lower, foot = side .. "UpperLeg", side .. "LowerLeg", side .. "Foot"
		local a = turnOf(upper) * swing(J[lower] - J[upper], DOWN)
		local b = turnOf(lower) * swing(J[foot] - J[lower], DOWN)
		local hip = hips + pelvis * (J[upper] - J.LowerTorso)
		local knee = hip + a * (J[lower] - J[upper])
		local ankle = knee + b * (J[foot] - J[lower])
		legs[side] = { hip, knee, ankle, a, b }
		lowest = math.min(lowest, ankle.Y - J[foot].Y)
		floor = math.min(floor, parts[foot].Position.Y - parts[foot].Size.Y / 2)
	end
	-- Die Beine sind anders lang als bei R15: Koerper so heben, dass die Sohle den Boden trifft
	local lift = if pelvis.UpVector.Y > 0.7 then v(0, math.clamp(floor - lowest, -1.5, 1.5), 0) else Vector3.zero
	hips += lift
	set("LowerTorso", hips, pelvis)
	for side, leg in legs do
		set(side .. "UpperLeg", leg[1] + lift, leg[4])
		set(side .. "LowerLeg", leg[2] + lift, leg[5])
		set(side .. "Foot", leg[3] + lift, turnOf(side .. "Foot"))
	end

	-- Oberkoerper: mit Waffe leicht eingedreht, die linke Schulter kommt nach vorn
	local armed = grips ~= nil and grips.Left ~= nil and grips.Right ~= nil
	local chest = turnOf("UpperTorso") * (if armed then CFrame.Angles(0, -0.42, 0) else CFrame.identity)
	set("UpperTorso", out.LowerTorso * J.UpperTorso, chest)
	set("Head", out.UpperTorso * J.Head, turnOf("Head"))

	for _, side in { "Left", "Right" } do
		local upper, lower, hand = side .. "UpperArm", side .. "LowerArm", side .. "Hand"
		local shoulder = out.UpperTorso * J[upper]
		local first, second = J[lower] - J[upper], J[hand] - J[lower]
		local a, b, palm: CFrame
		local grip: BasePart? = if armed and grips then (grips :: any)[side] else nil
		if grip then
			-- Zwei Knochen, ein Ziel: Ellbogen ueber den Kosinussatz
			local data = (Rest.Hands :: any)[side]
			palm = grip.CFrame.Rotation * GRASP[side] * basis(data.Forward, data.Palm):Inverse()
			local wrist = grip.Position - palm * (data.Grip * SoldierPose.Scale - J[hand])
			local line = wrist - shoulder
			local la, lb = first.Magnitude, second.Magnitude
			local reach = math.clamp(line.Magnitude, math.abs(la - lb) + 0.05, (la + lb) * 0.998)
			local dir = line.Unit
			local pole = chest * v(if side == "Left" then -0.35 else 0.75, -1, 0.1)
			local bend = (pole - dir * pole:Dot(dir)).Unit
			local along = (la * la + reach * reach - lb * lb) / (2 * reach)
			local elbow = dir * along + bend * math.sqrt(math.max(0, la * la - along * along))
			a = swing(chest * first, elbow) * chest
			b = swing(a * second, dir * reach - elbow) * a
		else
			a = turnOf(upper) * swing(first, DOWN)
			b = turnOf(lower) * swing(second, DOWN)
			palm = turnOf(hand) * swing(second, DOWN)
		end
		local elbow = shoulder + a * first
		set(upper, shoulder, a)
		set(lower, elbow, b)
		set(hand, elbow + b * second, palm)
	end
	return out
end

return SoldierPose
