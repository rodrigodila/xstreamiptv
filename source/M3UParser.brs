' =============================================================================
' M3UParser.brs - Interpretador otimizado de listas M3U / M3U8
' =============================================================================

function M3U_ParseFromFile(filePath as String) as Object
    if not CreateObject("roFileSystem").Exists(filePath)
        return { ok: false, error: "Arquivo M3U nao encontrado para leitura." }
    end if

    content = ReadAsciiFile(filePath)
    if content = invalid or content.Trim() = ""
        return { ok: false, error: "A lista M3U esta vazia ou ilegivel." }
    end if

    return M3U_ParseText(content)
end function

function M3U_ParseText(rawText as String) as Object
    if rawText = invalid or rawText.Trim() = ""
        return { ok: false, error: "Conteudo M3U vazio." }
    end if

    ' Normaliza quebras de linha
    normalized = rawText.Replace(Chr(13) + Chr(10), Chr(10)).Replace(Chr(13), Chr(10))
    lines = normalized.Split(Chr(10))
    if lines.Count() = 0
        return { ok: false, error: "Nenhuma linha encontrada na lista M3U." }
    end if

    hasHeader = false
    tvgUrl = ""

    liveStreams = []
    vodStreams = []
    seriesList = []
    liveCatMap = {}
    vodCatMap = {}
    liveCats = []
    vodCats = []

    regexAttr = CreateObject("roRegex", "([a-zA-Z0-9\-_]+)\s*=\s*" + Chr(34) + "([^" + Chr(34) + "]*)" + Chr(34), "")
    regexSingle = CreateObject("roRegex", "([a-zA-Z0-9\-_]+)\s*=\s*'([^']*)'", "")

    pendingMeta = invalid
    liveCounter = 0
    vodCounter = 0

    for i = 0 to lines.Count() - 1
        line = lines[i].Trim()
        if line <> ""
            upperLine = UCase(line)
            if Left(upperLine, 7) = "#EXTM3U"
                hasHeader = true
                tvgUrl = M3U_ExtractAttr(line, "url-tvg")
                if tvgUrl = "" then tvgUrl = M3U_ExtractAttr(line, "x-tvg-url")
            else if Left(upperLine, 8) = "#EXTINF:"
                pendingMeta = M3U_ParseExtInf(line, regexAttr, regexSingle)
            else if Left(upperLine, 10) = "#EXTGRP:"
                if pendingMeta <> invalid and pendingMeta.groupTitle = "Geral"
                    grpVal = Mid(line, 9).Trim()
                    if grpVal <> "" then pendingMeta.groupTitle = grpVal
                end if
            else if Left(line, 1) <> "#"
                ' Linha de URL do stream
                if Network_IsValidUrl(line)
                    meta = pendingMeta
                    if meta = invalid
                        meta = {
                            title: "Stream " + StrI(liveCounter + 1).Trim()
                            tvgId: ""
                            tvgName: ""
                            tvgLogo: ""
                            groupTitle: "Geral"
                        }
                    end if

                    catName = meta.groupTitle
                    if catName = "" then catName = "Geral"
                    catId = M3U_MakeCategoryId(catName)

                    mediaKind = M3U_DetectMediaKind(line, catName)
                    if mediaKind = "movie"
                        vodCounter = vodCounter + 1
                        if vodCatMap[catId] = invalid
                            vodCatMap[catId] = true
                            vodCats.Push({ id: catId, name: catName })
                        end if
                        ext = M3U_DetectExtension(line)
                        vodStreams.Push({
                            id: "m3u_vod_" + StrI(vodCounter).Trim()
                            mediaType: "movie"
                            title: meta.title
                            poster: meta.tvgLogo
                            categoryId: catId
                            categoryName: catName
                            containerExt: ext
                            streamFormat: Playback_MapExtensionToFormat(ext)
                            url: line
                        })
                    else
                        liveCounter = liveCounter + 1
                        if liveCatMap[catId] = invalid
                            liveCatMap[catId] = true
                            liveCats.Push({ id: catId, name: catName })
                        end if
                        ext = M3U_DetectExtension(line)
                        fmt = "hls"
                        if ext <> "" then fmt = Playback_MapExtensionToFormat(ext)
                        liveStreams.Push({
                            id: "m3u_live_" + StrI(liveCounter).Trim()
                            num: liveCounter
                            mediaType: "live"
                            title: meta.title
                            poster: meta.tvgLogo
                            categoryId: catId
                            categoryName: catName
                            epgChannelId: meta.tvgId
                            tvgName: meta.tvgName
                            streamFormat: fmt
                            url: line
                        })
                    end if
                end if
                pendingMeta = invalid
            end if
        end if
    end for

    if liveStreams.Count() = 0 and vodStreams.Count() = 0
        return {
            ok: false
            error: "Nenhum stream valido encontrado. Verifique se o arquivo e uma lista M3U/M3U8 valida."
        }
    end if

    return {
        ok: true
        hasHeader: hasHeader
        tvgUrl: tvgUrl
        liveCategories: liveCats
        liveStreams: liveStreams
        vodCategories: vodCats
        vodStreams: vodStreams
        seriesCategories: []
        seriesList: seriesList
    }
