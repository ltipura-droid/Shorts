-- Kleine Helfer, damit alle Oberflaechen gleich aussehen.
local Ui = {}

Ui.Red = Color3.fromRGB(235, 75, 75)
Ui.Blue = Color3.fromRGB(70, 130, 250)
Ui.Dark = Color3.fromRGB(28, 30, 44)
Ui.Panel = Color3.fromRGB(44, 47, 68)
Ui.Accent = Color3.fromRGB(255, 200, 60)
Ui.White = Color3.new(1, 1, 1)

function Ui.make(className: string, props: { [string]: any }, parent: Instance?): any
	local object: any = Instance.new(className :: any)
	if object:IsA("GuiObject") then
		object.BorderSizePixel = 0
	end
	for key, value in props do
		object[key] = value
	end
	object.Parent = parent
	return object
end

function Ui.round(object: Instance, radius: number)
	Ui.make("UICorner", { CornerRadius = UDim.new(0, radius) }, object)
end

function Ui.screen(name: string, order: number): any
	local gui = Ui.make("ScreenGui", { Name = name, ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = order },
		game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui"))
	local scale = Ui.make("UIScale", {}, gui)
	local camera = workspace.CurrentCamera
	local function fit()
		scale.Scale = math.clamp(camera.ViewportSize.Y / 720, 0.55, 1.4)
	end
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	fit()
	return gui
end

function Ui.label(props: { [string]: any }, parent: Instance): any
	local label = Ui.make("TextLabel", {
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextColor3 = Ui.White,
		TextSize = 22,
		TextStrokeTransparency = 0.6,
	}, nil)
	for key, value in props do
		label[key] = value
	end
	label.Parent = parent
	return label
end

function Ui.button(props: { [string]: any }, parent: Instance): any
	local button = Ui.make("TextButton", {
		BackgroundColor3 = Ui.Panel,
		Font = Enum.Font.FredokaOne,
		TextColor3 = Ui.White,
		TextSize = 20,
		AutoButtonColor = true,
	}, nil)
	for key, value in props do
		button[key] = value
	end
	Ui.round(button, 10)
	button.Parent = parent
	return button
end

return Ui
