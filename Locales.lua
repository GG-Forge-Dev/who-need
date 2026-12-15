-- Textos en inglés, español y portugués. El idioma sale del cliente;
-- cualquier otro idioma usa el inglés.
local _, ns = ...

local locale = GetLocale()
-- 1 inglés, 2 español, 3 portugués.
ns.LANG = (locale == "esES" or locale == "esMX") and 2
    or (locale == "ptBR" or locale == "ptPT") and 3
    or 1

local TEXTS = {
    -- Inglés
    {
        DEVELOPED = "Developed by GG Forge",
        COPY = "Ctrl+C to copy, Escape to close",
        HELP = "/whoneed: settings. /whoneed move: move the panel. /whoneed test: show a sample roll. /whoneed reset: panel back to its place. /whoneed minimap: show or hide the minimap icon.",
        TIP = "Click: settings.",
        MINIMAP_ON = "Minimap icon shown.",
        MINIMAP_OFF = "Minimap icon hidden. /whoneed minimap brings it back.",
        OPT_ANNOUNCE = "Say in chat who won and with what roll",
        OPT_PASSNAMES = "Show the names of who passed",
        MOVE = "Move",
        LOCK = "Lock",
        TEST = "Test",
        RESET = "Reset",
        MOVING = "Drag to move. Click Lock when done.",
        LOCKED = "Panel locked. It does not block the mouse.",
        PLACE_RESET = "Panel back to its place.",
        WON = "%s won %s (%s %d)",
        WON_NOROLL = "%s won %s (%s)",
        WINS = "%s wins",
        ALL_PASSED = "Everyone passed",
        WAITING = "Waiting:",
        NEED = "Need",
        OFFSPEC = "Off-spec",
        TRANSMOG = "Transmog",
        GREED = "Greed",
        PASS = "Pass",
        NO_HISTORY = "This client has no loot history: WhoNeed cannot follow the rolls.",
        SAMPLE_ITEM = "Sample item",
    },
    -- Español
    {
        DEVELOPED = "Desarrollado por GG Forge",
        COPY = "Ctrl+C para copiar, Escape para cerrar",
        HELP = "/whoneed: ajustes. /whoneed move: mover el panel. /whoneed test: ver una tirada de ejemplo. /whoneed reset: el panel vuelve a su sitio. /whoneed minimap: muestra u oculta el icono del minimapa.",
        TIP = "Clic: ajustes.",
        MINIMAP_ON = "Icono del minimapa visible.",
        MINIMAP_OFF = "Icono del minimapa oculto. /whoneed minimap lo vuelve a mostrar.",
        OPT_ANNOUNCE = "Decir en el chat quién ganó y con qué tirada",
        OPT_PASSNAMES = "Mostrar los nombres de quien pasó",
        MOVE = "Mover",
        LOCK = "Fijar",
        TEST = "Probar",
        RESET = "Reiniciar",
        MOVING = "Arrastra para moverlo. Pulsa Fijar al terminar.",
        LOCKED = "Panel fijado. No bloquea el ratón.",
        PLACE_RESET = "El panel ha vuelto a su sitio.",
        WON = "%s ganó %s (%s %d)",
        WON_NOROLL = "%s ganó %s (%s)",
        WINS = "Gana %s",
        ALL_PASSED = "Todos pasaron",
        WAITING = "Faltan:",
        NEED = "Necesidad",
        OFFSPEC = "Secundaria",
        TRANSMOG = "Transfiguración",
        GREED = "Codicia",
        PASS = "Pasar",
        NO_HISTORY = "Este cliente no tiene historial de botín: WhoNeed no puede seguir las tiradas.",
        SAMPLE_ITEM = "Objeto de ejemplo",
    },
    -- Portugués
    {
        DEVELOPED = "Desenvolvido por GG Forge",
        COPY = "Ctrl+C para copiar, Escape para fechar",
        HELP = "/whoneed: ajustes. /whoneed move: mover o painel. /whoneed test: ver uma rolagem de exemplo. /whoneed reset: o painel volta ao lugar. /whoneed minimap: mostra ou oculta o ícone do minimapa.",
        TIP = "Clique: ajustes.",
        MINIMAP_ON = "Ícone do minimapa visível.",
        MINIMAP_OFF = "Ícone do minimapa oculto. /whoneed minimap o mostra de novo.",
        OPT_ANNOUNCE = "Dizer no chat quem ganhou e com qual rolagem",
        OPT_PASSNAMES = "Mostrar os nomes de quem passou",
        MOVE = "Mover",
        LOCK = "Fixar",
        TEST = "Testar",
        RESET = "Redefinir",
        MOVING = "Arraste para mover. Clique em Fixar ao terminar.",
        LOCKED = "Painel fixado. Não bloqueia o mouse.",
        PLACE_RESET = "O painel voltou ao lugar.",
        WON = "%s ganhou %s (%s %d)",
        WON_NOROLL = "%s ganhou %s (%s)",
        WINS = "%s ganha",
        ALL_PASSED = "Todos passaram",
        WAITING = "Faltam:",
        NEED = "Necessidade",
        OFFSPEC = "Secundária",
        TRANSMOG = "Transmogrificação",
        GREED = "Ganância",
        PASS = "Passar",
        NO_HISTORY = "Este cliente não tem histórico de saque: o WhoNeed não pode acompanhar as rolagens.",
        SAMPLE_ITEM = "Item de exemplo",
    },
}

ns.L = TEXTS[ns.LANG]
