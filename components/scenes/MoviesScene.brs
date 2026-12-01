sub init()
    m.top.focusable = true
    Config_Log("MoviesScene", "init")
    m.gridTitle = m.top.findNode("gridTitle")
    m.btnSearchBg = m.top.findNode("btnSearchBg")
    m.btnBackBg = m.top.findNode("btnBackBg")
    m.categoryList = m.top.findNode("categoryList")
    m.movieGrid = m.top.findNode("movieGrid")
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
    m.detBtnPlayBg = m.top.findNode("detBtnPlayBg")
    m.detBtnPlayLbl = m.top.findNode("detBtnPlayLbl")
    m.detBtnPlotBg = m.top.findNode("detBtnPlotBg")
    m.detBtnFavBg = m.top.findNode("detBtnFavBg")
    m.detBtnFavLbl = m.top.findNode("detBtnFavLbl")
    m.detBtnCloseBg = m.top.findNode("detBtnCloseBg")
    m.synopsisModal = m.top.findNode("synopsisModal")
    m.synopsisModal.observeField("closed", "onSynopsisClosed")

    m.categoryList.observeField("itemSelected", "onCategorySelected")
    m.movieGrid.observeField("itemFocused", "onMovieFocused")
    m.movieGrid.observeField("itemSelected", "onMovieSelected")

    m.focusZone = "categories"
    m.topBtnIdx = 0
    m.detBtnIdx = 0
    m.activeConn = invalid
    m.settings = Storage_GetSettings()
    m.categories = []
    m.selectedCatId = "all"
    m.selectedCatName = "Todos os Filmes"
    m.searchQuery = ""
    m.movies = []
    m.currentPage = 0
    m.hasMore = false
    m.isLoadingMore = false
    m.catalogTask = invalid
    m.infoTask = invalid
    m.selectedMovie = invalid
end sub

function onShow(params as Object) as Boolean
    Config_Log("MoviesScene", "onShow")
    m.settings = Storage_GetSettings()
    curConn = Storage_GetActiveConnection()
    if params <> invalid and params.resuming = true and m.activeConn <> invalid and curConn <> invalid and m.activeConn.id = curConn.id and m.movies.Count() > 0
        m.detailModal.visible = false
        restoreFocus()
        return true
    end if

    m.activeConn = curConn
    m.detailModal.visible = false

    if m.activeConn = invalid
        m.emptyLbl.visible = true
        m.emptyLbl.text = "Conecte uma lista Xtream ou M3U para ver filmes."
        m.focusZone = "topbar"
        m.topBtnIdx = 1
        updateTopButtons()
        m.top.setFocus(true)
        return true
    end if

    m.searchQuery = ""
    loadCategories()
    loadMovies(0, false)
    m.focusZone = "categories"
    m.categoryList.setFocus(true)
    updateTopButtons()
    return true
end function

function onHide() as Boolean
    Config_Log("MoviesScene", "onHide")
    if m.catalogTask <> invalid then m.catalogTask.control = "stop"
    if m.infoTask <> invalid then m.infoTask.control = "stop"
    return true
end function

