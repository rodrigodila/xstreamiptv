' =============================================================================
' NetworkManager.brs - Gerenciamento seguro de requisicoes HTTP/HTTPS no Roku
' =============================================================================

function Network_IsValidUrl(url as Dynamic) as Boolean
    if url = invalid or type(url) <> "String" and type(url) <> "roString" then return false
    trimmed = url.Trim()
    if Len(trimmed) < 10 then return false
    lower = LCase(trimmed)
    if Left(lower, 7) <> "http://" and Left(lower, 8) <> "https://" then return false
    ' Verifica se ha host apos o protocolo
    if Left(lower, 7) = "http://"
        rest = Mid(trimmed, 8)
    else
        rest = Mid(trimmed, 9)
    end if
    if Len(rest) = 0 or Left(rest, 1) = "/" then return false
    return true
end function

function Network_SanitizeUrl(url as String) as String
    if url = "" then return ""
    sanitized = url
    regexPass = CreateObject("roRegex", "(password=)[^&]*", "i")
    sanitized = regexPass.ReplaceAll(sanitized, "\1***")
    regexUser = CreateObject("roRegex", "(username=)[^&]*", "i")
    sanitized = regexUser.ReplaceAll(sanitized, "\1***")
    regexTypePath = CreateObject("roRegex", "(/(?:live|movie|series)/)[^/]+/[^/]+(/)", "i")
    sanitized = regexTypePath.ReplaceAll(sanitized, "\1***/***\2")
    regexM3uPath = CreateObject("roRegex", "(https?://[^/]+/)[^/]+/[^/]+(/[0-9]+(?:\.[a-z0-9]+)?(?:\?.*)?$)", "i")
    sanitized = regexM3uPath.ReplaceAll(sanitized, "\1***/***\2")
    return sanitized
end function

function Network_CreateTransfer(url as String, userAgent = "" as String) as Object
    xfer = CreateObject("roUrlTransfer")
    xfer.SetUrl(url)
    xfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    xfer.InitClientCertificates()
    xfer.EnableEncodings(true)
    xfer.RetainBodyOnError(true)
    resolvedUa = Config_ResolveUserAgent(userAgent)
    xfer.AddHeader("User-Agent", resolvedUa)
    xfer.AddHeader("Accept", "*/*")
    return xfer
end function

function Network_GetString(url as String, timeoutMs = 20000 as Integer, userAgent = "" as String) as Object
    if not Network_IsValidUrl(url)
        return {
            ok: false
            code: 0
            data: ""
            error: "URL invalida. Utilize http:// ou https:// com endereco valido."
        }
    end if

    xfer = Network_CreateTransfer(url.Trim(), userAgent)
    port = CreateObject("roMessagePort")
    xfer.SetMessagePort(port)

    if not xfer.AsyncGetToString()
        return {
            ok: false
            code: 0
            data: ""
            error: "Falha ao iniciar requisicao de rede."
        }
    end if

    msg = wait(timeoutMs, port)
    if msg = invalid
        xfer.AsyncCancel()
        return {
            ok: false
            code: 408
            data: ""
            error: "Tempo limite de conexao esgotado (" + StrI(Int(timeoutMs / 1000)).Trim() + "s)."
        }
    end if

    if type(msg) = "roUrlEvent"
        code = msg.GetResponseCode()
        body = msg.GetString()
        if code >= 200 and code < 300
            return {
                ok: true
                code: code
                data: body
                error: ""
            }
        else if code < 0
            return {
                ok: false
                code: code
                data: ""
                error: "Servidor indisponivel ou erro SSL/rede (" + msg.GetFailureReason() + ")."
            }
        else
            return {
                ok: false
                code: code
                data: body
                error: "Erro HTTP " + StrI(code).Trim() + " ao acessar o servidor."
            }
        end if
    end if

    return {
        ok: false
        code: 0
        data: ""
        error: "Resposta inesperada da camada de rede."
    }
end function

