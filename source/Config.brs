' =============================================================================
' Config.brs - Constantes globais, identidade visual e configuracoes padrao
' =============================================================================

function Config_GetTheme() as Object
    return {
        bgPrimary: "0x060B16FF"
        bgSecondary: "0x0B1324FF"
        bgCard: "0x111C33FF"
        bgElevated: "0x172542FF"
        accentBlue: "0x00A8FFFF"
        accentCyan: "0x00E5FFFF"
        accentDarkBlue: "0x0055C8FF"
        textPrimary: "0xF8FAFCFF"
        textSecondary: "0x94A3B8FF"
        textMuted: "0x64748BFF"
        success: "0x22C55EFF"
        warning: "0xF59E0BFF"
        danger: "0xEF4444FF"
        gold: "0xFACC15FF"
    }
end function

function Config_GetDefaultSettings() as Object
    return {
        liveStreamFormat: "m3u8"
        autoReconnect: true
        maxReconnectAttempts: 3
        resumePlayback: true
        autoNextEpisode: true
        showHiddenCategories: false
        hiddenCategories: {}
        customBannerUrl: ""
        epgOffsetHours: 0
        clockOffsetHours: 0
        userAgent: "VLC/3.0.20 LibVLC/3.0.20"
        pageSize: 60
    }
end function

function Config_GetAppInfo() as Object
    return {
        appName: "XStream IPTV Player"
        version: "1.0.0"
        platform: "Roku OS (BrightScript + SceneGraph)"
        description: "Player IPTV profissional para Roku TV com suporte a Xtream Codes API, listas M3U/M3U8, EPG XMLTV, VOD e Series."
        privacyPolicy: "PRIVACIDADE E SEGURANCA" + Chr(10) + Chr(10) + "1. Armazenamento Local: Suas credenciais IPTV, favoritos, historico e configuracoes sao armazenados exclusivamente na memoria local do seu dispositivo Roku de forma protegida." + Chr(10) + Chr(10) + "2. Sem Coleta de Dados: Este aplicativo nao envia, vende ou compartilha suas credenciais, listas ou habitos de visualizacao para servidores de terceiros." + Chr(10) + Chr(10) + "3. Conteudo: O XStream IPTV Player e apenas um reprodutor de midia e nao fornece nem hospeda qualquer conteudo audiovisual. O usuario e responsavel pelas listas e streams adicionados."
    }
end function

function Config_GetMenuItems() as Object
    return [
        { id: "live", title: "TV AO VIVO", icon: "pkg:/images/icon_live.png", subtitle: "Canais ao vivo" }
        { id: "movies", title: "FILMES", icon: "pkg:/images/icon_movies.png", subtitle: "Catalogo VOD" }
        { id: "series", title: "SERIES", icon: "pkg:/images/icon_series.png", subtitle: "Temporadas e episodios" }
        { id: "epg", title: "GUIA DE PROGRAMACAO (EPG)", icon: "pkg:/images/icon_epg.png", subtitle: "Grade de horarios" }
        { id: "favorites", title: "FAVORITOS", icon: "pkg:/images/icon_favorites.png", subtitle: "Seus itens salvos" }
        { id: "recent", title: "RECENTEMENTE ASSISTIDOS", icon: "pkg:/images/icon_recent.png", subtitle: "Historico de reproducao" }
        { id: "search", title: "PESQUISAR", icon: "pkg:/images/icon_search.png", subtitle: "Buscar em todo catalogo" }
        { id: "settings", title: "CONFIGURACOES", icon: "pkg:/images/icon_settings.png", subtitle: "Listas, player e sistema" }
        { id: "profile", title: "PERFIL / CONTA", icon: "pkg:/images/icon_profile.png", subtitle: "Dados da assinatura" }
    ]
end function

function Config_Join(arr as Object, sep as String) as String
    if arr = invalid or arr.Count() = 0 then return ""
    out = ""
    for i = 0 to arr.Count() - 1
        if i > 0 then out = out + sep
        out = out + arr[i].ToStr()
    end for
    return out
end function

function Config_ResolveUserAgent(ua = "" as Dynamic) as String
    if ua <> invalid
        s = ua.ToStr().Trim()
        if s <> "" and s <> "XStreamIPTV-Roku/1.0"
            return s
        end if
    end if
    return "VLC/3.0.20 LibVLC/3.0.20"
end function

