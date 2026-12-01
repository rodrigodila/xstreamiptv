sub init()
    m.bg = m.top.findNode("bg")
    m.focusBorder = m.top.findNode("focusBorder")
    m.activeBar = m.top.findNode("activeBar")
    m.icon = m.top.findNode("icon")
    m.titleLabel = m.top.findNode("titleLabel")
    m.subLabel = m.top.findNode("subLabel")
end sub

sub onContentChange()
    item = m.top.itemContent
    if item = invalid then return
    m.titleLabel.text = item.title
    if item.description <> invalid
        m.subLabel.text = item.description
    end if
    if item.hdPosterUrl <> invalid and item.hdPosterUrl <> ""
        m.icon.uri = item.hdPosterUrl
    end if
    if item.hasField("isSelected") and item.isSelected = true
        m.activeBar.visible = true
    else
        m.activeBar.visible = false
    end if
end sub

sub onFocusChange()
    fp = m.top.focusPercent
    hasFocus = m.top.listHasFocus
    focused = (hasFocus and fp > 0.5)
    m.focusBorder.visible = focused
    if focused
        m.titleLabel.color = "0xFFFFFFFF"
        m.subLabel.color = "0xE0F2FEFF"
        m.bg.opacity = 0.0
    else
        m.titleLabel.color = "0xCBD5E1FF"
        m.subLabel.color = "0x64748BFF"
        m.bg.opacity = 0.35
    end if
end sub
