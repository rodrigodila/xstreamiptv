' =============================================================================
' HlsProxyTask.brs - Proxy HTTP local (127.0.0.1) via roUrlTransfer para HLS
' Contorna erro "Curl error: Bad IPv6 address" e redirecionamentos no Video node
' =============================================================================

sub init()
    m.top.functionName = "execute"
end sub

sub execute()
    upstreamUrl = ""
    if m.top.upstreamUrl <> invalid then upstreamUrl = m.top.upstreamUrl.ToStr().Trim()
    if not Network_IsValidUrl(upstreamUrl)
        m.top.proxyStatus = { ok: false, proxyUrl: "", error: "URL invalida para proxy." }
        return
    end if

    ua = Config_ResolveUserAgent(m.top.userAgent)

    port = CreateObject("roMessagePort")
    m.top.observeField("stopRequested", port)

    listenSock = invalid
    boundPort = 0
    addr = CreateObject("roSocketAddress")
    addr.SetAddress("127.0.0.1")

    for tryPort = 48920 to 48945
        sock = CreateObject("roStreamSocket")
        sock.SetMessagePort(port)
        addr.SetPort(tryPort)
        sock.SetAddress(addr)
        sock.NotifyReadable(true)
        if sock.Listen(8) and sock.eOK()
            listenSock = sock
            boundPort = tryPort
            exit for
        end if
        sock.Close()
    end for

    if listenSock = invalid or boundPort = 0
        m.top.proxyStatus = { ok: false, proxyUrl: "", error: "Falha ao abrir porta local do proxy." }
        return
    end if

    baseProxyUrl = "http://127.0.0.1:" + StrI(boundPort).Trim()
    idToUrl = {}
    idToUrl.SetModeCaseSensitive()
    urlToId = {}
    urlToId.SetModeCaseSensitive()
    state = {
        upstreamUrl: upstreamUrl
        ua: ua
        sendUa: true
        baseProxyUrl: baseProxyUrl
        idToUrl: idToUrl
        urlToId: urlToId
        idOrder: []
        nextId: 0
        cookies: []
        useReferer: false
        checkedRedirect: false
        ipCache: {}
        loggedFirstM3u8: false
        loggedFirstSeg: false
        tmpSegPath: "tmp:/hls_proxy_" + StrI(boundPort).Trim() + ".bin"
    }

    Config_Log("HlsProxyTask", "listening on " + baseProxyUrl + "/live.m3u8")
    m.top.proxyStatus = { ok: true, proxyUrl: baseProxyUrl + "/live.m3u8", error: "" }

    while m.top.stopRequested <> true
        ev = wait(100, port)
        if m.top.stopRequested = true then exit while
        while m.top.stopRequested <> true
            client = listenSock.Accept()
            if client = invalid then exit while
            HlsProxy_HandleClient(client, state)
        end while
    end while

    listenSock.Close()
    if CreateObject("roFileSystem").Exists(state.tmpSegPath)
        DeleteFile(state.tmpSegPath)
    end if
    Config_Log("HlsProxyTask", "stopped")
end sub

