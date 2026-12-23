-- WhoNeed - by GG Forge
-- Cómo se ve cada tirada, al estilo de la ventana de tirada del propio juego:
--   - una barra fina pegada debajo de esa ventana ("Brakka gana 87", o cuántos
--     han elegido qué mientras se decide);
--   - con un clic en la barra (o al pasar el ratón, si se elige), una lista
--     desplegable con cada jugador: su elección, su número, su clase y si era
--     para su especialización principal o secundaria.
-- Solo se ancla a la ventana del juego: nunca la mueve ni la tapa, así que no
-- choca con otros addons ni deja zonas donde no se pueda hacer clic. Cuando la
-- ventana del juego se cierra (ya elegiste, o se acabó), el objeto pasa a una
-- columna propia que se puede mover. Todo se crea con la primera tirada.
local ADDON, ns = ...
local L = ns.L
local STATE = ns.STATE

local WIDTH = 277     -- ancho de la ventana de tirada del juego
local BAR = 20
local ROW = 16
local HEAD = 22       -- fila con el objeto, solo en la columna propia
local LOOT_FRAMES = 4 -- GroupLootFrame1..4

local ATLAS = {
    [STATE.NEED] = "lootroll-toast-icon-need-up",
    [STATE.OFFSPEC] = "lootroll-toast-icon-need-up",
    [STATE.TRANSMOG] = "lootroll-toast-icon-transmog-up",
    [STATE.GREED] = "lootroll-toast-icon-greed-up",
    [STATE.PASS] = "lootroll-toast-icon-pass-up",
}
local LABEL = {
    [STATE.NEED] = L.MAINSPEC,
    [STATE.OFFSPEC] = L.OFFSPEC,
    [STATE.TRANSMOG] = L.TRANSMOG,
    [STATE.GREED] = L.GREED,
    [STATE.PASS] = L.PASS,
}
-- Orden de la lista: el ganador arriba y luego por elección y número.
local ORDER = {
    [STATE.NEED] = 1, [STATE.OFFSPEC] = 2, [STATE.TRANSMOG] = 3,
    [STATE.GREED] = 4, [STATE.NOROLL] = 5, [STATE.PASS] = 6,
}
local CHECK = "Interface\\RaidFrame\\ReadyCheck-Ready"
local CLASS_ICONS = "Interface\\TargetingFrame\\UI-Classes-Circles"

local DEFAULT_POS = { "BOTTOM", "BOTTOM", 330, 220 }

local panel, handle
local blocks = {}
local open = {} -- clave del objeto -> lista desplegada
local unlocked = false

------------------------------------------------------------------------
-- Textos (funciones puras: los tests las usan sin dibujar nada)
------------------------------------------------------------------------

local function Icon(state, size)
    local atlas = ATLAS[state]
    if not atlas then return "" end
    size = size or 14
    return ("|A:%s:%d:%d|a"):format(atlas, size, size)
end

function ns.ClassColor(class)
    local colors = (CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS)
    local c = class and colors and colors[class]
    return c and c.colorStr
end

local function Colored(p)
    local color = ns.ClassColor(p.class)
    return color and ("|c" .. color .. p.name .. "|r") or p.name
end

-- Los jugadores en el orden de la lista.
function ns.Rows(d)
    local rows = {}
    for i, p in ipairs(d.players) do rows[i] = p end
    table.sort(rows, function(a, b)
        if a.isWinner ~= b.isWinner then return a.isWinner end
        local oa, ob = ORDER[a.state] or 5, ORDER[b.state] or 5
        if oa ~= ob then return oa < ob end
        if (a.roll or -1) ~= (b.roll or -1) then return (a.roll or -1) > (b.roll or -1) end
        return a.name < b.name
    end)
    return rows
end

