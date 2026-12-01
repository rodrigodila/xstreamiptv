sub init()
    m.focusBorder = m.top.findNode("focusBorder")
    m.activeBar = m.top.findNode("activeBar")
    m.titleLabel = m.top.findNode("titleLabel")
    m.subLabel = m.top.findNode("subLabel")
    m.rightLabel = m.top.findNode("rightLabel")
end sub

sub onContentChange()
    item = m.top.itemContent
    if item = invalid then return
    m.titleLabel.text = item.title
    if item.description <> invalid
        m.subLabel.text = item.description
    else
        m.subLabel.text = ""
    end if
    if item.hasField("rightText")
        m.rightLabel.text = item.rightText
    else
        m.rightLabel.text = ""
    end if
    if item.hasField("isActive") and item.isActive = true
        m.activeBar.visible = true
    else
        m.activeBar.visible = false
    end if
end sub

sub onFocusChange()
    focused = (m.top.listHasFocus and m.top.focusPercent > 0.5)
    m.focusBorder.visible = focused
    if focused
        m.titleLabel.color = "0xFFFFFFFF"
    else
        m.titleLabel.color = "0xE2E8F0FF"
    end if
end sub
