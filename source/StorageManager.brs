' =============================================================================
' StorageManager.brs - Persistencia segura (roRegistrySection) e cache tmp:/
' =============================================================================

function Storage_GetSection(sectionName as String) as Object
    return CreateObject("roRegistrySection", sectionName)
end function

' Gera chave de ofuscacao vinculada ao dispositivo Roku para proteger credenciais
function Storage_GetDeviceKey() as String
    di = CreateObject("roDeviceInfo")
    clientId = di.GetChannelClientId()
    if clientId = invalid or clientId = ""
        clientId = "XStreamRokuDefaultKey2026"
    end if
    return clientId + "-XStreamSalt91"
end function

function Storage_XorByte(a as Integer, b as Integer) as Integer
    res = 0
    bitVal = 1
    va = a
    vb = b
    for bit = 0 to 7
        ba = va mod 2
        bb = vb mod 2
        if ba <> bb then res = res + bitVal
        va = Int(va / 2)
        vb = Int(vb / 2)
        bitVal = bitVal * 2
    end for
    return res
end function

function Storage_ProtectSecret(plain as String) as String
    if plain = invalid or plain = "" then return ""
    key = Storage_GetDeviceKey()
    baPlain = CreateObject("roByteArray")
    baPlain.FromAsciiString(plain)
    baKey = CreateObject("roByteArray")
    baKey.FromAsciiString(key)

    baOut = CreateObject("roByteArray")
    keyLen = baKey.Count()
    for i = 0 to baPlain.Count() - 1
        kByte = baKey[i mod keyLen]
        baOut.Push(Storage_XorByte(baPlain[i], kByte))
    end for
    return "enc1:" + baOut.ToBase64String()
end function

function Storage_UnprotectSecret(cipher as String) as String
    if cipher = invalid or cipher = "" then return ""
    if Left(cipher, 5) <> "enc1:" then return cipher

    encoded = Mid(cipher, 6)
    baIn = CreateObject("roByteArray")
    baIn.FromBase64String(encoded)
    if baIn.Count() = 0 then return ""

    key = Storage_GetDeviceKey()
    baKey = CreateObject("roByteArray")
    baKey.FromAsciiString(key)
    keyLen = baKey.Count()

    baOut = CreateObject("roByteArray")
    for i = 0 to baIn.Count() - 1
        kByte = baKey[i mod keyLen]
        baOut.Push(Storage_XorByte(baIn[i], kByte))
    end for
    return baOut.ToAsciiString()
end function

function Storage_GenerateId(prefix = "id" as String) as String
    dt = CreateObject("roDateTime")
    return prefix + "_" + StrI(dt.AsSeconds()).Trim() + "_" + StrI(Rnd(9999)).Trim()
end function

' ---------------- CONEXOES IPTV ----------------

function Storage_GetConnections() as Object
    sec = Storage_GetSection("connections")
    raw = sec.Read("list")
    if raw = invalid or raw = "" then return []

    list = ParseJson(raw)
    if list = invalid or type(list) <> "roArray" then return []

    ' Desofusca credenciais em memoria
    for each conn in list
        if conn.passwordEnc <> invalid and conn.passwordEnc <> ""
            conn.password = Storage_UnprotectSecret(conn.passwordEnc)
        else if conn.password = invalid
            conn.password = ""
        end if
        if conn.usernameEnc <> invalid and conn.usernameEnc <> ""
            conn.username = Storage_UnprotectSecret(conn.usernameEnc)
        else if conn.username = invalid
            conn.username = ""
        end if
    end for
    return list
end function

function Storage_SaveConnections(list as Object) as Boolean
    sec = Storage_GetSection("connections")
    safeList = []
    for each conn in list
        copy = {}
        for each k in conn
            if k <> "password" and k <> "username" and k <> "passwordEnc" and k <> "usernameEnc"
                copy[k] = conn[k]
            end if
        end for
        if conn.username <> invalid and conn.username <> ""
            copy.usernameEnc = Storage_ProtectSecret(conn.username)
        else
            copy.usernameEnc = ""
        end if
        if conn.password <> invalid and conn.password <> ""
            copy.passwordEnc = Storage_ProtectSecret(conn.password)
        else
            copy.passwordEnc = ""
        end if
        safeList.Push(copy)
    end for

    sec.Write("list", FormatJson(safeList))
    return sec.Flush()
end function