function Network_GetJson(url as String, timeoutMs = 20000 as Integer, userAgent = "" as String) as Object
    res = Network_GetString(url, timeoutMs, userAgent)
    if not res.ok then return res

    if res.data = invalid or res.data.Trim() = ""
        return {
            ok: false
            code: res.code
            json: invalid
            error: "Servidor retornou resposta vazia."
        }
    end if

    parsed = ParseJson(res.data)
    if parsed = invalid
        return {
            ok: false
            code: res.code
            json: invalid
            error: "Resposta do servidor nao e um JSON valido."
        }
    end if

    return {
        ok: true
        code: res.code
        json: parsed
        error: ""
    }
end function

function Network_DownloadToFile(url as String, destPath as String, timeoutMs = 45000 as Integer, userAgent = "" as String) as Object
    if not Network_IsValidUrl(url)
        return {
            ok: false
            code: 0
            path: ""
            error: "URL invalida."
        }
    end if

    xfer = Network_CreateTransfer(url.Trim(), userAgent)
    port = CreateObject("roMessagePort")
    xfer.SetMessagePort(port)

    if not xfer.AsyncGetToFile(destPath)
        return {
            ok: false
            code: 0
            path: ""
            error: "Nao foi possivel iniciar o download."
        }
    end if

    msg = wait(timeoutMs, port)
    if msg = invalid
        xfer.AsyncCancel()
        DeleteFile(destPath)
        return {
            ok: false
            code: 408
            path: ""
            error: "Tempo limite excedido ao baixar arquivo."
        }
    end if

    if type(msg) = "roUrlEvent"
        code = msg.GetResponseCode()
        if code >= 200 and code < 300
            return {
                ok: true
                code: code
                path: destPath
                error: ""
            }
        else
            DeleteFile(destPath)
            reason = msg.GetFailureReason()
            if reason = "" then reason = "HTTP " + StrI(code).Trim()
            return {
                ok: false
                code: code
                path: ""
                error: "Falha no download: " + reason
            }
        end if
    end if

    return {
        ok: false
        code: 0
        path: ""
        error: "Erro desconhecido no download."
    }
end function

function Network_UrlEncode(value as String) as String
    xfer = CreateObject("roUrlTransfer")
    return xfer.Escape(value)
end function

function Network_ExtractOrigin(url as String) as String
    schemeEnd = Instr(1, url, "://")
    if schemeEnd = 0 then return ""
    slashIdx = Instr(schemeEnd + 3, url, "/")
    if slashIdx = 0 then return url
    return Left(url, slashIdx - 1)
end function

function Network_ResolveRelativeUrl(baseUrl as String, loc as String) as String
    trimmed = loc.Trim()
    if trimmed = "" then return ""
    lower = LCase(trimmed)
    if Left(lower, 7) = "http://" or Left(lower, 8) = "https://"
        return trimmed
    end if
    origin = Network_ExtractOrigin(baseUrl)
    if origin = "" then return trimmed
    if Left(trimmed, 2) = "//"
        schemeEnd = Instr(1, baseUrl, "://")
        if schemeEnd > 0 then return Left(baseUrl, schemeEnd) + trimmed
    end if
    if Left(trimmed, 1) = "/"
        return origin + trimmed
    end if
    qIdx = Instr(1, baseUrl, "?")
    noQuery = baseUrl
    if qIdx > 0 then noQuery = Left(baseUrl, qIdx - 1)
    lastSlash = 0
    for idx = Len(noQuery) to 1 step -1
        if Mid(noQuery, idx, 1) = "/"
            lastSlash = idx
            exit for
        end if
    end for
    if lastSlash > 8
        return Left(noQuery, lastSlash) + trimmed
    end if
    return origin + "/" + trimmed
end function

sub Network_AddUniqueStr(arr as Object, val as String)
    if val = "" or not Network_IsValidUrl(val) then return
    for each existing in arr
        if existing = val then return
    end for
    arr.Push(val)
end sub

