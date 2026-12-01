sub init()
    m.top.focusable = true
    Config_Log("SeriesScene", "init")
    m.gridTitle = m.top.findNode("gridTitle")
    m.btnSearchBg = m.top.findNode("btnSearchBg")
    m.btnBackBg = m.top.findNode("btnBackBg")
    m.categoryList = m.top.findNode("categoryList")
    m.seriesGrid = m.top.findNode("seriesGrid")
    m.emptyLbl = m.top.findNode("emptyLbl")
    m.previewTitle = m.top.findNode("previewTitle")
    m.previewPlot = m.top.findNode("previewPlot")

    m.detailModal = m.top.findNode("detailModal")
    m.detPoster = m.top.findNode("detPoster")
    m.detTitle = m.top.findNode("detTitle")
    m.detMeta = m.top.findNode("detMeta")
    m.detGenre = m.top.findNode("detGenre")
    m.detCredits = m.top.findNode("detCredits")
    m.detPlot = m.top.findNode("detPlot")
    m.detLoading = m.top.findNode("detLoading")
    m.detBtnEpsBg = m.top.findNode("detBtnEpsBg")
    m.detBtnPlotBg = m.top.findNode("detBtnPlotBg")
    m.detBtnFavBg = m.top.findNode("detBtnFavBg")
    m.detBtnFavLbl = m.top.findNode("detBtnFavLbl")
    m.detBtnCloseBg = m.top.findNode("detBtnCloseBg")
    m.synopsisModal = m.top.findNode("synopsisModal")
    m.synopsisModal.observeField("closed", "onSynopsisClosed")

    m.categoryList.observeField("itemSelected", "onCategorySelected")
    m.seriesGrid.observeField("itemFocused", "onSeriesFocused")
    m.seriesGrid.observeField("itemSelected", "onSeriesSelected")

    m.focusZone = "categories"
    m.topBtnIdx = 0
    m.detBtnIdx = 0
    m.activeConn = invalid
    m.settings = Storage_GetSettings()
    m.categories = []
    m.selectedCatId = "all"
    m.selectedCatName = "Todas as Series"
    m.searchQuery = ""
    m.seriesItems = []
    m.currentPage = 0
    m.hasMore = false
    m.isLoadingMore = false
    m.catalogTask = invalid
    m.infoTask = invalid
    m.selectedSeries = invalid
    m.preloadedSeriesRes = invalid
end sub

function onShow(params as Object) as Boolean
    Config_Log("SeriesScene", "onShow")
    m.settings = Storage_GetSettings()
    curConn = Storage_GetActiveConnection()
    if params <> invalid and params.resuming = true and m.activeConn <> invalid and curConn <> invalid and m.activeConn.id = curConn.id and m.seriesItems.Count() > 0
        restoreFocus()
        return true
    end if

    m.activeConn = curConn

    if m.activeConn = invalid
        m.emptyLbl.visible = true
        m.emptyLbl.text = "Conecte uma conta Xtream Codes para acessar o catalogo de series."
        m.focusZone = "topbar"
        m.topBtnIdx = 1
        updateTopButtons()
        m.top.setFocus(true)
        return true
    end if

    m.searchQuery = ""
    loadCategories()
    loadSeries(0, false)
    m.focusZone = "categories"
    m.categoryList.setFocus(true)
    updateTopButtons()
    return true
end function

function onHide() as Boolean
    Config_Log("SeriesScene", "onHide")
    if m.catalogTask <> invalid then m.catalogTask.control = "stop"
    if m.infoTask <> invalid then m.infoTask.control = "stop"
    return true
end function

sub loadCategories(rawOverride = invalid as Object)
    rawCats = rawOverride
    if rawCats = invalid and m.activeConn <> invalid
        summary = Storage_GetMemorySummary(m.activeConn.id)
        if summary <> invalid and summary.seriesCategories <> invalid
            rawCats = summary.seriesCategories
        end if
    end if
    if rawCats = invalid then rawCats = []

    m.categories = [
        { id: "all", name: "Todas as Series" }
        { id: "__favorites__", name: "Favoritas" }
        { id: "__recent__", name: "Assistidas Recentemente" }
    ]
    for each c in rawCats
        m.categories.Push({ id: c.id, name: c.name })
    end for

    root = CreateObject("roSGNode", "ContentNode")
    for each c in m.categories
        node = root.createChild("ContentNode")
        node.title = c.name
        node.addFields({ isActive: (c.id = m.selectedCatId) })
    end for
    m.categoryList.content = root
end sub

