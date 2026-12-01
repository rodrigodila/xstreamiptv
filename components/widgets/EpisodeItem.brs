sub init()
    m.focusBorder = m.top.findNode("focusBorder")
    m.thumb = m.top.findNode("thumb")
    m.numLabel = m.top.findNode("numLabel")
    m.titleLabel = m.top.findNode("titleLabel")
    m.durLabel = m.top.findNode("durLabel")
    m.statusLabel = m.top.findNode("statusLabel")
end sub

sub onContentChange()
    item = m.top.itemContent
    if item = invalid then return

    if item.hasField("epNumText") then m.numLabel.text = item.epNumText
    m.titleLabel.text = item.title
    if item.hasField("durText") then m.durLabel.text = item.durText
    if item.hasField("statusText") then m.statusLabel.text = item.statusText

    if item.hdPosterUrl <> invalid and item.hdPosterUrl <> ""
        m.thumb.uri = item.hdPosterUrl
    else
        m.thumb.uri = "pkg:/images/placeholder_poster.png"
    end if
end sub

sub onFocusChange()
    focused = (m.top.listHasFocus and m.top.focusPercent > 0.5)
    m.focusBorder.visible = focused
end sub
