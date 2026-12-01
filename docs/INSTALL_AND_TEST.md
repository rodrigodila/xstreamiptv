# Instrucoes de Instalacao e Teste (Sideload)

## 1. Ativar o Modo Desenvolvedor na Roku TV

1. No controle remoto da sua Roku TV ou dispositivo Roku, pressione a sequencia:
   - **Home (3x)** -> **Cima (2x)** -> **Direita** -> **Esquerda** -> **Direita** -> **Esquerda** -> **Direita**
2. Anote o **Endereco IP** exibido na tela (ex.: `192.168.1.50`).
3. Selecione **Enable installer and restart**.
4. Leia e aceite os termos de desenvolvedor.
5. Defina uma **senha de desenvolvedor** (ex.: `1234`) — o usuario padrao e sempre `rokudev`.
6. O dispositivo ira reiniciar.

## 2. Gerar o Pacote `.zip` para Teste

No Windows (PowerShell), execute na pasta do projeto:

```powershell
.\scripts\build_zip.ps1
```

Isso gerara o arquivo `dist\XStreamIPTV-Roku.zip` contendo `manifest`, `source/`, `components/` e `images/`.

## 3. Instalar no Dispositivo Roku

1. Abra o navegador no computador (mesma rede Wi-Fi/cabo da Roku TV) e acesse:
   `http://<IP_DA_ROKU>` (ex.: `http://192.168.1.50`)
2. Faca login com:
   - **Username**: `rokudev`
   - **Password**: a senha definida no passo 1.
3. Em **Development Application Installer**, clique em **Upload**, selecione `dist\XStreamIPTV-Roku.zip` e clique em **Install**.
4. O aplicativo **XStream IPTV Player** abrira automaticamente na sua TV.

## 4. Depuracao de Logs em Tempo Real

Para acompanhar logs e erros de BrightScript/SceneGraph durante os testes:

```powershell
telnet <IP_DA_ROKU> 8085
```

> Nota: Por seguranca, o aplicativo mascara credenciais em URLs e nao imprime senhas nos logs.

## 5. Checklist de Testes Recomendados

- **Login Xtream Codes**: Testar autenticacao valida e invalida (mensagem de erro clara).
- **Login M3U / M3U8**: Testar URL M3U com tags `group-title`, `tvg-logo` e `tvg-id`.
- **TV ao Vivo**: Trocar categorias, buscar canal, marcar favorito com `*`, ocultar categoria com `*`, abrir tela cheia e trocar canais com `CIMA`/`BAIXO` ou OSD.
- **Player**: Testar pausa/play, faixas de audio/legenda (quando disponiveis no stream) e reconexao ao simular queda de rede.
- **VOD e Series**: Abrir detalhes do filme, iniciar/retomar reproducao, navegar temporadas e episodios e validar proximo episodio.
- **EPG**: Sincronizar XMLTV e conferir barra de progresso e horarios na tela `EPGScene`.
