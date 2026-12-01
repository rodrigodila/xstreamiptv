# Arquitetura do Projeto

## Estrutura de Pastas

```text
Iptv/
├── manifest                          # Configuracoes do canal Roku (FHD, splash, icones)
├── source/                           # Modulos BrightScript puros
│   ├── main.brs                      # Ponto de entrada (roSGScreen + HomeScene)
│   ├── Config.brs                    # Tema visual, menu, configuracoes padrao e app info
│   ├── NetworkManager.brs            # Requisicoes HTTP/HTTPS (roUrlTransfer), validacao e sanitizacao
│   ├── StorageManager.brs            # Persistencia roRegistrySection (ofuscada) + cache tmp:/
│   ├── XtreamAPI.brs                 # Cliente Xtream Codes API
│   ├── M3UParser.brs                 # Parser M3U / M3U8 com suporte a tags EXTINF
│   ├── XMLTVParser.brs               # Parser XMLTV para EPG
│   └── PlaybackManager.brs           # Configuracao de ContentNode e formatos Roku
├── components/
│   ├── HomeScene.xml / .brs          # Cena raiz, dashboard inicial e pilha de navegacao
│   ├── tasks/
│   │   ├── SyncTask.xml / .brs       # Task assincrona para rede e parsing (Xtream/M3U/EPG)
│   │   └── CatalogTask.xml / .brs    # Task assincrona para paginacao, busca e EPG
│   ├── widgets/                      # Componentes reutilizaveis de lista e grade
│   │   ├── MenuItem.xml / .brs
│   │   ├── CategoryItem.xml / .brs
│   │   ├── ChannelItem.xml / .brs
│   │   ├── PosterCard.xml / .brs
│   │   ├── EPGRowItem.xml / .brs
│   │   ├── EpisodeItem.xml / .brs
│   │   └── ListOptionItem.xml / .brs
│   └── scenes/                       # Telas independentes do aplicativo
│       ├── LoginScene.xml / .brs
│       ├── LiveTVScene.xml / .brs
│       ├── ChannelPlayerScene.xml / .brs
│       ├── MoviesScene.xml / .brs
│       ├── SeriesScene.xml / .brs
│       ├── EpisodeScene.xml / .brs
│       ├── EPGScene.xml / .brs
│       ├── FavoritesScene.xml / .brs
│       ├── RecentScene.xml / .brs
│       ├── SearchScene.xml / .brs
│       ├── SettingsScene.xml / .brs
│       └── ProfileScene.xml / .brs
├── images/                           # Assets PNG e 9-patch (.9.png) FHD/HD
├── scripts/
│   └── build_zip.ps1                 # Script para gerar pacote ZIP de instalacao
└── docs/                             # Guias tecnicos de instalacao e publicacao
```

## Modelo de Threads e Desempenho

- **Render Thread (SceneGraph UI)**: Responsavel exclusivamente por renderizacao, animacoes e navegacao via controle remoto (`onKeyEvent`).
- **Task Threads (`SyncTask`, `CatalogTask`)**: Todas as chamadas HTTP (`roUrlTransfer`), downloads e interpretacoes de listas M3U/XMLTV/JSON ocorrem fora da thread de UI para evitar travamentos.
- **Armazenamento e Cache**:
  - `roRegistrySection` guarda apenas configuracoes, conexoes (com usuario/senha ofuscados por chave vinculada ao dispositivo via `GetChannelClientId()`), favoritos e historico recente compacto — respeitando o limite de registro do Roku OS.
  - `tmp:/` armazena o catalogo em cache JSON para paginacao rapida (`CatalogTask`) sem sobrecarregar a memoria RAM.
