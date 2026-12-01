sub init()
    m.top.focusable = true
    Config_Log("SearchScene", "init")
    m.btnBackBg = m.top.findNode("btnBackBg")
    m.miniKeyboard = m.top.findNode("miniKeyboard")
    m.resultsHeader = m.top.findNode("resultsHeader")
    m.resultsList = m.top.findNode("resultsList")
    m.emptyLbl = m.top.findNode("emptyLbl")
    m.debounceTimer = m.top.findNode("debounceTimer")

    m.miniKeyboard.observeField("text", "onQueryChanged")
    m.debounceTimer.observeField("fire", "runSearch")
    m.resultsList.observeField("itemSelected", "onResultSelected")

    m.focusZone = "keyboard"
    m.results = []
    m.catalogTask = invalid
    m.activeConn = invalid
end sub

function onShow(params as Object) as Boolean
    Config_Log("SearchScene", "onShow")
    m.activeConn = Storage_GetActiveConnection()
    if params <> invalid and params.resuming = true and m.results <> invalid and m.results.Count() > 0 then
        m.btnBackBg.uri = "pkg:/images/btn_normal.9.png"
        m.focusZone = "results"
        m.resultsList.setFocus(true)
        return true
    end if
    m.miniKeyboard.text = ""
    m.results = []
    m.resultsList.content = invalid
    m.resultsHeader.text = "RESULTADOS"
    m.emptyLbl.visible = true
    m.emptyLbl.text = "Digite o nome de um canal, filme ou serie."

    m.focusZone = "keyboard"
    m.btnBackBg.uri = "pkg:/images/btn_normal.9.png"
    m.miniKeyboard.setFocus(true)
    return true
end function

function onHide() as Boolean
    Config_Log("SearchScene", "onHide")
    m.debounceTimer.control = "stop"
    if m.catalogTask <> invalid then m.catalogTask.control = "stop"
    return true
end function

sub onQueryChanged()
    m.debounceTimer.control = "stop"
    m.debounceTimer.control = "start"
end sub

sub runSearch()
    if m.activeConn = invalid
        m.emptyLbl.visible = true
        m.emptyLbl.text = "Conecte uma lista IPTV primeiro."
        return
    end if

    q = m.miniKeyboard.text.Trim()
    if Len(q) < 2
        m.results = []
        m.resultsList.content = invalid
        m.resultsHeader.text = "RESULTADOS"
        m.emptyLbl.visible = true
        m.emptyLbl.text = "Digite pelo menos 2 caracteres para buscar."
        return
    end if

    if m.catalogTask <> invalid then m.catalogTask.control = "stop"
    m.catalogTask = CreateObject("roSGNode", "CatalogTask")
    m.catalogTask.action = "search_all"
    m.catalogTask.connectionId = m.activeConn.id
    m.catalogTask.query = q
    m.catalogTask.settings = Storage_GetSettings()
    m.catalogTask.observeField("result", "onSearchResults")
    m.catalogTask.control = "RUN"
end sub

sub onSearchResults()
    res = m.catalogTask.result
    if res = invalid or res.ok <> true then return

    m.results = []
    root = CreateObject("roSGNode", "ContentNode")

    for each ch in res.live
        m.results.Push(ch)
        node = root.createChild("ContentNode")
        node.title = ch.title
        node.description = "TV AO VIVO"
        node.addFields({ rightText: "Assistir", isActive: true })
    end for

    for each mv in res.movies
        m.results.Push(mv)
        node = root.createChild("ContentNode")
        node.title = mv.title
        node.description = "FILME (VOD)"
        node.addFields({ rightText: "Sinopse", isActive: false })
    end for

    for each sr in res.series
        m.results.Push(sr)
        node = root.createChild("ContentNode")
        node.title = sr.title
        node.description = "SERIE"
        node.addFields({ rightText: "Sinopse", isActive: false })
    end for

    m.resultsList.content = root
    total = m.results.Count()
    m.resultsHeader.text = "RESULTADOS (" + StrI(total).Trim() + ")"
    if total = 0
        m.emptyLbl.visible = true
        m.emptyLbl.text = "Nenhum resultado encontrado para '" + res.query + "'."
    else
        m.emptyLbl.visible = false
    end if
end sub

sub onResultSelected()
    idx = m.resultsList.itemSelected
    if idx < 0 or idx >= m.results.Count() then return
    item = m.results[idx]
    if item.mediaType = "series" or item.mediaType = "movie"
        m.top.eventOutput = { action: "open_detail", item: item }
    else
        m.top.eventOutput = { action: "play", item: item }
    end if
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false
    if not m.top.visible then return false
    Config_Log("SearchScene", "key=" + key)

    if key = "back"
        m.top.eventOutput = { action: "close" }
        return true
    end if

    if m.focusZone = "keyboard"
        if key = "right" and m.results.Count() > 0
            m.focusZone = "results"
            m.resultsList.setFocus(true)
            return true
        else if key = "up"
            m.focusZone = "back"
            m.btnBackBg.uri = "pkg:/images/btn_focus.9.png"
            m.top.setFocus(true)
            return true
        end if
    else if m.focusZone = "results"
        if key = "left"
            m.focusZone = "keyboard"
            m.miniKeyboard.setFocus(true)
            return true
        else if key = "up" and m.resultsList.itemFocused = 0
            m.focusZone = "back"
            m.btnBackBg.uri = "pkg:/images/btn_focus.9.png"
            m.top.setFocus(true)
            return true
        end if
    else if m.focusZone = "back"
        if key = "down"
            m.focusZone = "keyboard"
            m.btnBackBg.uri = "pkg:/images/btn_normal.9.png"
            m.miniKeyboard.setFocus(true)
            return true
        else if key = "OK"
            m.top.eventOutput = { action: "close" }
            return true
        end if
        return true
    end if

    return false
end function
