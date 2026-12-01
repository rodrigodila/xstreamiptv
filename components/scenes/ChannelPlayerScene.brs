sub init()
    m.top.focusable = true
    Config_Log("ChannelPlayerScene", "init")
    m.video = m.top.findNode("videoPlayer")
    m.bufferingGroup = m.top.findNode("bufferingGroup")
    m.osdGroup = m.top.findNode("osdGroup")
    m.osdLogo = m.top.findNode("osdLogo")
    m.osdTitle = m.top.findNode("osdTitle")
    m.osdSubTitle = m.top.findNode("osdSubTitle")
    m.osdClock = m.top.findNode("osdClock")
    m.osdEpgLabel = m.top.findNode("osdEpgLabel")
    m.osdPosLabel = m.top.findNode("osdPosLabel")
    m.osdDurLabel = m.top.findNode("osdDurLabel")
    m.osdProgressFill = m.top.findNode("osdProgressFill")

    m.btnPlayPauseLbl = m.top.findNode("btnPlayPauseLbl")
    m.btnPrevLbl = m.top.findNode("btnPrevLbl")
    m.btnNextLbl = m.top.findNode("btnNextLbl")
    m.btnFavLbl = m.top.findNode("btnFavLbl")

    m.btnBgs = [
        m.top.findNode("btnPlayPauseBg")
        m.top.findNode("btnPrevBg")
        m.top.findNode("btnNextBg")
        m.top.findNode("btnAudioBg")
        m.top.findNode("btnSubBg")
        m.top.findNode("btnFavBg")
        m.top.findNode("btnBackBg")
    ]

    m.trackModal = m.top.findNode("trackModal")
    m.trackModalTitle = m.top.findNode("trackModalTitle")
    m.trackList = m.top.findNode("trackList")

    m.errorOverlay = m.top.findNode("errorOverlay")
    m.errorMsgLabel = m.top.findNode("errorMsgLabel")
    m.errRetryBg = m.top.findNode("errRetryBg")
    m.errBackBg = m.top.findNode("errBackBg")

    m.osdTimer = m.top.findNode("osdTimer")
    m.progressTimer = m.top.findNode("progressTimer")
    m.reconnectTimer = m.top.findNode("reconnectTimer")
    m.candRetryTimer = m.top.findNode("candRetryTimer")

    m.video.observeField("state", "onVideoStateChanged")
    m.osdTimer.observeField("fire", "onOsdTimeout")
    m.progressTimer.observeField("fire", "onProgressTick")
    m.reconnectTimer.observeField("fire", "onReconnectTick")
    m.candRetryTimer.observeField("fire", "onCandRetryTick")
    m.trackList.observeField("itemSelected", "onTrackSelected")

    m.focusedBtn = 0
    m.errFocusedBtn = 0
    m.retryCount = 0
    m.saveCounter = 0
    m.trackMode = ""
    m.trackValues = []
    m.queue = []
    m.queueIndex = 0
    m.currentItem = invalid
    m.settings = Storage_GetSettings()
end sub

function onShow(params as Object) as Boolean
    Config_Log("ChannelPlayerScene", "onShow")
    m.settings = Storage_GetSettings()
    m.errorOverlay.visible = false
    m.trackModal.visible = false
    m.retryCount = 0
    m.saveCounter = 0
    m.playbackSeq = 0
    m.streamCandidates = []
    m.candidateIdx = 0
    m.sawRawTs = false
    m.attemptLogs = []
    m.diagTriedAlt = false
    m.diagTriedProxy = false
    m.diagDone = false
    m.lastDiagSummary = ""

    if params <> invalid
        m.queue = []
        if params.queue <> invalid then m.queue = params.queue
        m.queueIndex = 0
        if params.queueIndex <> invalid then m.queueIndex = params.queueIndex
        if params.item <> invalid
            startPlayback(params.item)
        end if
    end if
    m.top.setFocus(true)
    return true
end function

function onHide() as Boolean
    Config_Log("ChannelPlayerScene", "onHide")
    stopAndSave()
    return true
end function

