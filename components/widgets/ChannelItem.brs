sub init()
    m.bg = m.top.findNode("bg")
    m.focusBorder = m.top.findNode("focusBorder")
    m.playingBar = m.top.findNode("playingBar")
    m.numLabel = m.top.findNode("numLabel")
    m.logo = m.top.findNode("logo")
    m.titleLabel = m.top.findNode("titleLabel")
    m.epgLabel = m.top.findNode("epgLabel")
    m.favIcon = m.top.findNode("favIcon")
end sub

sub onContentChange()
    item = m.top.itemContent
    if item = invalid then return

    if m.observedNode <> invalid
        m.observedNode.unobserveField("isFavorite")
    end if
    m.observedNode = item
    if item.hasField("isFavorite")
        item.observeField("isFavorite", "onFavChanged")
    end if

    if item.hasField("numText")
        m.numLabel.text = item.numText
    else
        m.numLabel.text = ""
    end if
    m.titleLabel.text = item.title
    if item.description <> invalid and item.description <> ""
        m.epgLabel.text = item.description
    else
        m.epgLabel.text = "Ao vivo"
    end if

    if item.hdPosterUrl <> invalid and item.hdPosterUrl <> ""
        m.logo.uri = item.hdPosterUrl
    else
        m.logo.uri = "pkg:/images/placeholder_channel.png"
    end if

    onFavChanged()

    if item.hasField("isPlaying") and item.isPlaying = true
        m.playingBar.visible = true
    else
        m.playingBar.visible = false
    end if
end sub

sub onFavChanged()
    item = m.top.itemContent
    if item = invalid then return
    if item.hasField("isFavorite") and item.isFavorite = true
        m.favIcon.visible = true
    else
        m.favIcon.visible = false
    end if
end sub

sub onFocusChange()
    focused = (m.top.listHasFocus and m.top.focusPercent > 0.5)
    m.focusBorder.visible = focused
    if focused
        m.bg.opacity = 1.0
        m.titleLabel.color = "0xFFFFFFFF"
        m.epgLabel.color = "0x38BDF8FF"
    else
        m.bg.opacity = 0.7
        m.titleLabel.color = "0xF8FAFCFF"
        m.epgLabel.color = "0x94A3B8FF"
    end if
end sub
