import Foundation

/// クリックした直後に、クリックに使ったキーがもう一度打たれたかを見分ける。
public struct SecondPress<Key: Equatable> {
    private let key: Key
    private let deadline: TimeInterval

    public init(of key: Key, until deadline: TimeInterval) {
        self.key = key
        self.deadline = deadline
    }

    public func matches(_ key: Key, at time: TimeInterval) -> Bool {
        key == self.key && time <= deadline
    }
}
