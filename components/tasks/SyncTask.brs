' =============================================================================
' SyncTask.brs - Tarefa em background para API Xtream, M3U e XMLTV EPG
' =============================================================================

sub init()
    m.top.functionName = "execute"
end sub

sub execute()
    act = m.top.action
    conn = m.top.connection
    params = m.top.params
    if params = invalid then params = {}

    settings = Storage_GetSettings()
    ua = Config_ResolveUserAgent(settings.userAgent)

    if act = "test_xtream"
        m.top.progressMsg = "Autenticando no servidor Xtream..."
        auth = Xtream_Authenticate(conn, ua)
        if not auth.ok
            m.top.result = { ok: false, action: act, error: auth.error }
            return
        end if
        m.top.result = {
            ok: true
            action: act
            userInfo: auth.userInfo
            serverInfo: auth.serverInfo
        }
        return
    end if

    if act = "sync_xtream"
        doSyncXtream(conn, settings)
        return
    end if

    if act = "sync_m3u"
        doSyncM3U(conn, params, settings)
        return
    end if

    if act = "sync_epg"
        doSyncEpg(conn, params, settings)
        return
    end if

    if act = "fetch_vod_info"
        vodId = ""
        if params.vodId <> invalid then vodId = params.vodId.ToStr()
        res = Xtream_GetVodInfo(conn, vodId, ua)
        res.action = act
        m.top.result = res
        return
    end if

    if act = "fetch_series_info"
        seriesId = ""
        if params.seriesId <> invalid then seriesId = params.seriesId.ToStr()
        res = Xtream_GetSeriesInfo(conn, seriesId, ua)
        res.action = act
        m.top.result = res
        return
    end if

    if act = "fetch_short_epg"
        streamId = ""
        if params.streamId <> invalid then streamId = params.streamId.ToStr()
        res = Xtream_GetShortEpg(conn, streamId, 4, ua)
        res.action = act
        res.streamId = streamId
        m.top.result = res
        return
    end if

    if act = "resolve_stream"
        streamUrl = ""
        mediaType = "live"
        streamFmt = ""
        if params.url <> invalid then streamUrl = params.url.ToStr()
        if params.mediaType <> invalid then mediaType = params.mediaType.ToStr()
        if params.streamFormat <> invalid then streamFmt = params.streamFormat.ToStr()
        res = Network_ResolveStreamCandidates(streamUrl, mediaType, streamFmt, ua)
        res.action = act
        res.seq = params.seq
        res.originalUrl = streamUrl
        m.top.result = res
        return
    end if

    if act = "diagnose_stream"
        streamUrl = ""
        mediaType = "live"
        streamFmt = ""
        if params.url <> invalid then streamUrl = params.url.ToStr()
        if params.mediaType <> invalid then mediaType = params.mediaType.ToStr()
        if params.streamFormat <> invalid then streamFmt = params.streamFormat.ToStr()
        res = Network_DiagnoseStream(streamUrl, mediaType, streamFmt, ua)
        res.action = act
        res.seq = params.seq
        m.top.result = res
        return
    end if

    m.top.result = { ok: false, action: act, error: "Acao desconhecida: " + act }
end sub

sub doSyncXtream(conn as Object, settings as Object)
    ua = settings.userAgent
    prefExt = settings.liveStreamFormat
    if prefExt = invalid or prefExt = "" then prefExt = "m3u8"

    m.top.progressMsg = "Autenticando conta Xtream..."
    auth = Xtream_Authenticate(conn, ua)
    if not auth.ok
        m.top.result = { ok: false, action: "sync_xtream", error: auth.error }
        return
    end if

    m.top.progressMsg = "Carregando categorias e canais ao vivo..."
    liveCatsRes = Xtream_GetLiveCategories(conn, ua)
    liveCats = []
    if liveCatsRes.ok then liveCats = liveCatsRes.items

    liveStreamsRes = Xtream_GetLiveStreams(conn, prefExt, ua)
    liveStreams = []
    if liveStreamsRes.ok then liveStreams = liveStreamsRes.items

    m.top.progressMsg = "Carregando catalogo de filmes (VOD)..."
    vodCatsRes = Xtream_GetVodCategories(conn, ua)
    vodCats = []
    if vodCatsRes.ok then vodCats = vodCatsRes.items

    vodStreamsRes = Xtream_GetVodStreams(conn, ua)
    vodStreams = []
    if vodStreamsRes.ok then vodStreams = vodStreamsRes.items

    m.top.progressMsg = "Carregando catalogo de series..."
    seriesCatsRes = Xtream_GetSeriesCategories(conn, ua)
    seriesCats = []
    if seriesCatsRes.ok then seriesCats = seriesCatsRes.items

    seriesRes = Xtream_GetSeriesList(conn, ua)
    seriesList = []
    if seriesRes.ok then seriesList = seriesRes.items

    m.top.progressMsg = "Salvando cache local..."
    connId = conn.id
    Storage_SaveCacheJson(connId, "live_cats", liveCats)
    Storage_SaveCacheJson(connId, "live_streams", liveStreams)
    Storage_SaveCacheJson(connId, "vod_cats", vodCats)
    Storage_SaveCacheJson(connId, "vod_streams", vodStreams)
    Storage_SaveCacheJson(connId, "series_cats", seriesCats)
    Storage_SaveCacheJson(connId, "series_list", seriesList)

    dt = CreateObject("roDateTime")
    summary = {
        connId: connId
        liveCount: liveStreams.Count()
        vodCount: vodStreams.Count()
        seriesCount: seriesList.Count()
        liveCategories: liveCats
        vodCategories: vodCats
        seriesCategories: seriesCats
        userInfo: auth.userInfo
        serverInfo: auth.serverInfo
        syncedAt: dt.AsSeconds()
    }
    Storage_SaveCacheJson(connId, "summary", summary)

    m.top.result = {
        ok: true
        action: "sync_xtream"
        summary: summary
        userInfo: auth.userInfo
        serverInfo: auth.serverInfo
    }