function Storage_UpsertConnection(conn as Object) as Object
    list = Storage_GetConnections()
    if conn.id = invalid or conn.id = ""
        conn.id = Storage_GenerateId("conn")
    end if

    found = false
    for i = 0 to list.Count() - 1
        if list[i].id = conn.id
            list[i] = conn
            found = true
            exit for
        end if
    end for

    if not found
        list.Push(conn)
    end if

    Storage_SaveConnections(list)
    return conn
end function

function Storage_DeleteConnection(connId as String) as Boolean
    list = Storage_GetConnections()
    newList = []
    for each c in list
        if c.id <> connId
            newList.Push(c)
        end if
    end for

    Storage_SaveConnections(newList)
    if Storage_GetActiveConnectionId() = connId
        if newList.Count() > 0
            Storage_SetActiveConnectionId(newList[0].id)
        else
            Storage_SetActiveConnectionId("")
        end if
    end if
    Storage_ClearMemorySummary(connId)
    return true
end function

function Storage_GetActiveConnectionId() as String
    sec = Storage_GetSection("connections")
    val = sec.Read("active_id")
    if val = invalid then return ""
    return val
end function

sub Storage_SetActiveConnectionId(connId as String)
    sec = Storage_GetSection("connections")
    sec.Write("active_id", connId)
    sec.Flush()
end sub

function Storage_GetActiveConnection() as Object
    list = Storage_GetConnections()
    if list.Count() = 0 then return invalid
    activeId = Storage_GetActiveConnectionId()
    if activeId <> ""
        for each c in list
            if c.id = activeId then return c
        end for
    end if
    Storage_SetActiveConnectionId(list[0].id)
    return list[0]
end function

' ---------------- CONFIGURACOES ----------------

function Storage_GetSettings() as Object
    defaults = Config_GetDefaultSettings()
    sec = Storage_GetSection("settings")
    raw = sec.Read("prefs")
    if raw = invalid or raw = "" then return defaults

    saved = ParseJson(raw)
    if saved = invalid then return defaults

    for each k in defaults
        if saved[k] = invalid
            saved[k] = defaults[k]
        end if
    end for
    if saved.userAgent = invalid or saved.userAgent = "" or saved.userAgent = "XStreamIPTV-Roku/1.0"
        saved.userAgent = defaults.userAgent
    end if
    return saved
end function

function Storage_SaveSettings(settings as Object) as Boolean
    sec = Storage_GetSection("settings")
    sec.Write("prefs", FormatJson(settings))
    return sec.Flush()
end function

' ---------------- FAVORITOS ----------------

function Storage_GetFavorites() as Object
    sec = Storage_GetSection("favorites")
    raw = sec.Read("items")
    if raw = invalid or raw = "" then return []
    list = ParseJson(raw)
    if list = invalid or type(list) <> "roArray" then return []
    return list
end function

function Storage_IsFavorite(itemId as String, mediaType as String) as Boolean
    favs = Storage_GetFavorites()
    for each f in favs
        if f.id = itemId and f.mediaType = mediaType then return true
    end for
    return false
end function

function Storage_ToggleFavorite(item as Object) as Boolean
    favs = Storage_GetFavorites()
    newFavs = []
    removed = false
    itemId = ""
    if item.id <> invalid then itemId = item.id.ToStr()
    mType = ""
    if item.mediaType <> invalid then mType = item.mediaType

    for each f in favs
        if f.id = itemId and f.mediaType = mType
            removed = true
        else
            newFavs.Push(f)
        end if
    end for

    if not removed
        ' Armazena entrada compacta para respeitar limite de registro do Roku
        compact = {
            id: itemId
            mediaType: mType
            title: item.title
            poster: item.poster
            url: item.url
            categoryId: item.categoryId
            categoryName: item.categoryName
            epgChannelId: item.epgChannelId
            streamFormat: item.streamFormat
            connectionId: Storage_GetActiveConnectionId()
        }
        ' Limite maximo de 60 favoritos para manter registro leve
        if newFavs.Count() >= 60 then newFavs.Shift()
        newFavs.Push(compact)
    end if

    sec = Storage_GetSection("favorites")
    sec.Write("items", FormatJson(newFavs))
    sec.Flush()
    return not removed
end function

sub Storage_ClearFavorites()
    sec = Storage_GetSection("favorites")
    sec.Write("items", "[]")
    sec.Flush()
end sub

' ---------------- HISTORICO E POSICAO DE RETOMADA ----------------

function Storage_GetHistory() as Object
    sec = Storage_GetSection("history")
    raw = sec.Read("recent")
    if raw = invalid or raw = "" then return []
    list = ParseJson(raw)
    if list = invalid or type(list) <> "roArray" then return []
    return list
