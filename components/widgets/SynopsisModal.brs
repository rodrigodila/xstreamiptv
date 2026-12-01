sub init()
    m.top.focusable = true
    m.titleLbl = m.top.findNode("titleLbl")
    m.metaLbl = m.top.findNode("metaLbl")
    m.bodyScroll = m.top.findNode("bodyScroll")
end sub

sub openModal(params as Object)
    titleTxt = "Sinopse"
    metaTxt = ""
    bodyTxt = "Sinopse nao informada pelo servidor."
    if params <> invalid
        if params.title <> invalid and params.title <> "" then titleTxt = params.title.ToStr()
        if params.meta <> invalid then metaTxt = params.meta.ToStr()
        if params.body <> invalid and params.body.ToStr().Trim() <> ""
            bodyTxt = params.body.ToStr().Trim()
        end if
    end if
    m.titleLbl.text = titleTxt
    m.metaLbl.text = metaTxt
    m.bodyScroll.text = bodyTxt
    m.top.visible = true
    m.bodyScroll.setFocus(true)
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false
    if not m.top.visible then return false

    if key = "back" or key = "OK"
        m.top.visible = false
        m.top.closed = true
        return true
    end if

    return true
end function