function Network_DetectPlaybackFormat(url as String, mediaType as String, itemFmt = "" as String) as String
    clean = url
    qIdx = Instr(1, clean, "?")
    if qIdx > 0 then clean = Left(clean, qIdx - 1)
    lower = LCase(clean)
    if Right(lower, 5) = ".m3u8" then return "hls"
    if Right(lower, 4) = ".mp4" or Right(lower, 4) = ".m4v" or Right(lower, 4) = ".mov" then return "mp4"
    if Right(lower, 4) = ".mkv" then return "mkv"
    if Right(lower, 4) = ".mpd" then return "dash"
    if Right(lower, 4) = ".ism" then return "ism"

    f = LCase(itemFmt.Trim())
    if f = "mp4" or f = "mkv" or f = "dash" or f = "ism" or f = "hls" then return f
    if mediaType = "live" then return "hls"
    return "mp4"
end function

function Network_BuildStreamSeeds(url as String, mediaType as String) as Object
    seeds = []
    trimmed = url.Trim()
    if trimmed = "" then return seeds

    if mediaType <> "live"
        Network_AddUniqueStr(seeds, trimmed)
        return seeds
    end if

    qIdx = Instr(1, trimmed, "?")
    cleanUrl = trimmed
    queryPart = ""
    if qIdx > 0
        cleanUrl = Left(trimmed, qIdx - 1)
        queryPart = Mid(trimmed, qIdx)
    end if
    cleanLower = LCase(cleanUrl)
    queryLower = LCase(queryPart)

    ' Converte query ?output=ts / mpegts para output=m3u8 primeiro
    if Instr(1, queryLower, "output=ts") > 0 or Instr(1, queryLower, "output=mpegts") > 0
        regexOutTs = CreateObject("roRegex", "(output=)(?:ts|mpegts)", "i")
        hlsQueryUrl = regexOutTs.ReplaceAll(trimmed, "\1m3u8")
        Network_AddUniqueStr(seeds, hlsQueryUrl)
    end if

    origin = Network_ExtractOrigin(cleanUrl)
    relPath = ""
    if origin <> "" and Len(cleanUrl) > Len(origin)
        relPath = Mid(cleanUrl, Len(origin) + 1)
    end if

    if Right(cleanLower, 3) = ".ts"
        noTs = Left(cleanUrl, Len(cleanUrl) - 3)
        if Left(LCase(relPath), 6) = "/live/"
            Network_AddUniqueStr(seeds, noTs + ".m3u8" + queryPart)
        else if relPath <> ""
            parts = Mid(relPath, 2).Split("/")
            if parts.Count() = 3
                Network_AddUniqueStr(seeds, origin + "/live/" + Left(Mid(relPath, 2), Len(relPath) - 4) + ".m3u8" + queryPart)
            end if
            Network_AddUniqueStr(seeds, noTs + ".m3u8" + queryPart)
        else
            Network_AddUniqueStr(seeds, noTs + ".m3u8" + queryPart)
        end if
        return seeds
    end if

    if Right(cleanLower, 5) = ".m3u8"
        Network_AddUniqueStr(seeds, trimmed)
        return seeds
    end if

    hasKnownExt = (Right(cleanLower, 4) = ".mp4" or Right(cleanLower, 4) = ".mkv" or Right(cleanLower, 4) = ".mpd" or Right(cleanLower, 4) = ".ism")
    if not hasKnownExt
        noSlash = cleanUrl
        if Right(noSlash, 1) = "/" and Len(noSlash) > 10 then noSlash = Left(noSlash, Len(noSlash) - 1)
        relNoSlash = ""
        if origin <> "" and Len(noSlash) > Len(origin) then relNoSlash = Mid(noSlash, Len(origin) + 1)
        if Left(relNoSlash, 1) = "/"
            segs = Mid(relNoSlash, 2).Split("/")
            if segs.Count() = 3 and LCase(segs[0]) <> "live"
                Network_AddUniqueStr(seeds, origin + "/live/" + segs[0] + "/" + segs[1] + "/" + segs[2] + ".m3u8" + queryPart)
            else if segs.Count() = 4 and LCase(segs[0]) = "live"
                Network_AddUniqueStr(seeds, noSlash + ".m3u8" + queryPart)
            end if
        end if
        Network_AddUniqueStr(seeds, trimmed)
        return seeds
    end if

    Network_AddUniqueStr(seeds, trimmed)
    return seeds
