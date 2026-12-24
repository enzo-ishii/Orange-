import Foundation

// Respostas de demonstração das rotas /admin (modo demo, usuário owner).
// JSON no mesmo formato do contrato (/mnt/project-files/backend/API-CONTRATO.md).
extension DemoBackend {
    static func adminResponse(for endpoint: Endpoint) throws -> Data? {
        let p = endpoint.relativePath
        guard p.hasPrefix("admin/") else { return nil }
        if endpoint.method != .get { return Data("{}".utf8) }   // PATCH/POST: só aceita

        let json: String
        switch p {
        case "admin/summary":
            json = """
            {"salesTodayCents":128400,"ordersPending":14,"pickupsToday":9,"openTickets":3,"pickups":[\(order1),\(order2)]}
            """
        case "admin/orders":
            json = #"{"orders":[\#(order1),\#(order2),\#(order3)]}"#
        case "admin/customers":
            json = """
            {"customers":[
              {"id":"c1","name":"Ana Souza","subtitle":"Founders Nº 0313 · desde nov","state":"active"},
              {"id":"c2","name":"Pedro Lima","subtitle":"Semanal · próxima qui","state":"active"},
              {"id":"c3","name":"Carla Dias","subtitle":"sem plano · 1 chamado","state":"support"}]}
            """
        case let s where s.hasPrefix("admin/customers/"):
            json = """
            {"customer":{"id":"c1","name":"Ana Souza","phone":"+5561990000002","email":"ana@exemplo.com",
             "plan":"Kit Founders","subscriptionPaused":false,"walletBalanceCents":1240,
             "orders":[\(order1)],"tickets":[\(ticket1)]}}
            """
        case "admin/support/tickets":
            json = """
            {"tickets":[\(ticket1),
              {"id":"t2","subject":"Mudar ponto de retirada","customerName":"Pedro Lima","status":"in_progress"},
              {"id":"t3","subject":"Cobrança duplicada?","customerName":"Júlia Reis","status":"resolved"}]}
            """
        case let s where s.hasPrefix("admin/support/tickets/"):
            json = """
            {"ticket":\(ticket1),"messages":[
              {"id":"m1","author":"customer","content":"Oi! A retirada de hoje é até que horas na Smart Fit?"},
              {"id":"m2","author":"team","content":"Oi, Ana! Até as 19h. Já tá separado pra você."}]}
            """
        case "admin/inventory":
            json = """
            {"items":[{"sku":"PET300","name":"Garrafa 300 ml","quantity":42,"minimum":30},
                      {"sku":"KITF","name":"Kit Founders","quantity":8,"minimum":10}]}
            """
        case "admin/coupons":
            json = #"{"coupons":[{"id":"cp1","code":"BEMVINDO10","percentOff":10,"uses":23,"maxUses":100,"active":true}]}"#
        case "admin/plans":
            json = """
            {"plans":[{"id":"p1","name":"Semanal 4 garrafas","priceCents":4490,"active":true},
                      {"id":"p2","name":"Kit Founders","priceCents":4490,"active":true}]}
            """
        case "admin/team":
            json = """
            {"members":[{"id":"demo-owner","name":"Enzo","phone":"+5561900000001","role":"owner"},
                        {"id":"u2","name":"João","phone":"+5561900000003","role":"manager"},
                        {"id":"u3","name":"Atendente Asa Norte","phone":"+5561900000004","role":"staff"}]}
            """
        default:
            return nil
        }
        return Data(json.utf8)
    }

    private static let order1 = #"{"id":"o313","number":"0313","customerName":"Ana Souza","summary":"Kit Founders","totalCents":4490,"paymentMethod":"pix","pickupPoint":"Smart Fit Asa Norte","pickupUntil":"19h","status":"ready_for_pickup"}"#
    private static let order2 = #"{"id":"o312","number":"0312","customerName":"Pedro Lima","summary":"4 garrafas","totalCents":4490,"paymentMethod":"card","pickupPoint":"Academia SOF","pickupUntil":"20h","status":"paid"}"#
    private static let order3 = #"{"id":"o309","number":"0309","customerName":"Júlia Reis","summary":"Kit Founders","totalCents":4490,"paymentMethod":"card","pickupPoint":"Smart Fit Asa Norte","pickupUntil":null,"status":"picking"}"#
    private static let ticket1 = #"{"id":"t1","subject":"Horário da retirada","customerName":"Ana Souza","status":"open"}"#
}