sub startPlayback(item as Object)
    if m.resolveTask <> invalid
        m.resolveTask.unobserveField("result")
        m.resolveTask.control = "stop"
        m.resolveTask = invalid
    end if
    m.video.control = "stop"
    m.video.visible = false
    m.video.content = invalid

    if m.candRetryTimer <> invalid then m.candRetryTimer.control = "stop"
    stopProxyTask()
    m.currentItem = item
    m.retryCount = 0
    m.candidateIdx = 0
    m.streamCandidates = []
    m.sawRawTs = false
    m.attemptLogs = []
    m.diagTriedAlt = false
    m.diagTriedProxy = false
    m.diagDone = false
    m.lastDiagSummary = ""
    if m.playbackSeq = invalid then m.playbackSeq = 0
    m.playbackSeq = m.playbackSeq + 1

    m.errorOverlay.visible = false
    m.reconnectTimer.control = "stop"
    m.bufferingGroup.visible = true

    ' Preenche metadados do OSD
    m.osdTitle.text = item.title
    if item.categoryName <> invalid and item.categoryName <> ""
        m.osdSubTitle.text = item.categoryName
    else if item.mediaType = "live"
        m.osdSubTitle.text = "TV AO VIVO"
    else if item.mediaType = "episode"
        m.osdSubTitle.text = "Temporada " + item.seasonNum.ToStr() + " - Episodio " + item.episodeNum.ToStr()
    else
        m.osdSubTitle.text = "Filme (VOD)"
    end if

    if item.poster <> invalid and item.poster <> ""
        m.osdLogo.uri = item.poster
    else
        m.osdLogo.uri = "pkg:/images/placeholder_channel.png"
    end if

    if item.epgNow <> invalid and item.epgNow <> ""
        m.osdEpgLabel.text = "Agora: " + Config_DecodeBase64IfNeeded(item.epgNow)
        if item.epgTime <> invalid and item.epgTime <> ""
            m.osdEpgLabel.text = m.osdEpgLabel.text + " (" + item.epgTime + ")"
        end if
    else if item.description <> invalid and item.description <> ""
        m.osdEpgLabel.text = Config_DecodeBase64IfNeeded(item.description)
    else
        m.osdEpgLabel.text = ""
    end if

    if item.mediaType = "live"
        m.btnPrevLbl.text = "Canal Ant."
        m.btnNextLbl.text = "Prox. Canal"
    else if item.mediaType = "episode"
        m.btnPrevLbl.text = "Ep. Anterior"
        m.btnNextLbl.text = "Prox. Ep."
    else
        m.btnPrevLbl.text = "-30s"
        m.btnNextLbl.text = "+30s"
    end if

    updateFavoriteLabel()

    ' Busca posicao de retomada se aplicavel
    if item.mediaType <> "live" and item.resumePosition = invalid
        item.resumePosition = Storage_GetResumePosition(item.id.ToStr(), item.mediaType)
    end if

    Storage_AddHistoryItem(item, 0, 0)
    showOsd()

    ' Monta candidatos diretamente (sem pre-HEAD que pode bloquear max_connections=1)
    fmtStr = ""
    if item.streamFormat <> invalid then fmtStr = item.streamFormat.ToStr()
    urlStr = ""
    if item.url <> invalid then urlStr = item.url.ToStr()
    resolved = Network_ResolveStreamCandidates(urlStr, item.mediaType, fmtStr, m.settings.userAgent)
    if resolved <> invalid and resolved.candidates <> invalid and resolved.candidates.Count() > 0
        m.streamCandidates = resolved.candidates
    else
        ua = Config_ResolveUserAgent(m.settings.userAgent)
        fbFmt = "hls"
        if item.mediaType <> "live"
            fbFmt = Playback_DetectStreamFormat(urlStr, "mp4")
        end if
        m.streamCandidates = [
            { url: urlStr, streamFormat: fbFmt, useHeaders: true, userAgent: ua }
            { url: urlStr, streamFormat: fbFmt, useHeaders: false, userAgent: "" }
        ]
    end if

    ' Se este host ja precisou do proxy local ou IPv4 direto validado na sessao, prioriza
    origHost = Network_ExtractHostOnly(urlStr)
    if origHost <> "" and m.global <> invalid and m.global.hasField("proxyHostMap") and m.global.proxyHostMap <> invalid
        if m.global.proxyHostMap[origHost] = true
            firstCand = m.streamCandidates[0]
            pxList = [
                { url: firstCand.url, streamFormat: "hls", useHeaders: false, useProxy: true }
            ]
            for each cExisting in m.streamCandidates
                pxList.Push(cExisting)
            end for
            m.streamCandidates = pxList
        end if
    end if
    if origHost <> "" and m.global <> invalid and m.global.hasField("ipv4HostMap") and m.global.ipv4HostMap <> invalid
        cachedIp = m.global.ipv4HostMap[origHost]
        if cachedIp <> invalid and Network_IsIpv4Literal(cachedIp.ToStr())
            firstCand = m.streamCandidates[0]
            ipCandUrl = Network_SwapUrlHostToIp(firstCand.url, cachedIp.ToStr())
            if ipCandUrl <> ""
                ipList = [
                    { url: ipCandUrl, streamFormat: firstCand.streamFormat, useHeaders: true, userAgent: Config_ResolveUserAgent(m.settings.userAgent), customHost: "" }
                ]
                for each cExisting in m.streamCandidates
                    ipList.Push(cExisting)
                end for
                m.streamCandidates = ipList
            end if
        end if
    end if

    m.candidateIdx = 0
    playCandidateIndex(0)