end function

function Network_ExtractHostOnly(url as String) as String
    schemeEnd = Instr(1, url, "://")
    if schemeEnd = 0 then return ""
    afterScheme = Mid(url, schemeEnd + 3)
    slashIdx = Instr(1, afterScheme, "/")
    hostPort = afterScheme
    if slashIdx > 0 then hostPort = Left(afterScheme, slashIdx - 1)
    qIdx = Instr(1, hostPort, "?")
    if qIdx > 0 then hostPort = Left(hostPort, qIdx - 1)
    if Left(hostPort, 1) = "[" then return ""
    colonIdx = Instr(1, hostPort, ":")
    if colonIdx > 0 then return Left(hostPort, colonIdx - 1).Trim()
    return hostPort.Trim()
end function

function Network_IsIpv4Literal(host as String) as Boolean
    if host = "" then return false
    parts = host.Split(".")
    if parts.Count() <> 4 then return false
    for each part in parts
        if part = "" or Len(part) > 3 then return false
        for idx = 1 to Len(part)
            c = Asc(Mid(part, idx, 1))
            if c < 48 or c > 57 then return false
        end for
        n = Val(part)
        if n < 0 or n > 255 then return false
    end for
    return true
end function

function Network_SwapUrlHostToIp(url as String, ipAddr as String) as String
    if not Network_IsIpv4Literal(ipAddr) then return ""
    schemeEnd = Instr(1, url, "://")
    if schemeEnd = 0 then return ""
    schemePrefix = Left(url, schemeEnd + 2)
    afterScheme = Mid(url, schemeEnd + 3)
    slashIdx = Instr(1, afterScheme, "/")
    hostPort = afterScheme
    rest = ""
    if slashIdx > 0
        hostPort = Left(afterScheme, slashIdx - 1)
        rest = Mid(afterScheme, slashIdx)
    end if
    portSuffix = ""
    colonIdx = Instr(1, hostPort, ":")
    if colonIdx > 0 then portSuffix = Mid(hostPort, colonIdx)
    return schemePrefix + ipAddr + portSuffix + rest
end function

