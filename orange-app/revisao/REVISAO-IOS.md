# Revisão do app iOS (codigo/ios/) — 2026-12-23

Bom: cliente HTTP único (mesma API do Android/web), token no Keychain (AfterFirstUnlockThisDeviceOnly), 401 volta para o login, erros do contrato em português, URL da API no Info.plist, alegações ANVISA ("100% natural", "proteico", "sem açúcar") desligadas por padrão em Copy.swift, exclusão de conta no app (App Store 5.1.1(v)), modo adm só esconde telas (servidor confere). Sem segredos no código. ~4.000 linhas, bem divididas em Core/ e Features/.

## MÉDIA
1. **"Modo demonstração" aparece para o cliente** (`ProfileView.swift`, seção Desenvolvedor): quem ligar vê dados falsos (saldo, planos), e o revisor da App Store pode recusar. Pôr dentro de `#if DEBUG`.
2. **Trocar para o modo demo só sai localmente** (`signOutLocally`): o token continua valendo 180 dias no servidor. Usar `signOut()` (que chama /auth/logout).
3. **Valor da devolução fixo na tela** (`WalletView.swift`: "Cada garrafa devolvida vira R$ 1,00"): os valores ainda não estão definidos, e o número tem que vir da API (hoje é a constante `BOTTLE_CREDIT_CENTS` no back end). Expor o valor em `/wallet` ou `/content/home`.

## BAIXA
4. `AppConfig.supportWhatsApp` ainda é o número de teste (TODO): precisa do número real do Enzo.
5. Founders: enquanto carrega ou se falhar, mostra "RESTAM 0 DE 1000" (parece esgotado). Esconder o selo até chegar o dado.
6. A cópia do app está numa branch do repositório público `enzo-ishii/Orange-` (liberado pelo Enzo para compilar). O código não tem segredo, mas apague a branch quando não precisar mais.

## Conferência (03:28)
Os pontos 1, 2, 3 e 5 foram corrigidos e conferidos: o modo demo só aparece em DEBUG, o logout revoga o token, o valor fixo saiu e o selo Founders só aparece quando o dado carrega. O ponto 4 (número real do WhatsApp de suporte) fica com o Enzo.