end function

sub Storage_AddHistoryItem(item as Object, positionSec = 0 as Integer, durationSec = 0 as Integer)
    hist = Storage_GetHistory()
    itemId = ""
    if item.id <> invalid then itemId = item.id.ToStr()
    mType = "live"
    if item.mediaType <> invalid then mType = item.mediaType

    dt = CreateObject("roDateTime")
    nowSec = dt.AsSeconds()

    newHist = []
    compact = {
        id: itemId
        mediaType: mType
        title: item.title
        poster: item.poster
        url: item.url
        categoryId: item.categoryId
        categoryName: item.categoryName
        epgChannelId: item.epgChannelId
        streamFormat: item.streamFormat
        seriesId: item.seriesId
        seasonNum: item.seasonNum
        episodeNum: item.episodeNum
        position: positionSec
        duration: durationSec
        watchedAt: nowSec
        connectionId: Storage_GetActiveConnectionId()
    }
    newHist.Push(compact)

    for each h in hist
        if not (h.id = itemId and h.mediaType = mType)
            if newHist.Count() < 25
                newHist.Push(h)
            end if
        end if
    end for

    sec = Storage_GetSection("history")
    sec.Write("recent", FormatJson(newHist))
    if mType = "live"
        sec.Write("last_live", FormatJson(compact))
    end if
    sec.Flush()
end sub

function Storage_GetLastLiveChannel() as Object
    sec = Storage_GetSection("history")
    raw = sec.Read("last_live")
    if raw = invalid or raw = "" then return invalid
    return ParseJson(raw)
end function

function Storage_GetResumePosition(itemId as String, mediaType as String) as Integer
    hist = Storage_GetHistory()
    for each h in hist
        if h.id = itemId and h.mediaType = mediaType
            if h.position <> invalid then return h.position
        end if
    end for
    return 0
end function

sub Storage_ClearHistory()
    sec = Storage_GetSection("history")
    sec.Write("recent", "[]")
    sec.Delete("last_live")
    sec.Flush()
end sub

' ---------------- CACHE EM MEMORIA (m.global, seguro na Render Thread) ----------------

function Storage_GetMemorySummary(connId as String) as Object
    if connId = invalid or connId = "" then return invalid
    if m.global = invalid or not m.global.hasField("cacheSummaries") then return invalid
    summaries = m.global.cacheSummaries
    if summaries = invalid then return invalid
    return summaries[connId]
end function

sub Storage_SetMemorySummary(connId as String, summary as Object)
    if connId = invalid or connId = "" or m.global = invalid then return
    if not m.global.hasField("cacheSummaries")
        m.global.addFields({ cacheSummaries: {} })
    end if
    summaries = m.global.cacheSummaries
    if summaries = invalid then summaries = {}
    summaries[connId] = summary
    m.global.cacheSummaries = summaries
end sub

sub Storage_ClearMemorySummary(connId as String)
    if connId = invalid or connId = "" or m.global = invalid then return
    if not m.global.hasField("cacheSummaries") then return
    summaries = m.global.cacheSummaries
    if summaries = invalid then return
    summaries.Delete(connId)
    m.global.cacheSummaries = summaries
end sub

' ---------------- CACHE EM ARQUIVOS tmp:/ (APENAS Task / Main Thread!) ----------------

function Storage_GetCachePath(connId as String, kind as String) as String
    safeId = connId
    if safeId = "" then safeId = "default"
    return "tmp:/cache_" + safeId + "_" + kind + ".json"
end function

function Storage_SaveCacheJson(connId as String, kind as String, data as Object) as Boolean
    path = Storage_GetCachePath(connId, kind)
    jsonText = FormatJson(data)
    if jsonText = invalid then return false
    return WriteAsciiFile(path, jsonText)
end function

function Storage_LoadCacheJson(connId as String, kind as String) as Object
    path = Storage_GetCachePath(connId, kind)
    if not CreateObject("roFileSystem").Exists(path) then return invalid
    text = ReadAsciiFile(path)
    if text = invalid or text = "" then return invalid
    return ParseJson(text)
end function

sub Storage_DeleteCacheForConnection(connId as String)
    fs = CreateObject("roFileSystem")
    kinds = ["summary", "live_cats", "live_streams", "vod_cats", "vod_streams", "series_cats", "series_list", "epg"]
    for each k in kinds
        p = Storage_GetCachePath(connId, k)
        if fs.Exists(p) then DeleteFile(p)
    end for
end sub