end sub

sub stopProxyTask()
    if m.proxyTask <> invalid
        m.proxyTask.unobserveField("proxyStatus")
        m.proxyTask.stopRequested = true
        m.proxyTask = invalid
    end if
end sub

sub onCandRetryTick()
    if m.currentItem = invalid then return
    playCandidateIndex(m.candidateIdx)
end sub

sub playCandidateIndex(candIdx as Integer)
    if m.currentItem = invalid or m.streamCandidates = invalid then return
    if candIdx < 0 or candIdx >= m.streamCandidates.Count() then return

    stopProxyTask()
    m.candidateIdx = candIdx
    cand = m.streamCandidates[candIdx]

    if cand.useProxy = true
        m.video.control = "stop"
        m.video.visible = false
        m.video.content = invalid
        m.bufferingGroup.visible = true

        Config_Log("ChannelPlayerScene", "start proxy cand=" + StrI(candIdx + 1).Trim() + "/" + StrI(m.streamCandidates.Count()).Trim() + " src=" + Network_SanitizeUrl(cand.url))
        m.proxyTask = CreateObject("roSGNode", "HlsProxyTask")
        m.proxyTask.upstreamUrl = cand.url
        m.proxyTask.userAgent = Config_ResolveUserAgent(m.settings.userAgent)
        m.proxyTask.stopRequested = false
        m.proxyTask.observeField("proxyStatus", "onProxyStatusChanged")
        m.proxyTask.control = "RUN"
        return
    end if

    cHost = ""
    if cand.customHost <> invalid then cHost = cand.customHost.ToStr().Trim()
    candItem = {
        id: m.currentItem.id
        title: m.currentItem.title
        description: m.currentItem.description
        poster: m.currentItem.poster
        mediaType: m.currentItem.mediaType
        resumePosition: m.currentItem.resumePosition
        url: cand.url
        streamFormat: cand.streamFormat
        customHost: cHost
    }
    useHdr = (cand.useHeaders = true)
    contentNode = Playback_BuildContentNode(candItem, m.settings, useHdr)

    Config_Log("ChannelPlayerScene", "play cand=" + StrI(candIdx + 1).Trim() + "/" + StrI(m.streamCandidates.Count()).Trim() + " fmt=" + contentNode.streamFormat + " hdr=" + useHdr.ToStr() + " host=" + cHost + " url=" + Network_SanitizeUrl(cand.url))

    m.video.control = "stop"
    m.video.content = invalid
    m.video.content = contentNode
    m.video.visible = true
    m.video.control = "play"
    m.progressTimer.control = "start"
end sub