sub HlsProxy_HandleClient(client as Object, state as Object)
    readPort = CreateObject("roMessagePort")
    client.SetMessagePort(readPort)
    client.NotifyReadable(true)

    buf = CreateObject("roByteArray")
    buf[2048] = 0
    reqStr = ""
    crlf2 = Chr(13) + Chr(10) + Chr(13) + Chr(10)
    lf2 = Chr(10) + Chr(10)

    for waitTry = 1 to 15
        if m.top.stopRequested = true
            client.Close()
            return
        end if
        if client.IsReadable()
            cnt = client.Receive(buf, 0, 2048)
            if cnt > 0
                slice = CreateObject("roByteArray")
                for bi = 0 to cnt - 1
                    slice.Push(buf[bi])
                end for
                reqStr = reqStr + slice.ToAsciiString()
                if Instr(1, reqStr, crlf2) > 0 or Instr(1, reqStr, lf2) > 0
                    exit for
                end if
            else if cnt <= 0
                exit for
            end if
        end if
        ev = wait(80, readPort)
        if m.top.stopRequested = true
            client.Close()
            return
        end if
    end for

    if reqStr = ""
        client.Close()
        return
    end if

    lineEnd = Instr(1, reqStr, Chr(10))
    firstLine = reqStr
    if lineEnd > 0 then firstLine = Left(reqStr, lineEnd - 1)
    firstLine = firstLine.Replace(Chr(13), "").Trim()
    parts = firstLine.Split(" ")
    if parts.Count() < 2
        HlsProxy_SendText(client, 400, "Bad Request", "text/plain", "Bad Request", false)
        client.Close()
        return
    end if

    method = UCase(parts[0].Trim())
    reqPath = parts[1].Trim()
    if Left(LCase(reqPath), 7) = "http://" or Left(LCase(reqPath), 8) = "https://"
        schemePos = Instr(1, reqPath, "://")
        slashPos = Instr(schemePos + 3, reqPath, "/")
        if slashPos > 0
            reqPath = Mid(reqPath, slashPos)
        else
            reqPath = "/"
        end if
    end if
    qMark = Instr(1, reqPath, "?")
    cleanReqPath = reqPath
    if qMark > 0 then cleanReqPath = Left(reqPath, qMark - 1)

    isHeadOnly = (method = "HEAD")
    targetUrl = ""
    isManifestReq = false

    if cleanReqPath = "/live.m3u8" or cleanReqPath = "/playlist.m3u8"
        targetUrl = state.upstreamUrl
        isManifestReq = true
    else if state.idToUrl[cleanReqPath] <> invalid
        targetUrl = state.idToUrl[cleanReqPath]
        if Right(cleanReqPath, 5) = ".m3u8" then isManifestReq = true
    end if

    if targetUrl = "" or not Network_IsValidUrl(targetUrl)
        Config_Log("HlsProxyTask", "404 method=" + method + " path=" + cleanReqPath)
        HlsProxy_SendText(client, 404, "Not Found", "text/plain", "Not Found", isHeadOnly)
        client.Close()
        return
    end if

    if isManifestReq
        if cleanReqPath = "/live.m3u8" and state.checkedRedirect <> true
            state.checkedRedirect = true
            resolvedUp = HlsProxy_ResolveRawRedirects(state.upstreamUrl, state)
            if resolvedUp <> "" and resolvedUp <> state.upstreamUrl
                Config_Log("HlsProxyTask", "redir -> " + Network_SanitizeUrl(resolvedUp))
                state.upstreamUrl = resolvedUp
                targetUrl = resolvedUp
            end if
        end if
        res = HlsProxy_FetchString(targetUrl, state, 8000)
        if not res.ok and res.code = 403 and state.sendUa
            state.sendUa = false
            res = HlsProxy_FetchString(targetUrl, state, 8000)
        end if
        if not res.ok
            Config_Log("HlsProxyTask", "502 m3u8 code=" + StrI(res.code).Trim() + " reason=" + res.reason + " url=" + Network_SanitizeUrl(targetUrl))
            HlsProxy_SendText(client, 502, "Bad Gateway", "text/plain", "Upstream error", isHeadOnly)
            client.Close()
            return
        end if
        rewritten = HlsProxy_RewriteManifest(res.body, res.finalUrl, state)
        if not state.loggedFirstM3u8
            state.loggedFirstM3u8 = true
            Config_Log("HlsProxyTask", "m3u8 OK code=" + StrI(res.code).Trim() + " inLen=" + StrI(Len(res.body)).Trim() + " outLen=" + StrI(Len(rewritten)).Trim() + " segs=" + StrI(state.idOrder.Count()).Trim())
        end if
        HlsProxy_SendText(client, 200, "OK", "application/vnd.apple.mpegurl", rewritten, isHeadOnly)
        client.Close()
        return
    end if

    if isHeadOnly
        HlsProxy_SendText(client, 200, "OK", "video/mp2t", "", true)
        client.Close()
        return
    end if

    dlRes = HlsProxy_FetchBinaryToFile(targetUrl, state, state.tmpSegPath, 10000)
    if not dlRes.ok and dlRes.code = 403
        ' Tenta primeiro com Referer + UA preservado, depois sem UA se necessario
        if state.useReferer <> true
            state.useReferer = true
            dlRes = HlsProxy_FetchBinaryToFile(targetUrl, state, state.tmpSegPath, 10000)
        end if
        if not dlRes.ok and dlRes.code = 403 and state.sendUa = true
            state.sendUa = false
            dlRes = HlsProxy_FetchBinaryToFile(targetUrl, state, state.tmpSegPath, 10000)
            if not dlRes.ok then state.sendUa = true
        end if
    else if not dlRes.ok and (dlRes.code = 502 or dlRes.code = 503 or dlRes.code < 0)
        sleep(200)
        dlRes = HlsProxy_FetchBinaryToFile(targetUrl, state, state.tmpSegPath, 10000)
    end if
    if not dlRes.ok
        errBody = HlsProxy_ReadErrSnippet(state.tmpSegPath)
        rawSegInfo = ""
        if dlRes.code = 403
            rawSegInfo = HlsProxy_InspectRawSegHeader(targetUrl, state)
        end if
        Config_Log("HlsProxyTask", "502 seg code=" + StrI(dlRes.code).Trim() + " reason=" + dlRes.reason + " body=" + errBody + rawSegInfo + " url=" + Network_SanitizeUrl(targetUrl))
        HlsProxy_SendText(client, 502, "Bad Gateway", "text/plain", "Segment error", false)
        client.Close()
        return
    end if

    segBytes = CreateObject("roByteArray")
    loaded = segBytes.ReadFile(state.tmpSegPath)
    if CreateObject("roFileSystem").Exists(state.tmpSegPath)
        DeleteFile(state.tmpSegPath)
    end if

    if not loaded or segBytes.Count() = 0
        Config_Log("HlsProxyTask", "502 seg empty loaded=" + loaded.ToStr() + " url=" + Network_SanitizeUrl(targetUrl))
        HlsProxy_SendText(client, 502, "Bad Gateway", "text/plain", "Empty segment", false)
        client.Close()
        return
    end if

    if not state.loggedFirstSeg
        state.loggedFirstSeg = true
        Config_Log("HlsProxyTask", "seg OK bytes=" + StrI(segBytes.Count()).Trim() + " path=" + cleanReqPath)
    end if

    ctype = "video/mp2t"
    if Right(cleanReqPath, 4) = ".bin" then ctype = "application/octet-stream"
    crlf = Chr(13) + Chr(10)
    hdr = "HTTP/1.1 200 OK" + crlf + "Content-Type: " + ctype + crlf + "Content-Length: " + StrI(segBytes.Count()).Trim() + crlf + "Connection: close" + crlf + crlf
    hdrBytes = CreateObject("roByteArray")
    hdrBytes.FromAsciiString(hdr)

    if HlsProxy_SendAll(client, hdrBytes)
        HlsProxy_SendAll(client, segBytes)
    end if
    segBytes.Clear()
    client.Close()
