' =============================================================================
' CatalogTask.brs - Filtragem, paginacao, busca e EPG em background
' =============================================================================

sub init()
    m.top.functionName = "execute"
end sub

sub execute()
    act = m.top.action
    connId = m.top.connectionId
    if connId = ""
        m.top.result = { ok: false, error: "Nenhuma conexao ativa." }
        return
    end if

    settings = m.top.settings
    if settings = invalid then settings = Storage_GetSettings()

    if act = "load_items"
        doLoadItems(connId, settings)
        return
    end if

    if act = "load_summary"
        summary = Storage_LoadCacheJson(connId, "summary")
        m.top.result = {
            ok: true
            action: "load_summary"
            connId: connId
            summary: summary
        }
        return
    end if

    if act = "delete_cache"
        Storage_DeleteCacheForConnection(connId)
        m.top.result = { ok: true, action: "delete_cache", connId: connId }
        return
    end if

    if act = "search_all"
        doSearchAll(connId, settings)
        return
    end if

    if act = "load_epg"
        doLoadEpgGrid(connId, settings)
        return
    end if

    m.top.result = { ok: false, error: "Acao invalida no CatalogTask." }
end sub

sub doLoadItems(connId as String, settings as Object)
    mType = m.top.mediaType
    catId = m.top.categoryId
    query = LCase(m.top.query.Trim())
    page = m.top.page
    pageSize = m.top.pageSize
    if pageSize <= 0 then pageSize = 60

    cacheKind = "live_streams"
    catKind = "live_cats"
    if mType = "movie"
        cacheKind = "vod_streams"
        catKind = "vod_cats"
    else if mType = "series"
        cacheKind = "series_list"
        catKind = "series_cats"
    end if

    allItems = Storage_LoadCacheJson(connId, cacheKind)
    if allItems = invalid then allItems = []
    cats = Storage_LoadCacheJson(connId, catKind)
    if cats = invalid then cats = []

    epgMap = invalid
    if mType = "live"
        epgMap = Storage_LoadCacheJson(connId, "epg")
    end if

    hiddenMap = {}
    if settings.showHiddenCategories <> true and settings.hiddenCategories <> invalid
        hiddenMap = settings.hiddenCategories
    end if

    favSet = {}
    for each f in Storage_GetFavorites()
        if f.mediaType = mType
            favSet[f.id] = true
        end if
    end for

    filtered = []
    if catId = "__favorites__"
        for each item in allItems
            if favSet[item.id] = true
                if query = "" or Instr(1, LCase(item.title), query) > 0
                    filtered.Push(item)
                end if
            end if
        end for
    else if catId = "__recent__"
        hist = Storage_GetHistory()
        histIds = {}
        for each h in hist
            if h.mediaType = mType then histIds[h.id] = true
        end for
        for each item in allItems
            if histIds[item.id] = true
                if query = "" or Instr(1, LCase(item.title), query) > 0
                    filtered.Push(item)
                end if
            end if
        end for
    else
        for each item in allItems
            itemCat = ""
            if item.categoryId <> invalid then itemCat = item.categoryId
            isHidden = (hiddenMap[mType + "_" + itemCat] = true)
            if not isHidden
                matchesCat = (catId = "" or catId = "all" or itemCat = catId)
                if matchesCat
                    if query = "" or Instr(1, LCase(item.title), query) > 0
                        filtered.Push(item)
                    end if
                end if
            end if
        end for
    end if

    total = filtered.Count()
    startIdx = page * pageSize
    endIdx = startIdx + pageSize - 1
    if endIdx >= total then endIdx = total - 1

    dtNow = CreateObject("roDateTime")
    nowSec = dtNow.AsSeconds()

    pageItems = []
    if startIdx <= endIdx and startIdx < total
        for i = startIdx to endIdx
            it = filtered[i]
            it.isFavorite = (favSet[it.id] = true)
            if mType = "live" and epgMap <> invalid and it.epgChannelId <> invalid and it.epgChannelId <> ""
                epgInfo = XMLTV_GetChannelPrograms(epgMap, it.epgChannelId, nowSec)
                if epgInfo.current <> invalid
                    it.epgNow = Config_DecodeBase64IfNeeded(epgInfo.current.title)
                    it.epgDesc = Config_DecodeBase64IfNeeded(epgInfo.current.description)
                    it.epgTime = XMLTV_FormatTimeHHMM(epgInfo.current.startTs) + " - " + XMLTV_FormatTimeHHMM(epgInfo.current.stopTs)
                    it.epgProgress = epgInfo.progress
                end if
                if epgInfo.upcoming.Count() > 0
                    it.epgNext = Config_DecodeBase64IfNeeded(epgInfo.upcoming[0].title)
                end if
            end if
            pageItems.Push(it)
        end for
    end if

    m.top.result = {
        ok: true
        mediaType: mType
        categoryId: catId
        page: page
        totalCount: total
        hasMore: (endIdx < total - 1)
        items: pageItems
        categories: cats
    }