sub onProxyStatusChanged()
    if m.proxyTask = invalid or m.currentItem = invalid then return
    st = m.proxyTask.proxyStatus
    if st = invalid then return
    if st.ok = true and st.proxyUrl <> invalid and st.proxyUrl <> ""
        candItem = {
            id: m.currentItem.id
            title: m.currentItem.title
            description: m.currentItem.description
            poster: m.currentItem.poster
            mediaType: m.currentItem.mediaType
            resumePosition: m.currentItem.resumePosition
            url: st.proxyUrl
            streamFormat: "hls"
        }
        contentNode = Playback_BuildContentNode(candItem, m.settings, false)
        Config_Log("ChannelPlayerScene", "play proxy=" + st.proxyUrl)
        m.video.control = "stop"
        m.video.content = invalid
        m.video.content = contentNode
        m.video.visible = true
        m.video.control = "play"
        m.progressTimer.control = "start"
    else
        errMsg = "Falha no proxy local."
        if st.error <> invalid and st.error <> "" then errMsg = st.error
        Config_Log("ChannelPlayerScene", "proxy error: " + errMsg)
        stopProxyTask()
        handlePlaybackError()
    end if
end sub

sub stopAndSave()
    stopProxyTask()
    if m.resolveTask <> invalid
        m.resolveTask.unobserveField("result")
        m.resolveTask.control = "stop"
        m.resolveTask = invalid
    end if
    if m.candRetryTimer <> invalid then m.candRetryTimer.control = "stop"
    m.progressTimer.control = "stop"
    m.osdTimer.control = "stop"
    m.reconnectTimer.control = "stop"
    if m.currentItem <> invalid
        curPos = Int(m.video.position)
        dur = Int(m.video.duration)
        if curPos > 0 or m.currentItem.mediaType = "live"
            Storage_AddHistoryItem(m.currentItem, curPos, dur)
        end if
    end if
    m.video.control = "stop"
    m.video.visible = false
    m.video.content = invalid
end sub

sub onVideoStateChanged()
    st = m.video.state
    if st = "buffering"
        m.bufferingGroup.visible = true
    else if st = "playing"
        m.bufferingGroup.visible = false
        m.errorOverlay.visible = false
        m.retryCount = 0
        m.btnPlayPauseLbl.text = "Pausar"
        ' Cacheia IPv4 ou modo proxy validado na sessao
        if m.streamCandidates <> invalid and m.candidateIdx >= 0 and m.candidateIdx < m.streamCandidates.Count()
            okCand = m.streamCandidates[m.candidateIdx]
            if okCand.useProxy = true
                srcHost = Network_ExtractHostOnly(okCand.url.ToStr())
                if srcHost <> "" and m.global <> invalid and m.global.hasField("proxyHostMap")
                    pxMap = {}
                    if m.global.proxyHostMap <> invalid
                        for each pk in m.global.proxyHostMap
                            pxMap[pk] = m.global.proxyHostMap[pk]
                        end for
                    end if
                    pxMap[srcHost] = true
                    m.global.proxyHostMap = pxMap
                end if
            else if okCand.isDirectIpFallback = true
                okIp = Network_ExtractHostOnly(okCand.url.ToStr())
                origSrcHost = Network_ExtractHostOnly(m.currentItem.url.ToStr())
                if origSrcHost <> "" and Network_IsIpv4Literal(okIp) and m.global <> invalid and m.global.hasField("ipv4HostMap")
                    hostMap = {}
                    if m.global.ipv4HostMap <> invalid
                        for each hk in m.global.ipv4HostMap
                            hostMap[hk] = m.global.ipv4HostMap[hk]
                        end for
                    end if
                    hostMap[origSrcHost] = okIp
                    m.global.ipv4HostMap = hostMap
                end if
            end if
        end if
    else if st = "paused"
        m.bufferingGroup.visible = false
        m.btnPlayPauseLbl.text = "Reproduzir"
    else if st = "finished"
        m.bufferingGroup.visible = false
        if m.currentItem <> invalid and m.currentItem.mediaType = "episode" and m.settings.autoNextEpisode = true
            if m.queue.Count() > 0 and m.queueIndex + 1 < m.queue.Count()
                switchQueueIndex(m.queueIndex + 1)
                return
            end if
        end if
        showOsd()
    else if st = "error"
        m.bufferingGroup.visible = false
        handlePlaybackError()
    end if
end sub

