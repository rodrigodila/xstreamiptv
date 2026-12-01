sub init()
    if m.global <> invalid and not m.global.hasField("debugLastMsg")
        m.global.addFields({ debugLastMsg: "" })
    end if
    if m.global <> invalid and not m.global.hasField("cacheSummaries")
        m.global.addFields({ cacheSummaries: {} })
    end if
    m.debugLines = []
    m.debugPanel = m.top.findNode("debugPanel")
    m.debugLogLbl = m.top.findNode("debugLogLbl")
    if m.global <> invalid
        m.global.observeField("debugLastMsg", "onDebugMsgReceived")
    end if

    di = CreateObject("roDeviceInfo")
    uiRes = di.GetUIResolution()
    Config_Log("HomeScene", "init uiRes=" + uiRes.width.ToStr() + "x" + uiRes.height.ToStr() + " (" + uiRes.name + ")")

    m.homeDashboard = m.top.findNode("homeDashboard")
    m.homeFocusTarget = m.top.findNode("homeFocusTarget")
    m.sceneFocusGuard = m.top.findNode("sceneFocusGuard")
    m.sidebarMenu = m.top.findNode("sidebarMenu")
    m.connDot = m.top.findNode("connDot")
    m.connTitleLbl = m.top.findNode("connTitleLbl")
    m.connSubLbl = m.top.findNode("connSubLbl")
    m.btnLoginQuickBg = m.top.findNode("btnLoginQuickBg")
    m.btnLoginQuickLbl = m.top.findNode("btnLoginQuickLbl")
    m.dateTimeLbl = m.top.findNode("dateTimeLbl")
    m.heroBanner = m.top.findNode("heroBanner")
    m.heroHeadline = m.top.findNode("heroHeadline")
    m.heroStats = m.top.findNode("heroStats")

    m.cardLiveFocus = m.top.findNode("cardLiveFocus")
    m.cardMoviesFocus = m.top.findNode("cardMoviesFocus")
    m.cardSeriesFocus = m.top.findNode("cardSeriesFocus")
    m.cardLiveCount = m.top.findNode("cardLiveCount")
    m.cardMoviesCount = m.top.findNode("cardMoviesCount")
    m.cardSeriesCount = m.top.findNode("cardSeriesCount")

    m.cardLastFocus = m.top.findNode("cardLastFocus")
    m.lastChLogo = m.top.findNode("lastChLogo")
    m.lastChTitle = m.top.findNode("lastChTitle")
    m.lastChSub = m.top.findNode("lastChSub")
    m.lastChBtnLbl = m.top.findNode("lastChBtnLbl")

    m.loadingOverlay = m.top.findNode("loadingOverlay")
    m.loadingMsg = m.top.findNode("loadingMsg")
    m.clockTimer = m.top.findNode("clockTimer")
    m.focusTimer = m.top.findNode("focusTimer")
    m.postPushFocusTimer = m.top.findNode("postPushFocusTimer")

    ' Mapa de nome -> node pre-declarado
    m.sceneNodes = {
        "LoginScene":         m.top.findNode("scr_LoginScene")
        "LiveTVScene":        m.top.findNode("scr_LiveTVScene")
        "ChannelPlayerScene": m.top.findNode("scr_ChannelPlayerScene")
        "MoviesScene":        m.top.findNode("scr_MoviesScene")
        "SeriesScene":        m.top.findNode("scr_SeriesScene")
        "MediaDetailScene":   m.top.findNode("scr_MediaDetailScene")
        "EpisodeScene":       m.top.findNode("scr_EpisodeScene")
        "EPGScene":           m.top.findNode("scr_EPGScene")
        "FavoritesScene":     m.top.findNode("scr_FavoritesScene")
        "RecentScene":        m.top.findNode("scr_RecentScene")
        "SearchScene":        m.top.findNode("scr_SearchScene")
        "SettingsScene":      m.top.findNode("scr_SettingsScene")
        "ProfileScene":       m.top.findNode("scr_ProfileScene")
    }

    ' Registrar observadores de eventOutput em todos os nodes
    for each k in m.sceneNodes
        nd = m.sceneNodes[k]
        if nd <> invalid
            nd.observeField("eventOutput", "onChildEvent")
        end if
    end for

    m.clockTimer.observeField("fire", "updateClock")
    m.focusTimer.observeField("fire", "onFocusTimer")
    m.postPushFocusTimer.observeField("fire", "onPostPushFocus")

    m.menuItems = Config_GetMenuItems()
    m.focusZone = "sidebar"
    m.sidebarIdx = 0
    m.sidebarRowNodes = []
    m.shortcutIdx = 0
    m.screenStack = []   ' pilha de nomes (String)
    m.lastChannel = invalid
    m.syncTask = invalid
    m.cacheCheckTask = invalid

    buildSidebarMenu()

    updateClock()
    m.clockTimer.control = "start"

    refreshDashboard()
    m.homeFocusTarget.setFocus(true)
    updateHomeFocusVisuals()
    m.focusTimer.control = "start"

    checkAutoSyncOnStartup()
