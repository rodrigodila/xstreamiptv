sub init()
    m.top.focusable = true
    Config_Log("LoginScene", "init")
    m.tabXtreamBg = m.top.findNode("tabXtreamBg")
    m.tabM3uBg = m.top.findNode("tabM3uBg")

    m.fieldBgs = [
        m.top.findNode("field0Bg")
        m.top.findNode("field1Bg")
        m.top.findNode("field2Bg")
        m.top.findNode("field3Bg")
    ]
    m.fieldTitles = [
        m.top.findNode("field0Title")
        m.top.findNode("field1Title")
        m.top.findNode("field2Title")
        m.top.findNode("field3Title")
    ]
    m.fieldVals = [
        m.top.findNode("field0Val")
        m.top.findNode("field1Val")
        m.top.findNode("field2Val")
        m.top.findNode("field3Val")
    ]
    m.field3Group = m.top.findNode("field3")

    m.btnConnectBg = m.top.findNode("btnConnectBg")
    m.btnClearBg = m.top.findNode("btnClearBg")
    m.btnCancelBg = m.top.findNode("btnCancelBg")
    m.statusLabel = m.top.findNode("statusLabel")

    m.savedList = m.top.findNode("savedList")
    m.emptySavedLbl = m.top.findNode("emptySavedLbl")
    m.loadingOverlay = m.top.findNode("loadingOverlay")
    m.loadingMsg = m.top.findNode("loadingMsg")

    m.savedList.observeField("itemSelected", "onSavedConnSelected")

    m.mode = "xtream"
    m.editId = ""
    m.formData = {
        name: ""
        serverUrl: ""
        username: ""
        password: ""
        m3uUrl: ""
        epgUrl: ""
    }

    ' focusRow: 0=tabs, 1..4=fields, 5=buttons, 6=savedList
    m.focusRow = 1
    m.tabCol = 0
    m.btnCol = 0
    m.editingFieldIdx = -1
    m.syncTask = invalid
end sub

function onShow(params as Object) as Boolean
    Config_Log("LoginScene", "onShow")
    m.statusLabel.text = ""
    m.loadingOverlay.visible = false
    m.editId = ""
    m.formData = { name: "", serverUrl: "", username: "", password: "", m3uUrl: "", epgUrl: "" }

    if params <> invalid and params.editConnection <> invalid
        c = params.editConnection
        m.editId = c.id
        m.mode = c.type
        m.formData.name = c.name
        if c.type = "xtream"
            m.formData.serverUrl = c.serverUrl
            m.formData.username = c.username
            m.formData.password = c.password
        else
            m.formData.m3uUrl = c.m3uUrl
            if c.epgUrl <> invalid then m.formData.epgUrl = c.epgUrl
        end if
    end if

    loadSavedConnections()
    m.focusRow = 1
    refreshFormUi()
    updateFocusVisuals()
    m.top.setFocus(true)
    return true
end function

function onHide() as Boolean
    Config_Log("LoginScene", "onHide")
    if m.syncTask <> invalid
        m.syncTask.control = "stop"
        m.syncTask = invalid
    end if
    return true
end function

sub loadSavedConnections()
    conns = Storage_GetConnections()
    activeId = Storage_GetActiveConnectionId()
    m.savedConns = conns

    if conns.Count() = 0
        m.savedList.content = invalid
        m.emptySavedLbl.visible = true
        return
    end if

    m.emptySavedLbl.visible = false
    root = CreateObject("roSGNode", "ContentNode")
    for each c in conns
        node = root.createChild("ContentNode")
        node.title = c.name
        if c.type = "xtream"
            node.description = "Xtream • " + c.serverUrl
        else
            node.description = "M3U • " + c.m3uUrl
        end if
        rText = "Conectar"
        if c.id = activeId then rText = "Ativa"
        node.addFields({ rightText: rText, isActive: (c.id = activeId) })
    end for
    m.savedList.content = root
end sub

