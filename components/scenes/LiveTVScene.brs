sub init()
    m.top.focusable = true
    Config_Log("LiveTVScene", "init")
    m.headerInfo = m.top.findNode("headerInfo")
    m.btnSearchBg = m.top.findNode("btnSearchBg")
    m.btnToggleHiddenBg = m.top.findNode("btnToggleHiddenBg")
    m.btnToggleHiddenLbl = m.top.findNode("btnToggleHiddenLbl")
    m.btnBackBg = m.top.findNode("btnBackBg")

    m.categoryList = m.top.findNode("categoryList")
    m.channelListTitle = m.top.findNode("channelListTitle")
    m.channelList = m.top.findNode("channelList")
    m.emptyChannelLbl = m.top.findNode("emptyChannelLbl")

    m.detailLogo = m.top.findNode("detailLogo")
    m.detailTitle = m.top.findNode("detailTitle")
    m.detailCat = m.top.findNode("detailCat")
    m.detailNum = m.top.findNode("detailNum")
    m.epgNowTime = m.top.findNode("epgNowTime")
    m.epgNowTitle = m.top.findNode("epgNowTitle")
    m.epgProgress = m.top.findNode("epgProgress")
    m.epgNowDesc = m.top.findNode("epgNowDesc")
    m.epgNextTime = m.top.findNode("epgNextTime")
    m.epgNextTitle = m.top.findNode("epgNextTitle")
    m.paginationLbl = m.top.findNode("paginationLbl")

    m.categoryList.observeField("itemSelected", "onCategorySelected")
    m.channelList.observeField("itemFocused", "onChannelFocused")
    m.channelList.observeField("itemSelected", "onChannelSelected")

    m.focusZone = "categories" ' "categories", "channels", "topbar"
    m.topBtnIdx = 0
    m.activeConn = invalid
    m.settings = Storage_GetSettings()
    m.categories = []
    m.selectedCatId = "all"
    m.selectedCatName = "Todos os Canais"
    m.searchQuery = ""
    m.channels = []
    m.currentPage = 0
    m.totalCount = 0
    m.hasMore = false
    m.isLoadingMore = false
    m.catalogTask = invalid
    m.epgTask = invalid
end sub

function onShow(params as Object) as Boolean
    Config_Log("LiveTVScene", "onShow")
    m.settings = Storage_GetSettings()
    curConn = Storage_GetActiveConnection()
    if params <> invalid and params.resuming = true and m.activeConn <> invalid and curConn <> invalid and m.activeConn.id = curConn.id and m.channels.Count() > 0
        restoreZoneFocus()
        return true
    end if

    m.activeConn = curConn
    updateHiddenBtnLabel()

    if m.activeConn = invalid
        m.headerInfo.text = "Nenhuma conexao ativa."
        m.categoryList.content = invalid
        m.channelList.content = invalid
        m.emptyChannelLbl.visible = true
        m.emptyChannelLbl.text = "Conecte uma conta Xtream ou M3U primeiro."
        m.focusZone = "topbar"
        m.topBtnIdx = 2
        updateTopButtons()
        m.top.setFocus(true)
        return true
    end if

    m.headerInfo.text = m.activeConn.name
    m.searchQuery = ""
    loadCategories()
    loadChannels(0, false)

    m.focusZone = "categories"
    m.categoryList.setFocus(true)
    updateTopButtons()
    return true
end function

function onHide() as Boolean
    Config_Log("LiveTVScene", "onHide")
    if m.catalogTask <> invalid
        m.catalogTask.control = "stop"
        m.catalogTask = invalid
    end if
    if m.epgTask <> invalid
        m.epgTask.control = "stop"
        m.epgTask = invalid
    end if
    return true
end function

sub updateHiddenBtnLabel()
    if m.settings.showHiddenCategories = true
        m.btnToggleHiddenLbl.text = "Ocultar Ocultas"
    else
        m.btnToggleHiddenLbl.text = "Ver Ocultas"
    end if
end sub

sub loadCategories(rawOverride = invalid as Object)
    rawCats = rawOverride
    if rawCats = invalid and m.activeConn <> invalid
        summary = Storage_GetMemorySummary(m.activeConn.id)
        if summary <> invalid and summary.liveCategories <> invalid
            rawCats = summary.liveCategories
        end if
    end if
    if rawCats = invalid then rawCats = []

    hiddenMap = m.settings.hiddenCategories
    if hiddenMap = invalid then hiddenMap = {}

    m.categories = [
        { id: "all", name: "Todos os Canais" }
        { id: "__favorites__", name: "Favoritos" }
        { id: "__recent__", name: "Assistidos Recentemente" }
    ]

    for each c in rawCats
        isHidden = (hiddenMap["live_" + c.id] = true)
        if m.settings.showHiddenCategories = true or not isHidden
            label = c.name
            if isHidden then label = "[Oculta] " + label
            m.categories.Push({ id: c.id, name: label, rawId: c.id })
        end if
    end for

    root = CreateObject("roSGNode", "ContentNode")
    for each c in m.categories
        node = root.createChild("ContentNode")
        node.title = c.name
        node.addFields({ isActive: (c.id = m.selectedCatId) })
    end for
    m.categoryList.content = root