end sub

sub doSyncM3U(conn as Object, params as Object, settings as Object)
    ua = settings.userAgent
    tmpPath = "tmp:/m3u_download_" + conn.id + ".m3u"

    if params.rawText <> invalid and params.rawText.Trim() <> ""
        m.top.progressMsg = "Processando lista M3U inserida..."
        parsed = M3U_ParseText(params.rawText)
    else
        m.top.progressMsg = "Baixando lista M3U/M3U8..."
        dl = Network_DownloadToFile(conn.m3uUrl, tmpPath, 45000, ua)
        if not dl.ok
            m.top.result = { ok: false, action: "sync_m3u", error: dl.error }
            return
        end if
        m.top.progressMsg = "Interpretando canais e categorias M3U..."
        parsed = M3U_ParseFromFile(tmpPath)
        DeleteFile(tmpPath)
    end if

    if not parsed.ok
        m.top.result = { ok: false, action: "sync_m3u", error: parsed.error }
        return
    end if

    m.top.progressMsg = "Organizando catalogo local..."
    connId = conn.id
    Storage_SaveCacheJson(connId, "live_cats", parsed.liveCategories)
    Storage_SaveCacheJson(connId, "live_streams", parsed.liveStreams)
    Storage_SaveCacheJson(connId, "vod_cats", parsed.vodCategories)
    Storage_SaveCacheJson(connId, "vod_streams", parsed.vodStreams)
    Storage_SaveCacheJson(connId, "series_cats", parsed.seriesCategories)
    Storage_SaveCacheJson(connId, "series_list", parsed.seriesList)

    dt = CreateObject("roDateTime")
    summary = {
        connId: connId
        liveCount: parsed.liveStreams.Count()
        vodCount: parsed.vodStreams.Count()
        seriesCount: parsed.seriesList.Count()
        liveCategories: parsed.liveCategories
        vodCategories: parsed.vodCategories
        seriesCategories: parsed.seriesCategories
        detectedTvgUrl: parsed.tvgUrl
        syncedAt: dt.AsSeconds()
    }
    Storage_SaveCacheJson(connId, "summary", summary)

    m.top.result = {
        ok: true
        action: "sync_m3u"
        summary: summary
    }
end sub

sub doSyncEpg(conn as Object, params as Object, settings as Object)
    ua = settings.userAgent
    epgUrl = ""
    if params.epgUrl <> invalid and params.epgUrl <> ""
        epgUrl = params.epgUrl
    else if conn.epgUrl <> invalid and conn.epgUrl <> ""
        epgUrl = conn.epgUrl
    else if conn.type = "xtream"
        epgUrl = Xtream_GetXmltvUrl(conn)
    end if

    if not Network_IsValidUrl(epgUrl)
        m.top.result = { ok: false, action: "sync_epg", error: "Nenhuma URL XMLTV configurada para esta conexao." }
        return
    end if

    tmpXml = "tmp:/epg_dl_" + conn.id + ".xml"
    m.top.progressMsg = "Baixando guia EPG XMLTV..."
    dl = Network_DownloadToFile(epgUrl, tmpXml, 45000, ua)
    if not dl.ok
        m.top.result = { ok: false, action: "sync_epg", error: dl.error }
        return
    end if

    m.top.progressMsg = "Processando programacao XMLTV..."
    offsetH = 0
    if settings.epgOffsetHours <> invalid then offsetH = settings.epgOffsetHours
    parsed = XMLTV_ParseFromFile(tmpXml, offsetH)
    DeleteFile(tmpXml)

    if not parsed.ok
        m.top.result = { ok: false, action: "sync_epg", error: parsed.error }
        return
    end if

    Storage_SaveCacheJson(conn.id, "epg", parsed.epgMap)
    m.top.result = {
        ok: true
        action: "sync_epg"
        programmeCount: parsed.programmeCount
    }
end sub