sub refreshFormUi()
    if m.mode = "xtream"
        m.field3Group.visible = true
        m.fieldTitles[0].text = "Nome da Conexao"
        m.fieldTitles[1].text = "Endereco do Servidor (URL, ex: http://dominio:8080)"
        m.fieldTitles[2].text = "Usuario"
        m.fieldTitles[3].text = "Senha"

        setFieldDisplay(0, m.formData.name, "Minha TV Xtream")
        setFieldDisplay(1, m.formData.serverUrl, "http://servidor.com:8080")
        setFieldDisplay(2, m.formData.username, "Toque OK para inserir usuario")
        if m.formData.password <> ""
            m.fieldVals[3].text = "********"
            m.fieldVals[3].color = "0xF8FAFCFF"
        else
            m.fieldVals[3].text = "Toque OK para inserir senha"
            m.fieldVals[3].color = "0x64748BFF"
        end if
    else
        m.field3Group.visible = false
        m.fieldTitles[0].text = "Nome da Lista"
        m.fieldTitles[1].text = "URL da Playlist M3U / M3U8"
        m.fieldTitles[2].text = "URL do Guia EPG XMLTV (Opcional)"

        setFieldDisplay(0, m.formData.name, "Minha Lista M3U")
        setFieldDisplay(1, m.formData.m3uUrl, "http://servidor.com/lista.m3u8")
        setFieldDisplay(2, m.formData.epgUrl, "Opcional: http://servidor.com/epg.xml")
    end if
end sub

sub setFieldDisplay(idx as Integer, val as String, placeholder as String)
    if val <> invalid and val.Trim() <> ""
        m.fieldVals[idx].text = val
        m.fieldVals[idx].color = "0xF8FAFCFF"
    else
        m.fieldVals[idx].text = placeholder
        m.fieldVals[idx].color = "0x64748BFF"
    end if
end sub

sub updateFocusVisuals()
    ' Abas
    if m.mode = "xtream"
        m.tabXtreamBg.uri = "pkg:/images/btn_focus.9.png"
        m.tabM3uBg.uri = "pkg:/images/btn_normal.9.png"
    else
        m.tabXtreamBg.uri = "pkg:/images/btn_normal.9.png"
        m.tabM3uBg.uri = "pkg:/images/btn_focus.9.png"
    end if
    if m.focusRow = 0
        if m.tabCol = 0 then m.tabXtreamBg.uri = "pkg:/images/card_focus.9.png"
        if m.tabCol = 1 then m.tabM3uBg.uri = "pkg:/images/card_focus.9.png"
    end if

    ' Campos
    for i = 0 to 3
        if m.focusRow = i + 1
            m.fieldBgs[i].uri = "pkg:/images/card_focus.9.png"
        else
            m.fieldBgs[i].uri = "pkg:/images/card_bg.9.png"
        end if
    end for

    ' Botoes
    m.btnConnectBg.uri = "pkg:/images/btn_normal.9.png"
    m.btnClearBg.uri = "pkg:/images/btn_normal.9.png"
    m.btnCancelBg.uri = "pkg:/images/btn_normal.9.png"
    if m.focusRow = 5
        if m.btnCol = 0 then m.btnConnectBg.uri = "pkg:/images/btn_focus.9.png"
        if m.btnCol = 1 then m.btnClearBg.uri = "pkg:/images/btn_focus.9.png"
        if m.btnCol = 2 then m.btnCancelBg.uri = "pkg:/images/btn_focus.9.png"
    end if
end sub