function Network_HeadProbe(url as String, userAgent as String, sendUa as Boolean, timeoutMs = 2500 as Integer, customHost = "" as String) as Object
    curUrl = url
    for hop = 1 to 4
        xfer = CreateObject("roUrlTransfer")
        xfer.SetUrl(curUrl)
        xfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
        xfer.InitClientCertificates()
        xfer.EnableEncodings(true)
        xfer.RetainBodyOnError(true)
        if customHost <> ""
            xfer.AddHeader("Host", customHost)
        end if
        if sendUa
            xfer.AddHeader("User-Agent", Config_ResolveUserAgent(userAgent))
            xfer.AddHeader("Accept", "*/*")
        end if

        port = CreateObject("roMessagePort")
        xfer.SetMessagePort(port)
        if not xfer.AsyncHead()
            return { ok: false, code: 0, finalUrl: curUrl, targetIp: "", contentType: "", isRawTs: false, isHls: false }
        end if

        msg = wait(timeoutMs, port)
        if msg = invalid
            xfer.AsyncCancel()
            return { ok: false, code: 408, finalUrl: curUrl, targetIp: "", contentType: "", isRawTs: false, isHls: false }
        end if

        if type(msg) = "roUrlEvent"
            code = msg.GetResponseCode()
            effUrl = xfer.GetUrl()
            if effUrl <> invalid and Network_IsValidUrl(effUrl)
                finalUrl = effUrl.Trim()
            else
                finalUrl = curUrl
            end if

            targetIp = ""
            if code > 0
                rawIp = msg.GetTargetIpAddress()
                if rawIp <> invalid then targetIp = rawIp.ToStr().Trim()
            end if

            contentType = ""
            locationHdr = ""
            hdrs = msg.GetResponseHeaders()
            if hdrs <> invalid
                for each hk in hdrs
                    lhk = LCase(hk.ToStr())
                    if lhk = "content-type" and hdrs[hk] <> invalid
                        contentType = hdrs[hk].ToStr().Trim()
                    else if lhk = "location" and hdrs[hk] <> invalid
                        locationHdr = hdrs[hk].ToStr().Trim()
                    end if
                end for
            end if

            if (code = 301 or code = 302 or code = 303 or code = 307 or code = 308) and locationHdr <> ""
                nextUrl = Network_ResolveRelativeUrl(curUrl, locationHdr)
                if nextUrl <> "" and Network_IsValidUrl(nextUrl) and nextUrl <> curUrl
                    curUrl = nextUrl
                else
                    return { ok: false, code: code, finalUrl: finalUrl, targetIp: targetIp, contentType: contentType, isRawTs: false, isHls: false }
                end if
            else
                ct = LCase(contentType)
                isRawTs = (Instr(1, ct, "mp2t") > 0 or Instr(1, ct, "video/mpeg") > 0)
                isHls = (Instr(1, ct, "mpegurl") > 0 or Instr(1, ct, "m3u8") > 0)
                return {
                    ok: (code >= 200 and code < 300)
                    code: code
                    finalUrl: finalUrl
                    targetIp: targetIp
                    contentType: contentType
                    isRawTs: isRawTs
                    isHls: isHls
                }
            end if
        else
            return { ok: false, code: 0, finalUrl: curUrl, targetIp: "", contentType: "", isRawTs: false, isHls: false }
        end if
    end for

    return { ok: false, code: 310, finalUrl: curUrl, targetIp: "", contentType: "", isRawTs: false, isHls: false }
end function

sub Network_AddCandidate(candidates as Object, seen as Object, url as String, fmt as String, useHeaders as Boolean, ua as String)
    if candidates.Count() >= 6 then return
    if not Network_IsValidUrl(url) then return
    hdrFlag = "0"
    if useHeaders then hdrFlag = "1"
    key = url + "|" + fmt + "|" + hdrFlag
    if seen[key] = true then return
    seen[key] = true
    candidates.Push({
        url: url
        streamFormat: fmt
        useHeaders: useHeaders
        userAgent: ua
    })
end sub

function Network_ResolveStreamCandidates(url as String, mediaType as String, itemFmt = "" as String, userAgent = "" as String) as Object
    ua = Config_ResolveUserAgent(userAgent)
    seeds = Network_BuildStreamSeeds(url, mediaType)
    candidates = []
    seen = {}

    if seeds.Count() = 0
        return { ok: false, candidates: [], sawRawTs: false, error: "URL do stream invalida." }
    end if

    ' Monta candidatos diretamente sem HEAD previo para evitar bloqueio de max_connections=1
    for each seed in seeds
        if candidates.Count() >= 4 then exit for
        fmt = Network_DetectPlaybackFormat(seed, mediaType, itemFmt)
        Network_AddCandidate(candidates, seen, seed, fmt, true, ua)
        Network_AddCandidate(candidates, seen, seed, fmt, false, "")
    end for

    if candidates.Count() = 0
        fmtFallback = Network_DetectPlaybackFormat(url, mediaType, itemFmt)
        Network_AddCandidate(candidates, seen, url.Trim(), fmtFallback, true, ua)
        Network_AddCandidate(candidates, seen, url.Trim(), fmtFallback, false, "")
    end if

    return {
        ok: true
        candidates: candidates
        sawRawTs: false
        error: ""
    }
end function

