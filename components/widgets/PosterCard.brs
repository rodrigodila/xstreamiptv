sub init()
    m.cardRoot = m.top.findNode("cardRoot")
    m.posterImg = m.top.findNode("posterImg")
    m.ratingBg = m.top.findNode("ratingBg")
    m.ratingLabel = m.top.findNode("ratingLabel")
    m.favIcon = m.top.findNode("favIcon")
    m.titleLabel = m.top.findNode("titleLabel")
    m.focusBorder = m.top.findNode("focusBorder")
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

    m.titleLabel.text = item.title
    if item.hdPosterUrl <> invalid and item.hdPosterUrl <> ""
        m.posterImg.uri = item.hdPosterUrl
    else
        m.posterImg.uri = "pkg:/images/placeholder_poster.png"
    end if

    if item.hasField("ratingText") and item.ratingText <> "" and item.ratingText <> "0"
        m.ratingBg.visible = true
        m.ratingLabel.visible = true
        m.ratingLabel.text = item.ratingText
    else
        m.ratingBg.visible = false
        m.ratingLabel.visible = false
    end if

    onFavChanged()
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
    fp = m.top.focusPercent
    hasFocus = m.top.gridHasFocus
    focused = (hasFocus and fp > 0.5)
    m.focusBorder.visible = focused
    if hasFocus
        sc = 1.0 + (0.04 * fp)
        m.cardRoot.scale = [sc, sc]
    else
        m.cardRoot.scale = [1.0, 1.0]
    end if
    if focused
        m.titleLabel.color = "0xFFFFFFFF"
    else
        m.titleLabel.color = "0xCBD5E1FF"
    end if
end sub