sub handlePlaybackError()
    errCodeStr = ""
    if m.video.errorCode <> invalid
        errCodeStr = StrI(m.video.errorCode).Trim()
    end if
    errDetail = ""
    if m.video.errorMsg <> invalid then errDetail = Network_SanitizeUrl(m.video.errorMsg.ToStr().Trim())
    errExtra = ""
    if m.video.errorStr <> invalid then errExtra = Network_SanitizeUrl(m.video.errorStr.ToStr().Trim())

    curFmt = "hls"
    curHdr = "UA"
    if m.streamCandidates <> invalid and m.candidateIdx >= 0 and m.candidateIdx < m.streamCandidates.Count()
        cObj = m.streamCandidates[m.candidateIdx]
        if cObj.streamFormat <> invalid then curFmt = cObj.streamFormat
        if cObj.useHeaders <> true then curHdr = "noUA"
    end if

    shortReason = errExtra
    if shortReason = "" then shortReason = errDetail
    if Len(shortReason) > 90 then shortReason = Left(shortReason, 90)
    if m.attemptLogs = invalid then m.attemptLogs = []
    m.attemptLogs.Push("C" + StrI(m.candidateIdx + 1).Trim() + "[" + curFmt + "/" + curHdr + "] code=" + errCodeStr + " " + shortReason)

    Config_Log("ChannelPlayerScene", "error code=" + errCodeStr + " cand=" + StrI(m.candidateIdx + 1).Trim() + " fmt=" + curFmt + " hdr=" + curHdr + " msg=" + errDetail + " str=" + errExtra)

    ' Se falhou com Bad IPv6 address em hostname direto, pula tentativas extras no mesmo hostname
    if Instr(1, LCase(errExtra), "ipv6") > 0 and m.streamCandidates <> invalid and m.candidateIdx < m.streamCandidates.Count()
        curCandObj = m.streamCandidates[m.candidateIdx]
        if curCandObj.useProxy <> true
            while m.candidateIdx + 1 < m.streamCandidates.Count()
                nxtCandObj = m.streamCandidates[m.candidateIdx + 1]
                if nxtCandObj.useProxy = true then exit while
                m.candidateIdx = m.candidateIdx + 1
            end while
        end if
    end if

    ' Tenta proximo candidato com pequeno intervalo fora do callback de erro
    if m.streamCandidates <> invalid and m.candidateIdx + 1 < m.streamCandidates.Count()
        m.candidateIdx = m.candidateIdx + 1
        m.bufferingGroup.visible = true
        m.errorOverlay.visible = false
        m.candRetryTimer.control = "stop"
        m.candRetryTimer.control = "start"
        return
    end if

    ' Todos candidatos falharam: executa diagnostico HTTP/manifest uma unica vez
    m.lastErrCodeStr = errCodeStr
    m.lastErrDetail = errDetail

    if m.diagDone <> true and m.currentItem <> invalid and m.currentItem.url <> invalid and m.currentItem.url <> ""
        m.diagDone = true
        m.bufferingGroup.visible = true
        m.errorOverlay.visible = false
        if m.resolveTask <> invalid
            m.resolveTask.unobserveField("result")
            m.resolveTask.control = "stop"
        end if
        m.resolveTask = CreateObject("roSGNode", "SyncTask")
        m.resolveTask.action = "diagnose_stream"
        m.resolveTask.params = {
            seq: m.playbackSeq
            url: m.currentItem.url
            mediaType: m.currentItem.mediaType
            streamFormat: curFmt
        }
        m.resolveTask.observeField("result", "onStreamDiagnosed")
        m.resolveTask.control = "RUN"
        return
    end if

    showFinalPlaybackError(m.lastDiagSummary)
end sub

sub onStreamDiagnosed()
    if m.resolveTask = invalid or m.currentItem = invalid then return
    res = m.resolveTask.result
    if res = invalid or res.seq <> m.playbackSeq then return
    m.resolveTask = invalid
    m.bufferingGroup.visible = false

    if res.isRawTsOnly = true then m.sawRawTs = true

    if res.summary <> invalid and res.summary <> ""
        m.lastDiagSummary = res.summary
        Config_Log("ChannelPlayerScene", "diag: " + res.summary)
    end if

    ' Se o diagnostico descobriu redirect/IPv4 sem precisar de Host ou proxy local HLS necessario, tenta antes de desistir
    if res.altUrl <> invalid and res.altUrl <> "" and m.diagTriedAlt <> true
        m.diagTriedAlt = true
        ua = Config_ResolveUserAgent(m.settings.userAgent)
        altFmt = Network_DetectPlaybackFormat(res.altUrl, m.currentItem.mediaType, "")
        m.streamCandidates.Push({
            url: res.altUrl
            streamFormat: altFmt
            useHeaders: true
            userAgent: ua
            isDirectIpFallback: true
        })
        m.candidateIdx = m.streamCandidates.Count() - 1
        m.bufferingGroup.visible = true
        playCandidateIndex(m.candidateIdx)
        return
    end if

    if res.needsProxy = true and res.proxySourceUrl <> invalid and res.proxySourceUrl <> "" and m.diagTriedProxy <> true
        m.diagTriedProxy = true
        m.streamCandidates.Push({
            url: res.proxySourceUrl
            streamFormat: "hls"
            useHeaders: false
            useProxy: true
        })
        m.candidateIdx = m.streamCandidates.Count() - 1
        m.bufferingGroup.visible = true
        playCandidateIndex(m.candidateIdx)
        return
    end if

    diagTxt = ""
    if res.summary <> invalid then diagTxt = res.summary
    showFinalPlaybackError(diagTxt)
