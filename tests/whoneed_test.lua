-- Tiradas de botín: quién eligió qué, quién ganó, la barra bajo la ventana
-- del juego, la lista desplegable y los ajustes.
local T = {}

local NEED, OFFSPEC, TRANSMOG, GREED, NOROLL, PASS = 0, 1, 2, 3, 4, 5

local function Reset(ns, WOW)
    for i = 1, 4 do WOW.closeRoll(i) end
    ns.ClearDrops()
    WOW.advance(60) -- vacía esperas de otros tests
    WOW.loot = {}
    ns.db.announce, ns.db.hoverOpen, ns.db.pos = true, false, nil
    if ns.IsUnlocked() then ns.SetUnlocked(false) end
end

local function Plain(s)
    return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|A.-|a", "#"):gsub("|T.-|t", "#"))
end

local function Panel() return _G[ADDON_NAME .. "Panel"] end

local PARTY = {
    { "Brakka", "WARRIOR", NEED },
    { "Mira", "MAGE", NEED },
    { "Grimtusk", "SHAMAN", GREED },
    { "Eloween", "PRIEST", NOROLL },
}

local DONE = {
    { "Brakka", "WARRIOR", NEED, 87 }, { "Mira", "MAGE", OFFSPEC, 63 },
    { "Grimtusk", "SHAMAN", GREED, 42 }, { "Eloween", "PRIEST", PASS },
}

-- La barra (botón) que enseña ese objeto.
local function BarFor(ns, d)
    local found
    local function Walk(f)
        for _, c in ipairs(f.children or {}) do
            if c.drop == d and c:IsShown() then found = c end
            Walk(c)
        end
    end
    Walk(UIParent)
    return found
end

T["1 sin tiradas no crea el panel"] = function()
    assert(Panel() == nil, "el panel solo se crea con la primera tirada")
end