function Network_FetchTextSnippet(url as String, userAgent as String, sendUa as Boolean, timeoutMs = 2500 as Integer) as Object
    if not Network_IsValidUrl(url) then return { ok: false, code: 0, snippet: "" }
    xfer = CreateObject("roUrlTransfer")
    xfer.SetUrl(url)
    xfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    xfer.InitClientCertificates()
    xfer.EnableEncodings(true)
    xfer.RetainBodyOnError(true)
    if sendUa
        xfer.AddHeader("User-Agent", Config_ResolveUserAgent(userAgent))
        xfer.AddHeader("Accept", "*/*")
    end if
    xfer.AddHeader("Range", "bytes=0-2047")

    port = CreateObject("roMessagePort")
    xfer.SetMessagePort(port)
    if not xfer.AsyncGetToString()
        return { ok: false, code: 0, snippet: "" }
    end if

    msg = wait(timeoutMs, port)
    if msg = invalid
        xfer.AsyncCancel()
        return { ok: false, code: 408, snippet: "", firstSegment: "", targetIp: "" }
    end if

    if type(msg) = "roUrlEvent"
        code = msg.GetResponseCode()
        body = msg.GetString()
        targetIp = ""
        if code > 0
            rawIp = msg.GetTargetIpAddress()
            if rawIp <> invalid then targetIp = rawIp.ToStr().Trim()
        end if
        snip = ""
        firstSeg = ""
        if body <> invalid and body <> ""
            firstByte = Asc(Left(body, 1))
            if firstByte = 71 ' 0x47 MPEG-TS sync byte
                snip = "[BINARIO MPEG-TS]"
            else
                lines = body.Replace(Chr(13), "").Split(Chr(10))
                for each ln in lines
                    tln = ln.Trim()
                    if tln <> "" and Left(tln, 1) <> "#"
                        firstSeg = tln
                        exit for
                    end if
                end for
                cleanBody = body.Replace(Chr(13), " ").Replace(Chr(10), " | ").Trim()
                if Len(cleanBody) > 160 then cleanBody = Left(cleanBody, 160)
                snip = Network_SanitizeUrl(cleanBody)
            end if
        end if
        return { ok: (code >= 200 and code < 300), code: code, snippet: snip, firstSegment: firstSeg, targetIp: targetIp }
    end if
    return { ok: false, code: 0, snippet: "", firstSegment: "", targetIp: "" }
end function

