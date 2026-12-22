-- UIKit: tiny builders for a mobile-first UI. Every size and position is Scale; shapes are held by
-- UIAspectRatioConstraint and text by UITextSizeConstraint.
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local RS = game:GetService("ReplicatedStorage")
local MB = require(RS:WaitForChild("Shared"):WaitForChild("ModelBuilder"))

local K = {}
local rgb = Color3.fromRGB

K.Colors = {
	panel = rgb(88, 76, 190), card = rgb(112, 100, 216), dark = rgb(48, 38, 112), text = rgb(255, 255, 255), dim = rgb(222, 218, 255),
	green = rgb(72, 208, 104), red = rgb(250, 92, 116), yellow = rgb(255, 210, 64), blue = rgb(64, 168, 255), purple = rgb(164, 110, 255),
	orange = rgb(255, 152, 60), grey = rgb(142, 136, 196), robux = rgb(30, 200, 150), pink = rgb(255, 112, 172),
}

function K.new(class, props, children)
	local o = Instance.new(class)
	local parent = props and props.Parent
	for k, v in props or {} do if k ~= "Parent" then o[k] = v end end
	for _, c in children or {} do c.Parent = o end
	if parent then o.Parent = parent end
	return o
end
local new = K.new

function K.corner(r) return new("UICorner", { CornerRadius = UDim.new(r or 0.2, 0) }) end
function K.aspect(ratio, byWidth)
	local a = new("UIAspectRatioConstraint", { AspectRatio = ratio })
	if byWidth then
		a.AspectType = Enum.AspectType.ScaleWithParentSize
		a.DominantAxis = Enum.DominantAxis.Width
	end
	return a
end
function K.stroke(color, thickness) return new("UIStroke", { Color = color or K.Colors.dark, Thickness = thickness or 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }) end

-- soft light-to-dark sheen on any coloured shape
function K.shine(o, depth)
	local d = 255 - (depth or 50)
	return new("UIGradient", { Rotation = 90, Color = ColorSequence.new(rgb(255, 255, 255), rgb(d, d, math.min(255, d + 14))), Parent = o })
end

-- candy button look: soft light on top and a darker lip at the bottom edge, all in one gradient
local function lip(o)
	return new("UIGradient", { Rotation = 90, Parent = o, Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, rgb(255, 255, 255)), ColorSequenceKeypoint.new(0.5, rgb(238, 238, 244)),
		ColorSequenceKeypoint.new(0.86, rgb(226, 226, 236)), ColorSequenceKeypoint.new(0.87, rgb(176, 172, 200)), ColorSequenceKeypoint.new(1, rgb(176, 172, 200)),
	}) })
end
local function edge(color) return color:Lerp(rgb(30, 16, 80), 0.5) end

-- pos / size are {x, y} in scale
function K.frame(parent, pos, size, color, radius, props)
	local f = new("Frame", { Position = UDim2.fromScale(pos[1], pos[2]), Size = UDim2.fromScale(size[1], size[2]), BackgroundColor3 = color or K.Colors.card, BackgroundTransparency = color and 0 or 1, BorderSizePixel = 0 })
	for k, v in props or {} do f[k] = v end
	if radius then K.corner(radius).Parent = f end
	f.Parent = parent
	return f
end

function K.text(parent, str, pos, size, opts)
	opts = opts or {}
	local t = new("TextLabel", {
		Position = UDim2.fromScale(pos[1], pos[2]), Size = UDim2.fromScale(size[1], size[2]), BackgroundTransparency = 1, Text = str,
		TextColor3 = opts.color or K.Colors.text, TextScaled = true, TextWrapped = true, Font = opts.font or Enum.Font.FredokaOne,
		TextXAlignment = opts.align or Enum.TextXAlignment.Left, RichText = opts.rich or false, ZIndex = opts.z or 1,
	}, { new("UITextSizeConstraint", { MaxTextSize = opts.max or 30, MinTextSize = opts.min or 6 }) })
	if opts.anchor then t.AnchorPoint = Vector2.new(opts.anchor[1], opts.anchor[2]) end
	if opts.outline then new("UIStroke", { Color = K.Colors.dark, Thickness = 2, Parent = t }) end
	t.Parent = parent
	return t
end

local sounds = {}
function K.sound(id, volume, pitch)
	local s = sounds[id]
	if not s then
		s = new("Sound", { SoundId = "rbxasset://sounds/" .. id, Name = id, Parent = SoundService })
		sounds[id] = s
	end
	s.Volume = volume or 0.4
	s.PlaybackSpeed = pitch or 1
	s:Play()
