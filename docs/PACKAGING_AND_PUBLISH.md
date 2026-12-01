# Empacotamento (.pkg) e Publicacao na Roku Channel Store

## 1. Requisitos Previos

- Conta ativa no **Roku Developer Dashboard** (`https://developer.roku.com`).
- Aplicativo devidamente instalado via sideload no dispositivo Roku (`http://<IP_DA_ROKU>`).

## 2. Gerar a Chave de Assinatura (Signing Key)

A chave de assinatura vincula seu pacote `.pkg` a sua conta de desenvolvedor Roku. **Guarde a senha e o ID da chave com seguranca**, pois atualizacoes futuras precisam da mesma chave.

1. Conecte via Telnet na porta `8080` do dispositivo Roku:
   ```powershell
   telnet <IP_DA_ROKU> 8080
   ```
2. Digite o comando:
   ```text
   genkey
   ```
3. O dispositivo gerara uma senha (`Password`) e um `DevID`. Guarde ambos.

> Caso ja possua uma chave `.pkg` anterior, utilize o menu **Utilities -> Rekey** no painel web da Roku (`http://<IP_DA_ROKU>`) enviando o `.pkg` antigo e a senha correspondente.

## 3. Gerar o Pacote Instalavel Assinado (`.pkg`)

1. Certifique-se de que `manifest` possui a versao correta (`major_version`, `minor_version`, `build_version`) e `bs_const=debug=false`.
2. Acesse `http://<IP_DA_ROKU>` no navegador e entre em **Packager** (menu superior).
3. Preencha:
   - **App Name / Version**: `XStream IPTV Player` / `1.0`
   - **Password**: a senha gerada pelo `genkey`
4. Clique em **Package**.
5. O Roku gerara um arquivo assinado `XStreamIPTV.pkg`. Clique no link exibido para baixar o `.pkg` para seu computador.

## 4. Testar com Static Analysis e Certificacao Roku

Antes de publicar:
- Utilize a ferramenta oficial **Roku Static Analysis** no portal de desenvolvedor ou via BrightScript/Roku plugin para validar regras de certificacao.
- Verifique que o canal inicializa rapidamente (`AppLaunchComplete` beacon enviado em `main.brs`), responde ao botao `Back` em todas as telas e trata erros de rede sem travar.

## 5. Publicacao na Roku Channel Store

1. Acesse `https://developer.roku.com/developer` -> **Manage My Channels** -> **Add Channel**.
2. Preencha as informacoes da loja:
   - Nome, descricao, categoria (**Movies & TV** ou **Entertainment**), classificacao etaria e URL da Politica de Privacidade.
   - Imagens promocionais exigidas pela loja (FHD 540x405 e screenshots em 1920x1080).
3. Em **Channel Package**, faca o upload do arquivo `.pkg` gerado na etapa 3.
4. Envie para certificacao (**Submit for Publishing**) ou gere um **Beta / Private Channel** (quando aplicavel ao seu plano de desenvolvedor) para testes finais antes da publicacao publica.
