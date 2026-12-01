sub init()
    m.top.focusable = true
    Config_Log("SettingsScene", "init")
    print "[XStream] SettingsScene init"
    m.statusLbl = m.top.findNode("statusLbl")
    m.btnBackBg = m.top.findNode("btnBackBg")
    m.settingsList = m.top.findNode("settingsList")
    m.connList = m.top.findNode("connList")
    m.emptyConnLbl = m.top.findNode("emptyConnLbl")
    m.loadingOverlay = m.top.findNode("loadingOverlay")
    m.loadingMsg = m.top.findNode("loadingMsg")

    m.settingsList.observeField("itemSelected", "onSettingSelected")
    m.connList.observeField("itemSelected", "onConnSelected")

    m.focusZone = "settings"
    m.settings = Storage_GetSettings()
    m.conns = []
    m.syncTask = invalid
    m.selectedConnIdx = -1
end sub

function onShow(params as Object) as Boolean
    Config_Log("SettingsScene", "onShow")
    print "[XStream] SettingsScene onShow start"
    m.statusLbl.text = ""
    m.loadingOverlay.visible = false
    m.settings = Storage_GetSettings()
    renderSettingsList()
    renderConnectionsList()

    m.focusZone = "settings"
    m.btnBackBg.uri = "pkg:/images/btn_normal.9.png"
    m.settingsList.setFocus(true)
    print "[XStream] SettingsScene onShow end settingsList.hasFocus="; m.settingsList.hasFocus()
    return true
end function

function onHide() as Boolean
    Config_Log("SettingsScene", "onHide")
    if m.syncTask <> invalid then m.syncTask.control = "stop"
    return true
end function

sub renderSettingsList()
    s = m.settings
    fmtLabel = "HLS (.m3u8) - Recomendado"
    if s.liveStreamFormat = "ts" then fmtLabel = "MPEG-TS (.ts)"

    reconnLbl = "Desativada"
    if s.autoReconnect = true then reconnLbl = "Ativada (3 tentativas)"

    resumeLbl = "Desativado"
    if s.resumePlayback = true then resumeLbl = "Ativado"

    nextEpLbl = "Desativado"
    if s.autoNextEpisode = true then nextEpLbl = "Ativado"

    hiddenLbl = "Ocultas"
    if s.showHiddenCategories = true then hiddenLbl = "Visiveis"

    bannerVal = "Padrao do App"
    if s.customBannerUrl <> invalid and s.customBannerUrl <> "" then bannerVal = "Personalizado"

    clkOffset = 0
    if s.clockOffsetHours <> invalid then clkOffset = s.clockOffsetHours
    clkLbl = "Automatico (Sistema)"
    if clkOffset > 0
        clkLbl = "+" + StrI(clkOffset).Trim() + "h"
    else if clkOffset < 0
        clkLbl = StrI(clkOffset).Trim() + "h"
    end if

    m.settingItems = [
        { key: "add_conn", title: "Adicionar Nova Lista IPTV", desc: "Conectar via Xtream Codes API ou Lista M3U/M3U8", right: "+ Nova" }
        { key: "refresh_playlist", title: "Atualizar Playlist Ativa", desc: "Recarrega canais ao vivo, filmes e series do servidor", right: "Atualizar" }
        { key: "refresh_epg", title: "Atualizar Guia EPG (XMLTV)", desc: "Sincroniza grade de programacao da conexao ativa", right: "Sincronizar" }
        { key: "clock_offset", title: "Ajuste de Fuso Horario do Relogio", desc: "Corrige a hora da tela inicial caso o fuso da TV esteja errado", right: clkLbl }
        { key: "live_format", title: "Formato de Stream ao Vivo", desc: "Alterna entre HLS (.m3u8) e MPEG-TS (.ts) no Xtream", right: fmtLabel }
        { key: "auto_reconnect", title: "Reconexao Automatica do Player", desc: "Tenta reconectar automaticamente em falhas de rede", right: reconnLbl }
        { key: "resume_play", title: "Retomar Reproducao (VOD/Series)", desc: "Continua filmes e episodios de onde voce parou", right: resumeLbl }
        { key: "auto_next", title: "Proximo Episodio Automatico", desc: "Avanca automaticamente ao fim de cada episodio", right: nextEpLbl }
        { key: "show_hidden", title: "Categorias Ocultas na TV ao Vivo", desc: "Exibir ou ocultar categorias marcadas com *", right: hiddenLbl }
        { key: "custom_banner", title: "Banner Principal da Tela Inicial", desc: "Defina uma URL de imagem personalizada ou use o padrao", right: bannerVal }
        { key: "manage_favs", title: "Gerenciar Favoritos", desc: "Abrir lista de favoritos ou limpar todos os favoritos", right: "Abrir" }
        { key: "clear_history", title: "Limpar Historico de Reproducao", desc: "Remove lista de assistidos recentemente e ultimo canal", right: "Limpar" }
        { key: "app_info", title: "Informacoes do Aplicativo", desc: "Versao, plataforma e recursos do player", right: "Ver" }
        { key: "privacy", title: "Politica de Privacidade", desc: "Armazenamento local e seguranca de credenciais", right: "Ler" }
    ]

    root = CreateObject("roSGNode", "ContentNode")
    for each it in m.settingItems
        node = root.createChild("ContentNode")
        node.title = it.title
        node.description = it.desc
        node.addFields({ rightText: it.right, isActive: false })
    end for
    m.settingsList.content = root