end sub

function HlsProxy_CreateTransfer(url as String, state as Object, enableEnc as Boolean) as Object
    xfer = CreateObject("roUrlTransfer")
    xfer.SetUrl(url)
    xfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    xfer.InitClientCertificates()
    xfer.EnableEncodings(enableEnc)
    xfer.RetainBodyOnError(true)
    xfer.EnableCookies()
    if state.cookies <> invalid and state.cookies.Count() > 0
        xfer.AddCookies(state.cookies)
    end if
    if state.sendUa = true
        xfer.AddHeader("User-Agent", state.ua)
    end if
    if state.useReferer = true
        origin = Network_ExtractOrigin(state.upstreamUrl)
        if origin <> "" then xfer.AddHeader("Referer", origin + "/")
    end if
    xfer.AddHeader("Accept", "*/*")
    return xfer
end function

function HlsProxy_ReadErrSnippet(filePath as String) as String
    if not CreateObject("roFileSystem").Exists(filePath) then return "-"
    ba = CreateObject("roByteArray")
    if not ba.ReadFile(filePath) then return "-"
    DeleteFile(filePath)
    if ba.Count() = 0 then return "(empty)"
    limit = ba.Count()
    if limit > 180 then limit = 180
    out = ""
    for idx = 0 to limit - 1
        b = ba[idx]
        if b = 10 or b = 13 or b = 9
            out = out + " "
        else if b >= 32 and b <= 126
            out = out + Chr(b)
        end if
    end for
    if out.Trim() = "" then return "(bin)"
    return Network_SanitizeUrl(out.Trim())
end function

