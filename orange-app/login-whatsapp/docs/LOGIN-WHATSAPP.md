# Login por código no WhatsApp

A pessoa digita o celular no app, recebe um código de 6 dígitos no WhatsApp (com botão "Copiar código") e digita no app. Rotas e regras: `docs/API-CONTRATO.md` (`/auth/phone/start` e `/auth/phone/verify`).

## Código
- `backend/src/auth/phone/whatsapp.sender.ts`: envio pela WhatsApp Cloud API da Meta (implementa `OtpSender`). Gerar, guardar o hash e conferir o código fica no módulo `auth/phone` do back end único.
- Erros com `retryable: true` (número sem WhatsApp, limite da Meta, rede) podem cair no SMS como reserva.
- Nunca loga código nem token.

## O que o Enzo precisa providenciar (só ele consegue)
1. **Portfólio empresarial na Meta** (business.facebook.com) e um app do tipo "Business" em developers.facebook.com com o produto WhatsApp.
2. **Um número só para a Orange**, que não esteja em nenhum WhatsApp (nem Business no celular). Pode ser um chip novo; ele recebe um SMS ou ligação de confirmação uma vez.
3. **Template de autenticação** no WhatsApp Manager: categoria *Authentication*, nome `orange_login`, idioma Português (BR), botão "Copiar código", validade 5 min. A Meta fixa o texto; esperar a aprovação.
4. **Token permanente**: Usuário do sistema (System User) com permissão `whatsapp_business_messaging`, e o **Phone number ID** do número. Os dois vão no `.env` do servidor (`WHATSAPP_TOKEN`, `WHATSAPP_PHONE_NUMBER_ID`), nunca no app nem no Git.
5. **Cartão de crédito** na conta do WhatsApp (a Meta cobra por mensagem entregue).

## CNPJ
- Sem verificação da empresa dá para usar, mas com limite de 250 pessoas diferentes a cada 24 h e sem nome de exibição aprovado. Dá para lançar a pré-venda assim.
- Para passar disso e ter o nome "Orange" aprovado, a Meta pede a **verificação da empresa**, que no Brasil exige CNPJ (MEI serve) e comprovante no nome da empresa.

## Custo
Mensagem de autenticação no Brasil: cerca de **US$ 0,0068 por código entregue** (≈ R$ 0,04) nas tabelas públicas de 2026; código não entregue não é cobrado. Confirmar na tabela oficial da Meta (developers.facebook.com/docs/whatsapp/pricing), que pode passar a cobrar em reais.
