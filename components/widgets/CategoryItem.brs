sub init()
    m.bg = m.top.findNode("bg")
    m.focusBorder = m.top.findNode("focusBorder")
    m.selectedBar = m.top.findNode("selectedBar")
    m.titleLabel = m.top.findNode("titleLabel")
    m.badgeLabel = m.top.findNode("badgeLabel")
end sub

sub onContentChange()
    item = m.top.itemContent
    if item = invalid then return
    m.titleLabel.text = item.title
    if item.hasField("countText")
        m.badgeLabel.text = item.countText
    else
        m.badgeLabel.text = ""
    end if
    if item.hasField("isActive") and item.isActive = true
        m.selectedBar.visible = true
    else
        m.selectedBar.visible = false
    end if
end sub

sub onFocusChange()
    focused = (m.top.listHasFocus and m.top.focusPercent > 0.5)
    m.focusBorder.visible = focused
    if focused
        m.titleLabel.color = "0xFFFFFFFF"
        m.badgeLabel.color = "0xBAE6FDFF"
    else
        m.titleLabel.color = "0xCBD5E1FF"
        m.badgeLabel.color = "0x64748BFF"
    end if
end sub
