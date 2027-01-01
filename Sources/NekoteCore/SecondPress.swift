import Foundation

/// クリックした直後に、ラベルの最後の文字がもう一度打たれたかを見分ける。
public struct SecondPress {
    private let character: Character
    private let deadline: TimeInterval

    public init(of character: Character, until deadline: TimeInterval) {
        self.character = character
        self.deadline = deadline
    }

    public func matches(_ character: Character, at time: TimeInterval) -> Bool {
        character == self.character && time <= deadline
    }
}
