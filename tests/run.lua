-- Carga el addon sobre wow_mock.lua y pasa los tests. Lo lanza tools/test.js
-- una vez por idioma (inglés, español, portugués), cada vez desde cero.
-- Recibe: ADDON_NAME, WOW_LOCALE, MOCK, SOURCES, TESTS, SAVED y BINDING_FUNCS (de tools/test.js).
local passed, failed = 0, 0
local function Report(ok, name, err)
    if ok then
        passed = passed + 1
    else
        failed = failed + 1
        print(string.format("  FALLA [%s] %s\n    %s", WOW_LOCALE, name, tostring(err)))
    end
end

local function Run(code, path, ...)
    local chunk, err = load(code, "@" .. path)
    if not chunk then error(err, 0) end
    return chunk(...)
end

-- Variables globales que existen antes de cargar el addon.
Run(MOCK, "tests/wow_mock.lua")

-- Accesibilidad: cada botón, casilla o deslizador que crea el addon tiene que
-- decir para qué sirve al pasar el ratón. Se apunta dónde se crea cada uno.
local controls = {}
do
    local create = CreateFrame
    local KINDS = { Button = true, CheckButton = true, Slider = true }
    function CreateFrame(kind, name, parent, template, ...)
        local f = create(kind, name, parent, template, ...)
        if KINDS[kind] and template ~= "UIPanelCloseButton" then -- la X de cerrar se entiende sola
            local where = debug.traceback("", 2):match("\n%s*([%w_]+%.lua:%d+)") or "?"
            controls[#controls + 1] = { f = f, where = where }
        end
        return f
    end
end
local before = {}
for k in pairs(_G) do before[k] = true end

-- Cada archivo recibe, como en el juego, el nombre del addon y una tabla común.
local ns = {}
for _, file in ipairs(SOURCES) do
    local ok, err = pcall(Run, file.code, file.path, ADDON_NAME, ns)
    Report(ok, "carga " .. file.path, err)
    if not ok then
        print(string.format("%d bien, %d mal", passed, failed))
        return failed
    end
end

local ok, err = pcall(function()
    WOW.fire("ADDON_LOADED", ADDON_NAME)
    WOW.fire("PLAYER_LOGIN")
    WOW.fire("PLAYER_ENTERING_WORLD", true, false)
end)
Report(ok, "eventos de inicio", err)

-- Comprobaciones comunes a todos los addons del catálogo.
local allowed = {}
for _, name in ipairs(SAVED) do allowed[name] = true end
for _, name in ipairs(BINDING_FUNCS or {}) do
    allowed[name] = true
    Report(type(_G[name]) == "function", "atajos", "Bindings.xml llama a " .. name .. ", que no existe")
end
for k in pairs(_G) do
    if not before[k] and not allowed[k] and not k:match("^SLASH_") and not k:match("^BINDING_")
        and not (type(_G[k]) == "table" and _G[k].kind) then -- marcos con nombre
        Report(false, "variable global", "el addon crea la variable global '" .. k .. "' (usa local o ns)")
    end
end
for _, name in ipairs(SAVED) do
    Report(type(_G[name]) == "table", "SavedVariables", name .. " no se ha creado al cargar")
end

-- Los tres idiomas tienen los mismos textos que el inglés, sin huecos.
if ns.L and WOW_LOCALE == "enUS" then -- basta con mirarlo una vez
    local function TextsFor(locale)
        local saved = WOW.locale
        WOW.locale = locale
        local copy = {}
        for _, file in ipairs(SOURCES) do
            if file.path:match("Locales%.lua$") then Run(file.code, file.path, ADDON_NAME, copy) end
        end
        WOW.locale = saved
        return copy.L or {}
    end
    local en = TextsFor("enUS")
    for _, locale in ipairs({ "esES", "ptBR" }) do
        local other = TextsFor(locale)
        for key, value in pairs(en) do
            local v = other[key]
            Report(type(v) == type(value) and v ~= "", "textos " .. locale, "falta " .. key)
            if type(value) == "string" and type(v) == "string" then
                -- Mismos huecos %s/%d en el mismo orden (o con %1$s), para que format no falle.
                local function Holes(s)
                    local h = {}
                    for hole in s:gmatch("%%%d?%$?[sdf]") do h[#h + 1] = hole:sub(-1) end
                    table.sort(h)
                    return table.concat(h)
                end
                Report(Holes(value) == Holes(v), "huecos " .. locale, key .. ": '" .. value .. "' / '" .. v .. "'")
            end
        end
        for key in pairs(other) do
            Report(en[key] ~= nil, "textos " .. locale, "sobra " .. key .. " (no está en inglés)")
        end
    end
end

-- Tests del addon: cada archivo devuelve { ["nombre"] = function(ns, WOW) ... end }.
for _, file in ipairs(TESTS) do
    local suite = Run(file.code, file.path)
    local names = {}
    for name in pairs(suite) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        local okTest, errTest = xpcall(suite[name], debug.traceback, ns, WOW) -- con traza: dónde falló
        Report(okTest, file.path .. ": " .. name, errTest)
    end
end

for _, c in ipairs(controls) do -- y al pasar el ratón no falla
    local okTip, errTip = pcall(function()
        c.f:Fire("OnEnter")
        c.f:Fire("OnLeave")
    end)
    if not okTip then Report(false, "ayuda de " .. c.where, errTip) end
end
local told = {}
for _, c in ipairs(controls) do
    if not told[c.where] then
        -- Un botón sin tamaño ni ancla no se ve: solo recibe una tecla.
        local tip = c.f.scripts.OnEnter or c.f.hooks.OnEnter or (c.f.width == 0 and not c.f.points[1])
        Report(tip, "ayuda al pasar el ratón", "el control creado en " .. c.where .. " sale sin ayuda")
        told[c.where] = not tip or nil
    end
end

print(string.format("[%s] %d bien, %d mal", WOW_LOCALE, passed, failed))
return failed
