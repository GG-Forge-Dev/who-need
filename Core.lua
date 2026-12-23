-- WhoNeed - by GG Forge
-- Arranque, ajustes, icono del minimapa y comandos. El seguimiento de las
-- tiradas está en Rolls.lua y el panel en Panel.lua.
--
-- Rendimiento: sin OnUpdate ni temporizadores repetitivos; la ventana de
-- ajustes y el panel se crean la primera vez que hacen falta; solo escucha
-- los eventos del historial de botín.
local ADDON, ns = ...
local L = ns.L
local Brand = ns.Brand

local PREFIX = "|cffe6b84d" .. ADDON .. "|r: "

local db
local frame -- ventana de ajustes (se crea al abrirla por primera vez)

local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. msg)
end
ns.Print = Print

-- En combate y en algunas instancias el cliente da valores "secretos" que un
-- addon no puede comparar ni usar como clave. Esos datos se ignoran.
function ns.Secret(v)
    local check = issecretvalue
    return check ~= nil and check(v)
end

------------------------------------------------------------------------
-- Ajustes: pequeña, movible y se cierra con Escape.
------------------------------------------------------------------------

local function Check(parent, text, key, y, tip)
    local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    c:SetSize(22, 22)
    c:SetPoint("TOPLEFT", 8, y)
    c.label = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    c.label:SetPoint("LEFT", c, "RIGHT", 2, 0)
    c.label:SetText(text)
    c.key = key
    c:SetScript("OnClick", function(self)
        db[self.key] = self:GetChecked() and true or false
        ns.RefreshPanel()
    end)
    Brand.Tip(c, text, tip, c.label)
    return c
end

local function Button(parent, text, x, tip, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(76, 20)
    b:SetPoint("TOPLEFT", x, -84)
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    Brand.Tip(b, function(self) return self:GetText() end, tip)
    return b
end

local function Refresh()
    if not frame or not frame:IsShown() then return end
    for _, c in ipairs(frame.checks) do c:SetChecked(db[c.key]) end
    frame.move:SetText(ns.IsUnlocked() and L.LOCK or L.MOVE)
end
ns.Refresh = Refresh

local function CreateMainFrame()
    local name = ADDON .. "Frame"
    local f = CreateFrame("Frame", name, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(270, 140)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetPoint("CENTER")
    f:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    f:SetBackdropColor(0, 0, 0, 0.85)
    f:SetBackdropBorderColor(0.6, 0.6, 0.6, 0.9)

    local icon = f:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(Brand.MEDIA .. "Icon")
    icon:SetSize(14, 14)
    icon:SetPoint("TOPLEFT", 6, -5)

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    title:SetPoint("LEFT", icon, "RIGHT", 4, 0)
    title:SetText(ADDON)

    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetSize(20, 20)
    close:SetPoint("TOPRIGHT", 1, 1)

    f.checks = {
        Check(f, L.OPT_ANNOUNCE, "announce", -24, L.OPT_ANNOUNCE_TIP),
        Check(f, L.OPT_HOVER, "hoverOpen", -48, L.OPT_HOVER_TIP),
    }
    f.move = Button(f, L.MOVE, 8, L.MOVE_TIP, function()
        ns.SetUnlocked(not ns.IsUnlocked())
        Refresh()
    end)
    Button(f, L.TEST, 96, L.TEST_TIP, function() ns.Sample() end)
    Button(f, L.RESET, 184, L.RESET_TIP, function() ns.ResetPlace() end)

    Brand.AddLogo(f)
    Brand.AddCredit(f)

    f:SetScript("OnShow", Refresh)
    tinsert(UISpecialFrames, name) -- se cierra con Escape
    f:Hide()
    return f
end

local function Toggle()
    frame = frame or CreateMainFrame()
    frame:SetShown(not frame:IsShown())
end
ns.Toggle = Toggle

------------------------------------------------------------------------
-- Icono del minimapa (LibDBIcon: lo recogen los addons que agrupan iconos)
------------------------------------------------------------------------

local function MinimapLibs()
    local stub = _G.LibStub
    if not stub then return nil, nil end
    return stub:GetLibrary("LibDataBroker-1.1", true), stub:GetLibrary("LibDBIcon-1.0", true)
end

local function CreateMinimapIcon()
    local ldb, dbicon = MinimapLibs()
    if not ldb or not dbicon then return end
    local launcher = ldb:NewDataObject(ADDON, {
        type = "launcher",
        text = ADDON,
        icon = Brand.MEDIA .. "Icon",
        OnClick = Toggle,
        OnTooltipShow = function(tip)
            tip:AddLine(ADDON)
            tip:AddLine(L.TIP, 0.8, 0.8, 0.8, true)
            Brand.TooltipLine(tip)
        end,
    })
    dbicon:Register(ADDON, launcher, db.minimap)
end

local function ToggleMinimapIcon()
    local _, dbicon = MinimapLibs()
    if not dbicon then return end
    db.minimap.hide = not db.minimap.hide or nil
    if db.minimap.hide then
        dbicon:Hide(ADDON)
        Print(L.MINIMAP_OFF)
    else
        dbicon:Show(ADDON)
        Print(L.MINIMAP_ON)
    end
end

------------------------------------------------------------------------
-- Eventos: solo ADDON_LOADED al principio; el resto después de cargar.
------------------------------------------------------------------------

local EVENTS = { "LOOT_HISTORY_UPDATE_DROP", "LOOT_HISTORY_CLEAR_HISTORY" }

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self, event, ...)
    if event == "LOOT_HISTORY_UPDATE_DROP" then
        ns.OnDropUpdate(...)
    elseif event == "LOOT_HISTORY_CLEAR_HISTORY" then
        ns.ClearDrops()
    elseif event == "ADDON_LOADED" then
        if ... ~= ADDON then return end
        WhoNeedDB = WhoNeedDB or {}
        db = WhoNeedDB
        db.minimap = db.minimap or {}
        if db.announce == nil then db.announce = true end
        if db.hoverOpen == nil then db.hoverOpen = false end
        db.passNames = nil -- 0.1.0: ya no hace falta, la lista enseña a todos
        ns.db = db
        ns.HookLootFrames()
        CreateMinimapIcon()
        self:UnregisterEvent("ADDON_LOADED")
        for _, e in ipairs(EVENTS) do
            pcall(self.RegisterEvent, self, e) -- por si el cliente no tiene alguno
        end
    end
end)

SLASH_WHONEED1 = "/whoneed"
SlashCmdList.WHONEED = function(msg)
    if not db then return end
    msg = strlower(strtrim(msg or ""))
    if msg == "minimap" then
        ToggleMinimapIcon()
    elseif msg == "move" or msg == "mover" or msg == "lock" then
        ns.SetUnlocked(not ns.IsUnlocked())
        Refresh()
    elseif msg == "test" then
        if not (C_LootHistory and C_LootHistory.GetSortedInfoForDrop) then Print(L.NO_HISTORY) end
        ns.Sample()
    elseif msg == "debug" then
        db.debug = not db.debug or nil
        Print("debug " .. (db.debug and "on" or "off"))
    elseif msg == "reset" then
        ns.ResetPlace()
    elseif msg == "?" or msg == "help" or msg == "ayuda" or msg == "ajuda" then
        Print(L.HELP)
    else
        Toggle()
    end
end