sub loadSeries(page as Integer, appendMode as Boolean)
    if m.activeConn = invalid then return
    m.currentPage = page
    m.isLoadingMore = appendMode

    if m.catalogTask <> invalid then m.catalogTask.control = "stop"
    if m.infoTask <> invalid then m.infoTask.control = "stop"
    m.catalogTask = CreateObject("roSGNode", "CatalogTask")
    m.catalogTask.action = "load_items"
    m.catalogTask.connectionId = m.activeConn.id
    m.catalogTask.mediaType = "series"
    m.catalogTask.categoryId = m.selectedCatId
    m.catalogTask.query = m.searchQuery
    m.catalogTask.page = page
    m.catalogTask.pageSize = 60
    m.catalogTask.settings = m.settings
    m.catalogTask.observeField("result", "onSeriesLoaded")
    m.catalogTask.control = "RUN"
end sub

sub onSeriesLoaded()
    res = m.catalogTask.result
    if res = invalid or res.ok <> true then return

    if res.categories <> invalid and res.categories.Count() > 0 and m.categories.Count() <= 3
        loadCategories(res.categories)
    end if

    m.hasMore = res.hasMore
    if not m.isLoadingMore
        m.seriesItems = []
        m.gridRoot = CreateObject("roSGNode", "ContentNode")
    end if

    for each sr in res.items
        sr.categoryName = m.selectedCatName
        m.seriesItems.Push(sr)
        node = m.gridRoot.createChild("ContentNode")
        node.title = sr.title
        node.hdPosterUrl = sr.poster
        rText = ""
        if sr.rating <> invalid then rText = sr.rating.ToStr()
        node.addFields({
            ratingText: rText
            isFavorite: (sr.isFavorite = true)
        })
    end for

    if not m.isLoadingMore
        m.seriesGrid.content = m.gridRoot
    end if

    txt = m.selectedCatName + " (" + StrI(res.totalCount).Trim() + " series)"
    if m.searchQuery <> "" then txt = txt + " • Busca: " + m.searchQuery
    m.gridTitle.text = txt

    if m.seriesItems.Count() = 0
        m.emptyLbl.visible = true
        m.emptyLbl.text = "Nenhuma serie disponivel nesta categoria."
        updateSeriesPreview(-1)
    else
        m.emptyLbl.visible = false
        if not m.isLoadingMore
            updateSeriesPreview(0)
        end if
    end if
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
    loadSeries(0, false)
    m.focusZone = "grid"
    m.seriesGrid.setFocus(true)
end sub

sub onSeriesFocused()
    idx = m.seriesGrid.itemFocused
    updateSeriesPreview(idx)
    if m.hasMore and not m.isLoadingMore and idx >= m.seriesItems.Count() - 10
        loadSeries(m.currentPage + 1, true)
    end if
end sub

sub updateSeriesPreview(idx as Integer)
    if m.previewTitle = invalid or m.previewPlot = invalid then return
    if idx < 0 or idx >= m.seriesItems.Count()
        m.previewTitle.text = ""
        m.previewPlot.text = ""
        return
    end if
    sr = m.seriesItems[idx]
    titleTxt = sr.title
    if sr.rating <> invalid and sr.rating <> "" and sr.rating <> "0"
        titleTxt = titleTxt + "  (Nota: " + sr.rating.ToStr() + ")"
    end if
    m.previewTitle.text = titleTxt
    plotTxt = ""
    if sr.plot <> invalid and sr.plot <> ""
        plotTxt = Config_DecodeBase64IfNeeded(sr.plot.ToStr())
    end if
    if plotTxt = ""
        metaLine = m.selectedCatName
        if sr.genre <> invalid and sr.genre <> "" then metaLine = sr.genre.ToStr()
        plotTxt = "Genero/Categoria: " + metaLine + "  -  Pressione OK para ver sinopse e episodios."
    end if
    m.previewPlot.text = plotTxt
end sub

sub onSeriesSelected()
    idx = m.seriesGrid.itemSelected
    if idx < 0 or idx >= m.seriesItems.Count() then return
    m.top.eventOutput = {
        action: "open_detail"
        item: m.seriesItems[idx]
    }
end sub