end sub

sub loadChannels(page as Integer, appendMode as Boolean)
    if m.activeConn = invalid then return
    m.currentPage = page
    m.isLoadingMore = appendMode

    if m.catalogTask <> invalid then m.catalogTask.control = "stop"
    m.catalogTask = CreateObject("roSGNode", "CatalogTask")
    m.catalogTask.action = "load_items"
    m.catalogTask.connectionId = m.activeConn.id
    m.catalogTask.mediaType = "live"
    m.catalogTask.categoryId = m.selectedCatId
    m.catalogTask.query = m.searchQuery
    m.catalogTask.page = page
    m.catalogTask.pageSize = 80
    m.catalogTask.settings = m.settings
    m.catalogTask.observeField("result", "onChannelsLoaded")
    m.catalogTask.control = "RUN"
end sub

sub onChannelsLoaded()
    res = m.catalogTask.result
    if res = invalid or res.ok <> true then return

    if res.categories <> invalid and res.categories.Count() > 0 and m.categories.Count() <= 3
        loadCategories(res.categories)
    end if

    m.totalCount = res.totalCount
    m.hasMore = res.hasMore

    if not m.isLoadingMore
        m.channels = []
        m.channelRoot = CreateObject("roSGNode", "ContentNode")
    end if

    lastLive = Storage_GetLastLiveChannel()
    lastLiveId = ""
    if lastLive <> invalid and lastLive.id <> invalid then lastLiveId = lastLive.id.ToStr()

    for each ch in res.items
        ch.categoryName = m.selectedCatName
        m.channels.Push(ch)
        node = m.channelRoot.createChild("ContentNode")
        node.title = ch.title
        epgDesc = "Ao vivo"
        if ch.epgNow <> invalid and ch.epgNow <> ""
            epgDesc = Config_DecodeBase64IfNeeded(ch.epgNow)
            if ch.epgTime <> invalid and ch.epgTime <> "" then epgDesc = ch.epgTime + " - " + epgDesc
        end if
        node.description = epgDesc
        node.hdPosterUrl = ch.poster
        numTxt = ""
        if ch.num <> invalid then numTxt = StrI(ch.num).Trim()
        node.addFields({
            numText: numTxt
            isFavorite: (ch.isFavorite = true)
            isPlaying: (ch.id.ToStr() = lastLiveId)
        })
    end for

    if not m.isLoadingMore
        m.channelList.content = m.channelRoot
    end if

    titleTxt = m.selectedCatName + " (" + StrI(m.totalCount).Trim() + ")"
    if m.searchQuery <> "" then titleTxt = titleTxt + " • Busca: " + m.searchQuery
    m.channelListTitle.text = titleTxt

    if m.channels.Count() = 0
        m.emptyChannelLbl.visible = true
        m.emptyChannelLbl.text = "Nenhum canal nesta categoria."
    else
        m.emptyChannelLbl.visible = false
        if not m.isLoadingMore
            showChannelDetail(0)
        end if
    end if

    m.paginationLbl.text = "Exibindo " + StrI(m.channels.Count()).Trim() + " de " + StrI(m.totalCount).Trim() + " canais"
    m.isLoadingMore = false
end sub

sub onCategorySelected()
    idx = m.categoryList.itemSelected
    if idx < 0 or idx >= m.categories.Count() then return
    cat = m.categories[idx]
    m.selectedCatId = cat.id
    m.selectedCatName = cat.name
    m.searchQuery = ""
    loadCategories()
    loadChannels(0, false)
    m.focusZone = "channels"
    m.channelList.setFocus(true)
end sub

sub onChannelFocused()
    idx = m.channelList.itemFocused
    if idx < 0 or idx >= m.channels.Count() then return
    showChannelDetail(idx)

    ' Carregamento paginado automatico ao aproximar do fim da lista
    if m.hasMore and not m.isLoadingMore and idx >= m.channels.Count() - 12
        loadChannels(m.currentPage + 1, true)
    end if
end sub