end sub

sub showFinalPlaybackError(diagTxt as String)
    stopProxyTask()
    m.bufferingGroup.visible = false
    m.candidateIdx = 0

    headMsg = m.lastErrDetail
    if m.sawRawTs = true and m.currentItem <> invalid and m.currentItem.mediaType = "live"
        headMsg = "Servidor enviou MPEG-TS bruto sem playlist HLS (.m3u8), incompativel com o player nativo do Roku."
    else if headMsg = invalid or headMsg = ""
        headMsg = "Falha ao carregar o stream de video."
    end if
    if m.lastErrCodeStr <> invalid and m.lastErrCodeStr <> "" and m.lastErrCodeStr <> "0"
        headMsg = headMsg + " (Codigo " + m.lastErrCodeStr + ")"
    end if

    attemptsStr = ""
    if m.attemptLogs <> invalid and m.attemptLogs.Count() > 0
        attemptsStr = Config_Join(m.attemptLogs, Chr(10))
    end if

    fullBody = headMsg
    if attemptsStr <> "" then fullBody = fullBody + Chr(10) + attemptsStr
    if diagTxt <> "" then fullBody = fullBody + Chr(10) + "Diag: " + diagTxt

    maxRetries = 3
    if m.settings.maxReconnectAttempts <> invalid then maxRetries = m.settings.maxReconnectAttempts

    if m.settings.autoReconnect = true and m.retryCount < maxRetries
        m.retryCount = m.retryCount + 1
        m.errorOverlay.visible = true
        m.errorMsgLabel.text = fullBody + Chr(10) + "Reconectando (" + StrI(m.retryCount).Trim() + "/" + StrI(maxRetries).Trim() + ") em 3s..."
        updateErrorButtons()
        m.reconnectTimer.control = "start"
    else
        m.errorOverlay.visible = true
        m.errorMsgLabel.text = fullBody
        updateErrorButtons()
    end if
end sub

sub onReconnectTick()
    if m.currentItem = invalid then return
    m.errorOverlay.visible = false
    m.bufferingGroup.visible = true
    m.attemptLogs = []
    if m.streamCandidates <> invalid and m.streamCandidates.Count() > 0
        playCandidateIndex(0)
    else
        startPlayback(m.currentItem)
    end if
end sub

sub onProgressTick()
    m.osdClock.text = Config_GetClockParts(m.settings).timeText

    if m.currentItem <> invalid and m.currentItem.mediaType <> "live"
        curPos = Int(m.video.position)
        dur = Int(m.video.duration)
        m.osdPosLabel.text = Playback_FormatDuration(curPos)
        m.osdDurLabel.text = Playback_FormatDuration(dur)
        if dur > 0
            pct = curPos / dur
            if pct > 1.0 then pct = 1.0
            m.osdProgressFill.width = Int(1532 * pct)
        else
            m.osdProgressFill.width = 0
        end if

        m.saveCounter = m.saveCounter + 1
        if m.saveCounter >= 15 and curPos > 5
            m.saveCounter = 0
            Storage_AddHistoryItem(m.currentItem, curPos, dur)
        end if
    else
        m.osdPosLabel.text = "AO VIVO"
        m.osdDurLabel.text = ""
        pct = 0.0
        if m.currentItem <> invalid and m.currentItem.epgProgress <> invalid
            pct = m.currentItem.epgProgress
        end if
        m.osdProgressFill.width = Int(1532 * pct)
    end if
