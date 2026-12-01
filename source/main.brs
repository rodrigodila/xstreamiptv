' =============================================================================
' main.brs - Ponto de entrada do aplicativo Roku SceneGraph
' =============================================================================

sub Main(args as Object)
    screen = CreateObject("roSGScreen")
    m.port = CreateObject("roMessagePort")
    screen.setMessagePort(m.port)

    scene = screen.CreateScene("HomeScene")
    screen.show()

    ' Inicializa estado global de forma segura
    m.global = screen.getGlobalNode()
    if not m.global.hasField("launchArgs")
        m.global.addFields({ launchArgs: args })
    end if
    if not m.global.hasField("appVersion")
        m.global.addFields({ appVersion: "1.0.0" })
    end if
    if not m.global.hasField("debugLastMsg")
        m.global.addFields({ debugLastMsg: "" })
    end if
    if not m.global.hasField("cacheSummaries")
        m.global.addFields({ cacheSummaries: {} })
    end if
    if not m.global.hasField("ipv4HostMap")
        m.global.addFields({ ipv4HostMap: {} })
    end if
    if not m.global.hasField("proxyHostMap")
        m.global.addFields({ proxyHostMap: {} })
    end if

    ' Garante foco inicial apos a exibicao da cena
    scene.callFunc("onAppShown")

    ' Sinaliza conclusao do carregamento da tela inicial
    scene.signalBeacon("AppLaunchComplete")

    while true
        msg = wait(0, m.port)
        msgType = type(msg)
        if msgType = "roSGScreenEvent"
            if msg.isScreenClosed()
                return
            end if
        end if
    end while
end sub