sub loadCategories(rawOverride = invalid as Object)
    rawCats = rawOverride
    if rawCats = invalid and m.activeConn <> invalid
        summary = Storage_GetMemorySummary(m.activeConn.id)
        if summary <> invalid and summary.vodCategories <> invalid
            rawCats = summary.vodCategories
        end if
    end if
    if rawCats = invalid then rawCats = []

    m.categories = [
        { id: "all", name: "Todos os Filmes" }
        { id: "__favorites__", name: "Favoritos" }
        { id: "__recent__", name: "Assistidos Recentemente" }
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

sub loadMovies(page as Integer, appendMode as Boolean)
    if m.activeConn = invalid then return
    m.currentPage = page
    m.isLoadingMore = appendMode

    if m.catalogTask <> invalid then m.catalogTask.control = "stop"
    m.catalogTask = CreateObject("roSGNode", "CatalogTask")
    m.catalogTask.action = "load_items"
    m.catalogTask.connectionId = m.activeConn.id
    m.catalogTask.mediaType = "movie"
    m.catalogTask.categoryId = m.selectedCatId
    m.catalogTask.query = m.searchQuery
    m.catalogTask.page = page
    m.catalogTask.pageSize = 60
    m.catalogTask.settings = m.settings
    m.catalogTask.observeField("result", "onMoviesLoaded")
    m.catalogTask.control = "RUN"
end sub

sub onMoviesLoaded()
    res = m.catalogTask.result
    if res = invalid or res.ok <> true then return

    if res.categories <> invalid and res.categories.Count() > 0 and m.categories.Count() <= 3
        loadCategories(res.categories)
    end if

    m.hasMore = res.hasMore
    if not m.isLoadingMore
        m.movies = []
        m.gridRoot = CreateObject("roSGNode", "ContentNode")
    end if

    for each mv in res.items
        mv.categoryName = m.selectedCatName
        m.movies.Push(mv)
        node = m.gridRoot.createChild("ContentNode")
        node.title = mv.title
        node.hdPosterUrl = mv.poster
        rText = ""
        if mv.rating <> invalid then rText = mv.rating.ToStr()
        node.addFields({
            ratingText: rText
            isFavorite: (mv.isFavorite = true)
        })
    end for

    if not m.isLoadingMore
        m.movieGrid.content = m.gridRoot
    end if

    txt = m.selectedCatName + " (" + StrI(res.totalCount).Trim() + " filmes)"
    if m.searchQuery <> "" then txt = txt + " • Busca: " + m.searchQuery
    m.gridTitle.text = txt

    if m.movies.Count() = 0
        m.emptyLbl.visible = true
        m.emptyLbl.text = "Nenhum filme disponivel nesta categoria."
        updateMoviePreview(-1)
    else
        m.emptyLbl.visible = false
        if not m.isLoadingMore
            updateMoviePreview(0)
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
    loadMovies(0, false)
    m.focusZone = "grid"
    m.movieGrid.setFocus(true)
end sub

sub onMovieFocused()
    idx = m.movieGrid.itemFocused
    updateMoviePreview(idx)
    if m.hasMore and not m.isLoadingMore and idx >= m.movies.Count() - 10
        loadMovies(m.currentPage + 1, true)
    end if
end sub

sub updateMoviePreview(idx as Integer)
    if m.previewTitle = invalid or m.previewPlot = invalid then return
    if idx < 0 or idx >= m.movies.Count()
        m.previewTitle.text = ""
        m.previewPlot.text = ""
        return
    end if
    mv = m.movies[idx]
    titleTxt = mv.title
    if mv.rating <> invalid and mv.rating <> "" and mv.rating <> "0"
        titleTxt = titleTxt + "  (Nota: " + mv.rating.ToStr() + ")"
    end if
    m.previewTitle.text = titleTxt
    plotTxt = ""
    if mv.plot <> invalid and mv.plot <> ""
        plotTxt = Config_DecodeBase64IfNeeded(mv.plot.ToStr())
    else if mv.description <> invalid and mv.description <> ""
        plotTxt = Config_DecodeBase64IfNeeded(mv.description.ToStr())
    end if
    if plotTxt = ""
        plotTxt = "Categoria: " + m.selectedCatName + "  -  Pressione OK para carregar e ler a sinopse completa."
    end if
    m.previewPlot.text = plotTxt
end sub

sub onMovieSelected()
    idx = m.movieGrid.itemSelected
    if idx < 0 or idx >= m.movies.Count() then return
    m.top.eventOutput = {
        action: "open_detail"
        item: m.movies[idx]
    }
end sub

sub openMovieDetail(movie as Object)
    m.selectedMovie = movie
    m.detailModal.visible = true
    m.detBtnIdx = 0
    updateDetailButtons()

    m.detTitle.text = movie.title
    if movie.poster <> invalid and movie.poster <> ""
        m.detPoster.uri = movie.poster
    else
        m.detPoster.uri = "pkg:/images/placeholder_poster.png"
    end if

    metaParts = []
    if movie.rating <> invalid and movie.rating <> "" and movie.rating <> "0"
        metaParts.Push("Nota: " + movie.rating)
    end if
    m.detMeta.text = Config_Join(metaParts, "  -  ")
    m.detGenre.text = movie.categoryName
    m.detCredits.text = ""
    initPlot = ""
    if movie.plot <> invalid and movie.plot <> ""
        initPlot = Config_DecodeBase64IfNeeded(movie.plot.ToStr())
    else if movie.description <> invalid and movie.description <> ""
        initPlot = Config_DecodeBase64IfNeeded(movie.description.ToStr())
    end if
    if initPlot <> ""
        m.detPlot.text = initPlot
        m.selectedMovie.plot = initPlot
        m.selectedMovie.description = initPlot
    else
        m.detPlot.text = "Sinopse nao informada pelo servidor."
    end if

    resumePos = Storage_GetResumePosition(movie.id.ToStr(), "movie")
    if resumePos > 15
        m.detBtnPlayLbl.text = "RETOMAR (" + Playback_FormatDuration(resumePos) + ")"
    else
        m.detBtnPlayLbl.text = "ASSISTIR FILME"
    end if

    updateDetailFavLabel()
    m.top.setFocus(true)

    if m.activeConn <> invalid and m.activeConn.type = "xtream"
        m.detLoading.visible = true
        if m.infoTask <> invalid then m.infoTask.control = "stop"
        m.infoTask = CreateObject("roSGNode", "SyncTask")
        m.infoTask.action = "fetch_vod_info"
        m.infoTask.connection = m.activeConn
        m.infoTask.params = { vodId: movie.id }
        m.infoTask.observeField("result", "onVodInfoLoaded")
        m.infoTask.control = "RUN"
    end if
end sub

sub onVodInfoLoaded()
    m.detLoading.visible = false
    res = m.infoTask.result
    if res = invalid or res.ok <> true or res.detail = invalid then return
    d = res.detail
    if m.selectedMovie = invalid or m.selectedMovie.id.ToStr() <> d.id then return

    if d.url <> invalid and d.url <> "" then m.selectedMovie.url = d.url
    if d.streamFormat <> invalid then m.selectedMovie.streamFormat = d.streamFormat
    if d.poster <> invalid and d.poster <> ""
        m.selectedMovie.poster = d.poster
        m.detPoster.uri = d.poster
    end if

    metaArr = []
    if d.releaseDate <> "" then metaArr.Push("Ano: " + Left(d.releaseDate, 4))
    if d.duration <> "" then metaArr.Push("Duracao: " + d.duration)
    if d.rating <> "" and d.rating <> "0" then metaArr.Push("Nota: " + d.rating)
    if d.ageRating <> "" then metaArr.Push("Classificacao: " + d.ageRating)
    if metaArr.Count() > 0 then m.detMeta.text = Config_Join(metaArr, "  -  ")

    if d.genre <> "" then m.detGenre.text = "Genero: " + d.genre
    credArr = []
    if d.director <> invalid and d.director <> "" then credArr.Push("Direcao: " + d.director)
    if d.cast <> invalid and d.cast <> "" then credArr.Push("Elenco: " + d.cast)
    m.detCredits.text = Config_Join(credArr, "  -  ")

    if d.plot <> ""
        cleanPlot = Config_DecodeBase64IfNeeded(d.plot)
        m.detPlot.text = cleanPlot
        m.selectedMovie.plot = cleanPlot
        m.selectedMovie.description = cleanPlot
    end if
end sub

sub updateDetailFavLabel()
    if m.selectedMovie = invalid then return
    if Storage_IsFavorite(m.selectedMovie.id.ToStr(), "movie")
        m.detBtnFavLbl.text = "REMOVER FAV"
    else
        m.detBtnFavLbl.text = "FAVORITAR"
    end if
end sub

sub updateDetailButtons()
    m.detBtnPlayBg.uri = "pkg:/images/btn_normal.9.png"
    m.detBtnPlotBg.uri = "pkg:/images/btn_normal.9.png"
    m.detBtnFavBg.uri = "pkg:/images/btn_normal.9.png"
    m.detBtnCloseBg.uri = "pkg:/images/btn_normal.9.png"
    if m.detBtnIdx = 0 then m.detBtnPlayBg.uri = "pkg:/images/btn_focus.9.png"
    if m.detBtnIdx = 1 then m.detBtnPlotBg.uri = "pkg:/images/btn_focus.9.png"
    if m.detBtnIdx = 2 then m.detBtnFavBg.uri = "pkg:/images/btn_focus.9.png"
    if m.detBtnIdx = 3 then m.detBtnCloseBg.uri = "pkg:/images/btn_focus.9.png"
end sub

sub openFullMovieSynopsis()
    if m.selectedMovie = invalid then return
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
    dlg.title = "Pesquisar Filme"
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
        loadMovies(0, false)
    else if btn = 1
        m.searchQuery = ""
        loadMovies(0, false)
    end if
    restoreFocus()
end sub

sub restoreFocus()
    if m.focusZone = "categories"
        m.categoryList.setFocus(true)
    else if m.focusZone = "grid"
        m.movieGrid.setFocus(true)
    else
        m.top.setFocus(true)
    end if
    updateTopButtons()
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false
    if not m.top.visible then return false
    Config_Log("MoviesScene", "key=" + key)

    if m.synopsisModal <> invalid and m.synopsisModal.visible
        return true
    end if

    if m.detailModal.visible
        if key = "back"
            m.detailModal.visible = false
            restoreFocus()
            return true
        else if key = "options"
            openFullMovieSynopsis()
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
                m.top.eventOutput = { action: "play", item: m.selectedMovie }
            else if m.detBtnIdx = 1
                openFullMovieSynopsis()
            else if m.detBtnIdx = 2
                added = Storage_ToggleFavorite(m.selectedMovie)
                m.selectedMovie.isFavorite = added
                selIdx = m.movieGrid.itemSelected
                if selIdx >= 0 and m.movieGrid.content <> invalid
                    node = m.movieGrid.content.getChild(selIdx)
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
        idx = m.movieGrid.itemFocused
        if idx >= 0 and idx < m.movies.Count()
            added = Storage_ToggleFavorite(m.movies[idx])
            m.movies[idx].isFavorite = added
            node = m.movieGrid.content.getChild(idx)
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
            if m.movies.Count() > 0
                m.focusZone = "grid"
                m.movieGrid.setFocus(true)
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
        if key = "right" and m.movies.Count() > 0
            m.focusZone = "grid"
            m.movieGrid.setFocus(true)
            return true
        else if key = "up" and m.categoryList.itemFocused = 0
            m.focusZone = "topbar"
            m.top.setFocus(true)
            updateTopButtons()
            return true
        end if
    else if m.focusZone = "grid"
        if key = "left" and (m.movieGrid.itemFocused mod 5 = 0)
            m.focusZone = "categories"
            m.categoryList.setFocus(true)
            return true
        else if key = "up" and m.movieGrid.itemFocused < 5
            m.focusZone = "topbar"
            m.top.setFocus(true)
            updateTopButtons()
            return true
        end if
    end if

    return false
end function
