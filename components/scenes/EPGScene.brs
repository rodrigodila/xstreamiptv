sub init()
    m.top.focusable = true
    Config_Log("EPGScene", "init")
    m.statusLbl = m.top.findNode("statusLbl")
    m.btnSyncBg = m.top.findNode("btnSyncBg")
    m.btnSearchBg = m.top.findNode("btnSearchBg")
    m.btnBackBg = m.top.findNode("btnBackBg")

    m.selChannelLbl = m.top.findNode("selChannelLbl")
    m.selTimeLbl = m.top.findNode("selTimeLbl")
    m.selProgTitle = m.top.findNode("selProgTitle")
    m.selProgDesc = m.top.findNode("selProgDesc")

    m.epgList = m.top.findNode("epgList")
    m.emptyLbl = m.top.findNode("emptyLbl")
    m.loadingOverlay = m.top.findNode("loadingOverlay")
    m.loadingMsg = m.top.findNode("loadingMsg")

    m.epgList.observeField("itemFocused", "onRowFocused")
    m.epgList.observeField("itemSelected", "onRowSelected")

    m.focusZone = "list"
    m.topBtnIdx = 0
    m.rows = []
    m.channelsQueue = []
    m.searchQuery = ""
    m.currentPage = 0
    m.hasMore = false
    m.isLoadingMore = false
    m.catalogTask = invalid
    m.syncTask = invalid
    m.activeConn = invalid
end sub

function onShow(params as Object) as Boolean
    Config_Log("EPGScene", "onShow")
    curConn = Storage_GetActiveConnection()
    if params <> invalid and params.resuming = true and m.activeConn <> invalid and curConn <> invalid and m.activeConn.id = curConn.id and m.rows.Count() > 0
        m.focusZone = "list"
        m.epgList.setFocus(true)
        updateTopButtons()
        return true
    end if

    m.activeConn = curConn
    m.loadingOverlay.visible = false
    m.searchQuery = ""

    if m.activeConn = invalid
        m.emptyLbl.visible = true
        m.emptyLbl.text = "Conecte uma lista IPTV para visualizar o Guia EPG."
        m.focusZone = "topbar"
        m.topBtnIdx = 2
        updateTopButtons()
        m.top.setFocus(true)
        return true
    end if

    loadEpgRows(0, false)
    m.focusZone = "list"
    m.epgList.setFocus(true)
    updateTopButtons()
    return true
end function

function onHide() as Boolean
    Config_Log("EPGScene", "onHide")
    if m.catalogTask <> invalid then m.catalogTask.control = "stop"
    if m.syncTask <> invalid then m.syncTask.control = "stop"
    return true
end function

sub loadEpgRows(page as Integer, appendMode as Boolean)
    if m.activeConn = invalid then return
    m.currentPage = page
    m.isLoadingMore = appendMode

    if m.catalogTask <> invalid then m.catalogTask.control = "stop"
    m.catalogTask = CreateObject("roSGNode", "CatalogTask")
    m.catalogTask.action = "load_epg"
    m.catalogTask.connectionId = m.activeConn.id
    m.catalogTask.query = m.searchQuery
    m.catalogTask.page = page
    m.catalogTask.pageSize = 40
    m.catalogTask.settings = Storage_GetSettings()
    m.catalogTask.observeField("result", "onEpgLoaded")
    m.catalogTask.control = "RUN"
end sub

sub onEpgLoaded()
    res = m.catalogTask.result
    if res = invalid or res.ok <> true then return

    m.hasMore = res.hasMore
    if not m.isLoadingMore
        m.rows = []
        m.channelsQueue = []
        m.epgRoot = CreateObject("roSGNode", "ContentNode")
    end if

    for each r in res.rows
        m.rows.Push(r)
        m.channelsQueue.Push(r.channel)
        node = m.epgRoot.createChild("ContentNode")
        node.title = r.channel.title
        node.hdPosterUrl = r.channel.poster
        numTxt = ""
        if r.channel.num <> invalid then numTxt = StrI(r.channel.num).Trim()
        node.addFields({
            numText: numTxt
            nowTitle: r.nowTitle
            nowTime: r.nowTime
            progress: r.progress
            nextTitle: r.nextTitle
            nextTime: r.nextTime
        })
    end for

    if not m.isLoadingMore
        m.epgList.content = m.epgRoot
    end if

    m.statusLbl.text = StrI(res.totalCount).Trim() + " canais no guia"
    if m.rows.Count() = 0
        m.emptyLbl.visible = true
        m.emptyLbl.text = "Nenhum canal encontrado. Sincronize o EPG XMLTV ou sua playlist."
    else
        m.emptyLbl.visible = false
        if not m.isLoadingMore then showDetailForRow(0)
    end if
    m.isLoadingMore = false
end sub

