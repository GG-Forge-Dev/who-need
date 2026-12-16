-- WhoNeed - by GG Forge
-- Sigue las tiradas de botín del grupo con el historial de botín del juego
-- (C_LootHistory): quién eligió Necesidad, Codicia o Pasar en cada objeto y,
-- al acabar, quién ganó y con qué número. Solo lee: no toca las ventanas de
-- botín del juego ni tira por nadie.
--
-- Rendimiento: trabaja solo cuando el juego avisa de un cambio en una tirada
-- (LOOT_HISTORY_UPDATE_DROP). Sin OnUpdate; un temporizador suelto por objeto
-- para quitarlo del panel unos segundos después de decidirse.
local _, ns = ...
local L = ns.L

local MAX_DROPS = 4     -- objetos a la vez en el panel
local MAX_PLAYERS = 40  -- una banda entera
local LINGER = 8        -- segundos que se queda un objeto ya decidido

-- Enum.EncounterLootDropRollState, con sus valores por si el cliente no lo trae.
local S = Enum and Enum.EncounterLootDropRollState or {}
local STATE = {
    NEED = S.NeedMainSpec or 0,
    OFFSPEC = S.NeedOffSpec or 1,
    TRANSMOG = S.Transmog or 2,
    GREED = S.Greed or 3,
    NOROLL = S.NoRoll or 4,
    PASS = S.Pass or 5,
}
ns.STATE = STATE

-- Nombre de cada elección, para el chat.
local KIND = {
    [STATE.NEED] = L.NEED,
    [STATE.OFFSPEC] = L.OFFSPEC,
    [STATE.TRANSMOG] = L.TRANSMOG,
    [STATE.GREED] = L.GREED,
}

local drops = {} -- de más antiguo a más nuevo: { key, link, players, done, winner, allPassed }
ns.drops = drops

-- Un valor secreto (en combate o en algunos encuentros) no se puede usar: nil.
local function Plain(v)
    if ns.Secret(v) then return nil end
    return v
end

local function Short(name)
    return Ambiguate and Ambiguate(name, "short") or (name:match("^[^-]+") or name)
end

local function Find(key)
    for i, d in ipairs(drops) do
        if d.key == key then return d, i end
    end
end

-- Quita un objeto (o el más antiguo si no se dice cuál) y redibuja.
local function Remove(d)
    for i, other in ipairs(drops) do
        if other == d then
            table.remove(drops, i)
            if ns.RefreshPanel then ns.RefreshPanel() end
            return
        end
    end
end
ns.RemoveDrop = Remove

-- Sitio para uno más: primero se va el decidido más antiguo, si no el más antiguo.
local function MakeRoom()
    if #drops < MAX_DROPS then return end
    for i, d in ipairs(drops) do
        if d.done then
            table.remove(drops, i)
            return
        end
    end
    table.remove(drops, 1)
end

local function ReadPlayer(r)
    if type(r) ~= "table" or ns.Secret(r) then return nil end
    local name = Plain(r.playerName)
    if type(name) ~= "string" or name == "" then return nil end
    local roll, state, class = Plain(r.roll), Plain(r.state), Plain(r.playerClass)
    return {
        name = Short(name),
        class = type(class) == "string" and class or nil,
        state = type(state) == "number" and state or nil,
        roll = type(roll) == "number" and roll or nil,
        isSelf = Plain(r.isSelf) == true,
        isWinner = Plain(r.isWinner) == true,
    }
end

local function Announce(d)
    if not ns.db.announce or not d.winner or not d.link then return end
    local w = d.winner
    local kind = KIND[w.state] or L.NEED
    if w.roll then
        ns.Print(L.WON:format(w.name, d.link, kind, w.roll))
    else
        ns.Print(L.WON_NOROLL:format(w.name, d.link, kind))
    end
end

