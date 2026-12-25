-- CONFIGS
local blacklistedservices = {
  -- i litterally just listed everything on my explorer lol
    ["ReplicatedStorage"] = true,
    ["ReplicatedFirst"] = true,
    ["CoreGui"] = true,
    ["CorePackages"] = true,
    ["MaterialService"] = true,
    ["NetworkClient"] = true,
    ["PlatformLibraries"] = true,
    ["ServerScriptService"] = true,
    ["ServerStorage"] = true,
    ["StarterPlayer"] = true,
    -- questionable services below
    ["Chat"] = true,
    ["TextChatService"] = true,
}

local savedservices = {"Lighting", "StarterGui", "StarterPack", "Teams", "SoundService"}

local blacklistednames = {
    ["GestureArea"] = true,
    ["TouchGui"] = true,
    ["_RetroEngine"] = true,
    ["_RetroStudio"] = true,
    ["_RetroStudioCursor"] = true,
}
-- CONFIGS END HERE

local players = game:GetService("Players")

local properties = {
    "Position", "Size", "CFrame", "Color", "Transparency", 
    "Reflectance", "Anchored", "CanCollide", "Material",
    "CastShadow", "MeshId", "TextureID", "Text", "TextColor3",
    "MaxActivationDistance", "HoldDuration", "ActionText", "ObjectText", 
    "Enabled", "VisualSource", "Disabled", "Face", "Texture", "ZIndex", "Color3", 
    "BrickColor", "Neutral", "TeamColor", "FormFactor", 
    "Shape", "BackSurface", "BottomSurface", "FrontSurface", 
    "TopSurface", "LeftSurface", "RightSurface", "Part0", "Part1", 
    "Archivable", "Value", "OffsetStudsU", "OffsetStudsV", 
    "StudsPerTileU", "StudsPerTileV", "MeshType", 
    "Offset", "Scale", "Visible", "TextureId", "VertexColor", 
    "OverlayTextureId", "BodyPart", "BaseTextureId", 
    "AnimationId", "Active", "Adornee", "AlwaysOnTop", 
    "HeadColor", "TorsoColor", "RightLegColor", "RightArmColor", 
    "LeftLegColor", "LeftArmColor", "ConversationDistance", "GoodbyeDialog", 
    "InUse", "InitialPrompt", "Purpose", "Tone", "ResponseDialog", 
    "UserDialog", "Heat", "SecondaryColor", "Font", 
    "PantsTemplate", "ShirtTemplate", "LightEmission", "ZOffset", 
    "Lifetime", "Rate", "RotSpeed", "Rotation", "Orientation", 
    "Speed", "SpreadAngle", "Range", "Brightness", "Shadows", 
    "CartoonFactor", "Target", "TargetOffset", "TargetRadius", 
    "MaxSpeed", "MaxThrust", "ThrustD", "ThrustP", "TurnD", 
    "TurnP", "Opacity", "RiseVelocity", "SoundId", 
    "Playing", "Looped", "Volume", "Pitch", "PlayOnRemove", 
    "Locked", "Fog", "Health", "MaxHealth", 
    "WalkSpeed", "Sit", "PlatformStand", "FallenPartsDestroyHeight", 
    "FogColor", "FogEnd", "FogStart", "Image", "ImageTransparency", 
}
-- huge ass table ^^

local total = 0
local proc = 0
local yield = os.clock()
local yieldInterval = 0.08
local pcount = 0

local names = {}
local plrs = players:GetPlayers()

-- sigma opsec hashing algorithm you cant crack....
local rng = Random.new()
local hexchars = "0123456789abcdef"
for i = 1, #plrs do
    local p = plrs[i]
    local tagBytes = {}
    for j = 1, 12 do
        local idx = rng:NextInteger(1, 16)
        tagBytes[j] = string.sub(hexchars, idx, idx)
    end
    local tag = table.concat(tagBytes)
    table.insert(names, {p.Name, tag})
    if p.DisplayName ~= p.Name then
        table.insert(names, {p.DisplayName, tag})
    end
end

table.sort(names, function(a, b)
    return #a[1] > #b[1]
end)

local patterns = {}
local tags = {}

