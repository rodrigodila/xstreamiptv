sub init()
    m.focusBorder = m.top.findNode("focusBorder")
    m.logo = m.top.findNode("logo")
    m.chNameLabel = m.top.findNode("chNameLabel")
    m.chNumLabel = m.top.findNode("chNumLabel")
    m.nowTimeLabel = m.top.findNode("nowTimeLabel")
    m.nowTitleLabel = m.top.findNode("nowTitleLabel")
    m.progressBar = m.top.findNode("progressBar")
    m.nextTimeLabel = m.top.findNode("nextTimeLabel")
    m.nextTitleLabel = m.top.findNode("nextTitleLabel")
end sub

sub onContentChange()
    item = m.top.itemContent
    if item = invalid then return

    m.chNameLabel.text = item.title
    if item.hasField("numText") then m.chNumLabel.text = "Canal " + item.numText
    if item.hdPosterUrl <> invalid and item.hdPosterUrl <> ""
        m.logo.uri = item.hdPosterUrl
    else
        m.logo.uri = "pkg:/images/placeholder_channel.png"
    end if

    if item.hasField("nowTime") and item.nowTime <> ""
        m.nowTimeLabel.text = "AGORA - " + item.nowTime
    else
        m.nowTimeLabel.text = "AGORA"
    end if
    if item.hasField("nowTitle")
        m.nowTitleLabel.text = item.nowTitle
    else
        m.nowTitleLabel.text = "Sem informacao"
    end if

    pct = 0.0
    if item.hasField("progress") then pct = item.progress
    if pct < 0 then pct = 0.0
    if pct > 1 then pct = 1.0
    m.progressBar.width = Int(596 * pct)

    if item.hasField("nextTime") and item.nextTime <> ""
        m.nextTimeLabel.text = "A SEGUIR - " + item.nextTime
    else
        m.nextTimeLabel.text = "A SEGUIR"
    end if
    if item.hasField("nextTitle")
        m.nextTitleLabel.text = item.nextTitle
    else
        m.nextTitleLabel.text = "-"
    end if
end sub

sub onFocusChange()
    focused = (m.top.listHasFocus and m.top.focusPercent > 0.5)
    m.focusBorder.visible = focused
end sub
