-- Ruhelage des Soldatenmodells in Metern, vorne ist -Z, rechts ist +X, Boden bei 0. Erzeugt von tools/build_soldat.py.
local v = Vector3.new
return {
	Height = 1.8049,
	Joints = {
		LowerTorso = v(-0.0000, 0.9668, 0.0039),
		UpperTorso = v(0.0000, 1.0600, 0.0256),
		Head = v(-0.0000, 1.5591, -0.0184),
		LeftUpperArm = v(-0.2005, 1.4312, -0.0216),
		LeftLowerArm = v(-0.3721, 1.2380, -0.0194),
		LeftHand = v(-0.5083, 1.1077, -0.2132),
		RightUpperArm = v(0.2005, 1.4312, -0.0216),
		RightLowerArm = v(0.3721, 1.2380, -0.0194),
		RightHand = v(0.5083, 1.1077, -0.2132),
		LeftUpperLeg = v(-0.1108, 0.9668, 0.0039),
		LeftLowerLeg = v(-0.1506, 0.5400, -0.0310),
		LeftFoot = v(-0.2014, 0.0903, -0.0187),
		RightUpperLeg = v(0.1108, 0.9668, 0.0039),
		RightLowerLeg = v(0.1506, 0.5400, -0.0310),
		RightFoot = v(0.2014, 0.0903, -0.0187),
	},
	Hands = {
		Left = { Forward = v(-0.3986, -0.4657, -0.7901), Palm = v(0.7597, -0.6503, 0.0001), Grip = v(-0.5253, 1.0340, -0.2995) },
		Right = { Forward = v(0.3986, -0.4657, -0.7901), Palm = v(-0.7597, -0.6503, 0.0001), Grip = v(0.5253, 1.0340, -0.2995) },
	},
}
