' =============================================================================
' MediaDetailScene.brs - Tela dedicada de Sinopse e Detalhes para VOD e Series
' =============================================================================

sub init()
    m.top.focusable = true
    Config_Log("MediaDetailScene", "init")

    m.backdropImg = m.top.findNode("backdropImg")
    m.posterImg = m.top.findNode("posterImg")
    m.typeBadge = m.top.findNode("typeBadge")
    m.titleLbl = m.top.findNode("titleLbl")
    m.metaLbl = m.top.findNode("metaLbl")
    m.genreLbl = m.top.findNode("genreLbl")
    m.creditsLbl = m.top.findNode("creditsLbl")
    m.plotFocusBorder = m.top.findNode("plotFocusBorder")
    m.plotScroll = m.top.findNode("plotScroll")
    m.loadingLbl = m.top.findNode("loadingLbl")

    m.btnPrimaryBg = m.top.findNode("btnPrimaryBg")
    m.btnPrimaryLbl = m.top.findNode("btnPrimaryLbl")
    m.btnFavBg = m.top.findNode("btnFavBg")
    m.btnFavLbl = m.top.findNode("btnFavLbl")
    m.btnBackBg = m.top.findNode("btnBackBg")

    m.item = invalid
    m.preloadedSeriesRes = invalid
    m.infoTask = invalid
    m.activeConn = invalid
    m.focusZone = "buttons"
    m.btnIdx = 0
end sub

function onShow(params as Object) as Boolean
    Config_Log("MediaDetailScene", "onShow")
    m.activeConn = Storage_GetActiveConnection()

    if params <> invalid and params.resuming = true and m.item <> invalid
        m.loadingLbl.visible = false
        refreshActionLabels()
        m.focusZone = "buttons"
        m.btnIdx = 0
        updateButtonVisuals()
        m.top.setFocus(true)
        return true
    end if

    if m.infoTask <> invalid
        m.infoTask.unobserveField("result")
        m.infoTask.control = "stop"
        m.infoTask = invalid
    end if

    m.preloadedSeriesRes = invalid
    m.focusZone = "buttons"
    m.btnIdx = 0
    m.loadingLbl.visible = false
    m.backdropImg.uri = "pkg:/images/hero_banner.png"

    if params = invalid or params.item = invalid
        m.item = invalid
        m.titleLbl.text = "Titulo indisponivel"
        m.plotScroll.text = ""
        updateButtonVisuals()
        m.top.setFocus(true)
        return true
    end if

    m.item = params.item
    isSeries = (m.item.mediaType = "series")
    if isSeries
        m.typeBadge.text = "SERIE - SINOPSE E DETALHES"
    else
        m.typeBadge.text = "FILME (VOD) - SINOPSE E DETALHES"
    end if

    m.titleLbl.text = m.item.title
    if m.item.poster <> invalid and m.item.poster <> ""
        m.posterImg.uri = m.item.poster
    else
        m.posterImg.uri = "pkg:/images/placeholder_poster.png"
    end if

    metaParts = []
    if m.item.releaseDate <> invalid and m.item.releaseDate <> ""
        metaParts.Push("Ano: " + Left(m.item.releaseDate.ToStr(), 4))
    end if
    if m.item.rating <> invalid and m.item.rating <> "" and m.item.rating <> "0"
        metaParts.Push("Nota: " + m.item.rating.ToStr())
    end if
    m.metaLbl.text = Config_Join(metaParts, "  -  ")

    if m.item.genre <> invalid and m.item.genre <> ""
        m.genreLbl.text = "Genero: " + m.item.genre.ToStr()
    else if m.item.categoryName <> invalid and m.item.categoryName <> ""
        m.genreLbl.text = m.item.categoryName.ToStr()
    else
        m.genreLbl.text = ""
    end if

    credArr = []
    if m.item.director <> invalid and m.item.director <> "" then credArr.Push("Direcao: " + m.item.director.ToStr())
    if m.item.cast <> invalid and m.item.cast <> "" then credArr.Push("Elenco: " + m.item.cast.ToStr())
    m.creditsLbl.text = Config_Join(credArr, "  -  ")

    initPlot = ""
    if m.item.plot <> invalid and m.item.plot <> ""
        initPlot = Config_DecodeBase64IfNeeded(m.item.plot.ToStr())
    else if m.item.description <> invalid and m.item.description <> ""
        initPlot = Config_DecodeBase64IfNeeded(m.item.description.ToStr())
    end if
    if initPlot <> ""
        m.plotScroll.text = initPlot
        m.item.plot = initPlot
        m.item.description = initPlot
    else
        m.plotScroll.text = "Sinopse nao informada pelo servidor."
    end if

    refreshActionLabels()
    updateButtonVisuals()
    m.top.setFocus(true)

    if m.activeConn <> invalid and m.activeConn.type = "xtream"
        m.loadingLbl.visible = true
        m.infoTask = CreateObject("roSGNode", "SyncTask")
        m.infoTask.connection = m.activeConn
        if isSeries
            m.infoTask.action = "fetch_series_info"
            m.infoTask.params = { seriesId: m.item.id }
            m.infoTask.observeField("result", "onSeriesInfoLoaded")
        else
            m.infoTask.action = "fetch_vod_info"
            m.infoTask.params = { vodId: m.item.id }
            m.infoTask.observeField("result", "onVodInfoLoaded")
        end if
        m.infoTask.control = "RUN"
    end if

    return true