T["mientras se decide, la barra cuenta quién eligió qué y cuántos faltan"] = function(ns, WOW)
    Reset(ns, WOW)
    WOW.drop(10, 101, "Espada", PARTY)
    local d = ns.drops[1]
    assert(d and d.link:find("Espada", 1, true), "el objeto está")
    assert(#d.players == 4 and d.players[1].name == "Brakka", "nombre sin reino")
    local bar = Plain(ns.BarText(d))
    assert(bar:find("# 2", 1, true) and bar:find("# 1", 1, true), bar)
    assert(bar:find(ns.L.LEFT:format(1), 1, true), bar)
end

T["al acabar: ganador arriba con su número, y la lista ordenada"] = function(ns, WOW)
    Reset(ns, WOW)
    local before = #WOW.printed
    WOW.drop(10, 102, "Hacha", PARTY)
    WOW.drop(10, 102, "Hacha", DONE, 1)
    local d = ns.drops[1]
    local bar = Plain(ns.BarText(d))
    assert(bar:find(ns.L.WINS:format("Brakka"), 1, true) and bar:find("87", 1, true), bar)
    local rows = ns.Rows(d)
    local names = {}
    for i, p in ipairs(rows) do names[i] = p.name end
    assert(table.concat(names, ",") == "Brakka,Mira,Grimtusk,Eloween", table.concat(names, ","))
    assert(ns.RowLabel(rows[1]) == ns.L.MAINSPEC and ns.RowLabel(rows[2]) == ns.L.OFFSPEC, "principal / secundaria")
    assert(ns.RowLabel(rows[3]) == ns.L.GREED and ns.RowLabel(rows[4]) == ns.L.PASS)
    -- Chat: una línea con el ganador, el tipo y el número; no se repite.
    assert(#WOW.printed == before + 1, "una línea en el chat")
    local line = WOW.lastPrint()
    assert(line:find("Brakka", 1, true) and line:find(ns.L.NEED, 1, true) and line:find("87", 1, true), line)
    WOW.fire("LOOT_HISTORY_UPDATE_DROP", 10, 102)
    assert(#WOW.printed == before + 1, "el ganador se dice una vez")
    WOW.advance(9)
    assert(#ns.drops == 0, "se quita a los pocos segundos")
    assert(not Panel():IsShown(), "sin tiradas no se ve")
end

T["los que aún eligen salen en la lista como 'Eligiendo...'"] = function(ns, WOW)
    Reset(ns, WOW)
    WOW.drop(10, 103, "Anillo", PARTY)
    local rows = ns.Rows(ns.drops[1])
    assert(rows[#rows].name == "Eloween" and ns.RowLabel(rows[#rows]) == ns.L.CHOOSING, rows[#rows].name)
end

T["sin aviso en el chat si está apagado, y nada si todos pasan"] = function(ns, WOW)
    Reset(ns, WOW)
    ns.db.announce = false
    local before = #WOW.printed
    WOW.drop(10, 104, "Capa", { { "Brakka", "WARRIOR", NEED, 50 } }, 1)
    assert(#WOW.printed == before, "apagado: no escribe")
    ns.db.announce = true
    WOW.drop(10, 105, "Botas", { { "Brakka", "WARRIOR", PASS }, { "Mira", "MAGE", PASS } }, nil, true)
    assert(#WOW.printed == before, "todos pasaron: no escribe")
    assert(Plain(ns.BarText(ns.drops[#ns.drops])) == ns.L.ALL_PASSED)
end

T["la barra se pega bajo la ventana de tirada del juego sin moverla"] = function(ns, WOW)
    Reset(ns, WOW)
    local frame = _G.GroupLootFrame2
    WOW.openRoll(2, 777, 106)
    local before = #frame.points
    WOW.drop(10, 106, "Yelmo", PARTY)
    local d = ns.drops[1]
    local bar = BarFor(ns, d)
    assert(bar, "hay barra")
    local p = bar.points[#bar.points]
    assert(p[1] == "TOP" and p[2] == frame and p[3] == "BOTTOM", "anclada debajo de la ventana del juego")
    assert(not bar.head:IsShown(), "sin cabecera: el objeto ya lo enseña el juego")
    assert(#frame.points == before, "no mueve la ventana del juego")
    assert(d.rollID == 777, "unida a esa tirada")
    assert(not Panel():IsShown(), "la columna propia no hace falta")
    -- Se cierra la ventana del juego (ya elegiste): pasa a la columna propia.
    WOW.closeRoll(2)
    bar = BarFor(ns, d)
    assert(bar and bar.head:IsShown() and Panel():IsShown(), "pasa a la columna con el objeto")
    assert(bar.points[#bar.points][2] == Panel())
end

T["dos objetos iguales: cada uno con su ventana"] = function(ns, WOW)
    Reset(ns, WOW)
    WOW.openRoll(1, 801, 107)
    WOW.openRoll(2, 802, 107)
    WOW.drop(10, 107, "Daga", PARTY)
    WOW.loot["11:107"] = WOW.loot["10:107"]
    WOW.fire("LOOT_HISTORY_UPDATE_DROP", 11, 107)
    assert(ns.drops[1].rollID and ns.drops[2].rollID and ns.drops[1].rollID ~= ns.drops[2].rollID,
        "no se pegan los dos a la misma ventana")
end

T["clic en la barra abre y cierra la lista de jugadores"] = function(ns, WOW)
    Reset(ns, WOW)
    WOW.drop(10, 108, "Escudo", DONE, 1)
    local d = ns.drops[1]
    local bar = BarFor(ns, d)
    assert(not bar.list:IsShown(), "cerrada al principio")
    bar:Click()
    bar = BarFor(ns, d)
    assert(bar.list:IsShown(), "el clic la abre")
    local shown = 0
    for _, r in ipairs(bar.rows) do if r:IsShown() then shown = shown + 1 end end
    assert(shown == 4, "una fila por jugador: " .. shown)
    assert(bar.rows[1].check:IsShown() and not bar.rows[2].check:IsShown(), "marca al ganador")
    assert(bar.rows[1].choice.atlas and bar.rows[1].class:IsShown(), "icono de elección y de clase")
    bar:Click()
    assert(not BarFor(ns, d).list:IsShown(), "otro clic la cierra")
end

T["con la opción, la lista se abre al pasar el ratón"] = function(ns, WOW)
    Reset(ns, WOW)
    ns.db.hoverOpen = true
    WOW.drop(10, 109, "Guantes", DONE, 1)
    local d = ns.drops[1]
    local bar = BarFor(ns, d)
    bar:Fire("OnEnter")
    assert(BarFor(ns, d).list:IsShown(), "se abre al entrar")
    BarFor(ns, d):Fire("OnLeave")
    assert(not BarFor(ns, d).list:IsShown(), "se cierra al salir")
end

T["los valores secretos no rompen nada: se ignoran"] = function(ns, WOW)
    Reset(ns, WOW)
    local secret = {}
    issecretvalue = function(v) return v == secret end
    WOW.loot["10:110"] = {
        itemHyperlink = "|cffa335ee|Hitem:110::::::::60:::::|h[Guantes]|h|r",
        rollInfos = { { playerName = secret, state = NEED }, { playerName = "Mira", state = secret, roll = secret } },
        winner = secret,
        allPassed = secret,
    }
    WOW.fire("LOOT_HISTORY_UPDATE_DROP", 10, 110)
    local d = ns.drops[1]
    assert(d and #d.players == 1 and d.players[1].name == "Mira", "solo el jugador legible")
    assert(d.players[1].state == nil and d.players[1].roll == nil)
    assert(not d.done, "sin ganador legible sigue abierto")
    WOW.fire("LOOT_HISTORY_UPDATE_DROP", secret, 110)
    WOW.loot["10:111"] = secret
    WOW.fire("LOOT_HISTORY_UPDATE_DROP", 10, 111)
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

T["la columna propia no recoge el ratón; solo las barras, y moverla funciona"] = function(ns, WOW)
    Reset(ns, WOW)
    WOW.drop(10, 301, "Escudo", PARTY)
    local panel = Panel()
    assert(not panel:IsMouseEnabled(), "la columna no bloquea el ratón ni la cámara")
    local bar = BarFor(ns, ns.drops[1])
    assert(not bar.list:IsMouseEnabled() and not bar.head:IsMouseEnabled(), "lista y cabecera tampoco")
    WOW.slash("/whoneed", "move")
    assert(ns.IsUnlocked(), "modo mover")
    local handle = WOW.find(panel, function(o) return o.kind == "Button" and o:IsShown() end)
    assert(handle and handle.scripts.OnDragStart, "barra para arrastrar")
    handle.scripts.OnDragStart(handle)
    handle.scripts.OnDragStop(handle)
    assert(ns.db.pos, "guarda el sitio")
    WOW.slash("/whoneed", "move")
    assert(not ns.IsUnlocked() and not handle:IsShown(), "fijado otra vez")
    WOW.slash("/whoneed", "reset")
    assert(ns.db.pos == nil, "vuelve a su sitio")
end

T["borrar el historial vacía todo"] = function(ns, WOW)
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

T["las casillas de ajustes cambian la opción"] = function(ns, WOW)
    Reset(ns, WOW)
    WOW.slash("/whoneed")
    local frame = _G[ADDON_NAME .. "Frame"]
    if not frame:IsShown() then WOW.slash("/whoneed") end
    local box = WOW.find(frame, function(o) return o.key == "hoverOpen" end)
    box:SetChecked(true)
    box:Click()
    assert(ns.db.hoverOpen == true)
    frame:Hide()
    ns.db.hoverOpen = false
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