function Config_ParseDecimalInt(s as String) as Integer
    if s = "" then return -1
    numVal = 0
    for idx = 1 to Len(s)
        c = Asc(Mid(s, idx, 1))
        if c < 48 or c > 57 then return -1
        numVal = numVal * 10 + (c - 48)
        if numVal > 1114111 then return -1
    end for
    return numVal
end function

function Config_ParseHexInt(s as String) as Integer
    if s = "" then return -1
    numVal = 0
    for idx = 1 to Len(s)
        c = Asc(Mid(s, idx, 1))
        d = -1
        if c >= 48 and c <= 57
            d = c - 48
        else if c >= 65 and c <= 70
            d = c - 55
        else if c >= 97 and c <= 102
            d = c - 87
        else
            return -1
        end if
        numVal = numVal * 16 + d
        if numVal > 1114111 then return -1
    end for
    return numVal
end function

function Config_DecodeNumericEntities(s as String) as String
    if Instr(1, s, "&#") = 0 then return s
    out = ""
    cursor = 1
    totalLen = Len(s)
    while cursor <= totalLen
        foundAt = Instr(cursor, s, "&#")
        if foundAt = 0
            out = out + Mid(s, cursor)
            exit while
        end if
        if foundAt > cursor
            out = out + Mid(s, cursor, foundAt - cursor)
        end if
        semiAt = Instr(foundAt + 2, s, ";")
        if semiAt > 0 and (semiAt - foundAt) <= 10
            token = Mid(s, foundAt + 2, semiAt - (foundAt + 2))
            code = -1
            if Left(token, 1) = "x" or Left(token, 1) = "X"
                code = Config_ParseHexInt(Mid(token, 2))
            else
                code = Config_ParseDecimalInt(token)
            end if
            if (code >= 32 and code <> 127 and code <= 1114111) or code = 9 or code = 10 or code = 13
                if code = 9 or code = 10 or code = 13
                    out = out + " "
                else
                    out = out + Chr(code)
                end if
                cursor = semiAt + 1
            else
                out = out + "&#"
                cursor = foundAt + 2
            end if
        else
            out = out + "&#"
            cursor = foundAt + 2
        end if
    end while
    return out
end function

function Config_UnescapeEntities(s as Dynamic) as String
    if s = invalid then return ""
    out = s.ToStr()
    if out = "" then return ""
    if Instr(1, out, "<") > 0
        out = out.Replace("<![CDATA[", "").Replace("]]>", "")
        out = out.Replace("<br>", " ").Replace("<br/>", " ").Replace("<br />", " ")
        out = out.Replace("<p>", "").Replace("</p>", " ")
        out = out.Replace("<b>", "").Replace("</b>", "")
        out = out.Replace("<i>", "").Replace("</i>", "")
    end if
    if Instr(1, out, "&") = 0 then return out

    for pass = 1 to 2
        prevOut = out
        out = out.Replace("&quot;", Chr(34))
        out = out.Replace("&apos;", "'")
        out = out.Replace("&#39;", "'")
        out = out.Replace("&#039;", "'")
        out = out.Replace("&lt;", "<")
        out = out.Replace("&gt;", ">")
        out = out.Replace("&nbsp;", " ")
        out = out.Replace("&ndash;", "-")
        out = out.Replace("&mdash;", "-")
        out = out.Replace("&lsquo;", "'")
        out = out.Replace("&rsquo;", "'")
        out = out.Replace("&ldquo;", Chr(34))
        out = out.Replace("&rdquo;", Chr(34))
        out = out.Replace("&hellip;", "...")
        out = out.Replace("&bull;", "-")
        out = out.Replace("&aacute;", Chr(225)).Replace("&Aacute;", Chr(193))
        out = out.Replace("&agrave;", Chr(224)).Replace("&Agrave;", Chr(192))
        out = out.Replace("&acirc;", Chr(226)).Replace("&Acirc;", Chr(194))
        out = out.Replace("&atilde;", Chr(227)).Replace("&Atilde;", Chr(195))
        out = out.Replace("&eacute;", Chr(233)).Replace("&Eacute;", Chr(201))
        out = out.Replace("&ecirc;", Chr(234)).Replace("&Ecirc;", Chr(202))
        out = out.Replace("&iacute;", Chr(237)).Replace("&Iacute;", Chr(205))
        out = out.Replace("&oacute;", Chr(243)).Replace("&Oacute;", Chr(211))
        out = out.Replace("&ocirc;", Chr(244)).Replace("&Ocirc;", Chr(212))
        out = out.Replace("&otilde;", Chr(245)).Replace("&Otilde;", Chr(213))
        out = out.Replace("&uacute;", Chr(250)).Replace("&Uacute;", Chr(218))
        out = out.Replace("&uuml;", Chr(252)).Replace("&Uuml;", Chr(220))
        out = out.Replace("&ccedil;", Chr(231)).Replace("&Ccedil;", Chr(199))
        out = out.Replace("&ntilde;", Chr(241)).Replace("&Ntilde;", Chr(209))
        out = Config_DecodeNumericEntities(out)
        out = out.Replace("&amp;", "&")
        if out = prevOut then exit for
    end for
    return out
