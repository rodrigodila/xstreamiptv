' =============================================================================
' XtreamAPI.brs - Integracao completa com a API Xtream Codes
' =============================================================================

function Xtream_NormalizeBaseUrl(serverUrl as String) as String
    if serverUrl = invalid then return ""
    u = serverUrl.Trim()
    if u = "" then return ""
    while Right(u, 1) = "/"
        u = Left(u, Len(u) - 1)
    end while
    return u
end function

function Xtream_BuildApiUrl(conn as Object, action = "" as String, extraParams = "" as String) as String
    base = Xtream_NormalizeBaseUrl(conn.serverUrl)
    userEnc = Network_UrlEncode(conn.username)
    passEnc = Network_UrlEncode(conn.password)
    url = base + "/player_api.php?username=" + userEnc + "&password=" + passEnc
    if action <> ""
        url = url + "&action=" + action
    end if
    if extraParams <> ""
        url = url + "&" + extraParams
    end if
    return url
end function

function Xtream_GetXmltvUrl(conn as Object) as String
    base = Xtream_NormalizeBaseUrl(conn.serverUrl)
    userEnc = Network_UrlEncode(conn.username)
    passEnc = Network_UrlEncode(conn.password)
    return base + "/xmltv.php?username=" + userEnc + "&password=" + passEnc
end function

function Xtream_BuildStreamUrl(conn as Object, streamType as String, streamId as String, ext = "" as String) as String
    base = Xtream_NormalizeBaseUrl(conn.serverUrl)
    userEnc = Network_UrlEncode(conn.username)
    passEnc = Network_UrlEncode(conn.password)

    if streamType = "live"
        if ext = "" then ext = "m3u8"
        return base + "/live/" + userEnc + "/" + passEnc + "/" + streamId + "." + ext
    else if streamType = "movie"
        if ext = "" then ext = "mp4"
        return base + "/movie/" + userEnc + "/" + passEnc + "/" + streamId + "." + ext
    else if streamType = "series"
        if ext = "" then ext = "mp4"
        return base + "/series/" + userEnc + "/" + passEnc + "/" + streamId + "." + ext
    end if
    return ""
end function

function Xtream_Authenticate(conn as Object, userAgent = "" as String) as Object
    url = Xtream_BuildApiUrl(conn)
    res = Network_GetJson(url, 15000, userAgent)
    if not res.ok then return res

    data = res.json
    if data.user_info = invalid
        return {
            ok: false
            error: "Servidor nao respondeu com formato Xtream Codes valido."
        }
    end if

    authVal = 0
    if data.user_info.auth <> invalid
        if type(data.user_info.auth) = "roInt" or type(data.user_info.auth) = "Integer"
            authVal = data.user_info.auth
        else
            authVal = Val(data.user_info.auth.ToStr())
        end if
    end if

    if authVal <> 1
        msg = "Falha de autenticacao. Verifique usuario e senha."
        if data.user_info.message <> invalid and data.user_info.message <> ""
            msg = data.user_info.message
        end if
        return {
            ok: false
            error: msg
        }
    end if

    return {
        ok: true
        userInfo: data.user_info
        serverInfo: data.server_info
        error: ""
    }
end function

function Xtream_GetLiveCategories(conn as Object, userAgent = "" as String) as Object
    url = Xtream_BuildApiUrl(conn, "get_live_categories")
    res = Network_GetJson(url, 20000, userAgent)
    if not res.ok then return res
    if type(res.json) <> "roArray" then return { ok: true, items: [] }

    cats = []
    for each c in res.json
        if c.category_id <> invalid and c.category_name <> invalid
            cats.Push({
                id: c.category_id.ToStr()
                name: c.category_name.ToStr()
            })
        end if
    end for
    return { ok: true, items: cats }
end function