end function

function M3U_ParseExtInf(line as String, regexAttr as Object, regexSingle as Object) as Object
    tvgId = ""
    tvgName = ""
    tvgLogo = ""
    groupTitle = "Geral"
    title = ""

    ' Separa cabecalho e titulo apos a ultima virgula fora de aspas
    commaPos = M3U_FindTitleComma(line)
    headerPart = line
    if commaPos > 0
        headerPart = Left(line, commaPos - 1)
        title = Mid(line, commaPos + 1).Trim()
    end if

    matches = regexAttr.MatchAll(headerPart)
    for each matchItem in matches
        if matchItem.Count() >= 3
            key = LCase(matchItem[1])
            val = matchItem[2].Trim()
            if key = "tvg-id"
                tvgId = val
            else if key = "tvg-name"
                tvgName = val
            else if key = "tvg-logo"
                tvgLogo = val
            else if key = "group-title"
                if val <> "" then groupTitle = val
            end if
        end if
    end for

    ' Fallback para aspas simples
    if tvgLogo = "" or groupTitle = "Geral"
        sMatches = regexSingle.MatchAll(headerPart)
        for each matchItem in sMatches
            if matchItem.Count() >= 3
                key = LCase(matchItem[1])
                val = matchItem[2].Trim()
                if key = "tvg-id" and tvgId = "" then tvgId = val
                if key = "tvg-name" and tvgName = "" then tvgName = val
                if key = "tvg-logo" and tvgLogo = "" then tvgLogo = val
                if key = "group-title" and groupTitle = "Geral" and val <> "" then groupTitle = val
            end if
        end for
    end if

    if title = "" then title = tvgName
    if title = "" then title = "Canal Sem Nome"

    return {
        title: title
        tvgId: tvgId
        tvgName: tvgName
        tvgLogo: tvgLogo
        groupTitle: groupTitle
    }
end function

function M3U_FindTitleComma(line as String) as Integer
    inDouble = false
    inSingle = false
    lastComma = 0
    for i = 1 to Len(line)
        ch = Mid(line, i, 1)
        if ch = Chr(34) and not inSingle
            inDouble = not inDouble
        else if ch = "'" and not inDouble
            inSingle = not inSingle
        else if ch = "," and not inDouble and not inSingle
            lastComma = i
        end if
    end for
    return lastComma
end function

function M3U_ExtractAttr(line as String, attrName as String) as String
    regex = CreateObject("roRegex", attrName + "\s*=\s*" + Chr(34) + "([^" + Chr(34) + "]*)" + Chr(34), "i")
    matchItem = regex.Match(line)
    if matchItem.Count() >= 2 then return matchItem[1].Trim()
    return ""
end function

function M3U_MakeCategoryId(name as String) as String
    regex = CreateObject("roRegex", "[^a-zA-Z0-9]", "")
    cleaned = regex.ReplaceAll(LCase(name), "_")
    if cleaned = "" then cleaned = "geral"
    return "cat_" + cleaned
end function

function M3U_DetectExtension(url as String) as String
    cleanUrl = url
    qPos = Instr(1, cleanUrl, "?")
    if qPos > 0 then cleanUrl = Left(cleanUrl, qPos - 1)
    lower = LCase(cleanUrl)
    if Right(lower, 5) = ".m3u8" then return "m3u8"
    if Right(lower, 4) = ".mp4" then return "mp4"
    if Right(lower, 4) = ".mkv" then return "mkv"
    if Right(lower, 3) = ".ts" then return "ts"
    if Right(lower, 4) = ".mpd" then return "mpd"
    return "m3u8"
end function

function M3U_DetectMediaKind(url as String, groupName as String) as String
    lowerUrl = LCase(url)
    lowerGrp = LCase(groupName)
    if Right(lowerUrl, 4) = ".mp4" or Right(lowerUrl, 4) = ".mkv" or Instr(1, lowerUrl, "/movie/") > 0
        return "movie"
    end if
    if Instr(1, lowerGrp, "filme") > 0 or Instr(1, lowerGrp, "vod") > 0 or Instr(1, lowerGrp, "cinema") > 0
        if Right(lowerUrl, 5) <> ".m3u8" and Right(lowerUrl, 3) <> ".ts"
            return "movie"
        end if
    end if
    return "live"
end function