for i = 1, #names do
    local escaped = string.gsub(names[i][1], "([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
    patterns[i] = escaped
    tags[i] = names[i][2]
end

local function scrub(str)
    if type(str) ~= "string" then
        return str
    end
    for i = 1, #patterns do
        str = string.gsub(str, patterns[i], tags[i])
    end
    return str
end

-- plr / char check
local function isplr(inst)
    if inst:IsA("Player") then
        return true
    end
    return inst:IsA("Model") and players:GetPlayerFromCharacter(inst) ~= nil
end

local function skipped(inst)
    return blacklistedservices[inst.ClassName] or blacklistednames[inst.Name] or inst:IsA("Camera") or isplr(inst)
end

local function countsaved(inst)
    for _, child in inst:GetChildren() do
        if not skipped(child) then
            total += 1
            countsaved(child)
        end
    end
end

for _, child in workspace:GetChildren() do
    if not skipped(child) and not child:IsA("Terrain") then
        total += 1
        countsaved(child)
    end
end

for _, name in savedservices do
    if not blacklistedservices[name] then
        total += 1
        countsaved(game:GetService(name))
    end
end

-- turn values into stuff json can parse lol
-- note: not json anymore :D
local function parsev(v)
    local t = typeof(v)
    if t == "Vector3" then
        return {"V3", v.X, v.Y, v.Z}
    elseif t == "Color3" then
        return {"C3", v.R, v.G, v.B}
    elseif t == "BrickColor" then
        return {"BC", v.Name}
    elseif t == "CFrame" then
        return {"CF", {v:GetComponents()}}
    elseif t == "EnumItem" then
        return {"Enum", tostring(v)}
    elseif t == "string" then
        return scrub(v)
    elseif t == "boolean" or t == "number" then
        return v
    end
    return nil
end

-- get a property and shove thru pcall
local function read(inst, prop)
    return inst[prop]
end

-- same thing but for attributes^^^
local function readattributes(inst)
    return inst:GetAttributes()
end

local out = {}
local outCount = 0
local flushThreshold = 4096
local writtenHeader = false

local function flushout(append)
    if not writefile or outCount == 0 then
        return
    end
    local chunk = table.concat(out)
    table.clear(out)
    outCount = 0
    if not writtenHeader then
        writtenHeader = true
        writefile("game.raw", chunk)
    elseif append then
        if appendfile then
            appendfile("game.raw", chunk)
        else
            local prev = isfile and isfile("game.raw") and readfile("game.raw") or ""
            writefile("game.raw", prev .. chunk)
        end
    end
end

local function emit(s)
    outCount = outCount + 1
    out[outCount] = s
    if outCount >= flushThreshold then
        flushout(true)
        if os.clock() - yield >= yieldInterval then
            task.wait(0.05)
            yield = os.clock()
        end
    end
end

local function wbyte(b)
    emit(string.char(b))
end

local function wu32(n)
    local b0 = n % 256
    local b1 = math.floor(n / 256) % 256
    local b2 = math.floor(n / 65536) % 256
    local b3 = math.floor(n / 16777216) % 256
    emit(string.char(b0, b1, b2, b3))
end

local function wf64(n)
    emit(string.pack("<d", n))
end

local function wstring(s)
    wu32(#s)
    emit(s)
end

local function wval(v)
    local t = type(v)
    if v == nil then
        wbyte(0)
    elseif t == "boolean" then
        wbyte(1)
        wbyte(v and 1 or 0)
    elseif t == "number" then
        wbyte(2)
        wf64(v)
    elseif t == "string" then
        wbyte(3)
        wstring(v)
    elseif t == "table" then
        local tag = v[1]
        if tag == "V3" then
            wbyte(4)
            wf64(v[2]); wf64(v[3]); wf64(v[4])
        elseif tag == "C3" then
            wbyte(5)
            wf64(v[2]); wf64(v[3]); wf64(v[4])
        elseif tag == "BC" then
            wbyte(6)
            wstring(v[2])
        elseif tag == "CF" then
            wbyte(7)
            local comps = v[2]
            for i = 1, 12 do
                wf64(comps[i] or 0)
            end
        elseif tag == "Enum" then
            wbyte(8)
            wstring(v[2])
        end
    end
end

local function wnode(node)
    wstring(node.Class or "")
    wstring(node.Name or "")

    local props = node.Props or {}
    local pkeys = {}
    for k in pairs(props) do
        table.insert(pkeys, k)
    end
    wu32(#pkeys)
    for i = 1, #pkeys do
        local k = pkeys[i]
        wstring(k)
        wval(props[k])
    end

    local attrs = node.Attrs or {}
    local akeys = {}
    for k in pairs(attrs) do
        table.insert(akeys, k)
    end
    wu32(#akeys)
    for i = 1, #akeys do
        local k = akeys[i]
        wstring(k)
        wval(attrs[k])
    end

    local children = node.Children or {}
    wu32(#children)
    for i = 1, #children do
        wnode(children[i])
    end
end

-- spooky function that turns evil descendants into a table or something
local function serialize(obj)
    proc = proc + 1

    if proc - pcount >= 15 or proc == total then
        print(proc .. "/" .. total)
        pcount = proc
    end

    if os.clock() - yield >= yieldInterval then
        task.wait(0.05)
        yield = os.clock()
    end

    local data = {
        Class = obj.ClassName,
        Name = scrub(obj.Name),
        Props = {},
        Attrs = {},
        Children = {}
    }

    for i = 1, #properties do
        local prop = properties[i]
        if prop ~= "VisualSource" then
            local ok, val = pcall(read, obj, prop)
            if ok and val ~= nil then
                data.Props[prop] = parsev(val)
            end
        end
    end

    local okattrs, attrs = pcall(readattributes, obj)
    if okattrs and attrs then
        for name, val in pairs(attrs) do
            if name == "VisualSource" then
                data.Attrs[name] = val
            else
                data.Attrs[name] = parsev(val)
            end
        end
    end

    local children = obj:GetChildren()
    for i = 1, #children do
        local child = children[i]
        if not skipped(child) then
            table.insert(data.Children, serialize(child))
        end
    end

    return data
end

local dump = {}
local wc = workspace:GetChildren()

for i = 1, #wc do
    local item = wc[i]
    if not skipped(item) and not item:IsA("Terrain") then
        table.insert(dump, serialize(item))
    end
end

for _, name in savedservices do
    if not blacklistedservices[name] then
        table.insert(dump, serialize(game:GetService(name)))
    end
end

print("encoding")
emit("RBRS")
wbyte(1)
wu32(#dump)
for i = 1, #dump do
    wnode(dump[i])
    if os.clock() - yield >= yieldInterval then
        flushout(true)
        task.wait(0.05)
        yield = os.clock()
    end
end
flushout(true)

if writefile then
    print("saved game, check your exploit's Workspace folder")
-- i think it compiles the retrostudio ui too but idgaf
end
