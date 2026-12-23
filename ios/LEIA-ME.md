# App iOS da Orange (SwiftUI)

Reescrita do app que se perdeu com o MacBook, a partir dos prints. iOS 17+, SwiftUI + `@Observable`, sem dependências externas.

## Testar no seu iPhone sem Mac (Windows + xtool)
O xtool compila e instala o app a partir do Windows (pelo WSL). Você precisa: Windows 10/11, iPhone com cabo USB e um Apple ID (o gratuito serve; o app instalado assim vence em 7 dias e é só rodar de novo).

1. **WSL**: no PowerShell como administrador, `wsl --install -d Ubuntu`, reinicie e crie seu usuário do Ubuntu.
2. **USB para o WSL**: instale o usbipd-win (`winget install usbipd`). Com o iPhone ligado no cabo: `usbipd list`, depois `usbipd bind --busid <id do iPhone>` e `usbipd attach --wsl --busid <id>`. Se aparecer `AFCClient.Error.muxError`, siga o atalho pelo iTunes descrito na issue #19 do xtool.
3. **No Ubuntu**: instale o Swift 6.4 (swift.org/install/linux) e `sudo apt-get install usbmuxd libimobiledevice-utils`. Com o iPhone conectado, `ideviceinfo` deve mostrar o nome dele.
4. **Xcode.xip**: baixe o Xcode 27.1 em developer.apple.com/download/all no navegador (pede login da Apple; só você pode fazer). O xtool só usa o SDK de dentro dele.
5. **xtool**:
   ```bash
   curl -fL "https://github.com/xtool-org/xtool/releases/latest/download/xtool-$(uname -m).AppImage" -o xtool
   chmod +x xtool && sudo mv xtool /usr/local/bin/
   xtool setup   # escolha 1 (Password) se não tiver a conta paga; depois informe o caminho do Xcode.xip
   ```
6. **Rodar o app**: copie a pasta `codigo/ios` para o Ubuntu, entre nela e rode `xtool dev`. Na primeira vez o iPhone pede **Confiar** e o **Modo de desenvolvedor** (Ajustes › Privacidade e Segurança); aceite e rode `xtool dev` de novo.
7. No iPhone: Ajustes › Geral › VPN e Gerenciamento de Dispositivos › confiar no seu Apple ID. Abra o app Orange.

Sem servidor no ar, toque em "Só quero ver o app (demonstração)" na tela do celular e entre com (61) 98765-4321 e código 123456. Para o modo adm: (61) 90000-0001.
O xtool usa `Package.swift` + `xtool.yml` (já prontos nesta pasta). As imagens e fontes ficam soltas em `Resources/` porque o xtool não compila Asset Catalogs.

## Como abrir num Mac (Xcode 16 ou mais novo)
1. `brew install xcodegen`
2. Nesta pasta: `xcodegen generate` (cria `OrangeApp.xcodeproj` a partir do `project.yml`)
3. Abra o projeto, escolha um iPhone no simulador e rode.
4. Sem servidor? Em *Product › Scheme › Edit Scheme › Arguments* adicione `-demo` (dados de exemplo, código 123456). Também dá para ligar em Conta › Desenvolvedor.
   `-demo -screen carteira` abre direto numa tela (inicio, mapa, carteira, plano, assinatura, suporte, perfil, onboarding).

**Compilado e testado** num Mac da nuvem do GitHub (Xcode, simulador iPhone): build sem erros, 5 testes de unidade e o teste de interface que percorre o app (`OrangeAppUITests/TourUITests.swift`) passaram. A instalação pelo xtool não foi testada por nós (exige o Xcode.xip baixado com o seu Apple ID).

## Pastas
```
OrangeApp/
  App/            entrada, RootView (decide cliente × adm pelo role), abas e barra flutuante
  Core/Config/    AppConfig (URL da API, modo demo) e Copy (TODOS os textos de marketing)
  Core/Design/    Theme (cores, fontes, dinheiro, datas) e Components (botões, cartões, linhas)
  Core/Network/   APIClient (único), Endpoints+Customer, Endpoints+Admin, DemoBackend
  Core/Session/   SessionStore (login e usuário), AppData (dados das abas), Keychain
  Core/Models/    modelos iguais ao contrato da API v1 (backend/API-CONTRATO.md)
  Features/       uma pasta por área: Onboarding, Auth, Home, Map, Wallet, Plan, Founders, Support, Profile, Admin
  Resources/      fontes (Archivo Black, Fraunces Black), Assets (logo, garrafa, ícone)
OrangeAppTests/   testes de formatação, erros da API e modelos
OrangeAppUITests/ teste que percorre o app inteiro (usado para gravar o vídeo)
Package.swift, xtool.yml  projeto para o xtool (Windows/Linux)
project.yml               projeto para o Xcode (XcodeGen)
```

## Regras para mexer depois
- **Preço e plano nunca no código**: vêm de `GET /plans`. Sem preço (`null`) aparece "Em breve".
- **Textos de marketing só em `Core/Config/Copy.swift`**. "100% natural", "proteico" e "sem açúcar" estão desligados (`useOriginalClaims = false`) até validar com a ANVISA; os textos originais estão guardados ali.
- **Rota nova**: uma `static func` em `Endpoints+Customer.swift`, modelo em `Models.swift`, resposta de exemplo em `DemoBackend.swift`.
- **Tela nova**: pasta em `Features/`, usando `Brand`, `.card()`, `.orangeScreen()`, `PrimaryButtonStyle`.
- Erros da API chegam como `APIError` com `code` (o app decide por ele) e `message` (vai direto para a tela). 401 volta para o login sozinho.
- Ilustrações reais: adicione no Assets `onboarding-1/2/3` e `founders-1...7`; enquanto não existem, o app desenha substitutos.

## O que segue o parecer jurídico
Cancelar em dois toques sem tela de retenção; pausa de 1 a 3 meses; aviso de renovação; excluir conta e baixar dados dentro do app; data de nascimento com bloqueio abaixo de 16 anos; aceite dos termos com versão; localização só pedida ao tocar em "Usar localização"; saldo descrito como "vale só na Orange".

## Pendências que dependem de terceiros
- Cartão na Apple Wallet: precisa do Apple Developer (US$ 99/ano) e do certificado NFC; o botão já chama `GET /wallet/pass`.
- Checkout Mercado Pago: o app abre o `checkoutUrl` que a API devolver.
- Rotas `/plans`, `/subscription*` e `/content/home` foram pedidas ao back end (não estão no contrato v1 ainda); o app também manda `birthDate` em `PATCH /me`.
- Número do WhatsApp do suporte: `AppConfig.supportWhatsApp`.
