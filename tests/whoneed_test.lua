-- Tiradas de botín: quién eligió qué, quién ganó, el panel y los ajustes.
local T = {}

local NEED, OFFSPEC, TRANSMOG, GREED, NOROLL, PASS = 0, 1, 2, 3, 4, 5

local function Reset(ns, WOW)
    ns.ClearDrops()
    WOW.advance(60) -- vacía esperas de otros tests
    WOW.loot = {}
    ns.db.announce, ns.db.passNames, ns.db.pos = true, false, nil
    if ns.IsUnlocked() then ns.SetUnlocked(false) end
end

local function Plain(s) return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "#")) end

local function Panel() return _G[ADDON_NAME .. "Panel"] end

local function Count(WOW, text)
    local n = 0
    for _, msg in ipairs(WOW.printed) do
        if msg:find(text, 1, true) then n = n + 1 end
    end
    return n
end

local PARTY = {
    { "Brakka", "WARRIOR", NEED },
    { "Mira", "MAGE", NEED },
    { "Grimtusk", "SHAMAN", GREED },
    { "Eloween", "PRIEST", NOROLL },
}

T["1 sin tiradas no crea el panel"] = function()
    assert(Panel() == nil, "el panel solo se crea con la primera tirada")
end

T["muestra quién eligió qué y quién falta mientras se decide"] = function(ns, WOW)
    Reset(ns, WOW)
    WOW.drop(10, 101, "Espada", PARTY)
    local d = ns.drops[1]
    assert(d and d.link:find("Espada", 1, true), "el objeto está en el panel")
    assert(Panel():IsShown(), "el panel se ve")
    local choices, rest = ns.Summary(d)
    choices, rest = Plain(choices), Plain(rest)
    assert(choices:find("# Brakka, Mira", 1, true), choices)
    assert(choices:find("# Grimtusk", 1, true), choices)
    assert(rest:find("Eloween", 1, true) and rest:find(ns.L.WAITING, 1, true), rest)
    assert(ns.Status(d) == "3/4", ns.Status(d))
    assert(#d.players == 4 and d.players[1].name == "Brakka", "nombre sin reino")
end

T["al acabar dice quién gana, con su tirada, y lo quita a los pocos segundos"] = function(ns, WOW)
    Reset(ns, WOW)
    local before = #WOW.printed
    WOW.drop(10, 102, "Hacha", PARTY)
    WOW.drop(10, 102, "Hacha", {
        { "Brakka", "WARRIOR", NEED, 87 }, { "Mira", "MAGE", NEED, 63 },
        { "Grimtusk", "SHAMAN", GREED, 42 }, { "Eloween", "PRIEST", PASS },
    }, 1)
    local d = ns.drops[1]
    assert(Plain(ns.Status(d)):find("Brakka", 1, true), ns.Status(d))
    local choices, rest = ns.Summary(d)
    assert(Plain(choices):find("Brakka 87, Mira 63", 1, true), Plain(choices))
    assert(rest == "", "decidido: nadie falta")
    assert(#WOW.printed == before + 1, "una línea en el chat")
    local line = WOW.lastPrint()
    assert(line:find("Brakka", 1, true) and line:find("Hacha", 1, true)
        and line:find(ns.L.NEED, 1, true) and line:find("87", 1, true), line)
    -- El juego puede avisar otra vez del mismo objeto: no se repite el mensaje.
    WOW.fire("LOOT_HISTORY_UPDATE_DROP", 10, 102)
    assert(#WOW.printed == before + 1, "el ganador se dice una vez")
    WOW.advance(9)
    assert(#ns.drops == 0, "se quita del panel")
    assert(not Panel():IsShown(), "sin tiradas no se ve")
end

T["sin aviso en el chat si está apagado, y nada si todos pasan"] = function(ns, WOW)
    Reset(ns, WOW)
    ns.db.announce = false
    local before = #WOW.printed
    WOW.drop(10, 103, "Anillo", { { "Brakka", "WARRIOR", NEED, 50 } }, 1)
    assert(#WOW.printed == before, "apagado: no escribe")
    ns.db.announce = true
    WOW.drop(10, 104, "Capa", { { "Brakka", "WARRIOR", PASS }, { "Mira", "MAGE", PASS } }, nil, true)
    assert(#WOW.printed == before, "todos pasaron: no escribe")
    assert(Plain(ns.Status(ns.drops[#ns.drops])) == ns.L.ALL_PASSED)
end

T["secundaria y transfiguración se distinguen; el chat dice cuál ganó"] = function(ns, WOW)
    Reset(ns, WOW)
    WOW.drop(10, 105, "Botas", {
        { "Brakka", "WARRIOR", OFFSPEC, 70 }, { "Mira", "MAGE", TRANSMOG, 20 },
    }, 1)
    local choices = Plain(ns.Summary(ns.drops[1]))
    assert(choices:find(ns.L.OFFSPEC .. ": Brakka 70", 1, true), choices)
    assert(choices:find(ns.L.TRANSMOG .. ": Mira 20", 1, true), choices)
    assert(WOW.lastPrint():find(ns.L.OFFSPEC, 1, true), WOW.lastPrint())
end

T["los que pasan: cuántos, o sus nombres si se pide"] = function(ns, WOW)
    Reset(ns, WOW)
    WOW.drop(10, 106, "Yelmo", {
        { "Brakka", "WARRIOR", NEED }, { "Mira", "MAGE", PASS }, { "Eloween", "PRIEST", PASS },
    })
    local d = ns.drops[1]
    local choices = Plain(ns.Summary(d))
    assert(choices:find("# 2", 1, true) and not choices:find("Mira", 1, true), choices)
    ns.db.passNames = true
    choices = Plain(ns.Summary(d))
    assert(choices:find("Eloween, Mira", 1, true), choices)
end

T["los valores secretos no rompen nada: se ignoran"] = function(ns, WOW)
    Reset(ns, WOW)
    local secret = {}
    issecretvalue = function(v) return v == secret end
    WOW.loot["10:107"] = {
        itemHyperlink = "|cffa335ee|Hitem:107::::::::60:::::|h[Guantes]|h|r",
        rollInfos = { { playerName = secret, state = NEED }, { playerName = "Mira", state = secret, roll = secret } },
        winner = secret,
        allPassed = secret,
    }
    WOW.fire("LOOT_HISTORY_UPDATE_DROP", 10, 107)
    local d = ns.drops[1]
    assert(d and #d.players == 1 and d.players[1].name == "Mira", "solo el jugador legible")
    assert(d.players[1].state == nil and d.players[1].roll == nil)
    assert(not d.done, "sin ganador legible sigue abierto")
    WOW.fire("LOOT_HISTORY_UPDATE_DROP", secret, 107)
    WOW.loot["10:108"] = secret
    WOW.fire("LOOT_HISTORY_UPDATE_DROP", 10, 108)
    assert(#ns.drops == 1, "lo secreto entero se ignora")
    issecretvalue = nil
end

T["como mucho 4 objetos: se va primero el ya decidido"] = function(ns, WOW)
    Reset(ns, WOW)
    WOW.drop(10, 201, "Uno", { { "Brakka", "WARRIOR", NEED } })
    WOW.drop(10, 202, "Dos", { { "Brakka", "WARRIOR", NEED, 5 } }, 1)
    WOW.drop(10, 203, "Tres", { { "Brakka", "WARRIOR", NEED } })
    WOW.drop(10, 204, "Cuatro", { { "Brakka", "WARRIOR", NEED } })
    WOW.drop(10, 205, "Cinco", { { "Brakka", "WARRIOR", NEED } })
    assert(#ns.drops == 4, #ns.drops)
    for _, d in ipairs(ns.drops) do assert(not d.link:find("Dos", 1, true), "se fue el decidido") end
    WOW.drop(10, 206, "Seis", { { "Brakka", "WARRIOR", NEED } })
    assert(#ns.drops == 4 and ns.drops[1].link:find("Tres", 1, true), "luego el más antiguo")
end

T["el panel nunca recoge el ratón salvo mientras se mueve"] = function(ns, WOW)
    Reset(ns, WOW)
    WOW.drop(10, 301, "Escudo", PARTY)
    local panel = Panel()
    local function AnyMouse(f)
        if f.IsMouseEnabled and f:IsMouseEnabled() and f:IsShown() then return true end
        for _, c in ipairs(f.children or {}) do
            if c.kind ~= "Button" or c:IsShown() then
                if AnyMouse(c) then return true end
            end
        end
        return false
    end
    assert(not AnyMouse(panel), "fijado: no bloquea el ratón ni la cámara")
    WOW.slash("/whoneed", "move")
    assert(ns.IsUnlocked(), "modo mover")
    local handle = WOW.find(panel, function(o) return o.kind == "Button" and o:IsShown() end)
    assert(handle and handle.scripts.OnDragStart, "barra para arrastrar")
    handle.scripts.OnDragStart(handle)
    handle.scripts.OnDragStop(handle)
    assert(ns.db.pos, "guarda el sitio")
    WOW.slash("/whoneed", "move")
    assert(not ns.IsUnlocked() and not handle:IsShown(), "fijado otra vez")
    assert(not AnyMouse(panel), "fijado: no bloquea el ratón")
    WOW.slash("/whoneed", "reset")
    assert(ns.db.pos == nil, "vuelve a su sitio")
end

T["borrar el historial vacía el panel"] = function(ns, WOW)
    Reset(ns, WOW)
    WOW.drop(10, 401, "Daga", PARTY)
    WOW.fire("LOOT_HISTORY_CLEAR_HISTORY")
    assert(#ns.drops == 0 and not Panel():IsShown())
end

T["el ejemplo se ve, acaba solo y no escribe en el chat"] = function(ns, WOW)
    Reset(ns, WOW)
    local before = #WOW.printed
    WOW.slash("/whoneed", "test")
    assert(#ns.drops == 2 and Panel():IsShown(), "dos objetos de ejemplo")
    WOW.advance(8)
    assert(ns.drops[1] == nil or ns.drops[1].done, "el ejemplo termina")
    WOW.advance(10)
    assert(#ns.drops == 0, "y se va")
    assert(#WOW.printed == before, "no escribe en el chat")
    assert(ns.db.announce == true, "deja el ajuste como estaba")
end

T["las casillas de ajustes cambian lo que se ve"] = function(ns, WOW)
    Reset(ns, WOW)
    WOW.slash("/whoneed")
    local frame = _G[ADDON_NAME .. "Frame"]
    if not frame:IsShown() then WOW.slash("/whoneed") end
    local box = WOW.find(frame, function(o) return o.key == "passNames" end)
    box:SetChecked(true)
    box:Click()
    assert(ns.db.passNames == true)
    frame:Hide()
end

T["un cliente sin historial de botín no da errores"] = function(ns, WOW)
    Reset(ns, WOW)
    local saved = C_LootHistory
    C_LootHistory = nil
    WOW.fire("LOOT_HISTORY_UPDATE_DROP", 10, 501)
    WOW.slash("/whoneed", "test")
    assert(WOW.lastPrint():find(ns.L.NO_HISTORY, 1, true), "avisa con /whoneed test")
    C_LootHistory = saved
    Reset(ns, WOW)
end

return T