function Network_DiagnoseStream(url as String, mediaType as String, itemFmt = "" as String, userAgent = "" as String) as Object
    ua = Config_ResolveUserAgent(userAgent)
    seeds = Network_BuildStreamSeeds(url, mediaType)
    primary = url.Trim()
    if seeds.Count() > 0 then primary = seeds[0]

    probe = Network_HeadProbe(primary, ua, true, 3000)
    if probe.code = 403
        probeNoUa = Network_HeadProbe(primary, "", false, 2500)
        if probeNoUa.ok then probe = probeNoUa
    end if

    diagParts = []
    diagParts.Push("URL=" + Network_SanitizeUrl(primary))
    ctTxt = probe.contentType
    if ctTxt = "" then ctTxt = "-"
    diagParts.Push("HEAD=" + StrI(probe.code).Trim() + " (" + ctTxt + ")")

    bestIp = probe.targetIp
    if bestIp <> "" then diagParts.Push("IP=" + bestIp)

    altUrl = ""
    altHost = ""
    isRawTsOnly = false

    if probe.finalUrl <> "" and probe.finalUrl <> primary and probe.ok and not probe.isRawTs
        altUrl = probe.finalUrl
        diagParts.Push("REDIR=" + Network_SanitizeUrl(altUrl))
    end if

    segUrlFound = ""
    if probe.isRawTs
        isRawTsOnly = true
        diagParts.Push("MPEG-TS bruto detectado")
    else if probe.ok or probe.code = 405 or probe.code = 501
        if Right(LCase(primary), 5) = ".m3u8" or probe.isHls
            targetGet = primary
            if altUrl <> "" then targetGet = altUrl
            snipRes = Network_FetchTextSnippet(targetGet, ua, true, 2500)
            if snipRes.targetIp <> "" and bestIp = ""
                bestIp = snipRes.targetIp
                diagParts.Push("IP=" + bestIp)
            end if
            if snipRes.code > 0
                diagParts.Push("GET=" + StrI(snipRes.code).Trim())
            end if
            if snipRes.snippet <> ""
                diagParts.Push("BODY=" + snipRes.snippet)
                if snipRes.snippet = "[BINARIO MPEG-TS]"
                    isRawTsOnly = true
                end if
            end if
            if snipRes.firstSegment <> ""
                segUrlFound = Network_ResolveRelativeUrl(targetGet, snipRes.firstSegment)
                if Network_IsValidUrl(segUrlFound)
                    segProbe = Network_HeadProbe(segUrlFound, ua, true, 2000)
                    segInfo = "SEG=" + StrI(segProbe.code).Trim()
                    if segProbe.targetIp <> "" then segInfo = segInfo + " IP=" + segProbe.targetIp
                    if segProbe.finalUrl <> "" and segProbe.finalUrl <> segUrlFound
                        segInfo = segInfo + " -> " + Network_SanitizeUrl(segProbe.finalUrl)
                    end if
                    diagParts.Push(segInfo)
                end if
            end if
        end if
    else if probe.code = 404 and mediaType = "live" and Right(LCase(primary), 5) = ".m3u8"
        origin = Network_ExtractOrigin(primary)
        if origin <> "" and Len(primary) > Len(origin) + 6
            relPath = Mid(primary, Len(origin) + 1)
            if Left(LCase(relPath), 6) = "/live/"
                noLiveUrl = origin + Mid(relPath, 6)
                pAlt = Network_HeadProbe(noLiveUrl, ua, true, 2000)
                if pAlt.ok and not pAlt.isRawTs
                    altUrl = pAlt.finalUrl
                    if pAlt.targetIp <> "" then bestIp = pAlt.targetIp
                    diagParts.Push("ALT_HLS=" + StrI(pAlt.code).Trim())
                end if
            end if
        end if
        tsCheck = Left(primary, Len(primary) - 5) + ".ts"
        pTs = Network_HeadProbe(tsCheck, ua, true, 2000)
        if pTs.ok
            isRawTsOnly = pTs.isRawTs
            diagParts.Push("TS_CHECK=" + StrI(pTs.code).Trim() + " (" + pTs.contentType + ")")
        end if
    end if

    ' Se obteve IPv4 real ou manifesto HLS valido apesar do Video falhar (ex: Cloudflare AAAA Bad IPv6)
    checkTarget = primary
    if altUrl <> "" then checkTarget = altUrl
    origHost = Network_ExtractHostOnly(checkTarget)
    needsProxy = false
    if not isRawTsOnly and (probe.ok or probe.isHls) and mediaType = "live"
        needsProxy = true
    end if

    if not isRawTsOnly and Network_IsIpv4Literal(bestIp) and Left(LCase(checkTarget), 7) = "http://" and origHost <> "" and not Network_IsIpv4Literal(origHost)
        ipUrl = Network_SwapUrlHostToIp(checkTarget, bestIp)
        if ipUrl <> ""
            pIpNoHost = Network_HeadProbe(ipUrl, ua, true, 2000, "")
            diagParts.Push("IPV4_RAW=" + StrI(pIpNoHost.code).Trim())
            if pIpNoHost.ok and not pIpNoHost.isRawTs
                altUrl = ipUrl
                altHost = ""
                needsProxy = false
            else
                pIpHost = Network_HeadProbe(ipUrl, ua, true, 2200, origHost)
                diagParts.Push("IPV4_HOST=" + StrI(pIpHost.code).Trim())
                if pIpHost.ok and not pIpHost.isRawTs
                    needsProxy = true
                end if
            end if
        end if
    end if

    return {
        ok: true
        summary: Config_Join(diagParts, " | ")
        altUrl: altUrl
        altHost: altHost
        needsProxy: needsProxy
        proxySourceUrl: checkTarget
        targetIp: bestIp
        origHost: origHost
        isRawTsOnly: isRawTsOnly
        httpCode: probe.code
    }
end function
