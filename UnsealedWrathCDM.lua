-- Unsealed Wrath CDM (Paladin, WoW Forever)
--
-- Shows your Unsealed Wrath stacks (and optionally the remaining time) on the
-- seal's icon in a cooldown manager buff bar: EllesmereUI's (ECME_CDMBar_*)
-- or Blizzard's own (BuffIconCooldownViewer).
--
-- Colour: each Unsealed Wrath proc is the "Echo" of one seal. The number is
-- white while that seal is the active one and green while another seal is
-- active (your next hit with it consumes the stacks). Re-checked whenever a
-- seal is activated and after every weapon swing.
--
-- Proc auras cannot be read from Lua on this client, so the numbers are drawn
-- by the client's native AuraContainer (correct in combat). Each proc has a
-- white and a green container; the colour is switched with the alpha of our
-- own layer frames (alpha, unlike show/hide or text colour changes, is safe
-- on frames that parent engine containers, even in combat). Engine buttons
-- never get script handlers: with one, the engine can no longer show or hide
-- them from secret data.
--
-- Placement is by number (UIParent coordinates), never by anchoring to the
-- bar's frames, the way EllesmereUI places its own engine containers.
local _, class = UnitClass("player")
if class ~= "PALADIN" then return end

local ADDON = "Unsealed Wrath CDM"

-- Unsealed Wrath procs: each is the echo of one seal (WoW Forever spell data,
-- db.icy-veins.com/wow-forever/spells/<id>).
local PROC_SEAL = {
    [1311701] = "fury",          -- Echo of Fury
    [1311703] = "command",       -- Echo of Command
    [1311704] = "righteousness", -- Echo of Righteousness
    [1311705] = "justice",       -- Echo of Justice
    [1328198] = "light",         -- Echo of Light
    [1328206] = "wisdom",        -- Echo of Wisdom
}
local PROCS = { 1311701, 1311703, 1311704, 1311705, 1328198, 1328206 }

-- Seal spell IDs by seal (from ForeverSealFocus).
local SEALS = {
    righteousness = { 20154, 21084, 20287, 20288, 20289, 20290, 20291, 20292, 20293 },
    crusader      = { 21082, 20162, 20305, 20306, 20307, 20308 },
    command       = { 20375, 20915, 20918, 20919, 20920 },
    fury          = { 1311649, 1311656, 20163, 20419, 20421, 20422, 20423 },
    justice       = { 20164 },
    light         = { 20165, 20347, 20348, 20349 },
    wisdom        = { 20166, 20356, 20357 },
}
local SEAL_OF = {}           -- spellID -> seal key
for seal, ids in pairs(SEALS) do for _, id in ipairs(ids) do SEAL_OF[id] = seal end end
local SEAL_LABEL = {
    righteousness = "Righteousness", command = "Command", crusader = "Crusader",
    justice = "Justice", light = "Light", wisdom = "Wisdom", fury = "Fury",
}

local BLIZZ_VIEWER = "BuffIconCooldownViewer"
local BLIZZ_KEY = "__blizzard"
local WHITE = { 1, 1, 1 }
local GREEN = { 0.25, 1, 0.25 }
local isSecret = issecretvalue or function() return false end

-- The nine points of the icon a text can sit on.
local POINTS = {
    "TOPLEFT", "TOP", "TOPRIGHT",
    "LEFT", "CENTER", "RIGHT",
    "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT",
}
local POINT_LABEL = {
    TOPLEFT = "Top left", TOP = "Top", TOPRIGHT = "Top right",
    LEFT = "Left", CENTER = "Center", RIGHT = "Right",
    BOTTOMLEFT = "Bottom left", BOTTOM = "Bottom", BOTTOMRIGHT = "Bottom right",
}

local defaults = {
    bar = "buffs",           -- EllesmereUI bar key (ECME_CDMBar_<bar>) or "__blizzard"
    host = "slot",           -- slot: bar geometry | seal: the icon whose spell is a seal
    slot = 1,                -- icon of the row the texts sit on (1 = leftmost)
    spacing = 1,             -- gap between the bar's icons
    countPoint = "TOP", countX = 0, countY = 7, countSize = 19,
    showTimer = false,
    timerPoint = "TOPRIGHT", timerX = 2, timerY = 7, timerSize = 15,
}