end sub

sub onDebugMsgReceived()
    if m.global = invalid then return
    msg = m.global.debugLastMsg
    if msg = invalid or msg = "" then return
    m.debugLines.Push(msg)
    if m.debugLines.Count() > 9
        m.debugLines.Shift()
    end if
    if m.debugLogLbl <> invalid
        m.debugLogLbl.text = Config_Join(m.debugLines, Chr(10))
    end if
end sub

sub onFocusTimer()
    if m.screenStack.Count() = 0
        m.homeFocusTarget.setFocus(true)
        updateHomeFocusVisuals()
        Config_Log("HomeScene", "onFocusTimer targetFocus=" + m.homeFocusTarget.hasFocus().ToStr())
    end if
end sub

sub onAppShown()
    Config_Log("HomeScene", "onAppShown stack=" + m.screenStack.Count().ToStr())
    updateClock()
    if m.clockTimer <> invalid then m.clockTimer.control = "start"
    if m.screenStack.Count() = 0
        m.focusZone = "sidebar"
        restoreHomeFocus()
        Config_Log("HomeScene", "onAppShown targetFocus=" + m.homeFocusTarget.hasFocus().ToStr())
    end if
end sub

sub buildSidebarMenu()
    m.sidebarRowNodes = []
    for i = 0 to m.menuItems.Count() - 1
        mItem = m.menuItems[i]
        row = m.top.findNode("menuRow" + StrI(i).Trim())
        if row <> invalid
            node = CreateObject("roSGNode", "ContentNode")
            node.id = mItem.id
            node.title = mItem.title
            node.description = mItem.subtitle
            node.hdPosterUrl = mItem.icon
            node.addFields({ isSelected: false })
            row.itemContent = node
            m.sidebarRowNodes.Push(row)
        end if
    end for
end sub

sub updateClock()
    if m.dateTimeLbl = invalid then return
    clockInfo = Config_GetClockParts(Storage_GetSettings())
    m.dateTimeLbl.text = clockInfo.fullText
    if m.clockLogged <> true
        m.clockLogged = true
        Config_Log("HomeScene", "clock=" + clockInfo.fullText + " tzMin=" + StrI(clockInfo.tzMin).Trim() + " offsetH=" + StrI(clockInfo.offsetHours).Trim())
    end if
end sub