sub showChannelDetail(idx as Integer)
    if idx < 0 or idx >= m.channels.Count() then return
    ch = m.channels[idx]
    m.detailTitle.text = ch.title
    m.detailCat.text = m.selectedCatName
    if ch.num <> invalid
        m.detailNum.text = "Canal #" + StrI(ch.num).Trim()
    else
        m.detailNum.text = "Canal ao vivo"
    end if

    if ch.poster <> invalid and ch.poster <> ""
        m.detailLogo.uri = ch.poster
    else
        m.detailLogo.uri = "pkg:/images/placeholder_channel.png"
    end if

    if ch.epgNow <> invalid and ch.epgNow <> ""
        m.epgNowTitle.text = Config_DecodeBase64IfNeeded(ch.epgNow)
        m.epgNowTime.text = "AGORA - " + ch.epgTime
        pct = 0.0
        if ch.epgProgress <> invalid then pct = ch.epgProgress
        m.epgProgress.width = Int(700 * pct)
        if ch.epgDesc <> invalid and ch.epgDesc <> ""
            m.epgNowDesc.text = Config_DecodeBase64IfNeeded(ch.epgDesc)
        else
            m.epgNowDesc.text = ""
        end if
        if ch.epgNext <> invalid and ch.epgNext <> ""
            m.epgNextTime.text = "A SEGUIR"
            m.epgNextTitle.text = Config_DecodeBase64IfNeeded(ch.epgNext)
        else
            m.epgNextTime.text = "A SEGUIR"
            m.epgNextTitle.text = "Consulte o Guia EPG"
        end if
    else
        m.epgNowTime.text = "PROGRAMACAO ATUAL"
        m.epgNowTitle.text = "Informacao de EPG indisponivel"
        m.epgProgress.width = 0
        m.epgNowDesc.text = "Sincronize o guia XMLTV nas Configuracoes ou conecte via Xtream API."
        m.epgNextTime.text = "A SEGUIR"
        m.epgNextTitle.text = "-"

        if m.activeConn <> invalid and m.activeConn.type = "xtream"
            fetchShortEpgForChannel(ch.id.ToStr())
        end if
    end if
end sub

sub fetchShortEpgForChannel(streamId as String)
    if m.epgTask <> invalid then m.epgTask.control = "stop"
    m.epgTask = CreateObject("roSGNode", "SyncTask")
    m.epgTask.action = "fetch_short_epg"
    m.epgTask.connection = m.activeConn
    m.epgTask.params = { streamId: streamId }
    m.epgTask.observeField("result", "onShortEpgLoaded")
    m.epgTask.control = "RUN"
end sub

sub onShortEpgLoaded()
    res = m.epgTask.result
    if res = invalid or res.ok <> true or res.listings = invalid then return
    idx = m.channelList.itemFocused
    if idx < 0 or idx >= m.channels.Count() then return
    if m.channels[idx].id.ToStr() <> res.streamId then return

    if res.listings.Count() > 0
        cur = res.listings[0]
        m.epgNowTitle.text = Config_DecodeBase64IfNeeded(cur.title)
        m.epgNowTime.text = "AGORA - " + XMLTV_FormatTimeHHMM(cur.startTs) + " - " + XMLTV_FormatTimeHHMM(cur.stopTs)
        m.epgNowDesc.text = Config_DecodeBase64IfNeeded(cur.description)
        dt = CreateObject("roDateTime")
        nowSec = dt.AsSeconds()
        total = cur.stopTs - cur.startTs
        if total > 0
            pct = (nowSec - cur.startTs) / total
            if pct < 0 then pct = 0.0
            if pct > 1 then pct = 1.0
            m.epgProgress.width = Int(700 * pct)
        end if
        if res.listings.Count() > 1
            nxt = res.listings[1]
            m.epgNextTime.text = "A SEGUIR - " + XMLTV_FormatTimeHHMM(nxt.startTs) + " - " + XMLTV_FormatTimeHHMM(nxt.stopTs)
            m.epgNextTitle.text = Config_DecodeBase64IfNeeded(nxt.title)
        end if
    end if
end sub

sub onChannelSelected()
    idx = m.channelList.itemSelected
    if idx < 0 or idx >= m.channels.Count() then return
    ch = m.channels[idx]
    m.top.eventOutput = {
        action: "play"
        item: ch
        queue: m.channels
        queueIndex: idx
    }
end sub

sub openSearchDialog()
    dlg = CreateObject("roSGNode", "KeyboardDialog")
    dlg.title = "Buscar Canal ao Vivo"
    dlg.text = m.searchQuery
    dlg.buttons = ["Buscar", "Limpar", "Cancelar"]
    dlg.observeField("buttonSelected", "onSearchDialogBtn")
    m.searchDlg = dlg
    m.top.getScene().dialog = dlg
end sub

