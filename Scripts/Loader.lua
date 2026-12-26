--[[
i didnt make this with comments which was a huge pain in the ass
SHOUTOUT TO ARZELLIX HE HELPED ME CODE THIS
]]--

local httpsv = game:GetService("HttpService")
local storage = game:GetService("ReplicatedStorage")
local rs = storage:WaitForChild("_RetroStudio")
local remotes = rs.Remotes
local hash = require(rs.HashLib)

local blacklistedclasses = {
	["TouchTransmitter"] = true,
	["WeldConstraint"] = true,
	["RotateP"] = true,
	["Snap"] = true,
	["UICorner"] = true
}

local services = {
	Lighting = true,
	StarterGui = true,
	StarterPack = true,
	Teams = true,
	SoundService = true,
	Debris = true,
}

local readonlyprops = {
	ClassName = true,
	Parent = true,
	RobloxLocked = true,
	DataCost = true,
	IsLoaded = true,
}

local limit = 12
local maxtries = 6
local verifypasses = 2
local pace = 0.02
local scriptworkers = 3
local filterworkers = 8

local createremote = remotes.CreateObject
local propremote = remotes.ChangeObjectPropertyAndReturn
local attrremote = remotes:FindFirstChild("ChangeObjectAttribute") or remotes:FindFirstChild("SetAttribute") or remotes:FindFirstChild("ChangeAttribute")

local editorremotes = remotes.ScriptEditor
local scriptservice = require(rs.ScriptService)

local hint = Instance.new("Hint")
hint.Parent = workspace
hint.Text = "© Pendulum Core 2026"