end sub

sub doSearchAll(connId as String, settings as Object)
    q = LCase(m.top.query.Trim())
    if Len(q) < 2
        m.top.result = { ok: true, live: [], movies: [], series: [] }
        return
    end if

    liveList = Storage_LoadCacheJson(connId, "live_streams")
    if liveList = invalid then liveList = []
    vodList = Storage_LoadCacheJson(connId, "vod_streams")
    if vodList = invalid then vodList = []
    seriesList = Storage_LoadCacheJson(connId, "series_list")
    if seriesList = invalid then seriesList = []

    liveMatches = []
    for each item in liveList
        if Instr(1, LCase(item.title), q) > 0
            liveMatches.Push(item)
            if liveMatches.Count() >= 40 then exit for
        end if
    end for

    movieMatches = []
    for each item in vodList
        if Instr(1, LCase(item.title), q) > 0
            movieMatches.Push(item)
            if movieMatches.Count() >= 40 then exit for
        end if
    end for

    seriesMatches = []
    for each item in seriesList
        if Instr(1, LCase(item.title), q) > 0
            seriesMatches.Push(item)
            if seriesMatches.Count() >= 40 then exit for
        end if
    end for

    m.top.result = {
        ok: true
        query: m.top.query
        live: liveMatches
        movies: movieMatches
        series: seriesMatches
    }
end sub

sub doLoadEpgGrid(connId as String, settings as Object)
    liveList = Storage_LoadCacheJson(connId, "live_streams")
    if liveList = invalid then liveList = []
    epgMap = Storage_LoadCacheJson(connId, "epg")
    if epgMap = invalid then epgMap = {}

    page = m.top.page
    pageSize = m.top.pageSize
    if pageSize <= 0 then pageSize = 40
    query = LCase(m.top.query.Trim())

    dtNow = CreateObject("roDateTime")
    nowSec = dtNow.AsSeconds()

    filtered = []
    for each ch in liveList
        if query = "" or Instr(1, LCase(ch.title), query) > 0
            filtered.Push(ch)
        end if
    end for

    total = filtered.Count()
    startIdx = page * pageSize
    endIdx = startIdx + pageSize - 1
    if endIdx >= total then endIdx = total - 1

    rows = []
    if startIdx <= endIdx and startIdx < total
        for i = startIdx to endIdx
            ch = filtered[i]
            epgInfo = { current: invalid, upcoming: [], progress: 0.0 }
            if ch.epgChannelId <> invalid and ch.epgChannelId <> ""
                epgInfo = XMLTV_GetChannelPrograms(epgMap, ch.epgChannelId, nowSec)
            end if

            nowTitle = "Sem informacao de programacao"
            nowDesc = ""
            nowTime = ""
            nextTitle = "Sem proximo programa"
            nextTime = ""
            if epgInfo.current <> invalid
                nowTitle = Config_DecodeBase64IfNeeded(epgInfo.current.title)
                nowDesc = Config_DecodeBase64IfNeeded(epgInfo.current.description)
                nowTime = XMLTV_FormatTimeHHMM(epgInfo.current.startTs) + " - " + XMLTV_FormatTimeHHMM(epgInfo.current.stopTs)
            end if
            if epgInfo.upcoming.Count() > 0
                for each upProg in epgInfo.upcoming
                    upProg.title = Config_DecodeBase64IfNeeded(upProg.title)
                    upProg.description = Config_DecodeBase64IfNeeded(upProg.description)
                end for
                nextTitle = epgInfo.upcoming[0].title
                nextTime = XMLTV_FormatTimeHHMM(epgInfo.upcoming[0].startTs) + " - " + XMLTV_FormatTimeHHMM(epgInfo.upcoming[0].stopTs)
            end if

            rows.Push({
                channel: ch
                nowTitle: nowTitle
                nowDesc: nowDesc
                nowTime: nowTime
                progress: epgInfo.progress
                nextTitle: nextTitle
                nextTime: nextTime
                upcoming: epgInfo.upcoming
            })
        end for
    end if

    m.top.result = {
        ok: true
        totalCount: total
        page: page
        hasMore: (endIdx < total - 1)
        rows: rows
    }
end sub
