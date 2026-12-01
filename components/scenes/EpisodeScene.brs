sub init()
    m.top.focusable = true
    Config_Log("EpisodeScene", "init")
    m.backdropImg = m.top.findNode("backdropImg")
    m.coverImg = m.top.findNode("coverImg")
    m.seriesTitle = m.top.findNode("seriesTitle")
    m.seriesMeta = m.top.findNode("seriesMeta")
    m.seriesPlot = m.top.findNode("seriesPlot")
    m.btnSynopsisBg = m.top.findNode("btnSynopsisBg")
    m.btnFavBg = m.top.findNode("btnFavBg")
    m.btnFavLbl = m.top.findNode("btnFavLbl")
    m.btnBackBg = m.top.findNode("btnBackBg")
    m.seasonList = m.top.findNode("seasonList")
    m.epHeaderLbl = m.top.findNode("epHeaderLbl")
    m.episodeList = m.top.findNode("episodeList")
    m.emptyLbl = m.top.findNode("emptyLbl")
    m.epPlotHeader = m.top.findNode("epPlotHeader")
    m.epPlotLbl = m.top.findNode("epPlotLbl")
    m.synopsisModal = m.top.findNode("synopsisModal")
    m.synopsisModal.observeField("closed", "onSynopsisClosed")

    m.seasonList.observeField("itemSelected", "onSeasonSelected")
    m.episodeList.observeField("itemFocused", "onEpisodeFocused")
    m.episodeList.observeField("itemSelected", "onEpisodeSelected")

    m.focusZone = "seasons"
    m.topBtnIdx = 0
    m.series = invalid
    m.seasons = []
    m.episodesBySeason = {}
    m.currentEpisodes = []
    m.selectedSeasonKey = ""
    m.syncTask = invalid
end sub

function onShow(params as Object) as Boolean
    Config_Log("EpisodeScene", "onShow")
    if params <> invalid and params.resuming = true and m.series <> invalid and m.seasons.Count() > 0
        renderEpisodes(m.selectedSeasonKey)
        if m.currentEpisodes.Count() > 0
            m.focusZone = "episodes"
            m.episodeList.setFocus(true)
        else
            m.focusZone = "seasons"
            m.seasonList.setFocus(true)
        end if
        updateTopButtons()
        return true
    end if

    m.seasonList.content = invalid
    m.episodeList.content = invalid
    m.emptyLbl.visible = true
    m.emptyLbl.text = "Carregando temporadas e episodios..."

    if params = invalid or params.series = invalid then return true
    m.series = params.series

    m.seriesTitle.text = m.series.title
    if m.series.poster <> invalid and m.series.poster <> ""
        m.coverImg.uri = m.series.poster
    else
        m.coverImg.uri = "pkg:/images/placeholder_poster.png"
    end if
    m.backdropImg.uri = "pkg:/images/hero_banner.png"
    m.seriesPlot.text = ""
    if m.series.plot <> invalid and m.series.plot <> ""
        m.seriesPlot.text = Config_DecodeBase64IfNeeded(m.series.plot.ToStr())
    end if
    if m.epPlotLbl <> invalid then m.epPlotLbl.text = ""

    meta = []
    if m.series.genre <> invalid and m.series.genre <> "" then meta.Push(m.series.genre)
    if m.series.rating <> invalid and m.series.rating <> "" and m.series.rating <> "0" then meta.Push("Nota: " + m.series.rating)
    m.seriesMeta.text = Config_Join(meta, "  -  ")

    updateFavLabel()

    if params.preloadedInfo <> invalid and params.preloadedInfo.ok = true
        applySeriesInfoResult(params.preloadedInfo)
        return true
    end if

    conn = Storage_GetActiveConnection()
    if conn = invalid then return true

    if m.syncTask <> invalid then m.syncTask.control = "stop"
    m.syncTask = CreateObject("roSGNode", "SyncTask")
    m.syncTask.action = "fetch_series_info"
    m.syncTask.connection = conn
    m.syncTask.params = { seriesId: m.series.id }
    m.syncTask.observeField("result", "onSeriesInfoLoaded")
    m.syncTask.control = "RUN"

    m.focusZone = "seasons"
    m.seasonList.setFocus(true)
    updateTopButtons()
    return true
end function

function onHide() as Boolean
    Config_Log("EpisodeScene", "onHide")
    if m.syncTask <> invalid then m.syncTask.control = "stop"
    return true
end function

sub onSeriesInfoLoaded()
    if m.syncTask = invalid then return
    res = m.syncTask.result
    applySeriesInfoResult(res)
end sub

