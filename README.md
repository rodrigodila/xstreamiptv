# XStream IPTV Player para Roku TV

Cliente IPTV de alto desempenho desenvolvido nativamente em **BrightScript** e **SceneGraph** para dispositivos **Roku TV / Roku OS**. Inspirado na interface moderna e intuitiva do **XCIPTV Player**, oferece navegação fluida e suporte completo a transmissões ao vivo e conteúdo sob demanda.

## Principais Funcionalidades

- **Tela Inicial Dinâmica (`HomeScene`)**: Menu lateral com 9 seções, banner personalizável, relógio em tempo real, indicador de status da conexão, atalhos rápidos (TV ao Vivo, Filmes, Séries) e retomada instantânea do último canal assistido.
- **Autenticação Flexível e Multi-contas (`LoginScene`)**:
  - **Xtream Codes API**: Integração completa via `player_api.php` com carregamento de categorias, TV ao Vivo, Filmes (VOD), Séries (temporadas e episódios) e EPG.
  - **Suporte M3U / M3U8**: Parser nativo para `#EXTM3U` e `#EXTINF`, extraindo metadados (`tvg-id`, `tvg-name`, `tvg-logo`, `group-title`) com detecção automática de guia de programação (`url-tvg` / `x-tvg-url`).
  - **Gerenciador de Perfis**: Armazenamento local seguro de múltiplas contas com alternância rápida entre servidores.
- **TV ao Vivo Otimizada (`LiveTVScene`)**: Navegação por categorias, busca instantânea, gerenciamento de favoritos e visibilidade de grupos (via tecla `*`), histórico recente, paginação sob demanda para listas extensas e exibição de programação atual/próxima.
- **Player Nativo Robusto (`ChannelPlayerScene` + `PlaybackManager`)**: Construído sobre o componente nativo `Video` do Roku OS, com suporte a HLS (`.m3u8`), MP4, MKV e DASH. Inclui controle de faixas de áudio e legendas, gestão inteligente de buffer, retomada de reprodução e reconexão automática em quedas de sinal.
- **Catálogo de Filmes VOD (`MoviesScene`)**: Grade visual de pôsteres organizada por categorias, busca rápida, ficha técnica completa (sinopse, ano, gênero, duração e classificação indicativa), favoritos e retomada de onde parou.
- **Séries e Maratonas (`SeriesScene` & `EpisodeScene`)**: Catálogo detalhado com capas e banners, organização por temporadas e episódios numerados, controle de progresso assistido e reprodução contínua (*auto-play* do próximo episódio).
- **Guia Eletrônico de Programação (`EPGScene` + `XMLTVParser`)**: Grade interativa com programação atual e futura, barra de progresso em tempo real, sinopses detalhadas e sincronização via XMLTV.
- **Navegação Unificada (`FavoritesScene`, `RecentScene`, `SearchScene`)**: Acesso centralizado a conteúdos favoritos, histórico de reprodução e busca global em todo o catálogo.
- **Configurações e Personalização (`SettingsScene`, `ProfileScene`)**: Administração de conexões, sincronização manual de playlists e EPG, preferências do player, customização de banners e informações legais/privacidade.

## Documentação

- [Arquitetura do Projeto](docs/ARCHITECTURE.md)
- [Instalação e Testes no Roku TV](docs/INSTALL_AND_TEST.md)
- [Empacotamento (.pkg) e Publicação na Roku Channel Store](docs/PACKAGING_AND_PUBLISH.md)

## Feramentas Utilizadas 
- **Antigravity com Gemini Pro**

## PRIVACIDADE E SEGURANÇA 

- **1. Armazenamento Local**: Suas credênciais IPTV, favoritos, historico e configurações são armazenados exclusivamente na memoria local do seu dispositivo Roku de forma protegida. 
- **2. Sem Coleta de Dados**: Este aplicativo não envia, vende ou compartilha suas credênciais, listas ou habitos de visualização para servidores de terceiros. 
- **3. Conteúdo**: O XStream IPTV Player e apenas um reprodutor de midia e não fornece nem hospeda qualquer conteúdo audiovisual. O usuário e responsavel pelas listas e streams adicionados.


![Screenshot](docs/screenshot.jpg)