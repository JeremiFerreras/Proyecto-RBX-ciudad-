-- Runs the game: one server world, any number of client worlds, a 60 Hz virtual clock.
local Types = require("./datatypes")
local Scheduler = require("./scheduler")
local Instances = require("./instance")
local Layout = require("./layout")
local Services = require("./services")
local Network = require("./network")
local World = require("./world")
local Snapshot = require("./snapshot")
local Json = require("./json")

local Harness = {}
Harness.__index = Harness

local DT = 1 / 60
Harness.DT = DT

local function emit(kind, value)
	print("@@" .. kind .. " " .. Json.encode(value))
end

function Harness.new(bundle, options)
	local self = setmetatable({}, Harness)
	self.bundle, self.options = bundle, options or {}
	self.types = Types
	self.enumsUsed = {}
	self.enum = Types.newEnum(function(enumName, itemName)
		self.enumsUsed[enumName .. "." .. itemName] = true
	end)
	self.tweenInfo = Types.newTweenInfo(self.enum)
	self.runContexts = { [0] = self.enum.RunContext.Legacy, [1] = self.enum.RunContext.Server,
		[2] = self.enum.RunContext.Client }
	self.scheduler = Scheduler.new(function(world, message)
		self:scriptError(world, message)
	end)
	self.system = Instances.newSystem(Types, self.enum, self.scheduler)
	self.layout = Layout.new(self.system, Types, self.enum)
	self.services = Services.install(self.system, Types, self.enum, self.scheduler, self.layout)
	math.randomseed(self.options.seed or 2024) -- the game's math.random repeats from run to run
	self.random = Types.Random.new(self.options.seed or 2024)
	self.network = Network.new(self, (self.options.seed or 2024) + 1)
	Network.install(self)
	self.initialAttributes = self.options.attributes or {}
	self.assetDurations = {}
	self.clients, self.playerList, self.clientOf = {}, {}, {}
	self.frame = 0
	self.checks, self.checkOrder = {}, {}
	self.stats = { serverCpu = 0 }
	self.nextUserId = 1001
	self.system.onAttribute = function(inst, rec, name, value)
		if rec.world == self.server then
			self.network:replicateAttribute(self.system.fullName(inst), name, value)
		end
	end
	-- A game can observe its own modules as they are required: options.onModule(sim, world, name, module).
	if self.options.onModule then
		self.onModule = function(world, name, module)
			self.options.onModule(self, world, name, module)
		end
	end
	self.server = World.new(self, "server", { name = "server" })
	return self
end