function HlsProxy_RawHttpHeadGet(url as String, state as Object) as Object
    if Left(LCase(url), 7) <> "http://" then return { code: 0, location: "", serverHdr: "", bodyText: "" }
    afterScheme = Mid(url, 8)
    slashIdx = Instr(1, afterScheme, "/")
    hostPort = afterScheme
    pathAndQuery = "/"
    if slashIdx > 0
        hostPort = Left(afterScheme, slashIdx - 1)
        pathAndQuery = Mid(afterScheme, slashIdx)
    end if
    hostOnly = hostPort
    portStr = "80"
    colonIdx = Instr(1, hostPort, ":")
    if colonIdx > 0
        hostOnly = Left(hostPort, colonIdx - 1)
        portStr = Mid(hostPort, colonIdx + 1)
    end if

    ipAddr = hostOnly
    if not Network_IsIpv4Literal(ipAddr)
        if state.ipCache[hostOnly] <> invalid
            ipAddr = state.ipCache[hostOnly]
        else
            hp = Network_HeadProbe(url, state.ua, true, 1500)
            if Network_IsIpv4Literal(hp.targetIp)
                ipAddr = hp.targetIp
                state.ipCache[hostOnly] = ipAddr
            end if
        end if
    end if
    if not Network_IsIpv4Literal(ipAddr) then return { code: 0, location: "", serverHdr: "", bodyText: "" }

    sa = CreateObject("roSocketAddress")
    sa.SetAddress(ipAddr + ":" + portStr)
    sock = CreateObject("roStreamSocket")
    sock.SetSendToAddress(sa)
    if not sock.Connect()
        sock.Close()
        return { code: 0, location: "", serverHdr: "", bodyText: "" }
    end if

    crlf = Chr(13) + Chr(10)
    rawReq = "GET " + pathAndQuery + " HTTP/1.1" + crlf
    rawReq = rawReq + "Host: " + hostPort + crlf
    rawReq = rawReq + "User-Agent: " + state.ua + crlf
    rawReq = rawReq + "Accept: */*" + crlf
    rawReq = rawReq + "Connection: close" + crlf + crlf
    sock.SendStr(rawReq)

    rawPort = CreateObject("roMessagePort")
    sock.SetMessagePort(rawPort)
    sock.NotifyReadable(true)

    hdrText = ""
    elapsed = 0
    crlf2 = crlf + crlf
    lf2 = Chr(10) + Chr(10)
    while elapsed < 1500
        if m.top.stopRequested = true then exit while
        if sock.IsReadable()
            chunk = sock.ReceiveStr(1024)
            if chunk = invalid or chunk = "" then exit while
            hdrText = hdrText + chunk
            sepAt = Instr(1, hdrText, crlf2)
            if sepAt = 0 then sepAt = Instr(1, hdrText, lf2)
            if (sepAt > 0 and Len(hdrText) >= sepAt + 200) or Len(hdrText) > 2560
                exit while
            end if
        else
            wait(100, rawPort)
            elapsed = elapsed + 100
        end if
    end while
    sock.Close()

    if hdrText = "" then return { code: 0, location: "", serverHdr: "", bodyText: "" }
    rawHdrPart = hdrText
    rawBodyPart = ""
    sepCrlf = Instr(1, hdrText, crlf2)
    if sepCrlf > 0
        rawHdrPart = Left(hdrText, sepCrlf - 1)
        rawBodyPart = Mid(hdrText, sepCrlf + 4)
    else
        sepLf = Instr(1, hdrText, lf2)
        if sepLf > 0
            rawHdrPart = Left(hdrText, sepLf - 1)
            rawBodyPart = Mid(hdrText, sepLf + 2)
        end if
    end if

    lines = rawHdrPart.Replace(Chr(13), "").Split(Chr(10))
    statusCode = 0
    locHdr = ""
    srvHdr = ""
    if lines.Count() > 0
        sp = lines[0].Trim().Split(" ")
        if sp.Count() >= 2 then statusCode = Int(Val(sp[1]))
    end if
    for li = 1 to lines.Count() - 1
        ln = lines[li].Trim()
        if ln = "" then exit for
        cIdx = Instr(1, ln, ":")
        if cIdx > 1
            k = LCase(Left(ln, cIdx - 1).Trim())
            v = Mid(ln, cIdx + 1).Trim()
            if k = "location" then locHdr = v
            if k = "server" then srvHdr = v
        end if
    end for
    cleanRawBody = rawBodyPart.Replace(Chr(13), " ").Replace(Chr(10), " ").Trim()
    if Len(cleanRawBody) > 140 then cleanRawBody = Left(cleanRawBody, 140)
    return { code: statusCode, location: locHdr, serverHdr: srvHdr, bodyText: Network_SanitizeUrl(cleanRawBody) }
end function

function HlsProxy_ResolveRawRedirects(startUrl as String, state as Object) as String
    cur = startUrl
    for hop = 1 to 3
        r = HlsProxy_RawHttpHeadGet(cur, state)
        if (r.code = 301 or r.code = 302 or r.code = 303 or r.code = 307 or r.code = 308) and r.location <> ""
            nxt = Network_ResolveRelativeUrl(cur, r.location)
            if nxt <> "" and Network_IsValidUrl(nxt) and nxt <> cur
                cur = nxt
            else
                exit for
            end if
        else
            exit for
        end if
    end for
    return cur