function Xtream_GetLiveStreams(conn as Object, preferredExt = "m3u8" as String, userAgent = "" as String) as Object
    url = Xtream_BuildApiUrl(conn, "get_live_streams")
    res = Network_GetJson(url, 35000, userAgent)
    if not res.ok then return res
    if type(res.json) <> "roArray" then return { ok: true, items: [] }

    items = []
    idx = 0
    for each s in res.json
        if s.stream_id <> invalid
            idx = idx + 1
            sid = s.stream_id.ToStr()
            catId = "0"
            if s.category_id <> invalid then catId = s.category_id.ToStr()
            logo = ""
            if s.stream_icon <> invalid then logo = s.stream_icon.ToStr()
            epgId = ""
            if s.epg_channel_id <> invalid then epgId = s.epg_channel_id.ToStr()
            title = "Canal " + sid
            if s.name <> invalid then title = s.name.ToStr()
            num = idx
            if s.num <> invalid and Val(s.num.ToStr()) > 0 then num = Int(Val(s.num.ToStr()))

            fmt = "hls"

            items.Push({
                id: sid
                num: num
                mediaType: "live"
                title: title
                poster: logo
                categoryId: catId
                epgChannelId: epgId
                streamFormat: fmt
                url: Xtream_BuildStreamUrl(conn, "live", sid, preferredExt)
            })
        end if
    end for
    return { ok: true, items: items }
end function

function Xtream_GetVodCategories(conn as Object, userAgent = "" as String) as Object
    url = Xtream_BuildApiUrl(conn, "get_vod_categories")
    res = Network_GetJson(url, 20000, userAgent)
    if not res.ok then return res
    if type(res.json) <> "roArray" then return { ok: true, items: [] }

    cats = []
    for each c in res.json
        if c.category_id <> invalid and c.category_name <> invalid
            cats.Push({
                id: c.category_id.ToStr()
                name: c.category_name.ToStr()
            })
        end if
    end for
    return { ok: true, items: cats }
end function

function Xtream_GetVodStreams(conn as Object, userAgent = "" as String) as Object
    url = Xtream_BuildApiUrl(conn, "get_vod_streams")
    res = Network_GetJson(url, 40000, userAgent)
    if not res.ok then return res
    if type(res.json) <> "roArray" then return { ok: true, items: [] }

    items = []
    for each v in res.json
        if v.stream_id <> invalid
            sid = v.stream_id.ToStr()
            catId = "0"
            if v.category_id <> invalid then catId = v.category_id.ToStr()
            ext = "mp4"
            if v.container_extension <> invalid and v.container_extension.ToStr() <> ""
                ext = LCase(v.container_extension.ToStr())
            end if
            poster = ""
            if v.stream_icon <> invalid then poster = v.stream_icon.ToStr()
            rating = ""
            if v.rating <> invalid then rating = v.rating.ToStr()
            title = "Filme " + sid
            if v.name <> invalid then title = v.name.ToStr()
            vPlot = Xtream_PickPlot(v)

            items.Push({
                id: sid
                mediaType: "movie"
                title: title
                poster: poster
                categoryId: catId
                rating: rating
                plot: vPlot
                containerExt: ext
                streamFormat: Playback_MapExtensionToFormat(ext)
                url: Xtream_BuildStreamUrl(conn, "movie", sid, ext)
            })
        end if
    end for
    return { ok: true, items: items }
end function

function Xtream_GetVodInfo(conn as Object, vodId as String, userAgent = "" as String) as Object
    url = Xtream_BuildApiUrl(conn, "get_vod_info", "vod_id=" + Network_UrlEncode(vodId))
    res = Network_GetJson(url, 15000, userAgent)
    if not res.ok then return res

    info = {}
    if res.json.info <> invalid then info = res.json.info
    movieData = {}
    if res.json.movie_data <> invalid then movieData = res.json.movie_data

    ext = "mp4"
    if movieData.container_extension <> invalid and movieData.container_extension <> ""
        ext = LCase(movieData.container_extension.ToStr())
    end if

    plot = Xtream_PickPlot(info, movieData)

    genre = Config_DecodeBase64IfNeeded(Xtream_SafeStr(info.genre))
    releaseDate = Xtream_SafeStr(info.releasedate)
    if releaseDate = "" then releaseDate = Xtream_SafeStr(info.release_date)
    duration = Xtream_SafeStr(info.duration)
    rating = Xtream_SafeStr(info.rating)
    ageRating = Xtream_SafeStr(info.mpaa_rating)
    if ageRating = "" then ageRating = Xtream_SafeStr(info.age)
    director = Config_DecodeBase64IfNeeded(Xtream_SafeStr(info.director))
    castStr = Config_DecodeBase64IfNeeded(Xtream_SafeStr(info.cast))
    if castStr = "" then castStr = Config_DecodeBase64IfNeeded(Xtream_SafeStr(info.actors))
    poster = ""
    if info.movie_image <> invalid then poster = info.movie_image.ToStr()
    if poster = "" and info.cover_big <> invalid then poster = info.cover_big.ToStr()

    return {
        ok: true
        detail: {
            id: vodId
            plot: plot
            genre: genre
            releaseDate: releaseDate
            duration: duration
            rating: rating
            ageRating: ageRating
            director: director
            cast: castStr
            poster: poster
            containerExt: ext
            streamFormat: Playback_MapExtensionToFormat(ext)
            url: Xtream_BuildStreamUrl(conn, "movie", vodId, ext)
        }
    }