end sub

sub renderConnectionsList()
    m.conns = Storage_GetConnections()
    activeId = Storage_GetActiveConnectionId()
    if m.conns.Count() = 0
        m.connList.content = invalid
        m.emptyConnLbl.visible = true
        return
    end if

    m.emptyConnLbl.visible = false
    root = CreateObject("roSGNode", "ContentNode")
    for each c in m.conns
        node = root.createChild("ContentNode")
        node.title = c.name
        if c.type = "xtream"
            node.description = "Xtream • " + c.serverUrl
        else
            node.description = "M3U • " + c.m3uUrl
        end if
        rTxt = "Inativa"
        isAct = (c.id = activeId)
        if isAct then rTxt = "Ativa"
        node.addFields({ rightText: rTxt, isActive: isAct })
    end for
    m.connList.content = root
end sub

sub onSettingSelected()
    idx = m.settingsList.itemSelected
    if idx < 0 or idx >= m.settingItems.Count() then return
    item = m.settingItems[idx]
    k = item.key

    if k = "add_conn"
        m.top.eventOutput = { action: "open_login" }
    else if k = "refresh_playlist"
        runActiveSync("playlist")
    else if k = "refresh_epg"
        runActiveSync("epg")
    else if k = "clock_offset"
        curOff = 0
        if m.settings.clockOffsetHours <> invalid then curOff = m.settings.clockOffsetHours
        curOff = curOff + 1
        if curOff > 3 then curOff = -4
        m.settings.clockOffsetHours = curOff
        Storage_SaveSettings(m.settings)
        renderSettingsList()
        if curOff = 0
            m.statusLbl.text = "Fuso do relogio definido para automatico do sistema."
        else if curOff > 0
            m.statusLbl.text = "Ajuste do relogio definido para +" + StrI(curOff).Trim() + "h."
        else
            m.statusLbl.text = "Ajuste do relogio definido para " + StrI(curOff).Trim() + "h."
        end if
        m.top.eventOutput = { action: "catalog_updated" }
    else if k = "live_format"
        if m.settings.liveStreamFormat = "m3u8"
            m.settings.liveStreamFormat = "ts"
        else
            m.settings.liveStreamFormat = "m3u8"
        end if
        Storage_SaveSettings(m.settings)
        renderSettingsList()
        m.statusLbl.text = "Formato alterado. Atualize a playlist para aplicar aos canais."
    else if k = "auto_reconnect"
        m.settings.autoReconnect = not (m.settings.autoReconnect = true)
        Storage_SaveSettings(m.settings)
        renderSettingsList()
    else if k = "resume_play"
        m.settings.resumePlayback = not (m.settings.resumePlayback = true)
        Storage_SaveSettings(m.settings)
        renderSettingsList()
    else if k = "auto_next"
        m.settings.autoNextEpisode = not (m.settings.autoNextEpisode = true)
        Storage_SaveSettings(m.settings)
        renderSettingsList()
    else if k = "show_hidden"
        m.settings.showHiddenCategories = not (m.settings.showHiddenCategories = true)
        Storage_SaveSettings(m.settings)
        renderSettingsList()
    else if k = "custom_banner"
        openBannerDialog()
    else if k = "manage_favs"
        openFavOptionsDialog()
    else if k = "clear_history"
        Storage_ClearHistory()
        m.statusLbl.text = "Historico de reproducao limpo com sucesso."
    else if k = "app_info"
        info = Config_GetAppInfo()
        showInfoDialog(info.appName + " v" + info.version, info.platform + Chr(10) + Chr(10) + info.description)
    else if k = "privacy"
        info = Config_GetAppInfo()
        showInfoDialog("Politica de Privacidade", info.privacyPolicy)
    end if