sub openKeyboardForField(idx as Integer)
    m.editingFieldIdx = idx
    dlg = CreateObject("roSGNode", "KeyboardDialog")
    dlg.title = m.fieldTitles[idx].text

    curVal = ""
    if idx = 0
        curVal = m.formData.name
    else if idx = 1
        if m.mode = "xtream" then curVal = m.formData.serverUrl else curVal = m.formData.m3uUrl
        if curVal = "" then curVal = "http://"
    else if idx = 2
        if m.mode = "xtream" then curVal = m.formData.username else curVal = m.formData.epgUrl
    else if idx = 3
        curVal = m.formData.password
        if dlg.keyboard <> invalid and dlg.keyboard.textEditBox <> invalid
            dlg.keyboard.textEditBox.secureMode = true
        end if
    end if

    dlg.text = curVal
    dlg.buttons = ["Confirmar", "Cancelar"]
    dlg.observeField("buttonSelected", "onKeyboardDone")
    m.activeKeyboard = dlg
    m.top.getScene().dialog = dlg
end sub

sub onKeyboardDone()
    if m.activeKeyboard = invalid then return
    btn = m.activeKeyboard.buttonSelected
    val = m.activeKeyboard.text
    m.top.getScene().dialog = invalid
    m.activeKeyboard = invalid
    m.top.setFocus(true)

    if btn = 0
        val = val.Trim()
        idx = m.editingFieldIdx
        if idx = 0
            m.formData.name = val
        else if idx = 1
            if m.mode = "xtream" then m.formData.serverUrl = val else m.formData.m3uUrl = val
        else if idx = 2
            if m.mode = "xtream" then m.formData.username = val else m.formData.epgUrl = val
        else if idx = 3
            m.formData.password = val
        end if
        refreshFormUi()
    end if
end sub

sub submitLogin()
    m.statusLabel.text = ""
    nameVal = m.formData.name.Trim()

    if m.mode = "xtream"
        if nameVal = "" then nameVal = "Conexao Xtream"
        srv = m.formData.serverUrl.Trim()
        usr = m.formData.username.Trim()
        pwd = m.formData.password
        if not Network_IsValidUrl(srv)
            m.statusLabel.text = "Informe uma URL de servidor valida iniciando com http:// ou https://"
            return
        end if
        if usr = "" or pwd = ""
            m.statusLabel.text = "Informe usuario e senha da conta Xtream Codes."
            return
        end if

        conn = {
            id: m.editId
            type: "xtream"
            name: nameVal
            serverUrl: srv
            username: usr
            password: pwd
        }
        startSyncConnection(conn, "sync_xtream")
    else
        if nameVal = "" then nameVal = "Lista M3U"
        m3u = m.formData.m3uUrl.Trim()
        epg = m.formData.epgUrl.Trim()
        if not Network_IsValidUrl(m3u)
            m.statusLabel.text = "Informe uma URL M3U/M3U8 valida iniciando com http:// ou https://"
            return
        end if
        if epg <> "" and not Network_IsValidUrl(epg)
            m.statusLabel.text = "URL de EPG invalida. Deixe em branco ou informe http(s)://..."
            return
        end if

        conn = {
            id: m.editId
            type: "m3u"
            name: nameVal
            m3uUrl: m3u
            epgUrl: epg
        }
        startSyncConnection(conn, "sync_m3u")
    end if
end sub

sub startSyncConnection(conn as Object, taskAction as String)
    if conn.id = invalid or conn.id = ""
        conn.id = Storage_GenerateId("conn")
    end if
    m.pendingConn = conn

    m.loadingOverlay.visible = true
    m.loadingMsg.text = "Conectando e baixando canais..."

    m.syncTask = CreateObject("roSGNode", "SyncTask")
    m.syncTask.action = taskAction
    m.syncTask.connection = conn
    m.syncTask.observeField("progressMsg", "onTaskProgress")
    m.syncTask.observeField("result", "onTaskResult")
    m.syncTask.control = "RUN"
end sub

sub onTaskProgress()
    if m.syncTask <> invalid
        m.loadingMsg.text = m.syncTask.progressMsg
    end if
end sub