end function

function Xtream_GetSeriesCategories(conn as Object, userAgent = "" as String) as Object
    url = Xtream_BuildApiUrl(conn, "get_series_categories")
    res = Network_GetJson(url, 20000, userAgent)
    if not res.ok then return res
    if type(res.json) <> "roArray" then return { ok: true, items: [] }

    cats = []
    for each c in res.json
        if c.category_id <> invalid and c.category_name <> invalid
            cats.Push({
                id: c.category_id.ToStr()
                name: c.category_name.ToStr()
            })
        end if
    end for
    return { ok: true, items: cats }
end function

function Xtream_GetSeriesList(conn as Object, userAgent = "" as String) as Object
    url = Xtream_BuildApiUrl(conn, "get_series")
    res = Network_GetJson(url, 40000, userAgent)
    if not res.ok then return res
    if type(res.json) <> "roArray" then return { ok: true, items: [] }

    items = []
    for each s in res.json
        if s.series_id <> invalid
            sid = s.series_id.ToStr()
            catId = "0"
            if s.category_id <> invalid then catId = s.category_id.ToStr()
            poster = ""
            if s.cover <> invalid then poster = s.cover.ToStr()
            title = "Serie " + sid
            if s.name <> invalid then title = s.name.ToStr()
            plot = Xtream_PickPlot(s)
            genre = Config_DecodeBase64IfNeeded(Xtream_SafeStr(s.genre))
            rating = Xtream_SafeStr(s.rating)
            releaseDate = Xtream_SafeStr(s.releaseDate)
            castStr = Config_DecodeBase64IfNeeded(Xtream_SafeStr(s.cast))
            director = Config_DecodeBase64IfNeeded(Xtream_SafeStr(s.director))

            items.Push({
                id: sid
                mediaType: "series"
                title: title
                poster: poster
                categoryId: catId
                plot: plot
                genre: genre
                rating: rating
                releaseDate: releaseDate
                cast: castStr
                director: director
            })
        end if
    end for
    return { ok: true, items: items }
end function

function Xtream_GetSeriesInfo(conn as Object, seriesId as String, userAgent = "" as String) as Object
    url = Xtream_BuildApiUrl(conn, "get_series_info", "series_id=" + Network_UrlEncode(seriesId))
    res = Network_GetJson(url, 20000, userAgent)
    if not res.ok then return res

    data = res.json
    info = {}
    if data.info <> invalid then info = data.info

    seasonsOut = []
    episodesBySeason = {}

    if data.episodes <> invalid and type(data.episodes) = "roAssociativeArray"
        seasonKeys = []
        for each k in data.episodes
            seasonKeys.Push(k)
        end for
        ' Ordena temporadas numericamente
        seasonKeys = Xtream_SortNumericStrings(seasonKeys)

        for each sKey in seasonKeys
            epArray = data.episodes[sKey]
            if type(epArray) = "roArray" and epArray.Count() > 0
                seasonsOut.Push({
                    seasonNum: sKey
                    title: "Temporada " + sKey
                    episodeCount: epArray.Count()
                })
                epList = []
                for each ep in epArray
                    epId = ""
                    if ep.id <> invalid then epId = ep.id.ToStr()
                    ext = "mp4"
                    if ep.container_extension <> invalid and ep.container_extension <> ""
                        ext = LCase(ep.container_extension.ToStr())
                    end if
                    epNum = 0
                    if ep.episode_num <> invalid then epNum = Int(Val(ep.episode_num.ToStr()))
                    epTitle = "Episodio " + StrI(epNum).Trim()
                    if ep.title <> invalid and ep.title <> "" then epTitle = ep.title.ToStr()
                    epPlot = Xtream_PickPlot(ep.info, ep)
                    epDur = ""
                    epImg = ""
                    if ep.info <> invalid
                        if ep.info.duration <> invalid then epDur = ep.info.duration.ToStr()
                        if ep.info.movie_image <> invalid then epImg = ep.info.movie_image.ToStr()
                    end if

                    epList.Push({
                        id: epId
                        mediaType: "episode"
                        seriesId: seriesId
                        seasonNum: sKey
                        episodeNum: epNum
                        title: epTitle
                        plot: epPlot
                        description: epPlot
                        duration: epDur
                        poster: epImg
                        containerExt: ext
                        streamFormat: Playback_MapExtensionToFormat(ext)
                        url: Xtream_BuildStreamUrl(conn, "series", epId, ext)
                    })
                end for
                episodesBySeason[sKey] = epList
            end if
        end for
    end if

    return {
        ok: true
        info: {
            id: seriesId
            title: Config_DecodeBase64IfNeeded(Xtream_SafeStr(info.name))
            plot: Xtream_PickPlot(info)
            genre: Config_DecodeBase64IfNeeded(Xtream_SafeStr(info.genre))
            rating: Xtream_SafeStr(info.rating)
            releaseDate: Xtream_SafeStr(info.releaseDate)
            director: Config_DecodeBase64IfNeeded(Xtream_SafeStr(info.director))
            cast: Config_DecodeBase64IfNeeded(Xtream_SafeStr(info.cast))
            poster: Xtream_SafeStr(info.cover)
            backdrop: Xtream_GetFirstBackdrop(info.backdrop_path)
        }
        seasons: seasonsOut
        episodesBySeason: episodesBySeason
    }