sub openSeriesDetail(sr as Object)
    m.selectedSeries = sr
    m.preloadedSeriesRes = invalid
    m.detailModal.visible = true
    m.detBtnIdx = 0
    updateDetailButtons()

    m.detTitle.text = sr.title
    if sr.poster <> invalid and sr.poster <> ""
        m.detPoster.uri = sr.poster
    else
        m.detPoster.uri = "pkg:/images/placeholder_poster.png"
    end if

    metaParts = []
    if sr.releaseDate <> invalid and sr.releaseDate <> "" then metaParts.Push("Ano: " + Left(sr.releaseDate.ToStr(), 4))
    if sr.rating <> invalid and sr.rating <> "" and sr.rating <> "0" then metaParts.Push("Nota: " + sr.rating.ToStr())
    m.detMeta.text = Config_Join(metaParts, "  -  ")

    if sr.genre <> invalid and sr.genre <> ""
        m.detGenre.text = "Genero: " + sr.genre.ToStr()
    else
        m.detGenre.text = sr.categoryName
    end if

    credArr = []
    if sr.director <> invalid and sr.director <> "" then credArr.Push("Direcao: " + sr.director.ToStr())
    if sr.cast <> invalid and sr.cast <> "" then credArr.Push("Elenco: " + sr.cast.ToStr())
    m.detCredits.text = Config_Join(credArr, "  -  ")

    initPlot = ""
    if sr.plot <> invalid and sr.plot <> ""
        initPlot = Config_DecodeBase64IfNeeded(sr.plot.ToStr())
    end if
    if initPlot <> ""
        m.detPlot.text = initPlot
        m.selectedSeries.plot = initPlot
    else
        m.detPlot.text = "Sinopse nao informada pelo servidor."
    end if

    updateDetailFavLabel()
    m.top.setFocus(true)

    if m.activeConn <> invalid and m.activeConn.type = "xtream"
        m.detLoading.visible = true
        if m.infoTask <> invalid then m.infoTask.control = "stop"
        m.infoTask = CreateObject("roSGNode", "SyncTask")
        m.infoTask.action = "fetch_series_info"
        m.infoTask.connection = m.activeConn
        m.infoTask.params = { seriesId: sr.id }
        m.infoTask.observeField("result", "onSeriesInfoLoaded")
        m.infoTask.control = "RUN"
    end if
end sub

sub onSeriesInfoLoaded()
    m.detLoading.visible = false
    if m.infoTask = invalid then return
    res = m.infoTask.result
    if res = invalid or res.ok <> true or res.info = invalid then return
    if m.selectedSeries = invalid or m.selectedSeries.id.ToStr() <> res.info.id.ToStr() then return

    m.preloadedSeriesRes = res
    inf = res.info
    if inf.title <> invalid and inf.title <> "" then m.detTitle.text = inf.title
    if inf.poster <> invalid and inf.poster <> ""
        m.selectedSeries.poster = inf.poster
        m.detPoster.uri = inf.poster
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
    if metaArr.Count() > 0 then m.detMeta.text = Config_Join(metaArr, "  -  ")

    if inf.genre <> invalid and inf.genre <> "" then m.detGenre.text = "Genero: " + inf.genre

    credArr = []
    if inf.director <> invalid and inf.director <> "" then credArr.Push("Direcao: " + inf.director)
    if inf.cast <> invalid and inf.cast <> "" then credArr.Push("Elenco: " + inf.cast)
    if credArr.Count() > 0 then m.detCredits.text = Config_Join(credArr, "  -  ")

    if inf.plot <> invalid and inf.plot <> ""
        cleanPlot = Config_DecodeBase64IfNeeded(inf.plot)
        m.detPlot.text = cleanPlot
        m.selectedSeries.plot = cleanPlot
    end if
end sub

sub updateDetailFavLabel()
    if m.selectedSeries = invalid then return
    if Storage_IsFavorite(m.selectedSeries.id.ToStr(), "series")
        m.detBtnFavLbl.text = "REMOVER FAV"
    else
        m.detBtnFavLbl.text = "FAVORITAR"
    end if
end sub

sub updateDetailButtons()
    m.detBtnEpsBg.uri = "pkg:/images/btn_normal.9.png"
    m.detBtnPlotBg.uri = "pkg:/images/btn_normal.9.png"
    m.detBtnFavBg.uri = "pkg:/images/btn_normal.9.png"
    m.detBtnCloseBg.uri = "pkg:/images/btn_normal.9.png"
    if m.detBtnIdx = 0 then m.detBtnEpsBg.uri = "pkg:/images/btn_focus.9.png"
    if m.detBtnIdx = 1 then m.detBtnPlotBg.uri = "pkg:/images/btn_focus.9.png"
    if m.detBtnIdx = 2 then m.detBtnFavBg.uri = "pkg:/images/btn_focus.9.png"
    if m.detBtnIdx = 3 then m.detBtnCloseBg.uri = "pkg:/images/btn_focus.9.png"
end sub

sub openFullSeriesSynopsis()
    if m.selectedSeries = invalid then return
    bodyStr = m.detPlot.text
    if m.detCredits.text <> ""
        bodyStr = bodyStr + Chr(10) + Chr(10) + m.detCredits.text
    end if
    m.synopsisModal.callFunc("openModal", {
        title: m.detTitle.text
        meta: m.detMeta.text
        body: bodyStr
    })
end sub

sub onSynopsisClosed()
    if m.detailModal.visible
        m.top.setFocus(true)
    else
        restoreFocus()
    end if
