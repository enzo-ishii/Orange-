import SwiftUI

/// Suporte: perguntas rápidas, WhatsApp e chamados (pedido, pagamento, conta, produto).
struct SupportView: View {
    @Environment(AppData.self) private var data
    @Environment(\.openURL) private var openURL
    @State private var showNew = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenTitle(text: "Ajuda")
                Text("Respondemos em horário comercial, de segunda a sábado.").foregroundStyle(Brand.secondaryText)

                VStack(spacing: 0) {
                    Button { showNew = true } label: { ActionRow(icon: "square.and.pencil", title: "Abrir um chamado") }
                    RowDivider()
                    Button {
                        if let url = URL(string: "https://wa.me/\(AppConfig.supportWhatsApp)") { openURL(url) }
                    } label: { ActionRow(icon: "message.fill", title: "Falar no WhatsApp") }
                }
                .buttonStyle(.plain).card()

                if !data.tickets.isEmpty {
                    SectionTitle(text: "Meus chamados").padding(.top, 6)
                    VStack(spacing: 0) {
                        ForEach(Array(data.tickets.enumerated()), id: \.element.id) { i, t in
                            if i > 0 { RowDivider() }
                            NavigationLink { TicketDetailView(ticket: t) } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(t.subject).font(.system(size: 16, weight: .medium)).lineLimit(1)
                                        Text("\(t.category.label) · \(DateText.short(t.lastMessageAt))").font(.footnote).foregroundStyle(Brand.secondaryText)
                                    }
                                    Spacer()
                                    StatusPill(status: t.status)
                                }
                                .padding(.horizontal, 16).padding(.vertical, 12).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .card()
                }

                if let faq = data.content?.faq, !faq.isEmpty {
                    SectionTitle(text: "Perguntas rápidas").padding(.top, 6)
                    FAQList(items: faq)
                }
            }
            .padding(.horizontal, 20).padding(.bottom, 20)
        }
        .orangeScreen()
        .task { await data.loadTickets() }
        .refreshable { await data.loadTickets() }
        .sheet(isPresented: $showNew) { NewTicketView() }
    }
}

struct StatusPill: View {
    let status: Ticket.Status
    var body: some View {
        Text(status.label).font(.caption.weight(.semibold))
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background((status == .resolved || status == .closed ? Brand.positive : Brand.orange).opacity(0.18), in: Capsule())
            .foregroundStyle(status == .resolved || status == .closed ? Brand.positive : Brand.orange)
    }
}

struct NewTicketView: View {
    @Environment(AppData.self) private var data
    @Environment(\.dismiss) private var dismiss
    @State private var category: Ticket.Category = .pedido
    @State private var subject = ""
    @State private var message = ""
    @State private var error: String?
    @State private var sending = false

    private var valid: Bool { subject.count >= 3 && message.count >= 10 }

    var body: some View {
        NavigationStack {
            Form {
                Picker("Assunto", selection: $category) {
                    ForEach(Ticket.Category.allCases) { Text($0.label).tag($0) }
                }
                TextField("Resumo (ex.: cobrança em dobro)", text: $subject)
                Section("Conte o que aconteceu") {
                    TextEditor(text: $message).frame(minHeight: 140)
                }
                if let error { Text(error).foregroundStyle(Brand.danger) }
            }
            .scrollContentBackground(.hidden)
            .orangeScreen()
            .navigationTitle("Novo chamado").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enviar") { Task { await send() } }.disabled(!valid || sending)
                }
            }
        }
    }

    private func send() async {
        sending = true; defer { sending = false }
        do {
            try await data.createTicket(subject: subject, category: category, message: message)
            dismiss()
        } catch { self.error = error.localizedDescription }
    }
}

struct TicketDetailView: View {
    let ticket: Ticket
    @State private var messages: [TicketMessage] = []
    @State private var reply = ""
    @State private var error: String?

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 10) {
                    ForEach(messages) { m in
                        HStack {
                            if m.author == .customer { Spacer(minLength: 50) }
                            VStack(alignment: .leading, spacing: 4) {
                                Text(m.content)
                                Text(m.createdAt.formatted(date: .abbreviated, time: .shortened)).font(.caption2).opacity(0.6)
                            }
                            .padding(12)
                            .background(m.author == .customer ? Brand.orange.opacity(0.25) : Brand.card, in: RoundedRectangle(cornerRadius: 16))
                            if m.author == .team { Spacer(minLength: 50) }
                        }
                    }
                    if let error { Text(error).font(.footnote).foregroundStyle(Brand.danger) }
                }
                .padding(20)
            }
            if ticket.status != .closed {
                HStack(spacing: 10) {
                    TextField("Escreva uma mensagem", text: $reply, axis: .vertical).lineLimit(1...4)
                        .padding(12).card(radius: 14)
                    Button { Task { await send() } } label: {
                        Image(systemName: "arrow.up.circle.fill").font(.system(size: 32))
                    }
                    .disabled(reply.trimmingCharacters(in: .whitespaces).isEmpty)
                    .accessibilityLabel("Enviar")
                }
                .padding(12).background(.ultraThinMaterial)
            }
        }
        .orangeScreen()
        .navigationTitle(ticket.subject).navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func load() async {
        do {
            let d: TicketDetail = try await APIClient.shared.send(.ticket(ticket.id))
            messages = d.messages
        } catch { self.error = error.localizedDescription }
    }

    private func send() async {
        let text = reply
        reply = ""
        do {
            let env: MessageEnvelope = try await APIClient.shared.send(.replyTicket(ticket.id, content: text))
            messages.append(env.message)
        } catch { reply = text; self.error = error.localizedDescription }
    }
}
