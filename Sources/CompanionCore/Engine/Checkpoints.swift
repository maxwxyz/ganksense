import Foundation

package enum Checkpoints {
    package struct Row: Identifiable {
        package var id: Int
        package var values: [String]
    }

    static func cell(_ value:Int?, _ samples:[Int?]) -> String {
        guard let value else { return "—" }
        let valid = samples.compactMap { $0 }
        guard valid.count >= 5 else { return String(value) }
        let mean = valid.map(Double.init).reduce(0,+) / Double(valid.count)
        let gap = Double(value) - mean.rounded()
        return "\(value) (" + (gap == 0 ? "±0" : String(format:"%+.0f", gap)) + ")"
    }

    package static func rows(_ record: GameRecord, history:[GameRecord]) -> [Row] {
        guard !record.isVoid else { return [] }
        let prior = PaceTimeline.recent(history.filter { $0.id != record.id && $0.date < record.date },
                                        role:record.role, queue:record.queueID)
        return [10,15,20].compactMap { minute in
            func values(_ game:GameRecord) -> [Int?] {
                let reading = game.paceMinutes?[minute]
                return [PaceMetric.cs.observation(game,minute:minute), PaceMetric.gold.observation(game,minute:minute),
                        reading?[.vision], reading?.deaths, reading?.kp]
            }
            let now = values(record)
            guard now.contains(where:{ $0 != nil }) else { return nil }
            let before = prior.map(values)
            return Row(id:minute,values:now.indices.map { index in cell(now[index],before.map { $0[index] }) })
        }
    }
}
