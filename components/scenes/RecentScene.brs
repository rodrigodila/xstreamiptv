sub init()
    m.top.focusable = true
    Config_Log("RecentScene", "init")
    m.btnClearBg = m.top.findNode("btnClearBg")
    m.btnBackBg = m.top.findNode("btnBackBg")
    m.recentList = m.top.findNode("recentList")
    m.emptyLbl = m.top.findNode("emptyLbl")

    m.recentList.observeField("itemSelected", "onItemSelected")
    m.focusZone = "list"
    m.topBtnIdx = 1
    m.items = []
end sub

function onShow(params as Object) as Boolean
    Config_Log("RecentScene", "onShow")
    loadHistory()
    if m.items.Count() > 0
        m.focusZone = "list"
        m.recentList.setFocus(true)
    else
        m.focusZone = "topbar"
        m.topBtnIdx = 1
        m.top.setFocus(true)
    end if
    updateTopButtons()
    return true
end function

function onHide() as Boolean
    Config_Log("RecentScene", "onHide")
    return true
end function

sub loadHistory()
    m.items = Storage_GetHistory()
    if m.items.Count() = 0
        m.recentList.content = invalid
        m.emptyLbl.visible = true
        return
    end if

    m.emptyLbl.visible = false
    root = CreateObject("roSGNode", "ContentNode")
    for each h in m.items
        node = root.createChild("ContentNode")
        node.title = h.title

        typeLbl = "TV ao Vivo"
        if h.mediaType = "movie" then typeLbl = "Filme"
        if h.mediaType = "episode" then typeLbl = "Serie • T" + h.seasonNum.ToStr() + "E" + h.episodeNum.ToStr()

        node.description = typeLbl
        if h.categoryName <> invalid and h.categoryName <> ""
            node.description = typeLbl + " • " + h.categoryName
        end if

        rText = "Assistir"
        if h.mediaType <> "live" and h.position <> invalid and h.position > 15
            rText = "Retomar " + Playback_FormatDuration(h.position)
        end if
        node.addFields({ rightText: rText, isActive: false })
    end for
    m.recentList.content = root
end sub

sub onItemSelected()
    idx = m.recentList.itemSelected
    if idx < 0 or idx >= m.items.Count() then return
    item = m.items[idx]
    m.top.eventOutput = { action: "play", item: item }
end sub

sub updateTopButtons()
    m.btnClearBg.uri = "pkg:/images/btn_normal.9.png"
    m.btnBackBg.uri = "pkg:/images/btn_normal.9.png"
    if m.focusZone = "topbar"
        if m.topBtnIdx = 0 then m.btnClearBg.uri = "pkg:/images/btn_focus.9.png"
        if m.topBtnIdx = 1 then m.btnBackBg.uri = "pkg:/images/btn_focus.9.png"
    end if
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false
    if not m.top.visible then return false
    Config_Log("RecentScene", "key=" + key)

    if key = "back"
        m.top.eventOutput = { action: "close" }
        return true
    end if

    if m.focusZone = "topbar"
        if key = "left" and m.topBtnIdx > 0
            m.topBtnIdx = 0
            updateTopButtons()
            return true
        else if key = "right" and m.topBtnIdx < 1
            m.topBtnIdx = 1
            updateTopButtons()
            return true
        else if key = "down" and m.items.Count() > 0
            m.focusZone = "list"
            m.recentList.setFocus(true)
            updateTopButtons()
            return true
        else if key = "OK"
            if m.topBtnIdx = 0
                Storage_ClearHistory()
                loadHistory()
                m.topBtnIdx = 1
                updateTopButtons()
            else
                m.top.eventOutput = { action: "close" }
            end if
            return true
        end if
        return true
    end if

    if m.focusZone = "list" and key = "up" and m.recentList.itemFocused = 0
        m.focusZone = "topbar"
        m.top.setFocus(true)
        updateTopButtons()
        return true
    end if

    return false
end function
