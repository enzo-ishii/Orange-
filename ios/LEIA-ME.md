# App iOS da Orange (SwiftUI)

Reescrita do app que se perdeu com o MacBook, a partir dos prints. iOS 17+, SwiftUI + `@Observable`, sem dependências externas.

## Como abrir (precisa de um Mac com Xcode 16)
1. `brew install xcodegen`
2. Nesta pasta: `xcodegen generate` (cria `OrangeApp.xcodeproj` a partir do `project.yml`)
3. Abra o projeto, escolha um iPhone no simulador e rode.
4. Sem servidor? Em *Product › Scheme › Edit Scheme › Arguments* adicione `-demo` (dados de exemplo, código 123456). Também dá para ligar em Conta › Desenvolvedor.
   `-demo -screen carteira` abre direto numa tela (inicio, mapa, carteira, plano, assinatura, suporte, perfil, onboarding).

**Este código ainda não foi compilado**: foi escrito num ambiente Linux sem Xcode. Espere alguns ajustes pequenos na primeira compilação.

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
