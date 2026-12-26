-- Waffenmenue: Waffe und Aufsaetze waehlen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Weapons = require(Shared:WaitForChild("Weapons"))
local Texts = require(Shared:WaitForChild("Texts"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local Gun = require(script.Parent:WaitForChild("Gun"))

local Menu = {}

function Menu.start()
	local choice: any = table.clone(Weapons.Default)
	local gui = Ui.screen("Loadout", 20)
	local open = Ui.button({
		Text = if UserInputService.TouchEnabled then Texts.Loadout else Texts.LoadoutKey,
		Position = UDim2.new(0, 14, 0, 64), Size = UDim2.fromOffset(130, 40),
	}, gui)

	local panel = Ui.make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(800, 470),
		BackgroundColor3 = Ui.Dark, BackgroundTransparency = 0.05, Visible = false,
	}, gui)
	Ui.round(panel, 16)
	Ui.label({ Text = Texts.Loadout, TextSize = 32, Position = UDim2.fromOffset(0, 12), Size = UDim2.new(1, 0, 0, 36) }, panel)

	local buttons: { { button: any, slot: string, id: string } } = {}
	local stats = Ui.label({ Position = UDim2.fromOffset(0, 345), Size = UDim2.new(1, 0, 0, 28), TextColor3 = Ui.Accent }, panel)
	Ui.label({ Text = Texts.LoadoutHint, TextSize = 16, Position = UDim2.fromOffset(0, 375), Size = UDim2.new(1, 0, 0, 22) }, panel)

	local function refresh()
		for _, entry in buttons do
			local selected = choice[entry.slot] == entry.id
			entry.button.BackgroundColor3 = if selected then Ui.Accent else Ui.Panel
			entry.button.TextColor3 = if selected then Ui.Dark else Ui.White
		end
		local s = Weapons.resolve(choice)
		stats.Text = string.format(Texts.Stats, s.Damage, s.MagSize, s.ReloadTime, math.floor(s.Range))
	end

	local function row(slot: string, ids: { string }, y: number, left: number, names: any)
		local width = (780 - left) / #ids
		for i, id in ids do
			local b = Ui.button({
				Text = names[id].Name, TextSize = 18, TextWrapped = true,
				Position = UDim2.fromOffset(left + (i - 1) * width, y), Size = UDim2.fromOffset(width - 10, 52),
			}, panel)
			table.insert(buttons, { button = b, slot = slot, id = id })
			b.Activated:Connect(function()
				choice[slot] = id
				refresh()
				Remotes.SetLoadout:FireServer(choice)
			end)
		end
	end
	row("Weapon", Weapons.Order, 64, 24, Weapons.List)
	for i, slot in Weapons.Slots do
		local y = 72 + i * 64
		Ui.label({
			Text = (Texts.Slot :: any)[slot], Position = UDim2.fromOffset(24, y), Size = UDim2.fromOffset(110, 52),
			TextXAlignment = Enum.TextXAlignment.Left,
		}, panel)
		row(slot, Weapons.AttachmentOrder[slot], y, 140, Weapons.Attachments[slot])
	end

	-- Modal gibt in der Ich-Perspektive den Mauszeiger frei
	local close = Ui.button({
		Text = Texts.Close, Modal = true, AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 408), Size = UDim2.fromOffset(180, 46), BackgroundColor3 = Color3.fromRGB(70, 180, 110),
	}, panel)

	local function toggle(show: boolean)
		panel.Visible = show
		Gun.MenuOpen = show
	end
	open.Activated:Connect(function()
		toggle(not panel.Visible)
	end)
	close.Activated:Connect(function()
		toggle(false)
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.B then
			toggle(not panel.Visible)
		end
	end)
	refresh()
end

return Menu