end sub

sub runActiveSync(kind as String)
    conn = Storage_GetActiveConnection()
    if conn = invalid
        m.statusLbl.text = "Nenhuma conexao ativa para atualizar."
        return
    end if

    m.loadingOverlay.visible = true
    m.loadingMsg.text = "Iniciando atualizacao..."
    if m.syncTask <> invalid then m.syncTask.control = "stop"
    m.syncTask = CreateObject("roSGNode", "SyncTask")
    if kind = "epg"
        m.syncTask.action = "sync_epg"
    else if conn.type = "xtream"
        m.syncTask.action = "sync_xtream"
    else
        m.syncTask.action = "sync_m3u"
    end if
    m.syncTask.connection = conn
    m.syncTask.observeField("progressMsg", "onSyncProgress")
    m.syncTask.observeField("result", "onSyncDone")
    m.syncTask.control = "RUN"
end sub

sub onSyncProgress()
    if m.syncTask <> invalid then m.loadingMsg.text = m.syncTask.progressMsg
end sub

sub onSyncDone()
    m.loadingOverlay.visible = false
    res = m.syncTask.result
    if res <> invalid and res.ok = true
        if res.action = "sync_epg"
            m.statusLbl.text = "EPG atualizado (" + StrI(res.programmeCount).Trim() + " programas)."
        else
            conn = Storage_GetActiveConnection()
            if conn <> invalid and res.summary <> invalid
                Storage_SetMemorySummary(conn.id, res.summary)
            end if
            m.statusLbl.text = "Playlist atualizada com sucesso!"
            m.top.eventOutput = { action: "catalog_updated" }
        end if
    else
        err = "Erro ao atualizar."
        if res <> invalid and res.error <> invalid then err = res.error
        m.statusLbl.text = err
    end if
    m.settingsList.setFocus(true)
end sub

sub onConnSelected()
    idx = m.connList.itemSelected
    if idx < 0 or idx >= m.conns.Count() then return
    m.selectedConnIdx = idx
    c = m.conns[idx]

    dlg = CreateObject("roSGNode", "Dialog")
    dlg.title = c.name
    dlg.message = "Escolha uma acao para esta conexao:"
    dlg.buttons = ["Ativar e Carregar", "Editar", "Excluir", "Cancelar"]
    dlg.observeField("buttonSelected", "onConnDialogBtn")
    m.connDlg = dlg
    m.top.getScene().dialog = dlg
end sub

sub onConnDialogBtn()
    if m.connDlg = invalid then return
    btn = m.connDlg.buttonSelected
    m.top.getScene().dialog = invalid
    m.connDlg = invalid

    c = m.conns[m.selectedConnIdx]
    if btn = 0
        Storage_SetActiveConnectionId(c.id)
        renderConnectionsList()
        runActiveSync("playlist")
    else if btn = 1
        m.top.eventOutput = { action: "open_login", editConnection: c }
    else if btn = 2
        Storage_DeleteConnection(c.id)
        delTask = CreateObject("roSGNode", "CatalogTask")
        delTask.action = "delete_cache"
        delTask.connectionId = c.id
        delTask.control = "RUN"
        m.delCacheTask = delTask
        renderConnectionsList()
        m.statusLbl.text = "Conexao '" + c.name + "' excluida."
        m.top.eventOutput = { action: "catalog_updated" }
    end if
    m.connList.setFocus(true)
