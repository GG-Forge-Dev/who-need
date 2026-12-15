-- WhoNeed - by GG Forge
-- El panel: un bloque por objeto con quién eligió qué y, al acabar, quién ganó.
-- No toca las ventanas de botín del juego (por eso no choca con otros addons
-- de interfaz) y no recoge el ratón salvo mientras se mueve: nunca deja una
-- zona de la pantalla donde no se pueda hacer clic ni girar la cámara.
-- Se crea con la primera tirada y solo se ve mientras hay tiradas.
local ADDON, ns = ...
local L = ns.L
local STATE = ns.STATE

local WIDTH = 300
local ICON_SIZE = 20
local LINE = 14
local PAD = 5

local DICE = "|TInterface\\Buttons\\UI-GroupLoot-Dice-Up:14:14|t"
local COIN = "|TInterface\\Buttons\\UI-GroupLoot-Coin-Up:14:14|t"
local CROSS = "|TInterface\\Buttons\\UI-GroupLoot-Pass-Up:14:14|t"

-- Grupos en el orden en que se enseñan.
local GROUPS = {
    { state = STATE.NEED, label = DICE },
    { state = STATE.OFFSPEC, label = DICE .. L.OFFSPEC .. ":" },
    { state = STATE.TRANSMOG, label = L.TRANSMOG .. ":" },
    { state = STATE.GREED, label = COIN },
    { state = STATE.PASS, label = CROSS },
}

local DEFAULT_POS = { "BOTTOM", "BOTTOM", 330, 220 }

local panel, handle
local blocks = {}
local unlocked = false

------------------------------------------------------------------------
-- Textos (funciones puras: los tests las usan sin dibujar nada)
------------------------------------------------------------------------

local function Colored(p)
    local colors = (CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS)
    local c = p.class and colors and colors[p.class]
    local name = p.name
    if c and c.colorStr then name = "|c" .. c.colorStr .. name .. "|r" end
    if p.roll then name = name .. " " .. p.roll end
    return name
end

local function ByRoll(a, b)
    if (a.roll or -1) ~= (b.roll or -1) then return (a.roll or -1) > (b.roll or -1) end
    return a.name < b.name
end

-- Línea con las elecciones ("🎲 Brakka 87, Mira 63   🪙 Grimtusk 42   ✖ 1")
-- y línea con quién falta por elegir (vacía si ya está decidido).
function ns.Summary(d)
    local byState, waiting = {}, {}
    for _, p in ipairs(d.players) do
        if p.state == STATE.NOROLL or p.state == nil then
            waiting[#waiting + 1] = Colored(p)
        else
            byState[p.state] = byState[p.state] or {}
            table.insert(byState[p.state], p)
        end
    end
    local parts = {}
    for _, g in ipairs(GROUPS) do
        local list = byState[g.state]
        if list then
            table.sort(list, ByRoll)
            if g.state == STATE.PASS and not ns.db.passNames then
                parts[#parts + 1] = g.label .. " " .. #list
            else
                local names = {}
                for i, p in ipairs(list) do names[i] = Colored(p) end
                parts[#parts + 1] = g.label .. " " .. table.concat(names, ", ")
            end
        end
    end
    local choices = table.concat(parts, "   ")
    local rest = ""
    if not d.done and #waiting > 0 then
        rest = "|cff999999" .. L.WAITING .. "|r " .. table.concat(waiting, ", ")
    end
    return choices, rest
end

-- Lo que va a la derecha del objeto: quién gana, o cuántos han elegido.
function ns.Status(d)
    if d.winner then return "|cff40ff40" .. L.WINS:format(d.winner.name) .. "|r" end
    if d.allPassed then return "|cff999999" .. L.ALL_PASSED .. "|r" end
    local chosen = 0
    for _, p in ipairs(d.players) do
        if p.state ~= nil and p.state ~= STATE.NOROLL then chosen = chosen + 1 end
    end
    return chosen .. "/" .. #d.players
end

local function ItemIcon(link)
    local id = link and tonumber(link:match("item:(%d+)"))
    local icon = id and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)
    return icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end

------------------------------------------------------------------------
-- Marcos
------------------------------------------------------------------------

local function Backdrop(f)
    if not f.SetBackdrop then return end
    f:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 10,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    f:SetBackdropColor(0, 0, 0, 0.75)
    f:SetBackdropBorderColor(0.5, 0.5, 0.5, 0.8)
end

local function Place()
    local pos = ns.db.pos or DEFAULT_POS
    panel:ClearAllPoints()
    panel:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
end

local function CreatePanel()
    panel = CreateFrame("Frame", ADDON .. "Panel", UIParent)
    panel:SetSize(WIDTH, ICON_SIZE)
    panel:SetFrameStrata("MEDIUM")
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:EnableMouse(false)
    Place()

    -- Barra para arrastrar: solo existe a la vista mientras se mueve.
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
    handle:Hide()
    panel:Hide()
end

local function Block(i)
    if blocks[i] then return blocks[i] end
    local b = CreateFrame("Frame", nil, panel, BackdropTemplateMixin and "BackdropTemplate" or nil)
    b:SetWidth(WIDTH)
    Backdrop(b)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(ICON_SIZE, ICON_SIZE)
    b.icon:SetPoint("TOPLEFT", PAD, -PAD)
    b.status = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.status:SetPoint("TOPRIGHT", -PAD, -PAD - 3)
    b.title = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.title:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 4, -3)
    b.title:SetPoint("RIGHT", b.status, "LEFT", -6, 0)
    b.title:SetJustifyH("LEFT")
    b.title:SetWordWrap(false)
    b.choices = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.choices:SetPoint("TOPLEFT", b.icon, "BOTTOMLEFT", 0, -3)
    b.choices:SetWidth(WIDTH - 2 * PAD)
    b.choices:SetJustifyH("LEFT")
    b.rest = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.rest:SetPoint("TOPLEFT", b.choices, "BOTTOMLEFT", 0, -2)
    b.rest:SetWidth(WIDTH - 2 * PAD)
    b.rest:SetJustifyH("LEFT")
    blocks[i] = b
    return b
end

local function Height(fs)
    if fs:GetText() == "" then return 0 end
    return math.max(LINE, fs:GetStringHeight() or LINE)
end

-- Redibuja: el objeto más nuevo arriba. No hace nada si nunca hubo tiradas.
function ns.RefreshPanel()
    local drops = ns.drops
    if not panel then
        if #drops == 0 and not unlocked then return end
        CreatePanel()
    end
    local y = 0
    local shown = 0
    for i = #drops, 1, -1 do
        local d = drops[i]
        shown = shown + 1
        local b = Block(shown)
        b.icon:SetTexture(ItemIcon(d.link))
        b.title:SetText(d.link or "?")
        b.status:SetText(ns.Status(d))
        local choices, rest = ns.Summary(d)
        b.choices:SetText(choices)
        b.rest:SetText(rest)
        local h = PAD + ICON_SIZE + 3 + Height(b.choices) + (rest ~= "" and Height(b.rest) + 2 or 0) + PAD
        b:SetHeight(h)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -y)
        b:Show()
        y = y + h + 3
    end
    for i = shown + 1, #blocks do blocks[i]:Hide() end
    panel:SetHeight(math.max(y, ICON_SIZE))
    panel:SetShown(shown > 0 or unlocked)
end

------------------------------------------------------------------------
-- Mover y fijar
------------------------------------------------------------------------

function ns.IsUnlocked() return unlocked end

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
