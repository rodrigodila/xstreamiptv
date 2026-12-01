sub init()
    m.top.focusable = true
    Config_Log("FavoritesScene", "init")
    m.tabBgs = [
        m.top.findNode("tab0Bg")
        m.top.findNode("tab1Bg")
        m.top.findNode("tab2Bg")
        m.top.findNode("tab3Bg")
        m.top.findNode("btnBackBg")
    ]
    m.favGrid = m.top.findNode("favGrid")
    m.emptyLbl = m.top.findNode("emptyLbl")

    m.favGrid.observeField("itemSelected", "onFavSelected")

    m.filterIdx = 0
    m.topFocusIdx = 0
    m.focusZone = "grid"
    m.items = []
end sub

function onShow(params as Object) as Boolean
    Config_Log("FavoritesScene", "onShow")
    loadFavorites()
    if m.items.Count() > 0
        m.focusZone = "grid"
        m.favGrid.setFocus(true)
    else
        m.focusZone = "topbar"
        m.topFocusIdx = 4
        m.top.setFocus(true)
    end if
    updateTopButtons()
    return true
end function

function onHide() as Boolean
    Config_Log("FavoritesScene", "onHide")
    return true
end function

sub loadFavorites()
    allFavs = Storage_GetFavorites()
    types = ["all", "live", "movie", "series"]
    targetType = types[m.filterIdx]

    m.items = []
    root = CreateObject("roSGNode", "ContentNode")

    for each f in allFavs
        if targetType = "all" or f.mediaType = targetType
            m.items.Push(f)
            node = root.createChild("ContentNode")
            node.title = f.title
            node.hdPosterUrl = f.poster
            badge = "TV"
            if f.mediaType = "movie" then badge = "FILME"
            if f.mediaType = "series" then badge = "SERIE"
            node.addFields({ ratingText: badge, isFavorite: true })
        end if
    end for

    if m.items.Count() = 0
        m.favGrid.content = invalid
        m.emptyLbl.visible = true
    else
        m.emptyLbl.visible = false
        m.favGrid.content = root
    end if
end sub

sub onFavSelected()
    idx = m.favGrid.itemSelected
    if idx < 0 or idx >= m.items.Count() then return
    item = m.items[idx]
    if item.mediaType = "series" or item.mediaType = "movie"
        m.top.eventOutput = { action: "open_detail", item: item }
    else
        m.top.eventOutput = { action: "play", item: item }
    end if
end sub

sub updateTopButtons()
    for i = 0 to 4
        if i = m.filterIdx and i < 4
            m.tabBgs[i].uri = "pkg:/images/btn_focus.9.png"
        else
            m.tabBgs[i].uri = "pkg:/images/btn_normal.9.png"
        end if
    end for
    if m.focusZone = "topbar"
        m.tabBgs[m.topFocusIdx].uri = "pkg:/images/card_focus.9.png"
    end if
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false
    if not m.top.visible then return false
    Config_Log("FavoritesScene", "key=" + key)

    if key = "back"
        m.top.eventOutput = { action: "close" }
        return true
    end if

    if key = "options" and m.focusZone = "grid"
        idx = m.favGrid.itemFocused
        if idx >= 0 and idx < m.items.Count()
            Storage_ToggleFavorite(m.items[idx])
            loadFavorites()
            if m.items.Count() = 0
                m.focusZone = "topbar"
                m.topFocusIdx = 4
                m.top.setFocus(true)
                updateTopButtons()
            end if
            return true
        end if
    end if

    if m.focusZone = "topbar"
        if key = "left" and m.topFocusIdx > 0
            m.topFocusIdx = m.topFocusIdx - 1
            updateTopButtons()
            return true
        else if key = "right" and m.topFocusIdx < 4
            m.topFocusIdx = m.topFocusIdx + 1
            updateTopButtons()
            return true
        else if key = "down" and m.items.Count() > 0
            m.focusZone = "grid"
            m.favGrid.setFocus(true)
            updateTopButtons()
            return true
        else if key = "OK"
            if m.topFocusIdx = 4
                m.top.eventOutput = { action: "close" }
            else
                m.filterIdx = m.topFocusIdx
                loadFavorites()
                updateTopButtons()
            end if
            return true
        end if
        return true
    end if

    if m.focusZone = "grid" and key = "up" and m.favGrid.itemFocused < 6
        m.focusZone = "topbar"
        m.top.setFocus(true)
        updateTopButtons()
        return true
    end if

    return false
end function