sub applySeriesInfoResult(res as Object)
    if res = invalid or res.ok <> true
        m.emptyLbl.visible = true
        m.emptyLbl.text = "Nao foi possivel carregar os episodios desta serie."
        return
    end if

    if res.info <> invalid
        if res.info.title <> "" then m.seriesTitle.text = res.info.title
        if res.info.plot <> ""
            m.seriesPlot.text = Config_DecodeBase64IfNeeded(res.info.plot)
        end if
        if res.info.backdrop <> "" then m.backdropImg.uri = res.info.backdrop
        if res.info.poster <> "" then m.coverImg.uri = res.info.poster
        meta = []
        if res.info.genre <> "" then meta.Push(res.info.genre)
        if res.info.releaseDate <> "" then meta.Push(Left(res.info.releaseDate, 4))
        if res.info.rating <> "" and res.info.rating <> "0" then meta.Push("Nota: " + res.info.rating)
        if meta.Count() > 0 then m.seriesMeta.text = Config_Join(meta, "  -  ")
    end if

    m.seasons = res.seasons
    m.episodesBySeason = res.episodesBySeason

    if m.seasons.Count() = 0
        m.emptyLbl.visible = true
        m.emptyLbl.text = "Nenhum episodio disponivel."
        return
    end if

    m.selectedSeasonKey = m.seasons[0].seasonNum
    renderSeasons()
    renderEpisodes(m.selectedSeasonKey)
    m.focusZone = "episodes"
    m.episodeList.setFocus(true)
    updateTopButtons()
end sub

sub renderSeasons()
    root = CreateObject("roSGNode", "ContentNode")
    for each s in m.seasons
        node = root.createChild("ContentNode")
        node.title = s.title
        node.addFields({
            countText: StrI(s.episodeCount).Trim()
            isActive: (s.seasonNum = m.selectedSeasonKey)
        })
    end for
    m.seasonList.content = root
end sub

sub renderEpisodes(seasonKey as String)
    m.selectedSeasonKey = seasonKey
    epList = m.episodesBySeason[seasonKey]
    if epList = invalid then epList = []
    m.currentEpisodes = epList

    hist = Storage_GetHistory()
    histMap = {}
    for each h in hist
        if h.mediaType = "episode"
            histMap[h.id] = h
        end if
    end for

    m.epHeaderLbl.text = "TEMPORADA " + seasonKey + " (" + StrI(epList.Count()).Trim() + " episodios)"

    if epList.Count() = 0
        m.episodeList.content = invalid
        m.emptyLbl.visible = true
        m.emptyLbl.text = "Nenhum episodio nesta temporada."
        updateEpisodePreview(-1)
        return
    end if

    m.emptyLbl.visible = false
    root = CreateObject("roSGNode", "ContentNode")
    for each ep in epList
        ep.categoryName = m.series.title + " - T" + seasonKey
        if ep.poster = "" and m.series.poster <> invalid
            ep.poster = m.series.poster
        end if

        node = root.createChild("ContentNode")
        node.title = ep.title
        node.hdPosterUrl = ep.poster

        statusStr = ""
        hItem = histMap[ep.id]
        if hItem <> invalid
            if hItem.position > 15
                statusStr = "Assistido ate " + Playback_FormatDuration(hItem.position)
            else
                statusStr = "Assistido recentemente"
            end if
        end if

        node.addFields({
            epNumText: "EPISODIO " + StrI(ep.episodeNum).Trim()
            durText: ep.duration
            statusText: statusStr
        })
    end for
    m.episodeList.content = root
    updateEpisodePreview(0)
end sub

sub onEpisodeFocused()
    updateEpisodePreview(m.episodeList.itemFocused)
end sub

sub updateEpisodePreview(idx as Integer)
    if m.epPlotHeader = invalid or m.epPlotLbl = invalid then return
    if m.currentEpisodes = invalid or idx < 0 or idx >= m.currentEpisodes.Count()
        m.epPlotHeader.text = "SINOPSE DO EPISODIO"
        m.epPlotLbl.text = ""
        return
    end if
    ep = m.currentEpisodes[idx]
    m.epPlotHeader.text = "SINOPSE - EPISODIO " + StrI(ep.episodeNum).Trim() + ": " + ep.title
    epPlot = ""
    if ep.plot <> invalid and ep.plot <> ""
        epPlot = Config_DecodeBase64IfNeeded(ep.plot.ToStr())
    end if
    if epPlot = ""
        epPlot = "Sinopse do episodio nao informada pelo servidor."
    end if
    m.epPlotLbl.text = epPlot
end sub