end sub

sub showOsd()
    m.osdGroup.visible = true
    updateOsdButtons()
    m.osdTimer.control = "stop"
    m.osdTimer.control = "start"
end sub

sub onOsdTimeout()
    if not m.trackModal.visible and not m.errorOverlay.visible
        m.osdGroup.visible = false
    end if
end sub

sub updateOsdButtons()
    for i = 0 to m.btnBgs.Count() - 1
        if i = m.focusedBtn
            m.btnBgs[i].uri = "pkg:/images/btn_focus.9.png"
        else
            m.btnBgs[i].uri = "pkg:/images/btn_normal.9.png"
        end if
    end for
end sub

sub updateErrorButtons()
    if m.errFocusedBtn = 0
        m.errRetryBg.uri = "pkg:/images/btn_focus.9.png"
        m.errBackBg.uri = "pkg:/images/btn_normal.9.png"
    else
        m.errRetryBg.uri = "pkg:/images/btn_normal.9.png"
        m.errBackBg.uri = "pkg:/images/btn_focus.9.png"
    end if
end sub

sub updateFavoriteLabel()
    if m.currentItem = invalid then return
    isFav = Storage_IsFavorite(m.currentItem.id.ToStr(), m.currentItem.mediaType)
    if isFav
        m.btnFavLbl.text = "Remover Fav"
    else
        m.btnFavLbl.text = "Favoritar"
    end if
end sub

sub switchQueueIndex(newIdx as Integer)
    if m.queue.Count() = 0 then return
    if newIdx < 0 then newIdx = m.queue.Count() - 1
    if newIdx >= m.queue.Count() then newIdx = 0
    m.queueIndex = newIdx
    stopAndSave()
    startPlayback(m.queue[m.queueIndex])
end sub

sub openTrackModal(mode as String)
    m.trackMode = mode
    m.trackValues = []
    root = CreateObject("roSGNode", "ContentNode")

    if mode = "audio"
        m.trackModalTitle.text = "Selecionar Faixa de Audio"
        tracks = m.video.availableAudioTracks
        curTrack = m.video.audioTrack
        if tracks <> invalid and tracks.Count() > 0
            for each t in tracks
                node = root.createChild("ContentNode")
                lbl = t.Language
                if t.Name <> invalid and t.Name <> "" then lbl = lbl + " (" + t.Name + ")"
                if lbl = "" then lbl = "Faixa " + t.Track
                node.title = lbl
                node.description = "ID: " + t.Track
                node.addFields({ isActive: (t.Track = curTrack) })
                m.trackValues.Push(t.Track)
            end for
        else
            node = root.createChild("ContentNode")
            node.title = "Audio Padrao (unico disponivel)"
            node.description = "Este stream possui apenas uma trilha de audio."
            m.trackValues.Push("")
        end if
    else
        m.trackModalTitle.text = "Selecionar Legenda"
        desNode = root.createChild("ContentNode")
        desNode.title = "Desativar Legendas"
        desNode.description = "Nenhuma legenda exibida"
        desNode.addFields({ isActive: (m.video.subtitleTrack = "") })
        m.trackValues.Push("")

        subs = m.video.availableSubtitleTracks
        curSub = m.video.subtitleTrack
        if subs <> invalid and subs.Count() > 0
            for each s in subs
                node = root.createChild("ContentNode")
                lbl = s.Language
                if s.Description <> invalid and s.Description <> "" then lbl = lbl + " - " + s.Description
                node.title = lbl
                node.description = s.TrackName
                node.addFields({ isActive: (s.TrackName = curSub) })
                m.trackValues.Push(s.TrackName)
            end for
        end if
    end if

    m.trackList.content = root
    m.trackModal.visible = true
    m.osdTimer.control = "stop"
    m.trackList.setFocus(true)
end sub

sub onTrackSelected()
    idx = m.trackList.itemSelected
    if idx >= 0 and idx < m.trackValues.Count()
        val = m.trackValues[idx]
        if m.trackMode = "audio" and val <> ""
            m.video.audioTrack = val
        else if m.trackMode = "sub"
            m.video.subtitleTrack = val
        end if
    end if
    m.trackModal.visible = false
    m.top.setFocus(true)
    showOsd()
