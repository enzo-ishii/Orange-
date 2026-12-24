# Modo adm (iOS)

Mesmo login do cliente. O `RootView` abre `AdminTabView` quando `user.role.isAdmin` (staff, manager, owner).
Visual creme + topo verde de propósito, pra não confundir com o app do cliente. Desenho: `/mnt/project-files/app-admin/telas-adm.png`.

## Abas
- **Hoje**: vendas do dia (só gerente/dono), pra separar, retiradas, suporte aberto; botão que leva aos pedidos prontos.
- **Pedidos**: filtros pago / separando / pronto / todos; detalhe avança o status (paid → picking → ready_for_pickup → picked_up) ou cancela.
- **Clientes**: busca; ficha com plano, cashback, pedidos e chamados. Pausar plano só gerente/dono.
- **Mais**: Suporte (todos), Estoque, Cupons, Planos (gerente/dono), Equipe (dono), "Ver o app como cliente", Sair.

## Permissões
`Role+` em `AdminModels.swift` só esconde botões. Quem barra é a API (`@Roles` em toda rota `/admin`), conforme a matriz em `/mnt/project-files/backend/API-CONTRATO.md`.

## Arquivos
- `Core/Network/Endpoints+Admin.swift`: todas as rotas adm.
- `AdminUI.swift`: `AdminAPI` (único ponto que chama o `APIClient`), estilo e componentes.
- Uma tela por arquivo: `AdminTodayView`, `AdminOrdersView`, `AdminCustomersView`, `AdminMoreView` (suporte, estoque, cupons, planos, equipe).

## Depende de
- API fase 2: `/admin/orders`, estoque e cupons (ainda sem tabelas no back end).
- Retirada sem QR (decisão do Enzo): quem atende acha o pedido pelo nome, celular ou nº (busca em Pedidos, `GET /admin/orders?q=`) e confirma no detalhe ("Confirmar retirada").

## Fase 2
`AdminFeatures.phase2` (em `AdminUI.swift`) só é true no modo demo; fora dele, Pedidos mostra "em breve", Estoque e Cupons ficam escondidos e "Pausar plano" não aparece. Quando a API tiver essas rotas, troque para `true`. Qualquer rota que responder `not_found` também mostra "em breve" em vez de erro.