function Harness:scriptError(world, message)
	local entry = { world = world.name, time = self.scheduler.now, message = message }
	world.errors[#world.errors + 1] = entry
	if #world.errors <= 5 then
		emit("ERROR", entry)
	end
end

-- Records a named check. A check fails for good the first time it is false.
function Harness:check(name, ok, detail)
	local entry = self.checks[name]
	if not entry then
		entry = { name = name, passed = 0, failed = 0, detail = "" }
		self.checks[name] = entry
		self.checkOrder[#self.checkOrder + 1] = entry
	end
	if ok then
		entry.passed = entry.passed + 1
		if entry.failed == 0 and detail then
			entry.detail = detail
		end
	else
		if entry.failed == 0 then
			entry.detail = string.format("t=%.2fs %s", self.scheduler.now, detail or "")
		end
		entry.failed = entry.failed + 1
	end
	return ok
end

-- Something worth a human's look that does not fail the run.
function Harness:finding(detail)
	emit("NOTE", { kind = "finding", detail = detail })
end

function Harness:metric(group, name, value, unit)
	emit("METRIC", { group = group, name = name, value = value, unit = unit or "" })
end

function Harness:series(name, labels, rows)
	emit("SERIES", { name = name, labels = labels, rows = rows })
end

function Harness:start()
	local _, scripts = self.server.scripts()
	for _, inst in ipairs(scripts) do
		self.server.run(inst)
	end
	self:run(0.25)
end

-- Players -----------------------------------------------------------------------
function Harness:addPlayer(name, config)
	config = config or {}
	local system, record = self.system, self.system.record
	local server = self.server
	-- config.userId: the same person connecting again.
	local userId = config.userId or self.nextUserId
	if not config.userId then
		self.nextUserId = userId + 1
	end

	local viewport = config.viewport or { 1280, 720 }
	local client = World.new(self, "client", {
		name = name, viewport = Types.Vector2.new(viewport[1], viewport[2]), touch = config.touch,
		inset = config.inset,
	})
	client.userId = userId
	client.config = config

	local serverPlayer = system.create(server, "Player", name)
	system.setProperty(serverPlayer, "UserId", userId)
	system.setProperty(serverPlayer, "DisplayName", name)
	serverPlayer.Parent = server.service("Players")
	server.paths[system.fullName(serverPlayer)] = serverPlayer
	client.serverPlayer = serverPlayer
	self.clientOf[serverPlayer] = client
	self.playerList[#self.playerList + 1] = serverPlayer

	-- Replicated attributes as they are at the moment of joining.
	for path, inst in pairs(client.paths) do
		local source = server.paths[path]
		if source then
			for key, value in pairs(record(source).attributes) do
				record(inst).attributes[key] = value
			end
		end
	end

	local players = client.service("Players")
	local localPlayer = system.create(client, "Player", name)
	system.setProperty(localPlayer, "UserId", userId)
	system.setProperty(localPlayer, "DisplayName", name)
	localPlayer.Parent = players
	client.paths[system.fullName(localPlayer)] = localPlayer
	system.setProperty(players, "LocalPlayer", localPlayer)
	local playerGui = system.create(client, "PlayerGui", "PlayerGui")
	playerGui.Parent = localPlayer
	client.playerGui = playerGui
	local scripts = system.create(client, "PlayerScripts", "PlayerScripts")
	scripts.Parent = localPlayer
	local module = system.create(client, "ModuleScript", "PlayerModule")
	record(module).native = {
		GetControls = function()
			return { Disable = function() client.controlsDisabled = true end }
		end,
	}
	module.Parent = scripts
	local input = client.service("UserInputService")
	system.setProperty(input, "TouchEnabled", config.touch == true)
	system.setProperty(input, "KeyboardEnabled", config.touch ~= true)
	system.setProperty(input, "MouseEnabled", config.touch ~= true)

	self.network:link(client, config.network or self.options.network or { delay = 30, jitter = 5 })
	self.clients[#self.clients + 1] = client
	system.fire(server.service("Players"), "PlayerAdded", serverPlayer)
	self.scheduler:flush(server)

	local first, rest = client.scripts()
	for _, inst in ipairs(first) do
		client.run(inst)
	end
	self.scheduler:at(self.scheduler.now + 0.05, client, coroutine.create(function()
		for _, inst in ipairs(rest) do
			client.run(inst)
		end
	end), table.pack())
	return client
end

function Harness:removePlayer(client)
	local system = self.system
	for index, other in ipairs(self.clients) do
		if other == client then
			table.remove(self.clients, index)
			break
		end
	end
	for index, other in ipairs(self.playerList) do
		if other == client.serverPlayer then
			table.remove(self.playerList, index)
			break
		end
	end
	self.retired = self.retired or {}
	self.retired[#self.retired + 1] = client
	client.closed = true
	self.network:drop(client)
	self.clientOf[client.serverPlayer] = nil
	self.server.paths[system.fullName(client.serverPlayer)] = nil
	system.fire(self.server.service("Players"), "PlayerRemoving", client.serverPlayer)
	client.serverPlayer.Parent = nil
	self.scheduler:flush(self.server)
end

-- Input -------------------------------------------------------------------------
function Harness:fireOn(inst, event, ...)
	self.system.fire(inst, event, ...)
	self.scheduler:flush(self.system.record(inst).world)
end

-- Finger positions are reported below the top bar inset, like Roblox InputObjects.
function Harness:touchEvent(client, event, touch)
	self:fireOn(client.service("UserInputService"), event, touch, false)
end

function Harness:findGui(client, name)
	for _, inst in ipairs(client.playerGui:GetDescendants()) do
		if inst.Name == name then
			return inst
		end
	end
	return nil
end

-- True when nothing above the element hides it from the player (a disabled ScreenGui counts).
function Harness:isShown(inst)
	local node = inst
	while node ~= nil do
		if node:IsA("ScreenGui") and node.Enabled == false then
			return false
		end
		if node:IsA("GuiObject") and node.Visible == false then
			return false
		end
		node = node.Parent
	end
	return true
end

-- Whether a person could see and press this object: returns ok, reason, centre x, centre y.
function Harness:reachable(client, target)
	local record = self.system.record
	local node = target
	while node and node ~= client.playerGui do
		local rec = record(node)
		if rec.def.isa.GuiObject and not node.Visible then
			return false, rec.name .. " is hidden"
		end
		if rec.class == "ScreenGui" and not node.Enabled then
			return false, rec.name .. " is disabled"
		end
		node = rec.parent
	end
	if not node then
		return false, "not on screen"
	end
	local x, y, w, h = self.layout.rect(target)
	if w < 8 or h < 8 then
		return false, string.format("size is %.0fx%.0f", w, h)
	end
	local cx, cy = x + w / 2, y + h / 2
	if cx < 0 or cy < 0 or cx > client.viewport.X or cy > client.viewport.Y then
		return false, string.format("centre (%.0f, %.0f) is off screen", cx, cy)
	end
	local frame = Snapshot.capture(self, client)
	local top
	local function walk(item, clip)
		local r = item.r
		local inside = cx >= r[1] and cy >= r[2] and cx <= r[1] + r[3] and cy <= r[2] + r[4]
		if inside and clip and (item.c == "TextButton" or item.c == "TextBox") then
			top = item.n
		end
		for _, child in ipairs(item.children or {}) do
			walk(child, clip and (not item.clip or inside))
		end
	end
	for _, screen in ipairs(frame.screens) do
		for _, item in ipairs(screen.children) do
			walk(item, true)
		end
	end
	if top ~= target.Name then
		return false, "covered by " .. tostring(top)
	end
	return true, "", cx, cy
end

-- `name` is a GUI object's name, or the object itself when several share a name (one per list row).
function Harness:tap(client, name)
	local target
	if type(name) == "string" then
		target = self:findGui(client, name)
	else
		target = name
		name = target and target.Name or "?"
	end
	if not target then
		self:check("ui: buttons can be pressed", false, client.name .. ": " .. name .. " does not exist")
		return false
	end
	local ok, reason, x, y = self:reachable(client, target)
	self:check("ui: buttons can be pressed", ok, client.name .. ": " .. name .. " " .. reason)
	if not ok then
		return false
	end
	local inputType = client.touch and self.enum.UserInputType.Touch or self.enum.UserInputType.MouseButton1
	local object = { Position = { X = x, Y = y - client.inset, Z = 0 }, UserInputType = inputType }
	if client.touch then
		self:touchEvent(client, "TouchStarted", object)
	else
		self:fireOn(target, "MouseEnter", x, y)
	end
	self:fireOn(target, "InputBegan", object)
	self:fireOn(target, "MouseButton1Down", x, y)
	self:run(0.08)
	if self.system.record(target).destroyed then
		return true
	end
	self:fireOn(target, "MouseButton1Up", x, y)
	self:fireOn(target, "InputEnded", object)
	self:fireOn(client.service("UserInputService"), "InputEnded", object, false)
	if client.touch then
		self:touchEvent(client, "TouchEnded", object)
	end
	self:fireOn(target, "MouseButton1Click")
	self:fireOn(target, "Activated", object, 1)
	return true
end

-- Frame loop --------------------------------------------------------------------
function Harness:step()
	local scheduler, system = self.scheduler, self.system
	self.frame = self.frame + 1
	scheduler.now = self.frame * DT
	scheduler:runTimers()
	self.network:deliver()
	local worlds = { self.server }
	for _, client in ipairs(self.clients) do
		worlds[#worlds + 1] = client
	end
	for _, world in ipairs(worlds) do
		self.services.stepTweens(world, DT)
		self.services.stepSounds(world, DT)
		scheduler:flush(world)
	end
	local started = os.clock()
	local serverRun = self.server.service("RunService")
	system.fire(serverRun, "PreSimulation", DT)
	system.fire(serverRun, "Heartbeat", DT)
	scheduler:flush(self.server)
	self.stats.serverCpu = self.stats.serverCpu + (os.clock() - started)
	for _, client in ipairs({ table.unpack(self.clients) }) do
		if client.script then
			client.script(self, client)
		end
		local run = client.service("RunService")
		started = os.clock()
		system.fire(run, "PreRender", DT)
		system.fire(run, "RenderStepped", DT)
		scheduler:flush(client)
		system.fire(run, "Heartbeat", DT)
		scheduler:flush(client)
		self.services.stepGeometry(client)
		scheduler:flush(client)
		client.cpu = (client.cpu or 0) + (os.clock() - started)
	end
	if self.frame % 60 == 0 then
		self:audit()
	end
	if self.recording and self.frame >= self.recording.next then
		local rec = self.recording
		rec.next = rec.next + rec.every
		emit("FRAME", { kind = "video", video = rec.name, fps = rec.fps, client = rec.client.name,
			time = scheduler.now, frame = Snapshot.capture(self, rec.client) })
	end
end

function Harness:run(seconds)
	local frames = math.floor(seconds / DT + 0.5)
	for _ = 1, frames do
		self:step()
	end
end

function Harness:waitUntil(timeout, condition)
	local deadline = self.frame + math.floor(timeout / DT)
	while self.frame < deadline do
		if condition() then
			return true
		end
		self:step()
	end
	return condition()
end

function Harness:record(name, client, seconds, fps)
	fps = fps or 20
	local every = math.max(1, math.floor(60 / fps + 0.5))
	self.recording = { name = name, client = client, fps = 60 / every, every = every, next = self.frame + 1 }
	self:run(seconds)
	self.recording = nil
end

function Harness:screenshot(client, label)
	emit("FRAME", { kind = "shot", name = (self.options.name or "run") .. "-" .. label, client = client.name,
		time = self.scheduler.now, frame = Snapshot.capture(self, client) })
end

-- Once a second: nothing visible may be empty and no script may wait forever.
function Harness:audit()
	for _, client in ipairs(self.clients) do
		self:inspect(client)
	end
	for _, world in ipairs({ self.server, table.unpack(self.clients) }) do
		for _, waiter in ipairs(world.waiting) do
			if not waiter.done and not waiter.timeout and not waiter.reported
				and self.scheduler.now - waiter.since > 8 then
				waiter.reported = true
				self:check("scripts: no WaitForChild stays waiting forever", false,
					world.name .. ": " .. self.system.fullName(waiter.parent) .. ":WaitForChild(\"" .. waiter.name .. "\")")
			end
		end
	end
end

-- Visible content that ends up with no size on screen is almost always a layout mistake.
function Harness:inspect(client)
	local record, layout = self.system.record, self.layout
	local cache = {}
	local function walk(inst, path)
		for _, child in ipairs(record(inst).children) do
			local rec = record(child)
			if rec.def.isa.GuiObject then
				if child.Visible then
					local _, _, w, h = layout.rect(child, cache)
					local shows = child.BackgroundTransparency < 1
						or rec.def.props.Text ~= nil and child.Text ~= "" and child.TextTransparency < 1
						or layout.child(child, "UIStroke") ~= nil
						or #rec.children > 0
					local declared = child.Size
					-- Only layout-driven sizes: a box sized purely in pixels got that size on purpose.
					local meant = (declared.X.Scale ~= 0 or declared.Y.Scale ~= 0)
						and (declared.X.Scale ~= 0 or declared.X.Offset ~= 0
							or layout.child(child, "UIAspectRatioConstraint") ~= nil)
						and (declared.Y.Scale ~= 0 or declared.Y.Offset ~= 0)
					local key = path .. "." .. rec.name
					if shows and meant and (w < 0.5 or h < 0.5) then
						self.invisible = self.invisible or {}
						if not self.invisible[key] then
							self.invisible[key] = true
							emit("NOTE", { kind = "zero-size", detail = string.format("%s: %s está visible pero mide %.0f×%.0f px",
								client.name, key, w, h) })
						end
					end
					-- Everything inside an empty box is empty too: report only the box.
					if not (shows and meant and (w < 0.5 or h < 0.5)) then
						walk(child, key)
					end
				end
			elseif rec.class == "ScreenGui" then
				if child.Enabled then
					walk(child, rec.name)
				end
			end
		end
	end
	walk(client.playerGui, "PlayerGui")
end

-- Summary -------------------------------------------------------------------------
function Harness:finish()
	local elapsed = self.scheduler.now
	local all = { self.server }
	for _, client in ipairs(self.clients) do
		all[#all + 1] = client
	end
	for _, client in ipairs(self.retired or {}) do
		all[#all + 1] = client
	end
	local errors = 0
	for _, world in ipairs(all) do
		errors = errors + #world.errors
		self:check("scripts: no script errors", #world.errors == 0,
			world.name .. (world.errors[1] and (": " .. world.errors[1].message) or ""))
		local seen = {}
		for _, warning in ipairs(world.warnings) do
			if not seen[warning.message] then
				seen[warning.message] = true
				emit("WARN", { world = world.name, time = warning.time, message = warning.message })
			end
		end
		self:check("scripts: no warnings from the game", #world.warnings == 0,
			world.name .. (world.warnings[1] and (": " .. world.warnings[1].message) or ""))
	end
	self:check("network: nothing Roblox would drop or corrupt was sent", #self.network.problems == 0,
		self.network.problems[1] or "")
	for _, problem in ipairs(self.network.problems) do
		emit("NOTE", { kind = "network", detail = problem .. " (x" .. self.network.problemCount[problem] .. ")" })
	end

	self:metric("run", "simulated time", elapsed, "s")
	if self.frame > 0 then
		self:metric("cost (standalone Luau, not Roblox)", "server script time per frame",
			self.stats.serverCpu / self.frame * 1000, "ms")
	end
	for _, client in ipairs(self.clients) do
		local name = client.name
		local link = self.network.links[client]
		local alive = math.max(1e-6, elapsed - client.started)
		for _, direction in ipairs({ "down", "up" }) do
			for remote, meter in pairs(link.meter[direction]) do
				emit("TRAFFIC", { client = name, direction = direction, remote = remote, messages = meter.messages,
					bytes = meter.bytes, largest = meter.largest, dropped = meter.dropped, reliable = meter.reliable,
					seconds = alive })
			end
		end
		self:metric("cost (standalone Luau, not Roblox)", name .. " script time per frame",
			(client.cpu or 0) / math.max(1, alive / DT) * 1000, "ms")
		self:metric("visual", name .. " GUI instances", #client.playerGui:GetDescendants())
		-- Break the allocation total down by ScreenGui so optimization targets the largest
		-- retained interface trees instead of changing render or physics code speculatively.
		for _, screenGui in ipairs(client.playerGui:GetChildren()) do
			if screenGui:IsA("ScreenGui") then
				self:metric("visual", name .. " " .. screenGui.Name .. " GUI instances",
					#screenGui:GetDescendants() + 1, "instances")
			end
		end
		local plays = {}
		for _, sound in ipairs(client.audio) do
			plays[sound.name] = (plays[sound.name] or 0) + 1
			self:check("audio: sounds play attached to the game", sound.attached, name .. ": " .. sound.name)
		end
		for sound, count in pairs(plays) do
			emit("SOUND", { client = name, sound = sound, plays = count })
		end
	end
	local writes, enums = {}, {}
	for key in pairs(self.system.writes) do
		writes[#writes + 1] = key
	end
	for key in pairs(self.enumsUsed) do
		enums[#enums + 1] = key
	end
	table.sort(writes)
	table.sort(enums)
	local model = {}
	for className, class in pairs(self.system.classes) do
		for property in pairs(class.props) do
			model[#model + 1] = className .. "." .. property
		end
		for event in pairs(class.events) do
			model[#model + 1] = className .. "." .. event
		end
	end
	table.sort(model)
	emit("API", { properties = writes, enums = enums, model = model })
	for _, entry in ipairs(self.checkOrder) do
		emit("CHECK", entry)
	end
	emit("DONE", { errors = errors, time = elapsed })
end

function Harness.main(bundle, scenario, name)
	local options = scenario.options and scenario.options(bundle) or {}
	options.name = name
	local sim = Harness.new(bundle, options)
	local ok, failure = pcall(function()
		sim:start()
		scenario.run(sim)
	end)
	if not ok then
		sim:check("simulator: the scenario ran to the end", false, tostring(failure))
	else
		sim:check("simulator: the scenario ran to the end", true)
	end
	sim:finish()
end

return Harness
