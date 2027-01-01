import Testing
@testable import NekoteCore

@Test func 同じ文字が時間内に打たれたときだけ2回目とみなす() {
    let second = SecondPress(of: "J", until: 10.5)
    #expect(second.matches("J", at: 10.2))
    #expect(second.matches("J", at: 10.5))
    #expect(!second.matches("J", at: 10.6))
    #expect(!second.matches("F", at: 10.2))
}