sub refreshDashboard()
    updateClock()
    settings = Storage_GetSettings()
    if settings.customBannerUrl <> invalid and settings.customBannerUrl <> ""
        m.heroBanner.uri = settings.customBannerUrl
    else
        m.heroBanner.uri = "pkg:/images/hero_banner.png"
    end if

    conn = Storage_GetActiveConnection()
    if conn = invalid
        m.connDot.color = "0xEF4444FF"
        m.connTitleLbl.text = "Nenhuma conta IPTV conectada"
        m.connSubLbl.text = "Clique em 'Conectar Lista' para adicionar Xtream Codes ou M3U"
        m.btnLoginQuickLbl.text = "Conectar Lista"
        m.heroHeadline.text = "Conecte sua Lista IPTV para Comecar"
        m.heroStats.text = "Suporte completo a Xtream Codes API, M3U/M3U8 e Guia EPG XMLTV"
        m.cardLiveCount.text = "0 canais"
        m.cardMoviesCount.text = "0 filmes"
        m.cardSeriesCount.text = "0 series"
    else
        m.connDot.color = "0x22C55EFF"
        m.connTitleLbl.text = conn.name
        if conn.type = "xtream"
            m.connSubLbl.text = "Xtream API - " + conn.serverUrl
        else
            m.connSubLbl.text = "Lista M3U - " + conn.m3uUrl
        end if
        m.btnLoginQuickLbl.text = "Trocar Lista"
        m.heroHeadline.text = "Conectado: " + conn.name

        summary = Storage_GetMemorySummary(conn.id)
        if summary <> invalid
            m.cardLiveCount.text = StrI(summary.liveCount).Trim() + " canais"
            m.cardMoviesCount.text = StrI(summary.vodCount).Trim() + " filmes"
            m.cardSeriesCount.text = StrI(summary.seriesCount).Trim() + " series"
            m.heroStats.text = StrI(summary.liveCount).Trim() + " Canais - " + StrI(summary.vodCount).Trim() + " Filmes - " + StrI(summary.seriesCount).Trim() + " Series"
        else
            m.cardLiveCount.text = "Carregando..."
            m.cardMoviesCount.text = "Carregando..."
            m.cardSeriesCount.text = "Carregando..."
            m.heroStats.text = "Sincronizando catalogo..."
        end if
    end if

    m.lastChannel = Storage_GetLastLiveChannel()
    if m.lastChannel <> invalid and m.lastChannel.title <> invalid
        m.lastChTitle.text = m.lastChannel.title
        catTxt = "TV ao Vivo"
        if m.lastChannel.categoryName <> invalid and m.lastChannel.categoryName <> ""
            catTxt = m.lastChannel.categoryName
        end if
        m.lastChSub.text = catTxt + " - Pressione OK para retomar imediatamente"
        if m.lastChannel.poster <> invalid and m.lastChannel.poster <> ""
            m.lastChLogo.uri = m.lastChannel.poster
        else
            m.lastChLogo.uri = "pkg:/images/placeholder_channel.png"
        end if
        m.lastChBtnLbl.text = "ASSISTIR"
    else
        m.lastChTitle.text = "Nenhum canal assistido recentemente"
        m.lastChSub.text = "Explore TV ao Vivo ou conecte uma lista IPTV"
        m.lastChLogo.uri = "pkg:/images/placeholder_channel.png"
        m.lastChBtnLbl.text = "IR PARA TV"
    end if
end sub

sub checkAutoSyncOnStartup()
    conn = Storage_GetActiveConnection()
    if conn = invalid then return
    summary = Storage_GetMemorySummary(conn.id)
    if summary <> invalid then return

    m.loadingOverlay.visible = true
    m.loadingMsg.text = "Carregando lista '" + conn.name + "'..."
    if m.cacheCheckTask <> invalid then m.cacheCheckTask.control = "stop"
    m.cacheCheckTask = CreateObject("roSGNode", "CatalogTask")
    m.cacheCheckTask.action = "load_summary"
    m.cacheCheckTask.connectionId = conn.id
    m.cacheCheckTask.observeField("result", "onStartupCacheChecked")
    m.cacheCheckTask.control = "RUN"
end sub

sub onStartupCacheChecked()
    if m.cacheCheckTask = invalid then return
    res = m.cacheCheckTask.result
    m.cacheCheckTask = invalid

    conn = Storage_GetActiveConnection()
    if conn = invalid
        m.loadingOverlay.visible = false
        return
    end if

    if res <> invalid and res.ok = true and res.summary <> invalid
        Storage_SetMemorySummary(res.connId, res.summary)
        m.loadingOverlay.visible = false
        refreshDashboard()
        if m.screenStack.Count() = 0
            restoreHomeFocus()
        end if
        return
    end if

    if m.syncTask <> invalid then m.syncTask.control = "stop"
    m.syncTask = CreateObject("roSGNode", "SyncTask")
    if conn.type = "xtream"
        m.syncTask.action = "sync_xtream"
    else
        m.syncTask.action = "sync_m3u"
    end if
    m.syncTask.connection = conn
    m.syncTask.observeField("progressMsg", "onStartupSyncProgress")
    m.syncTask.observeField("result", "onStartupSyncDone")
    m.syncTask.control = "RUN"