end function

function Xtream_GetShortEpg(conn as Object, streamId as String, limit = 4 as Integer, userAgent = "" as String) as Object
    url = Xtream_BuildApiUrl(conn, "get_short_epg", "stream_id=" + Network_UrlEncode(streamId) + "&limit=" + StrI(limit).Trim())
    res = Network_GetJson(url, 10000, userAgent)
    if not res.ok then return res

    listings = []
    if res.json.epg_listings <> invalid and type(res.json.epg_listings) = "roArray"
        for each item in res.json.epg_listings
            title = Xtream_DecodeBase64IfNeeded(Xtream_SafeStr(item.title))
            desc = Xtream_DecodeBase64IfNeeded(Xtream_SafeStr(item.description))
            startTs = 0
            stopTs = 0
            if item.start_timestamp <> invalid then startTs = Int(Val(item.start_timestamp.ToStr()))
            if item.stop_timestamp <> invalid then stopTs = Int(Val(item.stop_timestamp.ToStr()))
            listings.Push({
                title: title
                description: desc
                startTs: startTs
                stopTs: stopTs
                startStr: Xtream_SafeStr(item.start)
                stopStr: Xtream_SafeStr(item.end)
            })
        end for
    end if
    return { ok: true, listings: listings }
end function

function Xtream_DecodeBase64IfNeeded(val as String) as String
    return Config_DecodeBase64IfNeeded(val)
end function

function Xtream_PickPlot(obj1 as Dynamic, obj2 = invalid as Dynamic) as String
    keys = ["plot", "description", "overview", "synopsis"]
    objs = [obj1, obj2]
    for each src in objs
        if src <> invalid and type(src) = "roAssociativeArray"
            for each k in keys
                v = src[k]
                if v <> invalid
                    txt = Config_DecodeBase64IfNeeded(v.ToStr()).Trim()
                    if txt <> "" and LCase(txt) <> "null"
                        return txt
                    end if
                end if
            end for
        end if
    end for
    return ""
end function

function Xtream_SafeStr(v as Dynamic) as String
    if v = invalid then return ""
    return v.ToStr()
end function

function Xtream_GetFirstBackdrop(bp as Dynamic) as String
    if bp = invalid then return ""
    if type(bp) = "roArray" and bp.Count() > 0
        return bp[0].ToStr()
    end if
    if type(bp) = "String" or type(bp) = "roString"
        return bp
    end if
    return ""
end function

function Xtream_SortNumericStrings(arr as Object) as Object
    n = arr.Count()
    if n <= 1 then return arr
    for i = 0 to n - 2
        for j = i + 1 to n - 1
            if Val(arr[j]) < Val(arr[i])
                tmp = arr[i]
                arr[i] = arr[j]
                arr[j] = tmp
            end if
        end for
    end for
    return arr
end function
