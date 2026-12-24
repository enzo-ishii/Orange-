import XCTest

/// Percorre o app no modo demonstração (usado para gravar o vídeo de apresentação).
/// Rodar: xcodebuild test -only-testing:OrangeAppUITests
final class TourUITests: XCTestCase {
    let app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = true
        app.launchArguments = ["-demo", "-reset"]
        app.launch()
    }

    private func pause(_ s: Double = 1.6) { Thread.sleep(forTimeInterval: s) }

    private func tap(_ element: XCUIElement, timeout: Double = 8) {
        if element.waitForExistence(timeout: timeout) { element.tap() } else { XCTFail("Não achei: \(element)") }
        pause()
    }

    private func login(_ digits: String) {
        let phone = app.textFields.firstMatch
        XCTAssertTrue(phone.waitForExistence(timeout: 8))
        phone.tap()
        phone.typeText(digits)
        pause(0.8)
        tap(app.buttons["Receber código no WhatsApp"])
        let code = app.textFields["Código de 6 dígitos"]
        XCTAssertTrue(code.waitForExistence(timeout: 8))
        code.typeText("123456")
        pause(3)
    }

    func testTour() {
        // Apresentação
        pause(2.5)
        tap(app.buttons["Próximo"])
        tap(app.buttons["Próximo"])
        tap(app.buttons["Começar"])

        // Login com código no WhatsApp
        login("61987654321")

        // Início
        app.swipeUp(); pause(); app.swipeUp(); pause(); app.swipeDown(); app.swipeDown(); pause()

        // Kit Founders
        if app.buttons.containing(NSPredicate(format: "label CONTAINS 'Ver o kit completo'")).firstMatch.waitForExistence(timeout: 3) {
            app.swipeUp(); pause()
            tap(app.buttons.containing(NSPredicate(format: "label CONTAINS 'Ver o kit completo'")).firstMatch)
            app.swipeLeft(); pause(); app.swipeLeft(); pause()
            tap(app.buttons["Fechar"])
            app.swipeDown(); pause()
        }

        // Mapa, Carteira, Plano
        tap(app.buttons["Mapa"]); pause(2.5)
        tap(app.buttons["Carteira"]); app.swipeUp(); pause(); app.swipeDown(); pause()
        tap(app.buttons["Plano"]); app.swipeUp(); pause(); app.swipeUp(); pause()

        // Assinar (vira Founder)
        app.swipeDown(); app.swipeDown(); pause()
        let mensal = app.buttons.containing(NSPredicate(format: "label CONTAINS 'MAIS PEDIDO'")).firstMatch
        if mensal.waitForExistence(timeout: 3) {
            tap(mensal)
            app.swipeUp(); pause()
            tap(app.buttons["Confirmar assinatura"])
            pause(2.5)
            tap(app.buttons["Continuar"])
            app.swipeUp(); pause(); app.swipeUp(); pause()
        }

        // Minha assinatura
        let mine = app.buttons.containing(NSPredicate(format: "label CONTAINS 'retiradas disponíveis no mês'")).firstMatch
        if mine.waitForExistence(timeout: 3) {
            tap(mine)
            app.swipeUp(); pause()
            tap(app.navigationBars.buttons.firstMatch)
        }

        // Ajuda e conta
        tap(app.buttons["Início"])
        tap(app.buttons["Perfil e conta"])
        tap(app.buttons["Suporte e chamados"])
        pause(2)
        tap(app.navigationBars.buttons.firstMatch)
        app.swipeUp(); pause()

        // Sair e entrar como adm
        tap(app.buttons["Sair"])
        pause(2)
        login("61900000001")
        pause(2)
        app.swipeUp(); pause(); app.swipeDown(); pause(2)
        let tabs = app.tabBars.buttons
        if tabs.count > 1 {
            for i in 1..<min(tabs.count, 5) { tabs.element(boundBy: i).tap(); pause(2) }
            tabs.element(boundBy: 0).tap(); pause(2)
        }
        if app.tabBars.buttons["Clientes"].exists {
            app.tabBars.buttons["Clientes"].tap(); pause()
            let ana = app.staticTexts["Ana Souza"]
            if ana.waitForExistence(timeout: 4) { ana.tap(); pause(2.5); app.navigationBars.buttons.firstMatch.tap(); pause() }
            app.tabBars.buttons["Hoje"].tap(); pause(2)
        }
    }
}
