sub init()
    m.top.focusable = true
    Config_Log("ProfileScene", "init")
    m.connNameLbl = m.top.findNode("connNameLbl")
    m.connTypeLbl = m.top.findNode("connTypeLbl")
    m.userServerLbl = m.top.findNode("userServerLbl")
    m.statusLbl = m.top.findNode("statusLbl")
    m.expLbl = m.top.findNode("expLbl")
    m.consLbl = m.top.findNode("consLbl")
    m.catalogStatsLbl = m.top.findNode("catalogStatsLbl")

    m.btnSwitchBg = m.top.findNode("btnSwitchBg")
    m.btnSettingsBg = m.top.findNode("btnSettingsBg")
    m.btnBackBg = m.top.findNode("btnBackBg")

    m.btnIdx = 0
    m.summaryTask = invalid
end sub

function onShow(params as Object) as Boolean
    Config_Log("ProfileScene", "onShow")
    conn = Storage_GetActiveConnection()
    if conn = invalid
        m.connNameLbl.text = "Nenhuma Conta Conectada"
        m.connTypeLbl.text = "Adicione uma conta Xtream Codes ou lista M3U"
        m.userServerLbl.text = "-"
        m.statusLbl.text = "Desconectado"
        m.statusLbl.color = "0xEF4444FF"
        m.expLbl.text = "-"
        m.consLbl.text = "-"
        m.catalogStatsLbl.text = "0 canais • 0 filmes • 0 series"
    else
        m.connNameLbl.text = conn.name
        if conn.type = "xtream"
            m.connTypeLbl.text = "XTREAM CODES API"
            m.userServerLbl.text = conn.username + " @ " + conn.serverUrl
        else
            m.connTypeLbl.text = "LISTA M3U / M3U8"
            m.userServerLbl.text = conn.m3uUrl
        end if

        summary = Storage_GetMemorySummary(conn.id)
        applySummary(summary)
        if summary = invalid
            if m.summaryTask <> invalid then m.summaryTask.control = "stop"
            m.summaryTask = CreateObject("roSGNode", "CatalogTask")
            m.summaryTask.action = "load_summary"
            m.summaryTask.connectionId = conn.id
            m.summaryTask.observeField("result", "onSummaryLoaded")
            m.summaryTask.control = "RUN"
        end if
    end if

    m.btnIdx = 0
    updateButtons()
    m.top.setFocus(true)
    return true
end function

sub onSummaryLoaded()
    if m.summaryTask = invalid then return
    res = m.summaryTask.result
    m.summaryTask = invalid
    if res <> invalid and res.ok = true and res.summary <> invalid
        Storage_SetMemorySummary(res.connId, res.summary)
        applySummary(res.summary)
    end if
end sub

sub applySummary(summary as Object)
    if summary <> invalid
            m.catalogStatsLbl.text = StrI(summary.liveCount).Trim() + " canais  •  " + StrI(summary.vodCount).Trim() + " filmes  •  " + StrI(summary.seriesCount).Trim() + " series"
            if summary.userInfo <> invalid
                ui = summary.userInfo
                st = "Ativa"
                if ui.status <> invalid then st = ui.status.ToStr()
                m.statusLbl.text = st
                if LCase(st) = "active" or LCase(st) = "ativa"
                    m.statusLbl.color = "0x22C55EFF"
                else
                    m.statusLbl.color = "0xF59E0BFF"
                end if

                if ui.exp_date <> invalid and ui.exp_date.ToStr() <> "" and ui.exp_date.ToStr() <> "null"
                    expSec = Int(Val(ui.exp_date.ToStr()))
                    if expSec > 0
                        dt = CreateObject("roDateTime")
                        dt.FromSeconds(expSec)
                        dt.ToLocalTime()
                        m.expLbl.text = dt.AsDateString("short-date")
                    else
                        m.expLbl.text = "Ilimitado"
                    end if
                else
                    m.expLbl.text = "Ilimitado"
                end if

                actCons = "0"
                maxCons = "1"
                if ui.active_cons <> invalid then actCons = ui.active_cons.ToStr()
                if ui.max_connections <> invalid then maxCons = ui.max_connections.ToStr()
                m.consLbl.text = actCons + " / " + maxCons
            else
                m.statusLbl.text = "Lista Carregada"
                m.statusLbl.color = "0x22C55EFF"
                m.expLbl.text = "Nao aplicavel (M3U)"
                m.consLbl.text = "-"
            end if
        else
            m.statusLbl.text = "Aguardando sincronizacao"
            m.statusLbl.color = "0xF59E0BFF"
            m.expLbl.text = "-"
            m.consLbl.text = "-"
            m.catalogStatsLbl.text = "Lista nao carregada"
        end if
end sub

sub cleanupSummaryTask()
    if m.summaryTask <> invalid
        m.summaryTask.control = "stop"
        m.summaryTask = invalid
    end if
end sub
function onHide() as Boolean
    cleanupSummaryTask()
    Config_Log("ProfileScene", "onHide")
    return true
end function

sub updateButtons()
    m.btnSwitchBg.uri = "pkg:/images/btn_normal.9.png"
    m.btnSettingsBg.uri = "pkg:/images/btn_normal.9.png"
    m.btnBackBg.uri = "pkg:/images/btn_normal.9.png"
    if m.btnIdx = 0 then m.btnSwitchBg.uri = "pkg:/images/btn_focus.9.png"
    if m.btnIdx = 1 then m.btnSettingsBg.uri = "pkg:/images/btn_focus.9.png"
    if m.btnIdx = 2 then m.btnBackBg.uri = "pkg:/images/btn_focus.9.png"
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false
    if not m.top.visible then return false
    Config_Log("ProfileScene", "key=" + key)

    if key = "back"
        m.top.eventOutput = { action: "close" }
        return true
    end if

    if key = "left" and m.btnIdx > 0
        m.btnIdx = m.btnIdx - 1
        updateButtons()
        return true
    else if key = "right" and m.btnIdx < 2
        m.btnIdx = m.btnIdx + 1
        updateButtons()
        return true
    else if key = "up"
        m.btnIdx = 2
        updateButtons()
        return true
    else if key = "down" and m.btnIdx = 2
        m.btnIdx = 0
        updateButtons()
        return true
    else if key = "OK"
        if m.btnIdx = 0
            m.top.eventOutput = { action: "open_login" }
        else if m.btnIdx = 1
            m.top.eventOutput = { action: "open_settings" }
        else
            m.top.eventOutput = { action: "close" }
        end if
        return true
    end if

    return false
end function