end sub

sub onStartupSyncProgress()
    if m.syncTask <> invalid then m.loadingMsg.text = m.syncTask.progressMsg
end sub

sub onStartupSyncDone()
    m.loadingOverlay.visible = false
    if m.syncTask <> invalid
        res = m.syncTask.result
        conn = Storage_GetActiveConnection()
        if res <> invalid and res.ok = true and res.summary <> invalid and conn <> invalid
            Storage_SetMemorySummary(conn.id, res.summary)
        end if
    end if
    refreshDashboard()
    if m.screenStack.Count() = 0
        restoreHomeFocus()
    end if
end sub

sub onPostPushFocus()
    if m.screenStack.Count() > 0
        topName = m.screenStack[m.screenStack.Count() - 1]
        topScr = m.sceneNodes[topName]
        if topScr <> invalid
            if not topScr.isInFocusChain()
                Config_Log("HomeScene", "postPushFocus forcing setFocus on " + topName)
                topScr.setFocus(true)
            end if
            fc = m.top.focusedChild
            fcId = "none"
            if fc <> invalid then fcId = fc.subtype() + "#" + fc.id
            Config_Log("HomeScene", "postPushFocus " + topName + " inChain=" + topScr.isInFocusChain().ToStr() + " foc=" + fcId)
        end if
    else
        if not m.homeFocusTarget.hasFocus()
            m.homeFocusTarget.setFocus(true)
            Config_Log("HomeScene", "postPopFocus restored homeFocusTarget=" + m.homeFocusTarget.hasFocus().ToStr())
        end if
    end if
end sub

sub openMenuTarget(mId as String)
    Config_Log("HomeScene", "openMenuTarget " + mId)
    if mId = "live"
        pushScreen("LiveTVScene", {})
    else if mId = "movies"
        pushScreen("MoviesScene", {})
    else if mId = "series"
        pushScreen("SeriesScene", {})
    else if mId = "epg"
        pushScreen("EPGScene", {})
    else if mId = "favorites"
        pushScreen("FavoritesScene", {})
    else if mId = "recent"
        pushScreen("RecentScene", {})
    else if mId = "search"
        pushScreen("SearchScene", {})
    else if mId = "settings"
        pushScreen("SettingsScene", {})
    else if mId = "profile"
        pushScreen("ProfileScene", {})
    end if
end sub

sub pushScreen(compName as String, params as Object)
    Config_Log("HomeScene", "pushScreen " + compName)

    scr = m.sceneNodes[compName]
    if scr = invalid
        Config_Log("HomeScene", "ERROR node not found for " + compName)
        dlg = CreateObject("roSGNode", "Dialog")
        dlg.title = "Erro ao abrir tela"
        dlg.message = "Componente nao encontrado: " + compName
        dlg.buttons = ["OK"]
        m.top.dialog = dlg
        return
    end if

    ' Evitar duplicatas no topo da pilha
    if m.screenStack.Count() > 0 and m.screenStack[m.screenStack.Count() - 1] = compName
        Config_Log("HomeScene", "pushScreen ignorado (topo ja e " + compName + ")")
        return
    end if

    ' Passo 1: Tornar nova tela visivel com geometria padrao
    scr.translation = [0, 0]
    scr.scale = [1, 1]
    scr.opacity = 1.0
    scr.visible = true

    ' Passo 2: Retirar foco folha de qualquer lista ou componente anterior via node folha focusavel
    m.sceneFocusGuard.setFocus(true)

    ' Passo 3: Ocultar tela anterior
    if m.screenStack.Count() > 0
        prevName = m.screenStack[m.screenStack.Count() - 1]
        prevScr = m.sceneNodes[prevName]
        if prevScr <> invalid
            prevScr.callFunc("onHide")
            prevScr.visible = false
        end if
    else
        m.homeDashboard.visible = false
    end if

    ' Passo 4: Empilhar, inicializar nova tela e garantir foco sem roubar do filho interno
    m.screenStack.Push(compName)
    resShow = scr.callFunc("onShow", params)
    if not scr.isInFocusChain()
        scr.setFocus(true)
    end if

    ' Passo 5: Timer de seguranca para confirmar foco
    m.postPushFocusTimer.control = "stop"
    m.postPushFocusTimer.control = "start"

    fc = m.top.focusedChild
    fcId = "none"
    if fc <> invalid then fcId = fc.subtype() + "#" + fc.id
    br = scr.boundingRect()
    Config_Log("HomeScene", "after push " + compName + " vis=" + scr.visible.ToStr() + " kids=" + scr.getChildCount().ToStr() + " rect=" + Int(br.x).ToStr() + "," + Int(br.y).ToStr() + " " + Int(br.width).ToStr() + "x" + Int(br.height).ToStr() + " inChain=" + scr.isInFocusChain().ToStr() + " foc=" + fcId + " res=" + resShow.ToStr())