end function

function onHide() as Boolean
    Config_Log("MediaDetailScene", "onHide")
    m.loadingLbl.visible = false
    if m.infoTask <> invalid
        m.infoTask.unobserveField("result")
        m.infoTask.control = "stop"
        m.infoTask = invalid
    end if
    return true
end function

sub refreshActionLabels()
    if m.item = invalid then return
    if m.item.mediaType = "series"
        m.btnPrimaryLbl.text = "VER EPISODIOS"
    else
        resumePos = Storage_GetResumePosition(m.item.id.ToStr(), "movie")
        if resumePos > 15
            m.btnPrimaryLbl.text = "RETOMAR (" + Playback_FormatDuration(resumePos) + ")"
        else
            m.btnPrimaryLbl.text = "ASSISTIR FILME"
        end if
    end if

    if Storage_IsFavorite(m.item.id.ToStr(), m.item.mediaType)
        m.btnFavLbl.text = "REMOVER FAV"
    else
        m.btnFavLbl.text = "FAVORITAR"
    end if
end sub

sub onVodInfoLoaded()
    m.loadingLbl.visible = false
    if m.infoTask = invalid then return
    res = m.infoTask.result
    m.infoTask = invalid
    if res = invalid or res.ok <> true or res.detail = invalid then return
    d = res.detail
    if m.item = invalid or m.item.id.ToStr() <> d.id.ToStr() then return

    if d.url <> invalid and d.url <> "" then m.item.url = d.url
    if d.streamFormat <> invalid then m.item.streamFormat = d.streamFormat
    if d.poster <> invalid and d.poster <> ""
        m.item.poster = d.poster
        m.posterImg.uri = d.poster
    end if

    metaArr = []
    if d.releaseDate <> invalid and d.releaseDate <> "" then metaArr.Push("Ano: " + Left(d.releaseDate, 4))
    if d.duration <> invalid and d.duration <> "" then metaArr.Push("Duracao: " + d.duration)
    if d.rating <> invalid and d.rating <> "" and d.rating <> "0" then metaArr.Push("Nota: " + d.rating)
    if d.ageRating <> invalid and d.ageRating <> "" then metaArr.Push("Classificacao: " + d.ageRating)
    if metaArr.Count() > 0 then m.metaLbl.text = Config_Join(metaArr, "  -  ")

    if d.genre <> invalid and d.genre <> "" then m.genreLbl.text = "Genero: " + d.genre

    credArr = []
    if d.director <> invalid and d.director <> "" then credArr.Push("Direcao: " + d.director)
    if d.cast <> invalid and d.cast <> "" then credArr.Push("Elenco: " + d.cast)
    if credArr.Count() > 0 then m.creditsLbl.text = Config_Join(credArr, "  -  ")

    if d.plot <> invalid and d.plot <> ""
        cleanPlot = Config_DecodeBase64IfNeeded(d.plot)
        m.plotScroll.text = cleanPlot
        m.item.plot = cleanPlot
        m.item.description = cleanPlot
    end if
end sub