sub onSearchDialogBtn()
    if m.searchDlg = invalid then return
    btn = m.searchDlg.buttonSelected
    q = m.searchDlg.text.Trim()
    m.top.getScene().dialog = invalid
    m.searchDlg = invalid

    if btn = 0
        m.searchQuery = q
        loadChannels(0, false)
    else if btn = 1
        m.searchQuery = ""
        loadChannels(0, false)
    end if
    restoreZoneFocus()
end sub

sub toggleHideFocusedCategory()
    idx = m.categoryList.itemFocused
    if idx < 0 or idx >= m.categories.Count() then return
    cat = m.categories[idx]
    if cat.id = "all" or cat.id = "__favorites__" or cat.id = "__recent__" then return

    hiddenMap = m.settings.hiddenCategories
    if hiddenMap = invalid then hiddenMap = {}
    key = "live_" + cat.id
    if hiddenMap[key] = true
        hiddenMap.Delete(key)
    else
        hiddenMap[key] = true
    end if
    m.settings.hiddenCategories = hiddenMap
    Storage_SaveSettings(m.settings)
    loadCategories()
end sub

sub toggleFavoriteFocusedChannel()
    idx = m.channelList.itemFocused
    if idx < 0 or idx >= m.channels.Count() then return
    ch = m.channels[idx]
    added = Storage_ToggleFavorite(ch)
    ch.isFavorite = added
    node = m.channelList.content.getChild(idx)
    if node <> invalid
        node.setField("isFavorite", added)
    end if
end sub

sub updateTopButtons()
    m.btnSearchBg.uri = "pkg:/images/btn_normal.9.png"
    m.btnToggleHiddenBg.uri = "pkg:/images/btn_normal.9.png"
    m.btnBackBg.uri = "pkg:/images/btn_normal.9.png"
    if m.focusZone = "topbar"
        if m.topBtnIdx = 0 then m.btnSearchBg.uri = "pkg:/images/btn_focus.9.png"
        if m.topBtnIdx = 1 then m.btnToggleHiddenBg.uri = "pkg:/images/btn_focus.9.png"
        if m.topBtnIdx = 2 then m.btnBackBg.uri = "pkg:/images/btn_focus.9.png"
    end if
end sub

sub restoreZoneFocus()
    if m.focusZone = "categories"
        m.categoryList.setFocus(true)
    else if m.focusZone = "channels"
        m.channelList.setFocus(true)
    else
        m.top.setFocus(true)
    end if
    updateTopButtons()
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false
    if not m.top.visible then return false
    Config_Log("LiveTVScene", "key=" + key)

    if key = "back"
        m.top.eventOutput = { action: "close" }
        return true
    end if

    if key = "options"
        if m.focusZone = "categories"
            toggleHideFocusedCategory()
            return true
        else if m.focusZone = "channels"
            toggleFavoriteFocusedChannel()
            return true
        end if
    end if

    if key = "play" and m.focusZone = "channels"
        idx = m.channelList.itemFocused
        if idx >= 0 and idx < m.channels.Count()
            m.top.eventOutput = { action: "play", item: m.channels[idx], queue: m.channels, queueIndex: idx }
            return true
        end if
    end if

    if m.focusZone = "topbar"
        if key = "left" and m.topBtnIdx > 0
            m.topBtnIdx = m.topBtnIdx - 1
            updateTopButtons()
            return true
        else if key = "right" and m.topBtnIdx < 2
            m.topBtnIdx = m.topBtnIdx + 1
            updateTopButtons()
            return true
        else if key = "down"
            if m.channels.Count() > 0
                m.focusZone = "channels"
                m.channelList.setFocus(true)
            else
                m.focusZone = "categories"
                m.categoryList.setFocus(true)
            end if
            updateTopButtons()
            return true
        else if key = "OK"
            if m.topBtnIdx = 0
                openSearchDialog()
            else if m.topBtnIdx = 1
                m.settings.showHiddenCategories = not (m.settings.showHiddenCategories = true)
                Storage_SaveSettings(m.settings)
                updateHiddenBtnLabel()
                loadCategories()
            else
                m.top.eventOutput = { action: "close" }
            end if
            return true
        end if
        return true
    end if

    if m.focusZone = "categories"
        if key = "right" and m.channels.Count() > 0
            m.focusZone = "channels"
            m.channelList.setFocus(true)
            return true
        else if key = "up" and m.categoryList.itemFocused = 0
            m.focusZone = "topbar"
            m.top.setFocus(true)
            updateTopButtons()
            return true
        end if
    else if m.focusZone = "channels"
        if key = "left"
            m.focusZone = "categories"
            m.categoryList.setFocus(true)
            return true
        else if key = "up" and m.channelList.itemFocused = 0
            m.focusZone = "topbar"
            m.top.setFocus(true)
            updateTopButtons()
            return true
        end if
    end if

    return false
end function