-- Lo que dice la barra: quién gana, o cuántos han elegido qué.
function ns.BarText(d)
    if d.winner then
        local text = Icon(d.winner.state) .. " " .. L.WINS:format(Colored(d.winner))
        if d.winner.roll then text = text .. " |cffffffff" .. d.winner.roll .. "|r" end
        return text
    end
    if d.allPassed then return "|cff999999" .. L.ALL_PASSED .. "|r" end
    local count, waiting = {}, 0
    for _, p in ipairs(d.players) do
        if p.state == nil or p.state == STATE.NOROLL then
            waiting = waiting + 1
        else
            local s = p.state == STATE.OFFSPEC and STATE.NEED or p.state
            count[s] = (count[s] or 0) + 1
        end
    end
    local parts = {}
    for _, s in ipairs({ STATE.NEED, STATE.TRANSMOG, STATE.GREED, STATE.PASS }) do
        if count[s] then parts[#parts + 1] = Icon(s) .. " " .. count[s] end
    end
    if waiting > 0 then parts[#parts + 1] = "|cff999999" .. L.LEFT:format(waiting) .. "|r" end
    return table.concat(parts, "   ")
end

-- La etiqueta gris de la derecha de cada fila.
function ns.RowLabel(p)
    if p.state == nil or p.state == STATE.NOROLL then return L.CHOOSING end
    return LABEL[p.state] or ""
end

local function ItemIcon(link)
    local id = link and tonumber(link:match("item:(%d+)"))
    local icon = id and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)
    return icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end

------------------------------------------------------------------------
-- Marcos
------------------------------------------------------------------------

local function Backdrop(f, alpha)
    if not f.SetBackdrop then return end
    f:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 10,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    f:SetBackdropColor(0.05, 0.05, 0.05, alpha or 0.9)
    f:SetBackdropBorderColor(0.6, 0.5, 0.3, 0.9) -- dorado apagado, como el juego
end

local function SetIcon(tex, state)
    local atlas = ATLAS[state]
    if atlas and tex.SetAtlas then
        tex:SetAtlas(atlas)
        tex:Show()
    else
        tex:Hide()
    end
end

local function SetClassIcon(tex, class)
    local coords = CLASS_ICON_TCOORDS and class and CLASS_ICON_TCOORDS[class]
    if coords then
        tex:SetTexture(CLASS_ICONS)
        tex:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
        tex:Show()
    else
        tex:Hide()
    end
end

local function Row(b, i)
    b.rows = b.rows or {}
    if b.rows[i] then return b.rows[i] end
    local r = CreateFrame("Frame", nil, b.list)
    r:SetHeight(ROW)
    r:SetPoint("TOPLEFT", b.list, "TOPLEFT", 4, -3 - (i - 1) * ROW)
    r:SetPoint("RIGHT", b.list, "RIGHT", -4, 0)
    r.choice = r:CreateTexture(nil, "ARTWORK")
    r.choice:SetSize(14, 14)
    r.choice:SetPoint("LEFT", 0, 0)
    r.roll = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.roll:SetWidth(24)
    r.roll:SetJustifyH("RIGHT")
    r.roll:SetPoint("LEFT", r.choice, "RIGHT", 2, 0)
    r.class = r:CreateTexture(nil, "ARTWORK")
    r.class:SetSize(13, 13)
    r.class:SetPoint("LEFT", r.roll, "RIGHT", 5, 0)
    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.name:SetPoint("LEFT", r.class, "RIGHT", 4, 0)
    r.check = r:CreateTexture(nil, "ARTWORK")
    r.check:SetSize(12, 12)
    r.check:SetTexture(CHECK)
    r.check:SetPoint("LEFT", r.name, "RIGHT", 3, 0)
    r.label = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    r.label:SetPoint("RIGHT", 0, 0)
    r.label:SetJustifyH("RIGHT")
    b.rows[i] = r
    return r
end

local function Toggle(b)
    if not b.drop then return end
    open[b.drop.key] = not open[b.drop.key] or nil
    ns.RefreshPanel()
end

local function NewBlock()
    -- La barra es un botón (para abrir la lista); la lista y la cabecera no
    -- recogen el ratón.
    local b = CreateFrame("Button", nil, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    b:SetSize(WIDTH, BAR)
    b:SetFrameStrata("DIALOG")
    b:SetClampedToScreen(true)
    b:RegisterForClicks("LeftButtonUp")
    Backdrop(b)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("LEFT", 8, 0)
    b.text:SetPoint("RIGHT", -20, 0)
    b.text:SetJustifyH("LEFT")
    b.text:SetWordWrap(false)
    b.arrow = b:CreateTexture(nil, "ARTWORK")
    b.arrow:SetSize(14, 14)
    b.arrow:SetPoint("RIGHT", -4, 0)
    b:SetScript("OnClick", Toggle)
    b:SetScript("OnEnter", function(self)
        if ns.db.hoverOpen and self.drop and not open[self.drop.key] then
            self.hovered = true
            Toggle(self)
        end
    end)
    b:SetScript("OnLeave", function(self)
        if self.hovered and self.drop and open[self.drop.key] then
            self.hovered = nil
            Toggle(self)
        end
    end)

    -- Cabecera con el objeto: solo cuando el bloque va en la columna propia.
    b.head = CreateFrame("Frame", nil, b, BackdropTemplateMixin and "BackdropTemplate" or nil)
    b.head:SetHeight(HEAD)
    b.head:SetPoint("BOTTOMLEFT", b, "TOPLEFT", 0, -1)
    b.head:SetPoint("BOTTOMRIGHT", b, "TOPRIGHT", 0, -1)
    Backdrop(b.head)
    b.head.icon = b.head:CreateTexture(nil, "ARTWORK")
    b.head.icon:SetSize(16, 16)
    b.head.icon:SetPoint("LEFT", 5, 0)
    b.head.link = b.head:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.head.link:SetPoint("LEFT", b.head.icon, "RIGHT", 4, 0)
    b.head.link:SetPoint("RIGHT", -5, 0)
    b.head.link:SetJustifyH("LEFT")
    b.head.link:SetWordWrap(false)

    -- Lista desplegable, justo debajo de la barra.
    b.list = CreateFrame("Frame", nil, b, BackdropTemplateMixin and "BackdropTemplate" or nil)
    b.list:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 0, 1)
    b.list:SetPoint("TOPRIGHT", b, "BOTTOMRIGHT", 0, 1)
    Backdrop(b.list, 0.95)
    b.list:Hide()
    return b
end

local function Fill(b, d)
    b.drop = d
    b.text:SetText(ns.BarText(d))
    local isOpen = open[d.key] and #d.players > 0
    b.arrow:SetTexture(isOpen and "Interface\\Buttons\\Arrow-Up-Up" or "Interface\\Buttons\\Arrow-Down-Up")
    b.arrow:SetShown(#d.players > 0)
    b.head.icon:SetTexture(ItemIcon(d.link))
    b.head.link:SetText(d.link or "?")
    if not isOpen then
        b.list:Hide()
        return
    end
    local rows = ns.Rows(d)
    for i, p in ipairs(rows) do
        local r = Row(b, i)
        SetIcon(r.choice, p.state)
        r.roll:SetText(p.roll and tostring(p.roll) or "")
        SetClassIcon(r.class, p.class)
        r.name:SetText(Colored(p))
        r.check:SetShown(p.isWinner)
        r.label:SetText(ns.RowLabel(p))
        r:SetAlpha(p.state == STATE.PASS and 0.55 or 1)
        r:Show()
    end
    for i = #rows + 1, #(b.rows or {}) do b.rows[i]:Hide() end
    b.list:SetHeight(#rows * ROW + 6)
    b.list:Show()
end

------------------------------------------------------------------------
-- Columna propia (para lo que ya no tiene ventana del juego)
------------------------------------------------------------------------

local function Place()
    local pos = ns.db.pos or DEFAULT_POS
    panel:ClearAllPoints()
    panel:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
end

local function CreatePanel()
    panel = CreateFrame("Frame", ADDON .. "Panel", UIParent)
    panel:SetSize(WIDTH, BAR)
    panel:SetFrameStrata("MEDIUM")
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:EnableMouse(false)
    Place()

    -- Barra para arrastrar: solo a la vista mientras se mueve.
    handle = CreateFrame("Button", nil, panel, BackdropTemplateMixin and "BackdropTemplate" or nil)
    handle:SetPoint("BOTTOMLEFT", panel, "TOPLEFT", 0, 2)
    handle:SetPoint("BOTTOMRIGHT", panel, "TOPRIGHT", 0, 2)
    handle:SetHeight(18)
    Backdrop(handle)
    handle.text = handle:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    handle.text:SetPoint("CENTER")
    handle.text:SetText(ADDON .. " - " .. L.MOVING)
    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart", function() panel:StartMoving() end)
    handle:SetScript("OnDragStop", function()
        panel:StopMovingOrSizing()
        local point, _, relPoint, x, y = panel:GetPoint()
        ns.db.pos = { point, relPoint, x, y }
    end)
    ns.Brand.Tip(handle, ADDON, L.MOVING)
    handle:Hide()
    panel:Hide()
end

------------------------------------------------------------------------
-- Qué ventana del juego corresponde a cada objeto
------------------------------------------------------------------------

local function RollLink(rollID)
    local get = GetLootRollItemLink
    if not get then return nil end
    local ok, link = pcall(get, rollID)
    if not ok or ns.Secret(link) or type(link) ~= "string" then return nil end
    return link
end

-- Mismo objeto aunque el enlace traiga distinta información extra.
local function SameItem(a, b)
    if not a or not b then return false end
    return a == b or a:match("item:(%d+)") == b:match("item:(%d+)")
end

-- Devuelve { [objeto] = ventana del juego } para las ventanas abiertas.
local function Attachments(drops)
    local map, used = {}, {}
    local frames = {}
    for i = 1, LOOT_FRAMES do
        local f = _G["GroupLootFrame" .. i]
        if f and f:IsShown() and f.rollID and not ns.Secret(f.rollID) then frames[#frames + 1] = f end
    end
    -- Primero los que ya estaban unidos a una tirada; luego por objeto.
    for _, d in ipairs(drops) do
        for _, f in ipairs(frames) do
            if d.rollID and d.rollID == f.rollID and not used[f] then
                map[d], used[f] = f, true
            end
        end
    end
    for _, d in ipairs(drops) do
        if not map[d] and not d.done then
            for _, f in ipairs(frames) do
                if not used[f] and (not d.rollID or d.rollID == f.rollID) and SameItem(RollLink(f.rollID), d.link) then
                    map[d], used[f] = f, true
                    d.rollID = f.rollID
                    break
                end
            end
        end
    end
    return map
end

------------------------------------------------------------------------
-- Redibujar
------------------------------------------------------------------------

function ns.RefreshPanel()
    local drops = ns.drops
    if not panel then
        if #drops == 0 and not unlocked then return end
        CreatePanel()
    end
    local attached = Attachments(drops)
    local y, loose, used = 0, 0, 0
    for i = #drops, 1, -1 do -- el más nuevo arriba
        local d = drops[i]
        used = used + 1
        local b = blocks[used] or NewBlock()
        blocks[used] = b
        local frame = attached[d]
        b:ClearAllPoints()
        if frame then
            b:SetWidth(frame:GetWidth() or WIDTH)
            b:SetPoint("TOP", frame, "BOTTOM", 0, 1)
            b:SetFrameStrata(frame:GetFrameStrata() or "DIALOG")
            b:SetFrameLevel((frame:GetFrameLevel() or 0) + 5)
            b.head:Hide()
        else
            loose = loose + 1
            b:SetWidth(WIDTH)
            b:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -y - HEAD)
            b:SetFrameStrata("MEDIUM")
            b.head:Show()
        end
        Fill(b, d)
        b:Show()
        if not frame then
            y = y + HEAD + BAR + (b.list:IsShown() and b.list:GetHeight() or 0) + 4
        end
    end
    for i = used + 1, #blocks do blocks[i]:Hide() end
    for key in pairs(open) do
        local alive = false
        for _, d in ipairs(drops) do if d.key == key then alive = true end end
        if not alive then open[key] = nil end
    end
    panel:SetHeight(math.max(y, BAR))
    panel:SetShown(loose > 0 or unlocked)
end

-- La ventana del juego aparece o se va: el bloque se pega a ella o pasa a la columna.
local hooked = false
function ns.HookLootFrames()
    if hooked then return end
    hooked = true
    for i = 1, LOOT_FRAMES do
        local f = _G["GroupLootFrame" .. i]
        if f and f.HookScript then
            f:HookScript("OnShow", function() ns.RefreshPanel() end)
            f:HookScript("OnHide", function() ns.RefreshPanel() end)
        end
    end
end

------------------------------------------------------------------------
-- Mover y fijar
------------------------------------------------------------------------

function ns.IsUnlocked() return unlocked end

-- Abre la lista de un objeto (el ejemplo la enseña abierta).
function ns.OpenList(key)
    open[key] = true
    ns.RefreshPanel()
end

function ns.SetUnlocked(on)
    unlocked = on and true or false
    if not panel then CreatePanel() end
    handle:SetShown(unlocked)
    if unlocked and #ns.drops == 0 then ns.Sample() end
    if not unlocked then ns.Print(L.LOCKED) end
    ns.RefreshPanel()
end

function ns.ResetPlace()
    ns.db.pos = nil
    if panel then Place() end
    ns.Print(L.PLACE_RESET)
end