end sub

sub popScreen()
    Config_Log("HomeScene", "popScreen stack=" + m.screenStack.Count().ToStr())
    if m.screenStack.Count() = 0 then return
    topName = m.screenStack.Pop()
    topScr = m.sceneNodes[topName]

    m.sceneFocusGuard.setFocus(true)
    if topScr <> invalid
        topScr.callFunc("onHide")
        topScr.visible = false
    end if

    if m.screenStack.Count() > 0
        nextName = m.screenStack[m.screenStack.Count() - 1]
        nextScr = m.sceneNodes[nextName]
        if nextScr <> invalid
            nextScr.visible = true
            nextScr.callFunc("onShow", { resuming: true })
            if not nextScr.isInFocusChain()
                nextScr.setFocus(true)
            end if
        end if
    else
        m.homeDashboard.visible = true
        refreshDashboard()
        restoreHomeFocus()
    end if

    m.postPushFocusTimer.control = "stop"
    m.postPushFocusTimer.control = "start"
end sub

sub onChildEvent(event as Object)
    data = event.getData()
    src = event.getRoSGNode()
    if data = invalid or not data.DoesExist("action") or data.action = invalid or data.action = ""
        return
    end if
    if src <> invalid
        src.eventOutput = {}
    end if

    act = data.action
    Config_Log("HomeScene", "onChildEvent action=" + act)

    if act = "close"
        popScreen()
    else if act = "play"
        pushScreen("ChannelPlayerScene", {
            item: data.item
            queue: data.queue
            queueIndex: data.queueIndex
        })
    else if act = "open_detail"
        pushScreen("MediaDetailScene", { item: data.item })
    else if act = "open_episodes"
        pushScreen("EpisodeScene", { series: data.series, preloadedInfo: data.preloadedInfo })
    else if act = "open_login"
        pushScreen("LoginScene", { editConnection: data.editConnection })
    else if act = "open_settings"
        pushScreen("SettingsScene", {})
    else if act = "open_favorites"
        pushScreen("FavoritesScene", {})
    else if act = "login_success"
        m.sceneFocusGuard.setFocus(true)
        while m.screenStack.Count() > 0
            scrName = m.screenStack.Pop()
            scrNd = m.sceneNodes[scrName]
            if scrNd <> invalid
                scrNd.callFunc("onHide")
                scrNd.visible = false
            end if
        end while
        m.homeDashboard.visible = true
        refreshDashboard()
        restoreHomeFocus()
        m.postPushFocusTimer.control = "stop"
        m.postPushFocusTimer.control = "start"
    else if act = "catalog_updated"
        refreshDashboard()
    end if
end sub

sub updateHomeFocusVisuals()
    inSidebar = (m.focusZone = "sidebar")
    for i = 0 to m.sidebarRowNodes.Count() - 1
        row = m.sidebarRowNodes[i]
        row.listHasFocus = inSidebar
        if inSidebar and i = m.sidebarIdx
            row.focusPercent = 1.0
        else
            row.focusPercent = 0.0
        end if
    end for

    m.btnLoginQuickBg.uri = "pkg:/images/btn_normal.9.png"
    m.cardLiveFocus.visible = false
    m.cardMoviesFocus.visible = false
    m.cardSeriesFocus.visible = false
    m.cardLastFocus.visible = false

    if m.focusZone = "login_btn"
        m.btnLoginQuickBg.uri = "pkg:/images/btn_focus.9.png"
    else if m.focusZone = "shortcuts"
        if m.shortcutIdx = 0 then m.cardLiveFocus.visible = true
        if m.shortcutIdx = 1 then m.cardMoviesFocus.visible = true
        if m.shortcutIdx = 2 then m.cardSeriesFocus.visible = true
    else if m.focusZone = "last_channel"
        m.cardLastFocus.visible = true
    end if