sub onRowFocused()
    idx = m.epgList.itemFocused
    if idx < 0 or idx >= m.rows.Count() then return
    showDetailForRow(idx)

    if m.hasMore and not m.isLoadingMore and idx >= m.rows.Count() - 8
        loadEpgRows(m.currentPage + 1, true)
    end if
end sub

sub showDetailForRow(idx as Integer)
    r = m.rows[idx]
    m.selChannelLbl.text = r.channel.title
    if r.nowTime <> ""
        m.selTimeLbl.text = r.nowTime
    else
        m.selTimeLbl.text = "Horario nao disponivel"
    end if
    m.selProgTitle.text = r.nowTitle
    if r.nowDesc <> ""
        m.selProgDesc.text = r.nowDesc
    else
        m.selProgDesc.text = "Clique em 'Atualizar EPG' para baixar a programacao completa XMLTV."
    end if
end sub

sub onRowSelected()
    idx = m.epgList.itemSelected
    if idx < 0 or idx >= m.channelsQueue.Count() then return
    m.top.eventOutput = {
        action: "play"
        item: m.channelsQueue[idx]
        queue: m.channelsQueue
        queueIndex: idx
    }
end sub

sub syncEpgNow()
    if m.activeConn = invalid then return
    m.loadingOverlay.visible = true
    m.loadingMsg.text = "Baixando guia XMLTV..."
    if m.syncTask <> invalid then m.syncTask.control = "stop"
    m.syncTask = CreateObject("roSGNode", "SyncTask")
    m.syncTask.action = "sync_epg"
    m.syncTask.connection = m.activeConn
    m.syncTask.observeField("progressMsg", "onSyncProgress")
    m.syncTask.observeField("result", "onSyncResult")
    m.syncTask.control = "RUN"
end sub

sub onSyncProgress()
    if m.syncTask <> invalid then m.loadingMsg.text = m.syncTask.progressMsg
end sub

sub onSyncResult()
    m.loadingOverlay.visible = false
    res = m.syncTask.result
    if res <> invalid and res.ok = true
        m.statusLbl.text = "EPG atualizado (" + StrI(res.programmeCount).Trim() + " programas)"
        loadEpgRows(0, false)
    else
        err = "Falha ao atualizar EPG."
        if res <> invalid and res.error <> invalid then err = res.error
        m.statusLbl.text = err
    end if
    m.focusZone = "list"
    m.epgList.setFocus(true)
    updateTopButtons()
end sub

sub openSearchDialog()
    dlg = CreateObject("roSGNode", "KeyboardDialog")
    dlg.title = "Filtrar Canal no EPG"
    dlg.text = m.searchQuery
    dlg.buttons = ["Filtrar", "Limpar", "Cancelar"]
    dlg.observeField("buttonSelected", "onSearchBtn")
    m.searchDlg = dlg
    m.top.getScene().dialog = dlg
end sub

sub onSearchBtn()
    if m.searchDlg = invalid then return
    btn = m.searchDlg.buttonSelected
    q = m.searchDlg.text.Trim()
    m.top.getScene().dialog = invalid
    m.searchDlg = invalid
    if btn = 0
        m.searchQuery = q
        loadEpgRows(0, false)
    else if btn = 1
        m.searchQuery = ""
        loadEpgRows(0, false)
    end if
    m.focusZone = "list"
    m.epgList.setFocus(true)
    updateTopButtons()
end sub

sub updateTopButtons()
    m.btnSyncBg.uri = "pkg:/images/btn_normal.9.png"
    m.btnSearchBg.uri = "pkg:/images/btn_normal.9.png"
    m.btnBackBg.uri = "pkg:/images/btn_normal.9.png"
    if m.focusZone = "topbar"
        if m.topBtnIdx = 0 then m.btnSyncBg.uri = "pkg:/images/btn_focus.9.png"
        if m.topBtnIdx = 1 then m.btnSearchBg.uri = "pkg:/images/btn_focus.9.png"
        if m.topBtnIdx = 2 then m.btnBackBg.uri = "pkg:/images/btn_focus.9.png"
    end if
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false
    if not m.top.visible then return false
    Config_Log("EPGScene", "key=" + key)
    if m.loadingOverlay.visible then return true

    if key = "back"
        m.top.eventOutput = { action: "close" }
        return true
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
        else if key = "down" and m.rows.Count() > 0
            m.focusZone = "list"
            m.epgList.setFocus(true)
            updateTopButtons()
            return true
        else if key = "OK"
            if m.topBtnIdx = 0
                syncEpgNow()
            else if m.topBtnIdx = 1
                openSearchDialog()
            else
                m.top.eventOutput = { action: "close" }
            end if
            return true
        end if
        return true
    end if

    if m.focusZone = "list" and key = "up" and m.epgList.itemFocused = 0
        m.focusZone = "topbar"
        m.top.setFocus(true)
        updateTopButtons()
        return true
    end if

    return false
end function