local function decodebin(raw: string): { any }
	assert(#raw >= 9, "game.raw is empty or truncated")
	assert(string.sub(raw, 1, 4) == "RBRS", "invalid binary header")
	local pos = 5
	assert(string.byte(raw, pos) == 1, "unsupported binary version")
	pos += 1

	local function need(n: number)
		if pos + n - 1 > #raw then
			error(string.format("unexpected EOF at pos %d (need %d, len %d)", pos, n, #raw))
		end
	end

	local function ru32(): number
		need(4)
		local b0, b1, b2, b3 = string.byte(raw, pos, pos + 3)
		pos += 4
		return b0 + b1 * 256 + b2 * 65536 + b3 * 16777216
	end

	local function rf64(): number
		need(8)
		local v
		v, pos = string.unpack("<d", raw, pos)
		return v
	end

	local function rstring(): string
		local len = ru32()
		if len == 0 then
			return ""
		end
		need(len)
		local s = string.sub(raw, pos, pos + len - 1)
		pos += len
		return s
	end

	local function rseq(name: string, width: number): { any }
		local seq: { any } = { name }
		for i = 1, ru32() do
			local key = table.create(width)
			for j = 1, width do
				key[j] = rf64()
			end
			seq[i + 1] = key
		end
		return seq
	end

	local function rval(): any
		need(1)
		local tag = string.byte(raw, pos)
		pos += 1
		if tag == 0 then
			return nil
		elseif tag == 1 then
			need(1)
			local b = string.byte(raw, pos)
			pos += 1
			return b == 1
		elseif tag == 2 then
			return rf64()
		elseif tag == 3 then
			return rstring()
		elseif tag == 4 then
			return { "V3", rf64(), rf64(), rf64() }
		elseif tag == 5 then
			return { "C3", rf64(), rf64(), rf64() }
		elseif tag == 6 then
			return { "BC", rstring() }
		elseif tag == 7 then
			local comps = table.create(12)
			for i = 1, 12 do
				comps[i] = rf64()
			end
			return { "CF", comps }
		elseif tag == 8 then
			return { "Enum", rstring() }
		elseif tag == 9 then
			return { "UD2", rf64(), rf64(), rf64(), rf64() }
		elseif tag == 10 then
			return { "UD", rf64(), rf64() }
		elseif tag == 11 then
			return { "V2", rf64(), rf64() }
		elseif tag == 12 then
			return { "R", rf64(), rf64(), rf64(), rf64() }
		elseif tag == 13 then
			return rseq("CS", 4)
		elseif tag == 14 then
			return rseq("NS", 3)
		elseif tag == 15 then
			return { "NR", rf64(), rf64() }
		elseif tag == 16 then
			return { "FNT", rstring(), rstring(), rstring() }
		end
		error(string.format("unknown value tag %s at pos %d", tostring(tag), pos - 1))
	end

	local function rnode()
		local node = {
			Class = rstring(),
			Name = rstring(),
			Props = {},
			Attrs = {},
			Children = {},
		}
		for _ = 1, ru32() do
			local k = rstring()
			node.Props[k] = rval()
		end
		for _ = 1, ru32() do
			local k = rstring()
			node.Attrs[k] = rval()
		end
		for i = 1, ru32() do
			node.Children[i] = rnode()
		end
		return node
	end

	local outnodes = {}
	for i = 1, ru32() do
		outnodes[i] = rnode()
	end
	return outnodes
end

local raw = readfile("game.raw")
local data
if string.sub(raw, 1, 4) == "RBRS" then
	data = decodebin(raw)
else
	data = httpsv:JSONDecode(raw)
end

local function hashgod999(): (string, number)
	local clk = os.clock()
	return hash.md5(("\224\182\158%*\224\182\158"):format(clk)), clk
end

local function sanitize(str: any): any
	if type(str) ~= "string" then
		return str
	end
	str = string.gsub(str, "\r\n", "\n")
	str = string.gsub(str, "\r", "\n")
	str = string.gsub(str, "[\0-\8\11\12\14-\31]", "")
	return str
end

local function dcval(val: any): any
	if type(val) == "table" then
		local tag = val[1]
		if tag == "V3" then
			return Vector3.new(val[2], val[3], val[4])
		elseif tag == "C3" then
			return Color3.new(val[2], val[3], val[4])
		elseif tag == "BC" then
			return BrickColor.new(val[2])
		elseif tag == "CF" then
			return CFrame.new(table.unpack(val[2]))
		elseif tag == "Enum" then
			local parts = string.split(val[2], ".")
			if #parts == 3 and Enum[parts[2]] then
				return Enum[parts[2]][parts[3]]
			end
		elseif tag == "UD2" then
			return UDim2.new(val[2], val[3], val[4], val[5])
		elseif tag == "UD" then
			return UDim.new(val[2], val[3])
		elseif tag == "V2" then
			return Vector2.new(val[2], val[3])
		elseif tag == "R" then
			return Rect.new(val[2], val[3], val[4], val[5])
		elseif tag == "CS" then
			local keys = {}
			for i = 2, #val do
				local k = val[i]
				table.insert(keys, ColorSequenceKeypoint.new(k[1], Color3.new(k[2], k[3], k[4])))
			end
			return ColorSequence.new(keys)
		elseif tag == "NS" then
			local keys = {}
			for i = 2, #val do
				local k = val[i]
				table.insert(keys, NumberSequenceKeypoint.new(k[1], k[2], k[3]))
			end
			return NumberSequence.new(keys)
		elseif tag == "NR" then
			return NumberRange.new(val[2], val[3])
		elseif tag == "FNT" then
			return Font.new(val[2], Enum.FontWeight[val[3]], Enum.FontStyle[val[4]])
		end
	elseif type(val) == "string" then
		return sanitize(val)
	end
	return val
end

type Job = {
	node: any,
	run: (Job) -> boolean,
	tries: number,
	result: { any }?,
	inst: Instance?,
}

local function call(job: Job, timeout: number, remote: RemoteFunction, ...: any): (boolean, any)
	local args = table.pack(...)
	local finished = false

	if not job.result then
		task.spawn(function()
			local ok, value = pcall(remote.InvokeServer, remote, table.unpack(args, 1, args.n))
			if ok and not job.result then
				job.result = table.pack(value)
			end
			finished = true
		end)

		local start = os.clock()
		while not job.result and not finished and os.clock() - start < timeout do
			task.wait()
		end

		if not job.result and not finished then
			limit = math.max(4, limit / 2)
		end
	end

	if job.result then
		limit = math.min(32, limit + 0.1)
		return true, job.result[1]
	end
	return false, nil
end

local queue: { Job } = {}
local pending = 0
local total = 0
local count = 0
local reported: { [any]: boolean } = {}
local creatednodes: { { node: any, inst: Instance, parent: Instance } } = {}
local badprops: { [string]: boolean } = {}

local function push(node: any, run: (Job) -> boolean)
	pending += 1
	table.insert(queue, { node = node, run = run, tries = 0 })
end

local function setproperty(node: any, inst: Instance, name: string, val: any)
	if readonlyprops[name] or badprops[node.Class .. "." .. name] then
		return
	end
	push(node, function(job)
		local ok, res = call(job, 8, propremote, { inst }, name, val)
		if not ok and job.tries + 1 >= maxtries then
			badprops[node.Class .. "." .. name] = true
			return true
		end
		if ok and res == false and job.tries + 1 >= maxtries then
			warn("refused", inst:GetFullName(), name, val)
		end
		if ok and type(val) == "string" then
			task.wait(0.2)
			local read, now = pcall(function()
				return (inst :: any)[name]
			end)
			if read and now ~= val then
				warn("text refused:", inst:GetFullName(), name, val)
				return true
			end
		end
		return ok and res ~= false
	end)
end

local function sendattr(node: any, inst: Instance, name: string, decoded: any)
	if not attrremote then
		return
	end
	if attrremote:IsA("RemoteFunction") then
		push(node, function(job)
			local ok = call(job, 8, attrremote, inst, name, decoded)
			return ok
		end)
	else
		push(node, function()
			(attrremote :: RemoteEvent):FireServer(inst, name, decoded)
			task.wait(pace)
			return true
		end)
	end
end

local scripts = {}

local function ask(remote: RemoteFunction, ...: any): (boolean, any)
	return call({} :: any, 15, remote, ...)
end

local function filterstrings(inst: Instance, data: any)
	local done = {}
	local list = {}
	local function send(text: any)
		if type(text) ~= "string" or text == "" or tonumber(text) or done[text] then
			return
		end
		done[text] = true
		table.insert(list, text)
	end

	local function check(text: string)
		local ok, res = ask(editorremotes.FilterString, inst, text, "text")
		if not ok then
			warn("filter didn't answer for", text)
		elseif res == false or (type(res) == "string" and res ~= text) then
			warn("filter changed", text, res)
		end
	end

	for name, block in data.Blocks do
		send(name)
		for _, input in block.Inputs do
			send(input.Value)
			send(input.Variable)
		end
		for _, output in block.Outputs do
			send(output)
		end
	end
	for _, comment in data.Comments or {} do
		send(comment.Name)
	end

	local running = 0
	for _, text in list do
		while running >= filterworkers do
			task.wait()
		end
		running += 1
		task.spawn(function()
			check(text)
			running -= 1
		end)
	end
	while running > 0 do
		task.wait()
	end
end

local function savescript(node: any, inst: Instance, source: string)
	local ok, data = pcall(scriptservice.loadScript, source)
	if not ok or type(data) ~= "table" or not data.Blocks then
		warn("couldn't decode", node.Name, data)
		return
	end

	ask(editorremotes.GetScriptEditor, inst)
	ask(editorremotes.OpenScript, inst)
	filterstrings(inst, data)

	local sent, res = ask(editorremotes.ScriptSaveRequested, {
		Editor = data.Editor or { CameraZoom = 0.45, CameraPosition = Vector2.new(0, 0) },
		Blocks = data.Blocks,
		Object = inst,
		Comments = data.Comments or {},
	})
	if sent then
		print("saved", node.Name, res)
	else
		warn("save failed", node.Name)
	end

	ask(editorremotes.CloseScript, inst)
end

local function savescripts()
	local index = 0
	local finished = 0
	local active = 0

	local function worker()
		while index < #scripts do
			index += 1
			local entry = scripts[index]
			if entry.inst.Parent then
				local start = os.clock()
				local ok, err = pcall(savescript, entry.node, entry.inst, entry.source)
				if not ok then
					warn("script failed", entry.node.Name, err)
				end
				print(string.format("%s took %.1fs", entry.node.Name, os.clock() - start))
			end
			finished += 1
		end
		active -= 1
	end

	for _ = 1, scriptworkers do
		active += 1
		task.spawn(worker)
	end

	while active > 0 do
		hint.Text = string.format("Saving scripts... (%d/%d)", finished, #scripts)
		task.wait(0.1)
	end
end

local function setattribute(node: any, inst: Instance, name: string, val: any)
	if name == "VisualSource" and type(val) == "string" then
		if val ~= "" then
			table.insert(scripts, { node = node, inst = inst, source = val })
		end
		return
	end

	local decoded = dcval(val)
	sendattr(node, inst, name, decoded)
	setproperty(node, inst, name, decoded)
end

local function countnode(nodes: { any })
	for _, node in ipairs(nodes) do
		if not blacklistedclasses[node.Class] then
			total += 1
		end
		if node.Children then
			countnode(node.Children)
		end
	end
end

local bnode

local function enqueuechildren(node: any, inst: Instance)
	for _, child in ipairs(node.Children or {}) do
		bnode(child, inst)
	end
end

local function applynode(node: any, inst: Instance)
	for attr, val in pairs(node.Attrs or {}) do
		setattribute(node, inst, attr, val)
	end
	for prop, val in pairs(node.Props or {}) do
		setproperty(node, inst, prop, dcval(val))
	end
	if node.Name then
		setproperty(node, inst, "Name", node.Name)
	end
end

function bnode(node: any, parentinst: Instance)
	if blacklistedclasses[node.Class] then
		for _, child in ipairs(node.Children or {}) do
			bnode(child, parentinst)
		end
		return
	end

	push(node, function(job)
		local inst = job.inst
		if not inst then
			local id, clk = hashgod999()
			local ok, created = call(job, 60, createremote, node.Class, parentinst, id, clk)
			if not ok or not created then
				job.result = nil
				return false
			end
			inst = created
			job.inst = inst
			count += 1
			table.insert(creatednodes, { node = node, inst = inst, parent = parentinst })
			enqueuechildren(node, inst)
		end

		applynode(node, inst)
		return true
	end)
end

local function drainqueue()
	local active = 0
	while pending > 0 or active > 0 do
		while active < limit and #queue > 0 do
			local job = table.remove(queue)
			if job then
				active += 1
				task.spawn(function()
					task.wait(pace * (active % 4))
					local ok, done = pcall(job.run, job)
					if ok and done then
						pending -= 1
					else
						job.tries += 1
						if job.tries < maxtries then
							task.wait(0.35 * job.tries)
							table.insert(queue, 1, job)
						else
							if not reported[job.node] then
								reported[job.node] = true
								print(job.node.Name or job.node.Class)
							end
							pending -= 1
						end
					end
					active -= 1
				end)
			end
		end
		hint.Text = string.format("Creating objects... (%d/%d) [queued: %d]", count, total, #queue)
		task.wait(0.08)
	end
end

local function sweepmissed()
	for pass = 1, verifypasses do
		local repaired = 0
		for _, entry in ipairs(creatednodes) do
			local node, inst, parentinst = entry.node, entry.inst, entry.parent
			if not inst or not inst.Parent then
				local target = (parentinst and parentinst.Parent) and parentinst or workspace
				local id, clk = hashgod999()
				local ok, recreated = call(
					{ node = node, run = function() return true end, tries = 0 },
					60,
					createremote,
					node.Class,
					target,
					id,
					clk
				)
				if ok and recreated then
					entry.inst = recreated
					repaired += 1
					enqueuechildren(node, recreated)
					applynode(node, recreated)
				end
			elseif node.Name and inst.Name ~= node.Name then
				setproperty(node, inst, "Name", node.Name)
				repaired += 1
			end
		end

		if repaired == 0 then
			break
		end
		hint.Text = string.format("Recovering missed parts... (pass %d/%d, %d)", pass, verifypasses, repaired)
		drainqueue()
	end
end

countnode(data)

for _, item in ipairs(data) do
	if services[item.Class] then
		total -= 1
		for _, child in ipairs(item.Children or {}) do
			bnode(child, game:GetService(item.Class))
		end
	else
		bnode(item, workspace)
	end
end

drainqueue()
sweepmissed()
savescripts()

remotes.ChangeHistoryInteractionRequested:FireServer("AddCheckpoint")
hint.Text = "finished loading?!?!"
task.wait(3)
hint:Destroy()