end

function K.button(parent, str, pos, size, color, callback, opts)
	opts = opts or {}
	local b = new("TextButton", {
		Position = UDim2.fromScale(pos[1], pos[2]), Size = UDim2.fromScale(size[1], size[2]), BackgroundColor3 = color, BorderSizePixel = 0,
		AutoButtonColor = true, Text = "", ZIndex = opts.z or 1,
	}, { K.corner(opts.radius or 0.28), K.stroke(edge(color), 2.5) })
	lip(b)
	if opts.anchor then b.AnchorPoint = Vector2.new(opts.anchor[1], opts.anchor[2]) end
	if opts.ratio then K.aspect(opts.ratio).Parent = b end
	local label = K.text(b, str, { 0.5, 0.46 }, { 0.9, 0.7 }, { align = Enum.TextXAlignment.Center, anchor = { 0.5, 0.5 }, max = opts.max or 28, outline = true, z = opts.z })
	label.Name = "Label"
	local scale = new("UIScale", { Parent = b })
	b.Activated:Connect(function()
		K.sound("volume_slider.ogg", 0.35, 1.1)
		scale.Scale = 0.92
		TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		if callback then callback(b) end
	end)
	b.Parent = parent
	return b, label
end

function K.setButton(b, str, color)
	if str and b.Label.Text ~= str then b.Label.Text = str end
	if color and b.BackgroundColor3 ~= color then
		b.BackgroundColor3 = color
		b:FindFirstChildOfClass("UIStroke").Color = edge(color)
	end
end

-- A scrolling list. Rows keep their shape through a width-driven aspect ratio, so no Offset is needed anywhere.
function K.scroll(parent, pos, size)
	local s = new("ScrollingFrame", {
		Position = UDim2.fromScale(pos[1], pos[2]), Size = UDim2.fromScale(size[1], size[2]), BackgroundTransparency = 1, BorderSizePixel = 0,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 6, ScrollBarImageColor3 = K.Colors.yellow, ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
	}, { new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
	s.Parent = parent
	return s
end

function K.row(scroll, ratio, order, color)
	local holder = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, LayoutOrder = order or 0 }, { K.aspect(ratio, true) })
	local card = K.frame(holder, { 0.01, 0.05 }, { 0.96, 0.9 }, color or K.Colors.card, 0.16)
	K.shine(card, 26)
	holder.Parent = scroll
	return card, holder
end

function K.clear(container)
	for _, c in container:GetChildren() do if c:IsA("GuiObject") then c:Destroy() end end
end

-- Long lists fill their 3D previews a few per frame, so opening a full bag never freezes a phone.
local queue, draining = {}, false
local function fillLater(view, build)
	table.insert(queue, { view, build })
	if draining then return end
	draining = true
	task.spawn(function()
		while #queue > 0 do
			for _ = 1, 3 do
				local job = table.remove(queue, 1)
				if job and job[1].Parent then
					local ok, model = pcall(job[2]) -- one bad preview must not stop the rest
					if ok then model.Parent = job[1] end
				end
			end
			RunService.Heartbeat:Wait()
		end
		draining = false
	end)
end

-- 3D preview of a pigeon or box inside a ViewportFrame; model can be a function that builds it later
function K.viewport(parent, pos, size, model, zoom, height)
	local v = new("ViewportFrame", {
		Position = UDim2.fromScale(pos[1], pos[2]), Size = UDim2.fromScale(size[1], size[2]), BackgroundTransparency = 1,
		Ambient = rgb(190, 190, 205), LightColor = rgb(255, 255, 250), LightDirection = Vector3.new(0.6, -1, 1),
	})
	local cam = new("Camera", { FieldOfView = 40, Parent = v })
	cam.CFrame = CFrame.lookAt(Vector3.new(-4.2, (height or 3) + 2, -9.5) * (zoom or 1), Vector3.new(0, height or 3, 0))
	v.CurrentCamera = cam
	v.Parent = parent
	if type(model) == "function" then fillLater(v, model) else model.Parent = v end
	return v
end

function K.pigeonView(parent, pos, size, p, skin, now)
	local function build() return MB.PigeonBase(p.s, { mutation = p.m, burnt = p.b, skin = skin ~= "" and skin or nil }) end
	return K.viewport(parent, pos, size, if now then build() else build)
end

return K