end function

function Config_TryDecodeBase64Once(val as String, requireStrongMarker as Boolean) as Object
    raw = val
    trimmed = raw.Trim()
    cleaned = trimmed.Replace(Chr(13), "").Replace(Chr(10), "")
    cleanedLen = Len(cleaned)
    if cleanedLen < 4 then return { decoded: false, text: raw, strong: false }
    if Instr(1, cleaned, " ") > 0 or Instr(1, cleaned, Chr(9)) > 0
        return { decoded: false, text: raw, strong: false }
    end if

    hasMarker = false
    padCount = 0
    for idx = 1 to cleanedLen
        c = Asc(Mid(cleaned, idx, 1))
        if c = 61 ' =
            padCount = padCount + 1
            hasMarker = true
            if padCount > 2 then return { decoded: false, text: raw, strong: false }
        else if padCount > 0
            return { decoded: false, text: raw, strong: false }
        else if (c >= 65 and c <= 90) or (c >= 97 and c <= 122)
            ' A-Z, a-z
        else if (c >= 48 and c <= 57) or c = 43 or c = 47
            hasMarker = true
        else
            return { decoded: false, text: raw, strong: false }
        end if
    end for

    if requireStrongMarker and not hasMarker
        return { decoded: false, text: raw, strong: false }
    end if

    modLen = cleanedLen mod 4
    if modLen = 1 then return { decoded: false, text: raw, strong: false }
    padded = cleaned
    if modLen = 2
        if not hasMarker then return { decoded: false, text: raw, strong: false }
        padded = cleaned + "=="
    else if modLen = 3
        if not hasMarker then return { decoded: false, text: raw, strong: false }
        padded = cleaned + "="
    end if

    ba = CreateObject("roByteArray")
    ba.FromBase64String(padded)
    cnt = ba.Count()
    if cnt = 0 then return { decoded: false, text: raw, strong: false }

    ' Valida integridade UTF-8 e caracteres legiveis nos bytes decodificados
    isValidUtf8 = true
    asciiWordCount = 0
    asciiSafePunct = 0
    asciiWeirdCount = 0
    utf8MultiCount = 0
    i = 0
    while i < cnt
        b = ba[i]
        if b = 0 or (b < 32 and b <> 9 and b <> 10 and b <> 13) or b = 127
            return { decoded: false, text: raw, strong: false }
        else if b >= 32 and b <= 126
            if b = 32 or (b >= 48 and b <= 57) or (b >= 65 and b <= 90) or (b >= 97 and b <= 122)
                asciiWordCount = asciiWordCount + 1
            else if Instr(1, ".,:;!?-_()'+" + Chr(34) + "/&%#[]*", Chr(b)) > 0
                asciiSafePunct = asciiSafePunct + 1
            else
                asciiWeirdCount = asciiWeirdCount + 1
            end if
            i = i + 1
        else if b >= 194 and b <= 223
            if i + 1 >= cnt
                isValidUtf8 = false
                exit while
            end if
            b2 = ba[i + 1]
            if b2 < 128 or b2 > 191 or (b = 194 and b2 < 160)
                isValidUtf8 = false
                exit while
            end if
            utf8MultiCount = utf8MultiCount + 1
            i = i + 2
        else if b >= 224 and b <= 239
            if i + 2 >= cnt
                isValidUtf8 = false
                exit while
            end if
            b2 = ba[i + 1]
            b3 = ba[i + 2]
            if b2 < 128 or b2 > 191 or b3 < 128 or b3 > 191
                isValidUtf8 = false
                exit while
            end if
            if (b = 224 and b2 < 160) or (b = 237 and b2 > 159)
                isValidUtf8 = false
                exit while
            end if
            utf8MultiCount = utf8MultiCount + 1
            i = i + 3
        else if b >= 240 and b <= 244
            if i + 3 >= cnt
                isValidUtf8 = false
                exit while
            end if
            b2 = ba[i + 1]
            b3 = ba[i + 2]
            b4 = ba[i + 3]
            if b2 < 128 or b2 > 191 or b3 < 128 or b3 > 191 or b4 < 128 or b4 > 191
                isValidUtf8 = false
                exit while
            end if
            utf8MultiCount = utf8MultiCount + 1
            i = i + 4
        else
            isValidUtf8 = false
            exit while
        end if
    end while

    if isValidUtf8
        if not hasMarker
            if asciiWeirdCount > 0 then return { decoded: false, text: raw, strong: false }
            if cleanedLen <= 8 and Instr(1, ba.ToAsciiString(), " ") = 0 and utf8MultiCount = 0
                return { decoded: false, text: raw, strong: false }
            end if
        end if
        decodedStr = ba.ToAsciiString()
        if decodedStr <> ""
            return { decoded: true, text: decodedStr, strong: hasMarker }
        end if
    else if hasMarker
        ' Fallback seguro para paineis Xtream antigos em ISO-8859-1 (Latin-1)
        latinOut = ""
        latinWord = 0
        for j = 0 to cnt - 1
            b = ba[j]
            if b = 0 or (b < 32 and b <> 9 and b <> 10 and b <> 13) or (b >= 127 and b <= 159)
                return { decoded: false, text: raw, strong: false }
            end if
            if b = 9 or b = 10 or b = 13
                latinOut = latinOut + " "
            else
                latinOut = latinOut + Chr(b)
            end if
            if b = 32 or (b >= 48 and b <= 57) or (b >= 65 and b <= 90) or (b >= 97 and b <= 122) or b >= 192
                latinWord = latinWord + 1
            end if
        end for
        if latinWord * 10 >= cnt * 6 and latinOut <> ""
            return { decoded: true, text: latinOut, strong: true }
        end if
    end if

    return { decoded: false, text: raw, strong: false }
