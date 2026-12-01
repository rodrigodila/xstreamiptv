' =============================================================================
' XMLTVParser.brs - Leitor otimizado de arquivos EPG XMLTV
' =============================================================================

function XMLTV_ParseFromFile(filePath as String, offsetHours = 0 as Integer) as Object
    if not CreateObject("roFileSystem").Exists(filePath)
        return { ok: false, error: "Arquivo XMLTV nao encontrado." }
    end if

    xmlText = ReadAsciiFile(filePath)
    if xmlText = invalid or xmlText.Trim() = ""
        return { ok: false, error: "Arquivo XMLTV vazio." }
    end if

    return XMLTV_ParseText(xmlText, offsetHours)
end function

function XMLTV_ParseText(xmlText as String, offsetHours = 0 as Integer) as Object
    if xmlText = invalid or xmlText = ""
        return { ok: false, error: "Conteudo XMLTV vazio." }
    end if

    dtNow = CreateObject("roDateTime")
    nowSec = dtNow.AsSeconds()
    minTime = nowSec - 7200       ' -2 horas
    maxTime = nowSec + 129600     ' +36 horas
    offsetSec = offsetHours * 3600

    epgMap = {}
    progCount = 0
    scanPos = 1
    textLen = Len(xmlText)

    while scanPos <= textLen
        startIdx = Instr(scanPos, xmlText, "<programme ")
        if startIdx = 0 then exit while

        endTagIdx = Instr(startIdx, xmlText, "</programme>")
        if endTagIdx = 0 then exit while

        block = Mid(xmlText, startIdx, (endTagIdx + 12) - startIdx)
        scanPos = endTagIdx + 12

        ' Extrai atributos start, stop e channel da tag de abertura
        openEnd = Instr(1, block, ">")
        if openEnd > 0
            header = Left(block, openEnd)
            chId = XMLTV_ExtractAttr(header, "channel")
            startStr = XMLTV_ExtractAttr(header, "start")
            stopStr = XMLTV_ExtractAttr(header, "stop")

            if chId <> "" and startStr <> "" and stopStr <> ""
                startTs = XMLTV_ParseDateToEpoch(startStr) + offsetSec
                stopTs = XMLTV_ParseDateToEpoch(stopStr) + offsetSec

                ' Mantem apenas janela util para economizar memoria no Roku
                if stopTs >= minTime and startTs <= maxTime and stopTs > startTs
                    title = XMLTV_ExtractTagText(block, "title")
                    desc = XMLTV_ExtractTagText(block, "desc")
                    if title = "" then title = "Programa sem titulo"

                    if epgMap[chId] = invalid
                        epgMap[chId] = []
                    end if
                    if epgMap[chId].Count() < 24
                        epgMap[chId].Push({
                            title: title
                            description: desc
                            startTs: startTs
                            stopTs: stopTs
                        })
                        progCount = progCount + 1
                    end if
                end if
            end if
        end if
    end while

    return {
        ok: true
        epgMap: epgMap
        programmeCount: progCount
    }
end function

function XMLTV_ExtractAttr(header as String, attrName as String) as String
    target1 = attrName + "=" + Chr(34)
    p = Instr(1, header, target1)
    quoteChar = Chr(34)
    if p = 0
        target2 = attrName + "='"
        p = Instr(1, header, target2)
        quoteChar = "'"
        if p = 0 then return ""
        valStart = p + Len(target2)
    else
        valStart = p + Len(target1)
    end if
    valEnd = Instr(valStart, header, quoteChar)
    if valEnd = 0 then return ""
    return Mid(header, valStart, valEnd - valStart).Trim()
end function

function XMLTV_ExtractTagText(block as String, tagName as String) as String
    openStart = Instr(1, block, "<" + tagName)
    if openStart = 0 then return ""
    openEnd = Instr(openStart, block, ">")
    if openEnd = 0 then return ""
    closeStart = Instr(openEnd + 1, block, "</" + tagName + ">")
    if closeStart = 0 then return ""
    raw = Mid(block, openEnd + 1, closeStart - (openEnd + 1))
    return XMLTV_Unescape(raw).Trim()
end function

function XMLTV_Unescape(s as String) as String
    if s = "" then return ""
    return Config_DecodeBase64IfNeeded(s)
end function

function XMLTV_ParseDateToEpoch(xmlDate as String) as Integer
    clean = xmlDate.Trim()
    if Len(clean) < 14 then return 0

    yr = Mid(clean, 1, 4)
    mo = Mid(clean, 5, 2)
    dy = Mid(clean, 7, 2)
    hr = Mid(clean, 9, 2)
    mn = Mid(clean, 11, 2)
    sc = Mid(clean, 13, 2)

    iso = yr + "-" + mo + "-" + dy + "T" + hr + ":" + mn + ":" + sc + "Z"
    dt = CreateObject("roDateTime")
    dt.FromISO8601String(iso)
    utcSec = dt.AsSeconds()

    ' Ajusta fuso horario se presente (ex: -0300 ou +0200)
    rest = Mid(clean, 15).Trim()
    if Len(rest) >= 5
        signChar = Left(rest, 1)
        if signChar = "+" or signChar = "-"
            tzH = Val(Mid(rest, 2, 2))
            tzM = Val(Mid(rest, 4, 2))
            tzSec = Int((tzH * 3600) + (tzM * 60))
            if signChar = "-"
                utcSec = utcSec + tzSec
            else
                utcSec = utcSec - tzSec
            end if
        end if
    end if

    return utcSec
end function

function XMLTV_GetChannelPrograms(epgMap as Object, epgChannelId as String, nowSec = 0 as Integer) as Object
    result = {
        current: invalid
        upcoming: []
        progress: 0.0
    }
    if epgMap = invalid or epgChannelId = "" then return result
    list = epgMap[epgChannelId]
    if list = invalid or list.Count() = 0 then return result

    if nowSec = 0
        dt = CreateObject("roDateTime")
        nowSec = dt.AsSeconds()
    end if

    for each prog in list
        if prog.startTs <= nowSec and prog.stopTs > nowSec
            result.current = prog
            total = prog.stopTs - prog.startTs
            if total > 0
                pct = (nowSec - prog.startTs) / total
                if pct < 0 then pct = 0.0
                if pct > 1 then pct = 1.0
                result.progress = pct
            end if
        else if prog.startTs > nowSec
            if result.upcoming.Count() < 5
                result.upcoming.Push(prog)
            end if
        end if
    end for

    return result
end function

function XMLTV_FormatTimeHHMM(epochSec as Integer) as String
    if epochSec <= 0 then return "--:--"
    dt = CreateObject("roDateTime")
    dt.FromSeconds(epochSec)
    dt.ToLocalTime()
    h = StrI(dt.GetHours()).Trim()
    if Len(h) = 1 then h = "0" + h
    minStr = StrI(dt.GetMinutes()).Trim()
    if Len(minStr) = 1 then minStr = "0" + minStr
    return h + ":" + minStr
end function