end sub

sub executeOsdButton()
    if m.focusedBtn = 0
        if m.video.state = "paused"
            m.video.control = "resume"
        else
            m.video.control = "pause"
        end if
    else if m.focusedBtn = 1
        if m.currentItem.mediaType = "live" or m.currentItem.mediaType = "episode"
            if m.queue.Count() > 1 then switchQueueIndex(m.queueIndex - 1)
        else
            seekBy(-30)
        end if
    else if m.focusedBtn = 2
        if m.currentItem.mediaType = "live" or m.currentItem.mediaType = "episode"
            if m.queue.Count() > 1 then switchQueueIndex(m.queueIndex + 1)
        else
            seekBy(30)
        end if
    else if m.focusedBtn = 3
        openTrackModal("audio")
    else if m.focusedBtn = 4
        openTrackModal("sub")
    else if m.focusedBtn = 5
        if m.currentItem <> invalid
            Storage_ToggleFavorite(m.currentItem)
            updateFavoriteLabel()
        end if
    else if m.focusedBtn = 6
        stopAndSave()
        m.top.eventOutput = { action: "close" }
    end if
end sub

sub seekBy(deltaSec as Integer)
    if m.currentItem = invalid or m.currentItem.mediaType = "live" then return
    target = m.video.position + deltaSec
    if target < 0 then target = 0
    if m.video.duration > 0 and target > m.video.duration - 2
        target = m.video.duration - 2
    end if
    m.video.seek = target
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false
    if not m.top.visible then return false
    Config_Log("ChannelPlayerScene", "key=" + key)

    if m.trackModal.visible
        if key = "back"
            m.trackModal.visible = false
            m.top.setFocus(true)
            showOsd()
            return true
        end if
        return false
    end if

    if m.errorOverlay.visible
        if key = "left" or key = "right"
            m.errFocusedBtn = 1 - m.errFocusedBtn
            updateErrorButtons()
            return true
        else if key = "OK"
            if m.errFocusedBtn = 0
                if m.currentItem <> invalid
                    startPlayback(m.currentItem)
                end if
            else
                stopAndSave()
                m.top.eventOutput = { action: "close" }
            end if
            return true
        else if key = "back"
            stopAndSave()
            m.top.eventOutput = { action: "close" }
            return true
        end if
        return true
    end if

    if key = "back"
        if m.osdGroup.visible
            m.osdGroup.visible = false
            return true
        end if
        stopAndSave()
        m.top.eventOutput = { action: "close" }
        return true
    end if

    if key = "play" or key = "pause"
        if m.video.state = "paused"
            m.video.control = "resume"
        else
            m.video.control = "pause"
        end if
        showOsd()
        return true
    end if

    if key = "fastforward"
        seekBy(30)
        showOsd()
        return true
    end if

    if key = "rewind"
        seekBy(-30)
        showOsd()
        return true
    end if

    if key = "options"
        showOsd()
        return true
    end if

    if not m.osdGroup.visible
        if key = "OK"
            showOsd()
            return true
        else if key = "up" or key = "channelup"
            if m.currentItem <> invalid and m.currentItem.mediaType = "live" and m.queue.Count() > 1
                switchQueueIndex(m.queueIndex + 1)
                return true
            end if
        else if key = "down" or key = "channeldown"
            if m.currentItem <> invalid and m.currentItem.mediaType = "live" and m.queue.Count() > 1
                switchQueueIndex(m.queueIndex - 1)
                return true
            end if
        else if key = "left"
            seekBy(-15)
            showOsd()
            return true
        else if key = "right"
            seekBy(15)
            showOsd()
            return true
        end if
        showOsd()
        return true
    end if

    ' OSD visivel
    if key = "left"
        m.focusedBtn = m.focusedBtn - 1
        if m.focusedBtn < 0 then m.focusedBtn = m.btnBgs.Count() - 1
        showOsd()
        return true
    else if key = "right"
        m.focusedBtn = m.focusedBtn + 1
        if m.focusedBtn >= m.btnBgs.Count() then m.focusedBtn = 0
        showOsd()
        return true
    else if key = "OK"
        executeOsdButton()
        showOsd()
        return true
    else if key = "down"
        m.osdGroup.visible = false
        return true
    end if

    return false
end function