end sub

sub updateTopButtons()
    m.btnSearchBg.uri = "pkg:/images/btn_normal.9.png"
    m.btnBackBg.uri = "pkg:/images/btn_normal.9.png"
    if m.focusZone = "topbar"
        if m.topBtnIdx = 0 then m.btnSearchBg.uri = "pkg:/images/btn_focus.9.png"
        if m.topBtnIdx = 1 then m.btnBackBg.uri = "pkg:/images/btn_focus.9.png"
    end if
end sub

sub openSearchDialog()
    dlg = CreateObject("roSGNode", "KeyboardDialog")
    dlg.title = "Pesquisar Serie"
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
        loadSeries(0, false)
    else if btn = 1
        m.searchQuery = ""
        loadSeries(0, false)
    end if
    restoreFocus()
end sub

sub restoreFocus()
    if m.focusZone = "categories"
        m.categoryList.setFocus(true)
    else if m.focusZone = "grid"
        m.seriesGrid.setFocus(true)
    else
        m.top.setFocus(true)
    end if
    updateTopButtons()
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false
    if not m.top.visible then return false
    Config_Log("SeriesScene", "key=" + key)

    if m.synopsisModal <> invalid and m.synopsisModal.visible
        return true
    end if

    if m.detailModal <> invalid and m.detailModal.visible
        if key = "back"
            m.detailModal.visible = false
            restoreFocus()
            return true
        else if key = "options"
            openFullSeriesSynopsis()
            return true
        else if key = "left" and m.detBtnIdx > 0
            m.detBtnIdx = m.detBtnIdx - 1
            updateDetailButtons()
            return true
        else if key = "right" and m.detBtnIdx < 3
            m.detBtnIdx = m.detBtnIdx + 1
            updateDetailButtons()
            return true
        else if key = "OK"
            if m.detBtnIdx = 0
                m.detailModal.visible = false
                m.top.eventOutput = {
                    action: "open_episodes"
                    series: m.selectedSeries
                    preloadedInfo: m.preloadedSeriesRes
                }
            else if m.detBtnIdx = 1
                openFullSeriesSynopsis()
            else if m.detBtnIdx = 2
                added = Storage_ToggleFavorite(m.selectedSeries)
                m.selectedSeries.isFavorite = added
                selIdx = m.seriesGrid.itemSelected
                if selIdx >= 0 and m.seriesGrid.content <> invalid
                    node = m.seriesGrid.content.getChild(selIdx)
                    if node <> invalid then node.setField("isFavorite", added)
                end if
                updateDetailFavLabel()
            else
                m.detailModal.visible = false
                restoreFocus()
            end if
            return true
        end if
        return true
    end if

    if key = "back"
        m.top.eventOutput = { action: "close" }
        return true
    end if

    if key = "options" and m.focusZone = "grid"
        idx = m.seriesGrid.itemFocused
        if idx >= 0 and idx < m.seriesItems.Count()
            added = Storage_ToggleFavorite(m.seriesItems[idx])
            m.seriesItems[idx].isFavorite = added
            node = m.seriesGrid.content.getChild(idx)
            if node <> invalid then node.setField("isFavorite", added)
            return true
        end if
    end if

    if m.focusZone = "topbar"
        if key = "left" and m.topBtnIdx > 0
            m.topBtnIdx = m.topBtnIdx - 1
            updateTopButtons()
            return true
        else if key = "right" and m.topBtnIdx < 1
            m.topBtnIdx = m.topBtnIdx + 1
            updateTopButtons()
            return true
        else if key = "down"
            if m.seriesItems.Count() > 0
                m.focusZone = "grid"
                m.seriesGrid.setFocus(true)
            else
                m.focusZone = "categories"
                m.categoryList.setFocus(true)
            end if
            updateTopButtons()
            return true
        else if key = "OK"
            if m.topBtnIdx = 0
                openSearchDialog()
            else
                m.top.eventOutput = { action: "close" }
            end if
            return true
        end if
        return true
    end if

    if m.focusZone = "categories"
        if key = "right" and m.seriesItems.Count() > 0
            m.focusZone = "grid"
            m.seriesGrid.setFocus(true)
            return true
        else if key = "up" and m.categoryList.itemFocused = 0
            m.focusZone = "topbar"
            m.top.setFocus(true)
            updateTopButtons()
            return true
        end if
    else if m.focusZone = "grid"
        if key = "left" and (m.seriesGrid.itemFocused mod 5 = 0)
            m.focusZone = "categories"
            m.categoryList.setFocus(true)
            return true
        else if key = "up" and m.seriesGrid.itemFocused < 5
            m.focusZone = "topbar"
            m.top.setFocus(true)
            updateTopButtons()
            return true
        end if
    end if

    return false
end function