sub onSeasonSelected()
    idx = m.seasonList.itemSelected
    if idx < 0 or idx >= m.seasons.Count() then return
    sKey = m.seasons[idx].seasonNum
    renderSeasons()
    renderEpisodes(sKey)
    m.focusZone = "episodes"
    m.episodeList.setFocus(true)
end sub

sub onEpisodeSelected()
    idx = m.episodeList.itemSelected
    if idx < 0 or idx >= m.currentEpisodes.Count() then return
    ep = m.currentEpisodes[idx]
    m.top.eventOutput = {
        action: "play"
        item: ep
        queue: m.currentEpisodes
        queueIndex: idx
    }
end sub

sub updateFavLabel()
    if m.series = invalid then return
    if Storage_IsFavorite(m.series.id.ToStr(), "series")
        m.btnFavLbl.text = "Remover Fav"
    else
        m.btnFavLbl.text = "Favoritar"
    end if
end sub

sub updateTopButtons()
    m.btnSynopsisBg.uri = "pkg:/images/btn_normal.9.png"
    m.btnFavBg.uri = "pkg:/images/btn_normal.9.png"
    m.btnBackBg.uri = "pkg:/images/btn_normal.9.png"
    if m.focusZone = "topbar"
        if m.topBtnIdx = 0 then m.btnSynopsisBg.uri = "pkg:/images/btn_focus.9.png"
        if m.topBtnIdx = 1 then m.btnFavBg.uri = "pkg:/images/btn_focus.9.png"
        if m.topBtnIdx = 2 then m.btnBackBg.uri = "pkg:/images/btn_focus.9.png"
    end if
end sub

sub openFullEpisodeSynopsis()
    sPlot = m.seriesPlot.text
    if sPlot = "" then sPlot = "Sinopse da serie nao informada pelo servidor."
    fullTxt = "SINOPSE DA SERIE:" + Chr(10) + sPlot

    idx = m.episodeList.itemFocused
    if m.currentEpisodes <> invalid and idx >= 0 and idx < m.currentEpisodes.Count()
        ep = m.currentEpisodes[idx]
        epPlot = ""
        if ep.plot <> invalid and ep.plot <> ""
            epPlot = Config_DecodeBase64IfNeeded(ep.plot.ToStr())
        end if
        if epPlot = "" then epPlot = "Sinopse do episodio nao informada pelo servidor."
        fullTxt = fullTxt + Chr(10) + Chr(10) + "EPISODIO " + StrI(ep.episodeNum).Trim() + " (T" + m.selectedSeasonKey + ") - " + ep.title + ":" + Chr(10) + epPlot
    end if

    m.synopsisModal.callFunc("openModal", {
        title: m.seriesTitle.text
        meta: m.seriesMeta.text
        body: fullTxt
    })
end sub

sub onSynopsisClosed()
    if m.focusZone = "episodes" and m.currentEpisodes.Count() > 0
        m.episodeList.setFocus(true)
    else if m.focusZone = "seasons"
        m.seasonList.setFocus(true)
    else
        m.top.setFocus(true)
    end if
    updateTopButtons()
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false
    if not m.top.visible then return false
    Config_Log("EpisodeScene", "key=" + key)

    if m.synopsisModal <> invalid and m.synopsisModal.visible
        return true
    end if

    if key = "back"
        m.top.eventOutput = { action: "close" }
        return true
    end if

    if key = "options"
        openFullEpisodeSynopsis()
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
        else if key = "down"
            if m.currentEpisodes.Count() > 0
                m.focusZone = "episodes"
                m.episodeList.setFocus(true)
            else
                m.focusZone = "seasons"
                m.seasonList.setFocus(true)
            end if
            updateTopButtons()
            return true
        else if key = "OK"
            if m.topBtnIdx = 0
                openFullEpisodeSynopsis()
            else if m.topBtnIdx = 1
                if m.series <> invalid
                    Storage_ToggleFavorite(m.series)
                    updateFavLabel()
                end if
            else
                m.top.eventOutput = { action: "close" }
            end if
            return true
        end if
        return true
    end if

    if m.focusZone = "seasons"
        if key = "right" and m.currentEpisodes.Count() > 0
            m.focusZone = "episodes"
            m.episodeList.setFocus(true)
            return true
        else if key = "up" and m.seasonList.itemFocused = 0
            m.focusZone = "topbar"
            m.top.setFocus(true)
            updateTopButtons()
            return true
        end if
    else if m.focusZone = "episodes"
        if key = "left"
            m.focusZone = "seasons"
            m.seasonList.setFocus(true)
            return true
        else if key = "up" and m.episodeList.itemFocused = 0
            m.focusZone = "topbar"
            m.top.setFocus(true)
            updateTopButtons()
            return true
        end if
    end if

    return false
end function