-- Guarda lo que dice el juego de un objeto (info = EncounterLootDropInfo).
function ns.ApplyDrop(key, info)
    if type(info) ~= "table" or ns.Secret(info) then return end
    local d = Find(key)
    if not d then
        MakeRoom()
        d = { key = key, players = {} }
        drops[#drops + 1] = d
    end
    local link = Plain(info.itemHyperlink)
    if type(link) == "string" then d.link = link end

    local players = {}
    local rolls = Plain(info.rollInfos)
    if type(rolls) == "table" then
        for _, r in ipairs(rolls) do
            local p = ReadPlayer(r)
            if p then players[#players + 1] = p end
            if #players >= MAX_PLAYERS then break end
        end
    end
    d.players = players

    local winner = ReadPlayer(Plain(info.winner))
    if not winner then
        for _, p in ipairs(players) do
            if p.isWinner then winner = p end
        end
    end
    d.winner = winner
    d.allPassed = Plain(info.allPassed) == true

    if (winner or d.allPassed) and not d.done then
        d.done = true
        Announce(d)
        C_Timer.After(LINGER, function() Remove(d) end)
    end
    if ns.RefreshPanel then ns.RefreshPanel() end
end

-- LOOT_HISTORY_UPDATE_DROP: el juego cambió algo de una tirada.
function ns.OnDropUpdate(encounterID, lootListID)
    if ns.Secret(encounterID) or ns.Secret(lootListID) then return end
    local get = C_LootHistory and C_LootHistory.GetSortedInfoForDrop
    if not get then return end
    local ok, info = pcall(get, encounterID, lootListID)
    if ns.db.debug then ns.Debug(encounterID, lootListID, ok, info) end
    if not ok then return end
    ns.ApplyDrop(tostring(encounterID) .. ":" .. tostring(lootListID), info)
end

-- /whoneed debug: escribe en el chat lo que devuelve el juego, para comprobar
-- en el cliente qué datos llegan y cuándo (solo en inglés: es para pruebas).
local function Show(v)
    if ns.Secret(v) then return "secret" end
    return tostring(v)
end

function ns.Debug(encounterID, lootListID, ok, info)
    if not ok or type(info) ~= "table" then
        ns.Print("debug " .. Show(encounterID) .. ":" .. Show(lootListID) .. " -> " .. Show(info))
        return
    end
    local parts = {}
    local rolls = Plain(info.rollInfos)
    for _, r in ipairs(type(rolls) == "table" and rolls or {}) do
        parts[#parts + 1] = Show(r.playerName) .. "=" .. Show(r.state) .. "/" .. Show(r.roll)
    end
    ns.Print(("debug %s:%s %s winner=%s allPassed=%s [%s]"):format(Show(encounterID), Show(lootListID),
        Show(info.itemHyperlink), Show(type(info.winner) == "table" and info.winner.playerName),
        Show(info.allPassed), table.concat(parts, " ")))
end

function ns.ClearDrops()
    wipe(drops)
    if ns.RefreshPanel then ns.RefreshPanel() end
end

------------------------------------------------------------------------
-- Ejemplo (/whoneed test): dos objetos inventados para ver y colocar el panel.
------------------------------------------------------------------------

local SAMPLE = {
    { "Brakka", "WARRIOR", STATE.NEED, 87 },
    { "Mira", "MAGE", STATE.NEED, 63 },
    { "Grimtusk", "SHAMAN", STATE.GREED, 42 },
    { "Eloween", "PRIEST", STATE.PASS },
}

-- step 1: dos han elegido; step 2: todos han elegido y ganó el primero.
local function SampleInfo(step, item)
    local rolls = {}
    for i, s in ipairs(SAMPLE) do
        local chosen = step > 1 or i <= 2
        rolls[#rolls + 1] = {
            playerName = s[1],
            playerClass = s[2],
            state = chosen and s[3] or STATE.NOROLL,
            roll = step > 1 and s[4] or nil,
            isWinner = step > 1 and i == 1,
        }
    end
    return {
        itemHyperlink = "|cffa335ee|Hitem:" .. item .. "::::::::60:::::|h[" .. L.SAMPLE_ITEM .. "]|h|r",
        rollInfos = rolls,
        winner = step > 1 and rolls[1] or nil,
    }
end

-- El ejemplo no escribe en el chat.
local function Quiet(key, info)
    local saved = ns.db.announce
    ns.db.announce = false
    ns.ApplyDrop(key, info)
    ns.db.announce = saved
end

function ns.Sample()
    Quiet("sample:1", SampleInfo(1, 19019))
    Quiet("sample:2", SampleInfo(1, 17182))
    ns.OpenList("sample:1")
    C_Timer.After(4, function()
        if Find("sample:1") then Quiet("sample:1", SampleInfo(2, 19019)) end
    end)
    C_Timer.After(7, function()
        if Find("sample:2") then Quiet("sample:2", SampleInfo(2, 17182)) end
    end)
end