sub onTaskResult()
    res = m.syncTask.result
    m.loadingOverlay.visible = false
    if res = invalid or res.ok <> true
        errMsg = "Erro ao conectar ao servidor."
        if res <> invalid and res.error <> invalid then errMsg = res.error
        m.statusLabel.text = errMsg
        m.top.setFocus(true)
        return
    end if

    ' Se M3U detectou url-tvg e o usuario nao informou, salva automaticamente
    if res.summary <> invalid and res.summary.detectedTvgUrl <> invalid and res.summary.detectedTvgUrl <> ""
        if m.pendingConn.epgUrl = invalid or m.pendingConn.epgUrl = ""
            m.pendingConn.epgUrl = res.summary.detectedTvgUrl
        end if
    end if
    m.pendingConn = Storage_UpsertConnection(m.pendingConn)
    Storage_SetActiveConnectionId(m.pendingConn.id)
    if res.summary <> invalid
        Storage_SetMemorySummary(m.pendingConn.id, res.summary)
    end if

    m.top.eventOutput = {
        action: "login_success"
        connection: m.pendingConn
        summary: res.summary
    }
end sub

sub onSavedConnSelected()
    idx = m.savedList.itemSelected
    if idx < 0 or idx >= m.savedConns.Count() then return
    conn = m.savedConns[idx]
    act = "sync_m3u"
    if conn.type = "xtream" then act = "sync_xtream"
    startSyncConnection(conn, act)
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false
    if not m.top.visible then return false
    Config_Log("LoginScene", "key=" + key)
    if m.loadingOverlay.visible then return true

    if key = "back"
        if m.focusRow = 6
            m.focusRow = 1
            m.top.setFocus(true)
            updateFocusVisuals()
            return true
        end if
        m.top.eventOutput = { action: "close" }
        return true
    end if

    if m.focusRow = 6
        if key = "left"
            m.focusRow = 1
            m.top.setFocus(true)
            updateFocusVisuals()
            return true
        end if
        return false
    end if

    maxFieldRow = 4
    if m.mode = "m3u" then maxFieldRow = 3

    if key = "up"
        if m.focusRow = 5
            m.focusRow = maxFieldRow
        else if m.focusRow > 0
            m.focusRow = m.focusRow - 1
        end if
        updateFocusVisuals()
        return true
    else if key = "down"
        if m.focusRow < maxFieldRow
            m.focusRow = m.focusRow + 1
        else if m.focusRow = maxFieldRow
            m.focusRow = 5
        end if
        updateFocusVisuals()
        return true
    else if key = "left"
        if m.focusRow = 0
            m.tabCol = 0
            m.mode = "xtream"
            refreshFormUi()
        else if m.focusRow = 5 and m.btnCol > 0
            m.btnCol = m.btnCol - 1
        end if
        updateFocusVisuals()
        return true
    else if key = "right"
        if m.focusRow = 0
            if m.tabCol = 0
                m.tabCol = 1
                m.mode = "m3u"
                refreshFormUi()
            else if m.savedConns.Count() > 0
                m.focusRow = 6
                m.savedList.setFocus(true)
            end if
        else if m.focusRow >= 1 and m.focusRow <= 4
            if m.savedConns.Count() > 0
                m.focusRow = 6
                m.savedList.setFocus(true)
            end if
        else if m.focusRow = 5
            if m.btnCol < 2
                m.btnCol = m.btnCol + 1
            else if m.savedConns.Count() > 0
                m.focusRow = 6
                m.savedList.setFocus(true)
            end if
        end if
        updateFocusVisuals()
        return true
    else if key = "OK"
        if m.focusRow = 0
            if m.tabCol = 0 then m.mode = "xtream" else m.mode = "m3u"
            refreshFormUi()
            updateFocusVisuals()
        else if m.focusRow >= 1 and m.focusRow <= 4
            openKeyboardForField(m.focusRow - 1)
        else if m.focusRow = 5
            if m.btnCol = 0
                submitLogin()
            else if m.btnCol = 1
                m.formData = { name: "", serverUrl: "", username: "", password: "", m3uUrl: "", epgUrl: "" }
                refreshFormUi()
            else if m.btnCol = 2
                m.top.eventOutput = { action: "close" }
            end if
        end if
        return true
    end if

    return false
end function