end function

function HlsProxy_InspectRawSegHeader(url as String, state as Object) as String
    r = HlsProxy_RawHttpHeadGet(url, state)
    out = " rawSeg=" + StrI(r.code).Trim()
    if r.serverHdr <> invalid and r.serverHdr <> "" then out = out + " srv=" + r.serverHdr
    if r.location <> invalid and r.location <> "" then out = out + " loc=" + Network_SanitizeUrl(r.location)
    if r.bodyText <> invalid and r.bodyText <> "" then out = out + " rawBody=" + r.bodyText
    return out
end function

sub HlsProxy_SaveCookies(xfer as Object, url as String, state as Object)
    host = Network_ExtractHostOnly(url)
    if host = "" then return
    cks = xfer.GetCookies(host, "/")
    if cks <> invalid and cks.Count() > 0
        state.cookies = cks
    end if
end sub

function HlsProxy_FetchString(url as String, state as Object, timeoutMs as Integer) as Object
    xfer = HlsProxy_CreateTransfer(url, state, true)
    port = CreateObject("roMessagePort")
    xfer.SetMessagePort(port)
    if not xfer.AsyncGetToString()
        return { ok: false, code: 0, reason: "AsyncGetToString false", body: "", finalUrl: url }
    end if

    elapsed = 0
    while elapsed < timeoutMs
        if m.top.stopRequested = true
            xfer.AsyncCancel()
            return { ok: false, code: 0, reason: "stopped", body: "", finalUrl: url }
        end if
        msg = wait(150, port)
        if type(msg) = "roUrlEvent"
            code = msg.GetResponseCode()
            reason = msg.GetFailureReason()
            if reason = invalid then reason = ""
            eff = xfer.GetUrl()
            finalUrl = url
            if eff <> invalid and Network_IsValidUrl(eff) then finalUrl = eff.Trim()
            HlsProxy_SaveCookies(xfer, finalUrl, state)
            if code >= 200 and code < 300
                body = msg.GetString()
                if body = invalid then body = ""
                return { ok: true, code: code, reason: "", body: body, finalUrl: finalUrl }
            end if
            return { ok: false, code: code, reason: reason, body: "", finalUrl: finalUrl }
        end if
        elapsed = elapsed + 150
    end while

    xfer.AsyncCancel()
    return { ok: false, code: 408, reason: "timeout", body: "", finalUrl: url }
end function

function HlsProxy_FetchBinaryToFile(url as String, state as Object, destPath as String, timeoutMs as Integer) as Object
    if CreateObject("roFileSystem").Exists(destPath)
        DeleteFile(destPath)
    end if
    xfer = HlsProxy_CreateTransfer(url, state, false)
    port = CreateObject("roMessagePort")
    xfer.SetMessagePort(port)
    if not xfer.AsyncGetToFile(destPath)
        return { ok: false, code: 0, reason: "AsyncGetToFile false" }
    end if

    elapsed = 0
    while elapsed < timeoutMs
        if m.top.stopRequested = true
            xfer.AsyncCancel()
            return { ok: false, code: 0, reason: "stopped" }
        end if
        msg = wait(150, port)
        if type(msg) = "roUrlEvent"
            code = msg.GetResponseCode()
            reason = msg.GetFailureReason()
            if reason = invalid then reason = ""
            HlsProxy_SaveCookies(xfer, url, state)
            return { ok: (code >= 200 and code < 300), code: code, reason: reason }
        end if
        elapsed = elapsed + 150
    end while

    xfer.AsyncCancel()
    return { ok: false, code: 408, reason: "timeout" }
end function

function HlsProxy_RegisterTarget(absUrl as String, extKind as String, state as Object) as String
    if absUrl = "" or not Network_IsValidUrl(absUrl) then return ""
    existing = state.urlToId[absUrl]
    if existing <> invalid then return state.baseProxyUrl + existing

    state.nextId = state.nextId + 1
    localPath = "/seg_" + StrI(state.nextId).Trim() + extKind
    state.idToUrl[localPath] = absUrl
    state.urlToId[absUrl] = localPath
    state.idOrder.Push({ path: localPath, url: absUrl })

    while state.idOrder.Count() > 120
        oldest = state.idOrder.Shift()
        if oldest <> invalid
            state.idToUrl.Delete(oldest.path)
            state.urlToId.Delete(oldest.url)
        end if
    end while

    return state.baseProxyUrl + localPath