local db, holder, preview, panel
local countFont, timerFont, previewCountFont, previewTimerFont
local containers = {}
local counts, timers = {}, {}
local layers = {}            -- procID -> { white = frame, green = frame }
local iconSize = 36          -- size of the icon the texts sit on (UI units)
local activeKey, activeName  -- the active seal
local swings = 0
local lastSig

local function say(msg) print("|cff66ccff" .. ADDON .. ":|r " .. msg) end

local function initDB()
    UnsealedWrathCDMDB = UnsealedWrathCDMDB or {}
    db = UnsealedWrathCDMDB
    -- Settings of earlier builds whose meaning changed: start again once.
    if not db.layoutV4 then
        for _, k in ipairs({ "offX", "offY", "timerGap", "size", "map", "learned",
                             "procMap", "procLearned", "styleV2", "styleV3", "insideV1" }) do
            db[k] = nil
        end
        db.countPoint, db.countX, db.countY = nil, nil, nil
        db.layoutV4 = true
    end
    for k, v in pairs(defaults) do
        if db[k] == nil then db[k] = v end
    end
    if db.host ~= "slot" and db.host ~= "seal" then db.host = "slot" end
end

----------------------------------------------------------------------
-- Colour
----------------------------------------------------------------------
local function isGreen(procID)
    return activeKey ~= nil and PROC_SEAL[procID] ~= nil and PROC_SEAL[procID] ~= activeKey
end

local function recolor()
    for procID, l in pairs(layers) do
        local g = isGreen(procID)
        l.white:SetAlpha(g and 0 or 1)
        l.green:SetAlpha(g and 1 or 0)
    end
end

local function sealKeyFromName(name)
    if type(name) ~= "string" or isSecret(name) then return nil end
    name = name:lower()
    for key in pairs(SEALS) do
        if name:find(key, 1, true) then return key end
    end
    return nil
end

local switchedAt = 0
local function setActiveSeal(name, key)
    key = key or sealKeyFromName(name)
    if not key then return end
    activeName = name
    if key ~= activeKey then
        activeKey = key
        switchedAt = GetTime()
    end
    recolor()
end

local function sealOn(key)
    for _, id in ipairs(SEALS[key] or {}) do
        local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
        if ok and aura ~= nil then return true end
    end
    return false
end

-- The seal on you: a lookup by spell ID still answers whether a seal aura is
-- there (its data may be secret). The known seal is kept while it is still
-- on, a fresh cast is trusted for a second, and an empty answer never clears
-- the seal.
local function readActiveSeal()
    if activeKey and sealOn(activeKey) then return end
    if activeKey and GetTime() - switchedAt < 1 then return end
    for key, ids in pairs(SEALS) do
        for _, id in ipairs(ids) do
            local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
            if ok and aura ~= nil then
                setActiveSeal(C_Spell.GetSpellName(id) or key, key)
                return
            end
        end
    end
end

local function onCast(spellID)
    if not spellID or isSecret(spellID) then return end
    local key = SEAL_OF[spellID]
    local name = C_Spell.GetSpellName(spellID)
    if not key and type(name) == "string" and name:find("^Seal of ") then key = sealKeyFromName(name) end
    if key then setActiveSeal(name or key, key) end
end

local function onSwing()
    readActiveSeal()
    recolor()
end

----------------------------------------------------------------------
-- Fonts: EllesmereUI's CDM font and icon-text outline when available
----------------------------------------------------------------------
local function setFont(fontObj, size)
    local E = EllesmereUI
    local path = E and E.GetFontPath and E.GetFontPath("cdm")
    local flag = E and E.GetIconTextOutlineFlag and E.GetIconTextOutlineFlag("cdm")
    if not path then path, flag = STANDARD_TEXT_FONT, "OUTLINE" end
    if not pcall(fontObj.SetFont, fontObj, path, size, flag or "OUTLINE") then
        fontObj:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE")
        flag = "OUTLINE"
    end
    if flag == "" then
        fontObj:SetShadowColor(0, 0, 0, 1)
        fontObj:SetShadowOffset(1, -1)
    else
        fontObj:SetShadowOffset(0, 0)
    end
end