end function

function Config_DecodeBase64IfNeeded(val as Dynamic) as String
    if val = invalid then return ""
    cur = val.ToStr()
    if cur = "" then return ""

    r1 = Config_TryDecodeBase64Once(cur, false)
    if r1.decoded
        cur = r1.text
        if r1.strong
            r2 = Config_TryDecodeBase64Once(cur, true)
            if r2.decoded then cur = r2.text
        end if
    end if

    return Config_UnescapeEntities(cur)
end function

function Config_GetClockParts(settings = invalid as Dynamic) as Object
    dt = CreateObject("roDateTime")
    dt.Mark()
    offsetHours = 0
    if settings <> invalid and settings.clockOffsetHours <> invalid
        offsetHours = settings.clockOffsetHours
    end if
    if offsetHours <> 0
        dt.FromSeconds(dt.AsSeconds() + (offsetHours * 3600))
    end if
    dt.ToLocalTime()

    tzMin = dt.GetTimeZoneOffset()
    dayStr = StrI(dt.GetDayOfMonth()).Trim()
    if Len(dayStr) = 1 then dayStr = "0" + dayStr
    monStr = StrI(dt.GetMonth()).Trim()
    if Len(monStr) = 1 then monStr = "0" + monStr
    yrStr = StrI(dt.GetYear()).Trim()
    hrStr = StrI(dt.GetHours()).Trim()
    if Len(hrStr) = 1 then hrStr = "0" + hrStr
    mnStr = StrI(dt.GetMinutes()).Trim()
    if Len(mnStr) = 1 then mnStr = "0" + mnStr

    dateText = dayStr + "/" + monStr + "/" + yrStr
    timeText = hrStr + ":" + mnStr
    return {
        dateText: dateText
        timeText: timeText
        fullText: dateText + " - " + timeText
        tzMin: tzMin
        offsetHours: offsetHours
    }
end function

sub Config_Log(tag as String, msg as String)
    dt = CreateObject("roDateTime")
    dt.Mark()
    dt.ToLocalTime()
    hh = StrI(dt.GetHours()).Trim()
    if Len(hh) = 1 then hh = "0" + hh
    mm = StrI(dt.GetMinutes()).Trim()
    if Len(mm) = 1 then mm = "0" + mm
    ss = StrI(dt.GetSeconds()).Trim()
    if Len(ss) = 1 then ss = "0" + ss
    line = "[" + hh + ":" + mm + ":" + ss + "][" + tag + "] " + msg
    print line
    if m <> invalid and m.global <> invalid and m.global.hasField("debugLastMsg")
        m.global.debugLastMsg = line
    end if
end sub