end function

function HlsProxy_RewriteTagUri(line as String, baseUrl as String, extKind as String, state as Object) as String
    marker = "URI=" + Chr(34)
    pStart = Instr(1, line, marker)
    if pStart = 0 then return line
    uStart = pStart + Len(marker)
    uEnd = Instr(uStart, line, Chr(34))
    if uEnd = 0 then return line
    rawUri = Mid(line, uStart, uEnd - uStart).Trim()
    absUri = Network_ResolveRelativeUrl(baseUrl, rawUri)
    proxied = HlsProxy_RegisterTarget(absUri, extKind, state)
    if proxied = "" then return line
    return Left(line, uStart - 1) + proxied + Mid(line, uEnd)
end function

function HlsProxy_RewriteManifest(body as String, baseUrl as String, state as Object) as String
    lines = body.Replace(Chr(13), "").Split(Chr(10))
    outLines = []
    expectSubPlaylist = false

    for each line in lines
        trimmed = line.Trim()
        if trimmed = ""
            ' ignora linhas vazias extras
        else if Left(trimmed, 1) = "#"
            upperTag = UCase(trimmed)
            if Left(upperTag, 18) = "#EXT-X-STREAM-INF:" or Left(upperTag, 25) = "#EXT-X-I-FRAME-STREAM-INF"
                expectSubPlaylist = true
                if Instr(1, trimmed, "URI=" + Chr(34)) > 0
                    trimmed = HlsProxy_RewriteTagUri(trimmed, baseUrl, ".m3u8", state)
                end if
            else if Left(upperTag, 13) = "#EXT-X-MEDIA:" and Instr(1, trimmed, "URI=" + Chr(34)) > 0
                trimmed = HlsProxy_RewriteTagUri(trimmed, baseUrl, ".m3u8", state)
            else if (Left(upperTag, 11) = "#EXT-X-KEY:" or Left(upperTag, 11) = "#EXT-X-MAP:") and Instr(1, trimmed, "URI=" + Chr(34)) > 0
                trimmed = HlsProxy_RewriteTagUri(trimmed, baseUrl, ".bin", state)
            end if
            outLines.Push(trimmed)
        else
            absUrl = Network_ResolveRelativeUrl(baseUrl, trimmed)
            cleanAbs = absUrl
            qIdx = Instr(1, cleanAbs, "?")
            if qIdx > 0 then cleanAbs = Left(cleanAbs, qIdx - 1)
            extKind = ".ts"
            if expectSubPlaylist or Right(LCase(cleanAbs), 5) = ".m3u8"
                extKind = ".m3u8"
            end if
            expectSubPlaylist = false
            proxied = HlsProxy_RegisterTarget(absUrl, extKind, state)
            if proxied <> ""
                outLines.Push(proxied)
            else
                outLines.Push(trimmed)
            end if
        end if
    end for

    return Config_Join(outLines, Chr(10)) + Chr(10)
end function

sub HlsProxy_SendText(client as Object, code as Integer, statusTxt as String, ctype as String, body as String, headOnly as Boolean)
    crlf = Chr(13) + Chr(10)
    bodyBytes = CreateObject("roByteArray")
    if not headOnly and body <> ""
        bodyBytes.FromAsciiString(body)
    end if
    hdr = "HTTP/1.1 " + StrI(code).Trim() + " " + statusTxt + crlf + "Content-Type: " + ctype + crlf + "Content-Length: " + StrI(bodyBytes.Count()).Trim() + crlf + "Connection: close" + crlf + crlf
    hdrBytes = CreateObject("roByteArray")
    hdrBytes.FromAsciiString(hdr)
    if HlsProxy_SendAll(client, hdrBytes) and not headOnly and bodyBytes.Count() > 0
        HlsProxy_SendAll(client, bodyBytes)
    end if
end sub

function HlsProxy_SendAll(client as Object, dataBytes as Object) as Boolean
    totalLen = dataBytes.Count()
    sentTotal = 0
    zeroCount = 0
    while sentTotal < totalLen
        if m.top.stopRequested = true then return false
        chunkLen = totalLen - sentTotal
        if chunkLen > 32768 then chunkLen = 32768
        sent = client.Send(dataBytes, sentTotal, chunkLen)
        if sent < 0
            return false
        else if sent = 0
            zeroCount = zeroCount + 1
            if zeroCount > 400 then return false
            sleep(15)
        else
            zeroCount = 0
            sentTotal = sentTotal + sent
        end if
    end while
    return true
end function