end sub

sub restoreHomeFocus()
    m.homeDashboard.visible = true
    m.homeFocusTarget.setFocus(true)
    updateHomeFocusVisuals()
    Config_Log("HomeScene", "restoreHomeFocus targetFocus=" + m.homeFocusTarget.hasFocus().ToStr())
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false
    Config_Log("HomeScene", "key=" + key + " zone=" + m.focusZone + " sbIdx=" + m.sidebarIdx.ToStr() + " stack=" + m.screenStack.Count().ToStr())
    if m.loadingOverlay.visible then return true

    if key = "options" and m.screenStack.Count() = 0
        if m.debugPanel <> invalid
            m.debugPanel.visible = not m.debugPanel.visible
            return true
        end if
    end if

    ' Com tela filha aberta: BACK fecha se a filha nao consumiu; demais teclas ficam com a filha
    if m.screenStack.Count() > 0
        if key = "back"
            popScreen()
            return true
        end if
        return false
    end if

    if key = "back"
        return false
    end if

    if m.focusZone = "sidebar"
        if key = "up"
            if m.sidebarIdx > 0
                m.sidebarIdx = m.sidebarIdx - 1
                updateHomeFocusVisuals()
            end if
            return true
        else if key = "down"
            if m.sidebarIdx < m.menuItems.Count() - 1
                m.sidebarIdx = m.sidebarIdx + 1
                updateHomeFocusVisuals()
            end if
            return true
        else if key = "right"
            m.focusZone = "shortcuts"
            m.shortcutIdx = 0
            updateHomeFocusVisuals()
            return true
        else if key = "OK"
            if m.sidebarIdx >= 0 and m.sidebarIdx < m.menuItems.Count()
                openMenuTarget(m.menuItems[m.sidebarIdx].id)
            end if
            return true
        end if
        return false
    end if

    if m.focusZone = "login_btn"
        if key = "left"
            m.focusZone = "sidebar"
            updateHomeFocusVisuals()
            return true
        else if key = "down"
            m.focusZone = "shortcuts"
            m.shortcutIdx = 0
            updateHomeFocusVisuals()
            return true
        else if key = "OK"
            pushScreen("LoginScene", {})
            return true
        end if
        return true
    end if

    if m.focusZone = "shortcuts"
        if key = "left"
            if m.shortcutIdx > 0
                m.shortcutIdx = m.shortcutIdx - 1
            else
                m.focusZone = "sidebar"
            end if
            updateHomeFocusVisuals()
            return true
        else if key = "right"
            if m.shortcutIdx < 2
                m.shortcutIdx = m.shortcutIdx + 1
                updateHomeFocusVisuals()
            end if
            return true
        else if key = "up"
            m.focusZone = "login_btn"
            updateHomeFocusVisuals()
            return true
        else if key = "down"
            m.focusZone = "last_channel"
            updateHomeFocusVisuals()
            return true
        else if key = "OK"
            if m.shortcutIdx = 0 then pushScreen("LiveTVScene", {})
            if m.shortcutIdx = 1 then pushScreen("MoviesScene", {})
            if m.shortcutIdx = 2 then pushScreen("SeriesScene", {})
            return true
        end if
        return true
    end if

    if m.focusZone = "last_channel"
        if key = "left"
            m.focusZone = "sidebar"
            updateHomeFocusVisuals()
            return true
        else if key = "up"
            m.focusZone = "shortcuts"
            updateHomeFocusVisuals()
            return true
        else if key = "OK"
            if m.lastChannel <> invalid and m.lastChannel.url <> invalid and m.lastChannel.url <> ""
                pushScreen("ChannelPlayerScene", { item: m.lastChannel })
            else
                pushScreen("LiveTVScene", {})
            end if
            return true
        end if
        return true
    end if

    return false
end function
