' =============================================================================
' PlaybackManager.brs - Configuracao de midia, formatos Roku e utilitarios
' =============================================================================

function Playback_MapExtensionToFormat(ext as String) as String
    if ext = invalid then return "hls"
    e = LCase(ext.Trim())
    if e = "m3u8" or e = "hls" or e = "ts" or e = "mpegts" then return "hls"
    if e = "mp4" or e = "m4v" or e = "mov" then return "mp4"
    if e = "mkv" or e = "webm" then return "mkv"
    if e = "mpd" or e = "dash" then return "dash"
    if e = "ism" then return "ism"
    return "hls"
end function

function Playback_DetectStreamFormat(url as String, fallbackFormat = "hls" as String) as String
    fb = LCase(fallbackFormat.Trim())
    if fb = "" or fb = "ts" or fb = "auto" then fb = "hls"
    if url = invalid or url = "" then return fb
    clean = url
    q = Instr(1, clean, "?")
    if q > 0 then clean = Left(clean, q - 1)
    lower = LCase(clean)
    if Right(lower, 5) = ".m3u8" then return "hls"
    if Right(lower, 4) = ".mp4" or Right(lower, 4) = ".m4v" or Right(lower, 4) = ".mov" then return "mp4"
    if Right(lower, 4) = ".mkv" then return "mkv"
    if Right(lower, 4) = ".mpd" then return "dash"
    if Right(lower, 4) = ".ism" then return "ism"
    if Right(lower, 3) = ".ts" then return "hls"
    return fb
end function

function Playback_BuildContentNode(item as Object, settings as Object, useHeaders = true as Boolean) as Object
    content = CreateObject("roSGNode", "ContentNode")
    streamUrl = ""
    if item.url <> invalid then streamUrl = item.url.ToStr().Trim()

    isLive = (item.mediaType = "live")
    fmt = "hls"
    if item.streamFormat <> invalid and item.streamFormat <> ""
        fmt = LCase(item.streamFormat.ToStr().Trim())
    end if
    if fmt = "" or fmt = "ts" or fmt = "auto"
        if isLive
            fmt = "hls"
        else
            fmt = Playback_DetectStreamFormat(streamUrl, "mp4")
        end if
    end if

    content.url = streamUrl
    content.title = item.title
    if item.description <> invalid then content.description = item.description
    if item.poster <> invalid and item.poster <> ""
        content.hdPosterUrl = item.poster
        content.sdPosterUrl = item.poster
    end if
    content.streamFormat = fmt
    content.live = isLive
    content.HttpCertificatesFile = "common:/certs/ca-bundle.crt"

    hdrList = []
    if item.customHost <> invalid and item.customHost.ToStr().Trim() <> ""
        hdrList.Push("Host: " + item.customHost.ToStr().Trim())
    end if
    if useHeaders
        ua = Config_ResolveUserAgent("")
        if settings <> invalid and settings.userAgent <> invalid
            ua = Config_ResolveUserAgent(settings.userAgent)
        end if
        hdrList.Push("User-Agent: " + ua)
    end if
    if hdrList.Count() > 0
        content.HttpHeaders = hdrList
    end if

    if not isLive and settings <> invalid and settings.resumePlayback = true
        if item.resumePosition <> invalid and item.resumePosition > 10
            content.playStart = item.resumePosition
        end if
    end if

    return content
end function

function Playback_FormatDuration(totalSeconds as Integer) as String
    if totalSeconds <= 0 then return "00:00"
    hrs = Int(totalSeconds / 3600)
    remSec = totalSeconds mod 3600
    mins = Int(remSec / 60)
    secs = remSec mod 60

    mStr = StrI(mins).Trim()
    if Len(mStr) = 1 then mStr = "0" + mStr
    sStr = StrI(secs).Trim()
    if Len(sStr) = 1 then sStr = "0" + sStr

    if hrs > 0
        hStr = StrI(hrs).Trim()
        if Len(hStr) = 1 then hStr = "0" + hStr
        return hStr + ":" + mStr + ":" + sStr
    end if
    return mStr + ":" + sStr
end function