end sub

sub openBannerDialog()
    dlg = CreateObject("roSGNode", "KeyboardDialog")
    dlg.title = "URL do Banner Personalizado (deixe vazio para padrao)"
    if m.settings.customBannerUrl <> invalid then dlg.text = m.settings.customBannerUrl
    dlg.buttons = ["Salvar", "Restaurar Padrao", "Cancelar"]
    dlg.observeField("buttonSelected", "onBannerBtn")
    m.bannerDlg = dlg
    m.top.getScene().dialog = dlg
end sub

sub onBannerBtn()
    if m.bannerDlg = invalid then return
    btn = m.bannerDlg.buttonSelected
    val = m.bannerDlg.text.Trim()
    m.top.getScene().dialog = invalid
    m.bannerDlg = invalid

    if btn = 0
        if val = "" or Network_IsValidUrl(val)
            m.settings.customBannerUrl = val
            Storage_SaveSettings(m.settings)
            renderSettingsList()
            m.statusLbl.text = "Banner atualizado."
        else
            m.statusLbl.text = "URL de imagem invalida."
        end if
    else if btn = 1
        m.settings.customBannerUrl = ""
        Storage_SaveSettings(m.settings)
        renderSettingsList()
        m.statusLbl.text = "Banner padrao restaurado."
    end if
    m.settingsList.setFocus(true)
end sub

sub openFavOptionsDialog()
    dlg = CreateObject("roSGNode", "Dialog")
    dlg.title = "Gerenciar Favoritos"
    dlg.message = "Deseja abrir sua lista de favoritos ou limpar todos?"
    dlg.buttons = ["Abrir Favoritos", "Limpar Todos", "Cancelar"]
    dlg.observeField("buttonSelected", "onFavOptBtn")
    m.favDlg = dlg
    m.top.getScene().dialog = dlg
end sub

sub onFavOptBtn()
    if m.favDlg = invalid then return
    btn = m.favDlg.buttonSelected
    m.top.getScene().dialog = invalid
    m.favDlg = invalid
    if btn = 0
        m.top.eventOutput = { action: "open_favorites" }
    else if btn = 1
        Storage_ClearFavorites()
        m.statusLbl.text = "Todos os favoritos foram removidos."
    end if
    m.settingsList.setFocus(true)
end sub

sub showInfoDialog(title as String, msg as String)
    dlg = CreateObject("roSGNode", "Dialog")
    dlg.title = title
    dlg.message = msg
    dlg.buttons = ["Fechar"]
    dlg.observeField("buttonSelected", "onInfoDlgClosed")
    m.infoDlg = dlg
    m.top.getScene().dialog = dlg
end sub

sub onInfoDlgClosed()
    m.top.getScene().dialog = invalid
    m.infoDlg = invalid
    m.settingsList.setFocus(true)
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false
    if not m.top.visible then return false
    Config_Log("SettingsScene", "key=" + key)
    if m.loadingOverlay.visible then return true

    if key = "back"
        m.top.eventOutput = { action: "close" }
        return true
    end if

    if m.focusZone = "settings"
        if key = "right" and m.conns.Count() > 0
            m.focusZone = "connections"
            m.connList.setFocus(true)
            return true
        else if key = "up" and m.settingsList.itemFocused = 0
            m.focusZone = "back"
            m.btnBackBg.uri = "pkg:/images/btn_focus.9.png"
            m.top.setFocus(true)
            return true
        end if
    else if m.focusZone = "connections"
        if key = "left"
            m.focusZone = "settings"
            m.settingsList.setFocus(true)
            return true
        else if key = "up" and m.connList.itemFocused = 0
            m.focusZone = "back"
            m.btnBackBg.uri = "pkg:/images/btn_focus.9.png"
            m.top.setFocus(true)
            return true
        end if
    else if m.focusZone = "back"
        if key = "down"
            m.focusZone = "settings"
            m.btnBackBg.uri = "pkg:/images/btn_normal.9.png"
            m.settingsList.setFocus(true)
            return true
        else if key = "OK"
            m.top.eventOutput = { action: "close" }
            return true
        end if
        return true
    end if

    return false
end function