sub onSeriesInfoLoaded()
    m.loadingLbl.visible = false
    if m.infoTask = invalid then return
    res = m.infoTask.result
    m.infoTask = invalid
    if res = invalid or res.ok <> true or res.info = invalid then return
    inf = res.info
    if m.item = invalid or m.item.id.ToStr() <> inf.id.ToStr() then return

    m.preloadedSeriesRes = res
    if inf.title <> invalid and inf.title <> "" then m.titleLbl.text = inf.title
    if inf.backdrop <> invalid and inf.backdrop <> "" then m.backdropImg.uri = inf.backdrop
    if inf.poster <> invalid and inf.poster <> ""
        m.item.poster = inf.poster
        m.posterImg.uri = inf.poster
    end if

    metaArr = []
    if inf.releaseDate <> invalid and inf.releaseDate <> "" then metaArr.Push("Ano: " + Left(inf.releaseDate, 4))
    if res.seasons <> invalid and res.seasons.Count() > 0
        totalEps = 0
        for each sObj in res.seasons
            epList = res.episodesBySeason[sObj.seasonNum]
            if epList <> invalid then totalEps = totalEps + epList.Count()
        end for
        metaArr.Push(StrI(res.seasons.Count()).Trim() + " temp. / " + StrI(totalEps).Trim() + " eps.")
    end if
    if inf.rating <> invalid and inf.rating <> "" and inf.rating <> "0" then metaArr.Push("Nota: " + inf.rating)
    if metaArr.Count() > 0 then m.metaLbl.text = Config_Join(metaArr, "  -  ")

    if inf.genre <> invalid and inf.genre <> "" then m.genreLbl.text = "Genero: " + inf.genre

    credArr = []
    if inf.director <> invalid and inf.director <> "" then credArr.Push("Direcao: " + inf.director)
    if inf.cast <> invalid and inf.cast <> "" then credArr.Push("Elenco: " + inf.cast)
    if credArr.Count() > 0 then m.creditsLbl.text = Config_Join(credArr, "  -  ")

    if inf.plot <> invalid and inf.plot <> ""
        cleanPlot = Config_DecodeBase64IfNeeded(inf.plot)
        m.plotScroll.text = cleanPlot
        m.item.plot = cleanPlot
        m.item.description = cleanPlot
    end if
end sub

sub updateButtonVisuals()
    m.btnPrimaryBg.uri = "pkg:/images/btn_normal.9.png"
    m.btnFavBg.uri = "pkg:/images/btn_normal.9.png"
    m.btnBackBg.uri = "pkg:/images/btn_normal.9.png"
    m.plotFocusBorder.visible = (m.focusZone = "plot")

    if m.focusZone = "buttons"
        if m.btnIdx = 0 then m.btnPrimaryBg.uri = "pkg:/images/btn_focus.9.png"
        if m.btnIdx = 1 then m.btnFavBg.uri = "pkg:/images/btn_focus.9.png"
        if m.btnIdx = 2 then m.btnBackBg.uri = "pkg:/images/btn_focus.9.png"
    end if
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false
    if not m.top.visible then return false
    Config_Log("MediaDetailScene", "key=" + key + " zone=" + m.focusZone)

    if key = "back"
        m.top.eventOutput = { action: "close" }
        return true
    end if

    if m.focusZone = "plot"
        if key = "down" or key = "OK" or key = "left" or key = "right"
            m.focusZone = "buttons"
            updateButtonVisuals()
            m.top.setFocus(true)
            return true
        end if
        return true
    end if

    if key = "up"
        m.focusZone = "plot"
        updateButtonVisuals()
        m.plotScroll.setFocus(true)
        return true
    else if key = "left" and m.btnIdx > 0
        m.btnIdx = m.btnIdx - 1
        updateButtonVisuals()
        return true
    else if key = "right" and m.btnIdx < 2
        m.btnIdx = m.btnIdx + 1
        updateButtonVisuals()
        return true
    else if key = "OK"
        if m.btnIdx = 0
            if m.item <> invalid
                if m.item.mediaType = "series"
                    m.top.eventOutput = {
                        action: "open_episodes"
                        series: m.item
                        preloadedInfo: m.preloadedSeriesRes
                    }
                else
                    m.top.eventOutput = {
                        action: "play"
                        item: m.item
                    }
                end if
            end if
        else if m.btnIdx = 1
            if m.item <> invalid
                Storage_ToggleFavorite(m.item)
                refreshActionLabels()
            end if
        else
            m.top.eventOutput = { action: "close" }
        end if
        return true
    end if

    return true
end function