----------------------------------------------------------------------
-- Texts (engine buttons are 72 units, scaled to the icon's size)
----------------------------------------------------------------------
local function scale() return iconSize / 72 end

local function placeText(fs, parent, point, x, y, k)
    fs:ClearAllPoints()
    fs:SetPoint(point, parent, point, x / k, y / k)
    local h = point:find("LEFT") and "LEFT" or (point:find("RIGHT") and "RIGHT" or "CENTER")
    fs:SetJustifyH(h)
end

local function layoutTexts()
    local k = scale()
    for _, fs in ipairs(counts) do
        pcall(placeText, fs, fs:GetParent(), db.countPoint, db.countX, db.countY, k)
    end
    for _, fs in ipairs(timers) do
        pcall(function()
            placeText(fs, fs:GetParent(), db.timerPoint, db.timerX, db.timerY, k)
            fs:SetAlpha(db.showTimer and 1 or 0)
        end)
    end
    if preview then
        placeText(preview.count, preview, db.countPoint, db.countX, db.countY, 1)
        placeText(preview.timer, preview, db.timerPoint, db.timerX, db.timerY, 1)
        preview.timer:SetShown(db.showTimer)
    end
end

local function applySize()
    local k = scale()
    -- Engine containers do not inherit the parent's scale: scale each one.
    for _, c in ipairs(containers) do pcall(c.SetScale, c, k) end
    setFont(countFont, db.countSize / k)
    setFont(timerFont, db.timerSize / k)
    setFont(previewCountFont, db.countSize)
    setFont(previewTimerFont, db.timerSize)
    layoutTexts()
end

local function styleButton(button, color)
    button:SetSize(72, 72)
    button:EnableMouse(false)
    -- The engine wants an icon; it stays invisible, only the texts are drawn.
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    icon:SetAlpha(0)
    button:SetIcon(icon)

    local count = button:CreateFontString(nil, "OVERLAY")
    count:SetFontObject(countFont)
    count:SetTextColor(color[1], color[2], color[3])
    count:SetPoint("CENTER")
    button:SetApplicationCount(count, { formatter = C_StringUtil.CreateAbbreviatedNumberFormatter() })
    counts[#counts + 1] = count

    local timer = button:CreateFontString(nil, "OVERLAY")
    timer:SetFontObject(timerFont)
    timer:SetTextColor(1, 1, 1)
    timer:SetPoint("CENTER")
    button:SetDurationText(timer)
    timers[#timers + 1] = timer

    layoutTexts()
end

local function build()
    -- Fonts need a face and size before any FontString uses them.
    countFont = CreateFont("UWCDMCount");               setFont(countFont, db.countSize)
    timerFont = CreateFont("UWCDMTimer");               setFont(timerFont, db.timerSize)
    previewCountFont = CreateFont("UWCDMPreviewCount"); setFont(previewCountFont, db.countSize)
    previewTimerFont = CreateFont("UWCDMPreviewTimer"); setFont(previewTimerFont, db.timerSize)

    holder = CreateFrame("Frame", nil, UIParent)
    holder:SetFrameStrata("MEDIUM")
    holder:SetFrameLevel(50)
    holder:SetSize(iconSize, iconSize)

    local built = 0
    for _, procID in ipairs(PROCS) do
        local pair = {}
        local ok, err = pcall(function()
            for name, color in pairs({ white = WHITE, green = GREEN }) do
                local layer = CreateFrame("Frame", nil, holder)
                layer:SetAllPoints(holder)
                pair[name] = layer
                local c = CreateFrame("AuraContainer", nil, layer, "CustomAuraContainerTemplate")
                c:SetEditModePreviewEnabled(false)
                c:SetUnit("player")
                c:SetPoint("TOPLEFT", layer, "TOPLEFT")
                c:AddAuraGroup("unsealed_" .. procID .. "_" .. name, "HELPFUL", {
                    candidateFilters = { includeSpellIDs = { [procID] = true } },
                    maxFrameCount = 1,
                    layout = { elementSpacing = 0 },
                    initializeFrame = function(button)
                        local ok2, err2 = pcall(styleButton, button, color)
                        if not ok2 then say("counter error (" .. procID .. "): " .. tostring(err2)) end
                    end,
                })
                c:SetEnabled(true)
                containers[#containers + 1] = c
            end
        end)
        if ok then
            layers[procID] = pair
            built = built + 1
        else
            say("could not create proc " .. procID .. ": " .. tostring(err))
        end
    end

    -- Static preview, shown while the options window is open.
    preview = CreateFrame("Frame", nil, holder)
    preview:SetAllPoints(holder)
    preview:SetFrameLevel(holder:GetFrameLevel() + 10)
    preview.box = preview:CreateTexture(nil, "BACKGROUND")
    preview.box:SetAllPoints()
    preview.box:SetColorTexture(1, 0.82, 0, 0.15)
    preview.count = preview:CreateFontString(nil, "OVERLAY")
    preview.count:SetFontObject(previewCountFont)
    preview.count:SetText("3")
    preview.timer = preview:CreateFontString(nil, "OVERLAY")
    preview.timer:SetFontObject(previewTimerFont)
    preview.timer:SetTextColor(1, 1, 1)
    preview.timer:SetText("12")
    preview:Hide()

    applySize()
    recolor()
    return built
end

----------------------------------------------------------------------
-- Finding the seal's icon
----------------------------------------------------------------------
local function rect(f)
    local l, r, t, b = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
    if not (l and r and t and b) then return nil end
    local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return l * k, r * k, t * k, b * k
end

local function barFrame()
    if db.bar ~= BLIZZ_KEY then
        local f = _G["ECME_CDMBar_" .. db.bar]
        if f and f:IsVisible() then return f end
    end
    return _G[BLIZZ_VIEWER]
end

local function collect(f, depth, out, within)
    for _, c in ipairs({ f:GetChildren() }) do
        if c ~= holder and c:IsShown() then
            local w, h = c:GetWidth(), c:GetHeight()
            if w >= 12 and h >= 12 and w <= 120 and h <= 120 then
                local ok = true
                if within then
                    local l, r, t, b = rect(c)
                    ok = l and l >= within[1] - 2 and r <= within[2] + 2
                        and t <= within[3] + 2 and b >= within[4] - 2
                end
                if ok then out[#out + 1] = c end
            elseif depth > 1 then
                collect(c, depth - 1, out, within)
            end
        end
    end
end

local function candidates(bar)
    local list = {}
    collect(bar, 3, list)
    local viewer = _G[BLIZZ_VIEWER]
    if viewer and viewer ~= bar then
        local l, r, t, b = rect(bar)
        if l then collect(viewer, 2, list, { l, r, t, b }) end
    end
    return list
end

local function spellOfItem(frame)
    local id = frame.cooldownID
    if type(id) ~= "number" or isSecret(id) then return nil end
    local gci = C_CooldownViewer and C_CooldownViewer.GetCooldownViewerCooldownInfo
    local info = gci and gci(id)
    if not info then return nil end
    return info.spellID, info.overrideSpellID
end

-- Left, top and size of the icon the texts sit on.
local function target(bar)
    if db.host == "seal" then
        for _, c in ipairs(candidates(bar)) do
            local a, b = spellOfItem(c)
            if (a and SEAL_OF[a]) or (b and SEAL_OF[b]) then
                local l, r, t = rect(c)
                if l then return l, t, r - l end
            end
        end
    end
    -- Geometry: one row of square icons as tall as the bar, from its left edge.
    local l, _, t, b = rect(bar)
    if not l then return nil end
    local h = t - b
    return l + (db.slot - 1) * (h + db.spacing), t, h
end

local function follow()
    if not holder then return end
    local bar = barFrame()
    if not bar then holder:Hide() return end
    local ok, x, y, size = pcall(target, bar)
    if not ok or not x or not size or size < 4 then holder:Hide() return end
    if math.abs(size - iconSize) > 0.5 then
        iconSize = size
        holder:SetSize(size, size)
        applySize()
        lastSig = nil
    end
    local sig = string.format("%.1f|%.1f", x, y)
    if sig ~= lastSig then
        lastSig = sig
        holder:ClearAllPoints()
        holder:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
    end
    holder:Show()
end

local function refresh()
    lastSig = nil
    applySize()
    follow()
end

----------------------------------------------------------------------
-- Options window
----------------------------------------------------------------------
local widgets = {}

local function ellesmereBars()
    local out = {}
    for name, v in pairs(_G) do
        if type(name) == "string" and type(v) == "table" then
            local key = name:match("^ECME_CDMBar_(.+)$")
            if key then out[#out + 1] = key end
        end
    end
    table.sort(out)
    out[#out + 1] = BLIZZ_KEY
    return out
end

local function barLabel(key)
    if key == BLIZZ_KEY then return "Blizzard Cooldown Manager" end
    return "EllesmereUI: " .. key
end

local function header(parent, x, y, text, width)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetText(text)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 0.82, 0, 0.35)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", x, y - 20)
    line:SetWidth(width or 400)
    return fs
end

local function label(parent, x, y, text, template)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetText(text)
    return fs
end

-- Compact slider row: label, slider, value, - and + buttons.
local function slider(parent, x, y, text, key, minV, maxV, step, sliderWidth)
    label(parent, x, y - 2, text)
    local s = CreateFrame("Slider", nil, parent)
    s:SetOrientation("HORIZONTAL")
    s:SetSize(sliderWidth or 120, 14)
    s:SetPoint("TOPLEFT", x + 70, y - 2)
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(step)
    s:SetObeyStepOnDrag(true)
    local bg = s:CreateTexture(nil, "BACKGROUND")
    bg:SetPoint("LEFT"); bg:SetPoint("RIGHT"); bg:SetHeight(4)
    bg:SetColorTexture(0.25, 0.25, 0.25, 1)
    s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")

    local val = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    val:SetPoint("LEFT", s, "RIGHT", 8, 0)
    val:SetWidth(28)
    val:SetJustifyH("RIGHT")

    local function set(v)
        v = math.max(minV, math.min(maxV, v))
        v = math.floor(v / step + 0.5) * step
        db[key] = v
        val:SetText(tostring(v))
        if s:GetValue() ~= v then s:SetValue(v) end
        refresh()
    end
    s:SetScript("OnValueChanged", function(_, v, user) if user then set(v) end end)

    local minus = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    minus:SetSize(20, 18)
    minus:SetPoint("LEFT", val, "RIGHT", 6, 0)
    minus:SetText("-")
    minus:SetScript("OnClick", function() set(db[key] - step) end)
    local plus = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    plus:SetSize(20, 18)
    plus:SetPoint("LEFT", minus, "RIGHT", 2, 0)
    plus:SetText("+")
    plus:SetScript("OnClick", function() set(db[key] + step) end)

    s.Sync = function() s:SetValue(db[key]); val:SetText(tostring(db[key])) end
    widgets[#widgets + 1] = s
    return s
end

-- Cycle button, used where the dropdown template is missing.
local function cycle(parent, x, y, getList, getText, key, width)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width or 230, 22)
    b:SetPoint("TOPLEFT", x, y)
    b.Sync = function() b:SetText(getText(db[key])) end
    b:SetScript("OnClick", function()
        local list = getList()
        local idx = 1
        for i, v in ipairs(list) do if v == db[key] then idx = i break end end
        db[key] = list[idx % #list + 1]
        b.Sync()
        refresh()
    end)
    widgets[#widgets + 1] = b
    return b
end

local function dropdown(parent, x, y, getList, getText, key, width)
    local ok, dd = pcall(CreateFrame, "DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    if not ok or not dd or not dd.SetupMenu then
        return cycle(parent, x, y, getList, getText, key, width)
    end
    dd:SetWidth(width or 230)
    dd:SetPoint("TOPLEFT", x, y)
    dd:SetupMenu(function(_, root)
        for _, v in ipairs(getList()) do
            root:CreateRadio(getText(v),
                function() return db[key] == v end,
                function() db[key] = v; refresh() end)
        end
    end)
    dd.Sync = function() dd:GenerateMenu() end
    widgets[#widgets + 1] = dd
    return dd
end

local function checkbox(parent, x, y, text, key)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetPoint("TOPLEFT", x, y)
    cb:SetSize(24, 24)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fs:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    fs:SetText(text)
    cb:SetScript("OnClick", function(self)
        db[key] = self:GetChecked() and true or false
        refresh()
    end)
    cb.Sync = function() cb:SetChecked(db[key] and true or false) end
    widgets[#widgets + 1] = cb
    return cb
end

-- 3x3 grid of the icon's points; the chosen one is highlighted.
local function pointGrid(parent, x, y, key)
    local CELL, GAP = 20, 3
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetPoint("TOPLEFT", x, y)
    frame:SetSize(3 * CELL + 2 * GAP + 8, 3 * CELL + 2 * GAP + 8)
    local bg = frame:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.45)
    local cells = {}
    for i, point in ipairs(POINTS) do
        local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
        local b = CreateFrame("Button", nil, frame)
        b:SetSize(CELL, CELL)
        b:SetPoint("TOPLEFT", 4 + col * (CELL + GAP), -4 - row * (CELL + GAP))
        b.tex = b:CreateTexture(nil, "ARTWORK")
        b.tex:SetAllPoints()
        b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        b:SetScript("OnClick", function()
            db[key] = point
            frame.Sync()
            refresh()
        end)
        b:SetScript("OnEnter", function()
            GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
            GameTooltip:SetText(POINT_LABEL[point])
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        cells[point] = b
    end
    frame.Sync = function()
        for point, b in pairs(cells) do
            if db[key] == point then
                b.tex:SetColorTexture(1, 0.82, 0, 1)
            else
                b.tex:SetColorTexture(0.35, 0.35, 0.35, 1)
            end
        end
    end
    widgets[#widgets + 1] = frame
    return frame
end

local previewGreen = false
local function syncPanel()
    for _, w in ipairs(widgets) do w.Sync() end
end

local function setPreviewColor()
    local c = previewGreen and GREEN or WHITE
    preview.count:SetTextColor(c[1], c[2], c[3])
end

local function buildPanel()
    local W = 440
    panel = CreateFrame("Frame", "UnsealedWrathCDMOptions", UIParent, "BasicFrameTemplateWithInset")
    panel:SetSize(W, 520)
    panel:SetPoint("CENTER")
    panel:SetFrameStrata("DIALOG")
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", panel.StartMoving)
    panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
    panel:SetClampedToScreen(true)
    tinsert(UISpecialFrames, "UnsealedWrathCDMOptions") -- Esc closes it
    if panel.TitleText then panel.TitleText:SetText(ADDON) end

    local X = 18
    -- Anchor
    local y = -34
    header(panel, X, y, "Anchor", W - 2 * X)
    y = y - 32
    label(panel, X, y - 4, "Bar")
    dropdown(panel, X + 70, y, ellesmereBars, barLabel, "bar", 250)
    y = y - 30
    label(panel, X, y - 4, "Find icon")
    dropdown(panel, X + 70, y, function() return { "slot", "seal" } end,
        function(v) return v == "seal" and "By the seal's spell" or "By position in the bar" end, "host", 250)
    y = y - 32
    slider(panel, X, y, "Icon #", "slot", 1, 12, 1, 200)
    y = y - 26
    slider(panel, X, y, "Spacing", "spacing", 0, 12, 1, 200)

    -- Stacks
    y = y - 34
    header(panel, X, y, "Stacks", W - 2 * X)
    y = y - 30
    pointGrid(panel, X, y, "countPoint")
    local sx = X + 86
    slider(panel, sx, y, "Size", "countSize", 8, 48, 1)
    slider(panel, sx, y - 26, "X offset", "countX", -40, 40, 1)
    slider(panel, sx, y - 52, "Y offset", "countY", -40, 40, 1)

    -- Timer
    y = y - 92
    header(panel, X, y, "Timer", W - 2 * X)
    checkbox(panel, X + 70, y + 3, "Show", "showTimer")
    y = y - 30
    pointGrid(panel, X, y, "timerPoint")
    slider(panel, sx, y, "Size", "timerSize", 8, 48, 1)
    slider(panel, sx, y - 26, "X offset", "timerX", -40, 40, 1)
    slider(panel, sx, y - 52, "Y offset", "timerY", -40, 40, 1)

    -- Bottom row
    local colorBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    colorBtn:SetSize(150, 22)
    colorBtn:SetPoint("BOTTOMLEFT", 16, 40)
    colorBtn:SetText("Preview: green")
    colorBtn:SetScript("OnClick", function()
        previewGreen = not previewGreen
        setPreviewColor()
        colorBtn:SetText(previewGreen and "Preview: white" or "Preview: green")
    end)

    local reset = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    reset:SetSize(150, 22)
    reset:SetPoint("BOTTOMRIGHT", -16, 40)
    reset:SetText("Reset to defaults")
    reset:SetScript("OnClick", function()
        for k, v in pairs(defaults) do db[k] = v end
        syncPanel()
        refresh()
    end)

    local note = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    note:SetPoint("BOTTOM", 0, 16)
    note:SetWidth(W - 40)
    note:SetText("While this window is open, a sample \"3\" / \"12\" shows on the icon.")

    panel:SetScript("OnShow", function()
        syncPanel()
        previewGreen = false
        setPreviewColor()
        colorBtn:SetText("Preview: green")
        preview:Show()
        refresh()
    end)
    panel:SetScript("OnHide", function() preview:Hide() end)
    panel:Hide()
end

local function openPanel()
    if not panel then buildPanel() end
    panel:Show()
end

-- Entry in the game's AddOns options, with a button to the window.
local function registerSettings()
    if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
    local canvas = CreateFrame("Frame")
    local t = canvas:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    t:SetPoint("TOPLEFT", 16, -16)
    t:SetText(ADDON)
    local b = CreateFrame("Button", nil, canvas, "UIPanelButtonTemplate")
    b:SetSize(200, 24)
    b:SetPoint("TOPLEFT", 16, -50)
    b:SetText("Open settings")
    b:SetScript("OnClick", function()
        if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
        openPanel()
    end)
    local cat = Settings.RegisterCanvasLayoutCategory(canvas, ADDON)
    Settings.RegisterAddOnCategory(cat)
end

----------------------------------------------------------------------
-- Commands
----------------------------------------------------------------------
local function slash(msg)
    local cmd = strsplit(" ", (msg or ""):lower(), 2)
    if cmd == "" or cmd == "config" or cmd == "options" then
        if not holder then say("not fully loaded (see the message shown on /reload).") return end
        openPanel()
    elseif cmd == "status" then
        readActiveSeal()
        say(string.format("active seal: %s | swings seen: %d", SEAL_LABEL[activeKey or ""] or "unknown", swings))
        for _, id in ipairs(PROCS) do
            say(string.format("  Echo of %s (%d): %s when up", SEAL_LABEL[PROC_SEAL[id]] or "?", id,
                isGreen(id) and "green" or "white"))
        end
    elseif cmd == "debug" then
        local bar = barFrame()
        say("bar: " .. (bar and (bar:GetName() or "?") or "not found") .. " (selected: " .. barLabel(db.bar) .. ")")
        if bar then
            local ok, x, y, size = pcall(target, bar)
            say(ok and x and string.format("icon: left=%d top=%d size=%d (%s, icon %d)", x, y, size, db.host, db.slot)
                or ("no icon: " .. tostring(x)))
        end
    else
        say("/uw opens the settings | /uw status | /uw debug")
    end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_LOGIN" then
        -- Commands first, so they exist even if building fails.
        SLASH_UNSEALEDWRATHCDM1, SLASH_UNSEALEDWRATHCDM2 = "/uw", "/unsealedwrath"
        SlashCmdList.UNSEALEDWRATHCDM = slash
        local ok, err = pcall(initDB)
        if not ok then say("settings error: " .. tostring(err)) return end
        local ok2, built = pcall(build)
        if not ok2 then say("build error: " .. tostring(built)) return end
        pcall(registerSettings)
        say("loaded (" .. tostring(built) .. "/" .. #PROCS .. " procs). Type /uw for settings.")
        ev:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
        ev:RegisterUnitEvent("UNIT_AURA", "player")
        ev:RegisterEvent("PLAYER_REGEN_ENABLED")
        ev:RegisterEvent("PLAYER_ENTERING_WORLD")
        pcall(ev.RegisterEvent, ev, "PLAYER_SWING")   -- WoW Forever: (duration, swingType)
        readActiveSeal()
        recolor()
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        local _, _, spellID = ...
        onCast(spellID)
    elseif event == "PLAYER_SWING" then
        local _, swingType = ...
        if isSecret(swingType) then return end
        local MH = Enum and Enum.PlayerSwingType and Enum.PlayerSwingType.MainHand
        if MH == nil or swingType == nil or swingType == MH then
            swings = swings + 1
            onSwing()
        end
    else
        readActiveSeal()
    end
end)

local acc = 0
ev:SetScript("OnUpdate", function(_, elapsed)
    if not db or not holder then return end
    acc = acc + elapsed
    if acc < 0.1 then return end
    acc = 0
    follow()
end)
