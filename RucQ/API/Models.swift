import Foundation

struct Camp: Codable, Hashable, Identifiable, Sendable {
    let id: Int
    let displayId: String
    let name: String
    let guidebook: String
    let isDraft: Bool
    let isRegistrationOpen: Bool
    let isPaymentOpen: Bool
    let dateStart: String
    let dateEnd: String

    var startDate: Date { DateText.jstDate(dateStart) }
    var endDate: Date { DateText.jstDate(dateEnd) }

    func isEnded(now: Date = .now) -> Bool {
        let end = DateText.jstCalendar.date(byAdding: .day, value: 1, to: endDate) ?? endDate
        return now > end
    }
}

struct User: Codable, Hashable, Sendable {
    let id: String
    let isStaff: Bool
}

struct Payment: Codable, Hashable, Sendable {
    let id: Int
    let userId: String
    let campId: Int
    let amount: Int
    let amountPaid: Int
}

struct RoomStatus: Codable, Hashable, Sendable {
    enum Kind: String, Codable, Sendable { case active, inactive }
    var type: Kind?
    var topic: String

    init(type: Kind?, topic: String) {
        self.type = type
        self.topic = topic
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        type = try c.decodeIfPresent(Kind.self, forKey: .type)
        topic = try c.decode(String.self, forKey: .topic)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(type, forKey: .type)
        try c.encode(topic, forKey: .topic)
    }

    enum CodingKeys: String, CodingKey { case type, topic }
}

struct RoomStatusLog: Codable, Hashable, Sendable {
    let type: RoomStatus.Kind?
    let topic: String
    let operatorId: String
    let updatedAt: Date
}

struct Room: Codable, Hashable, Identifiable, Sendable {
    let id: Int
    let name: String
    let members: [User]
    var status: RoomStatus
}

struct RoomGroup: Codable, Hashable, Identifiable, Sendable {
    let id: Int
    let name: String
    var rooms: [Room]
}

struct Dashboard: Codable, Hashable, Sendable {
    let id: String
    let payment: Payment?
    let room: Room?
}

enum CampEvent: Codable, Hashable, Identifiable, Sendable {
    case duration(DurationEvent)
    case official(OfficialEvent)
    case moment(MomentEvent)

    var id: Int {
        switch self {
        case let .duration(e): e.id
        case let .official(e): e.id
        case let .moment(e): e.id
        }
    }

    var name: String {
        switch self {
        case let .duration(e): e.name
        case let .official(e): e.name
        case let .moment(e): e.name
        }
    }

    var location: String {
        switch self {
        case let .duration(e): e.location
        case let .official(e): e.location
        case let .moment(e): e.location
        }
    }

    var description: String {
        switch self {
        case let .duration(e): e.description
        case let .official(e): e.description
        case let .moment(e): e.description
        }
    }

    var startTime: Date {
        switch self {
        case let .duration(e): e.timeStart
        case let .official(e): e.timeStart
        case let .moment(e): e.time
        }
    }

    var endTime: Date {
        switch self {
        case let .duration(e): e.timeEnd
        case let .official(e): e.timeEnd
        case let .moment(e): e.time
        }
    }

    var isMoment: Bool { if case .moment = self { true } else { false } }

    enum TypeKey: String, Codable { case duration, official, moment }
    private enum CodingKeys: String, CodingKey { case type }

    init(from decoder: Decoder) throws {
        let type = try decoder.container(keyedBy: CodingKeys.self).decode(TypeKey.self, forKey: .type)
        switch type {
        case .duration: self = try .duration(DurationEvent(from: decoder))
        case .official: self = try .official(OfficialEvent(from: decoder))
        case .moment: self = try .moment(MomentEvent(from: decoder))
        }
    }

    func encode(to encoder: Encoder) throws {
        switch self {
        case let .duration(e): try e.encode(to: encoder)
        case let .official(e): try e.encode(to: encoder)
        case let .moment(e): try e.encode(to: encoder)
        }
    }
}

struct DurationEvent: Codable, Hashable, Sendable {
    let id: Int
    var type = "duration"
    let name: String
    let description: String
    let location: String
    let timeStart: Date
    let timeEnd: Date
    let organizerId: String
    let displayColor: EventColor
}

struct OfficialEvent: Codable, Hashable, Sendable {
    let id: Int
    var type = "official"
    let name: String
    let description: String
    let location: String
    let timeStart: Date
    let timeEnd: Date
}

struct MomentEvent: Codable, Hashable, Sendable {
    let id: Int
    var type = "moment"
    let name: String
    let description: String
    let location: String
    let time: Date
}

struct DurationEventRequest: Codable, Hashable, Sendable {
    var type = "duration"
    let name: String
    let description: String
    let location: String
    let timeStart: String
    let timeEnd: String
    let organizerId: String
    let displayColor: EventColor
}

struct QuestionOption: Codable, Hashable, Identifiable, Sendable {
    let id: Int
    let content: String
}

struct Question: Codable, Hashable, Identifiable, Sendable {
    enum Kind: String, Codable, Sendable { case freeText = "free_text", freeNumber = "free_number", single, multiple }
    let id: Int
    let type: Kind
    let title: String
    let description: String?
    let isPublic: Bool
    let isOpen: Bool
    let isRequired: Bool?
    let options: [QuestionOption]?
}

struct QuestionGroup: Codable, Hashable, Identifiable, Sendable {
    let id: Int
    let name: String
    let description: String?
    let due: String
    let questions: [Question]
}

enum AnswerValue: Hashable, Codable, Sendable {
    case text(String)
    case number(Double)
    case single(Int)
    case multiple([Int])
}

struct Answer: Codable, Hashable, Identifiable, Sendable {
    let id: Int
    let type: Question.Kind
    let questionId: Int
    let userId: String
    let content: AnswerContent?
    let selectedOption: QuestionOption?
    let selectedOptions: [QuestionOption]?

    enum AnswerContent: Codable, Hashable, Sendable {
        case text(String), number(Double)
        init(from decoder: Decoder) throws {
            let c = try decoder.singleValueContainer()
            if let d = try? c.decode(Double.self) { self = .number(d) } else { self = try .text(c.decode(String.self)) }
        }

        func encode(to encoder: Encoder) throws {
            var c = encoder.singleValueContainer()
            switch self {
            case let .text(s): try c.encode(s)
            case let .number(n): try c.encode(n)
            }
        }
    }

    var value: AnswerValue? {
        switch type {
        case .freeText: if case let .text(s) = content { return .text(s) }
            if case let .number(n) = content { return .text(NumberText.format(n)) }
            return nil
        case .freeNumber: if case let .number(n) = content { return .number(n) }
            return nil
        case .single: return selectedOption.map { .single($0.id) }
        case .multiple: return .multiple((selectedOptions ?? []).map(\.id))
        }
    }

    var displayContents: [String] {
        switch type {
        case .freeText:
            if case let .text(s) = content { return [s] }
            if case let .number(n) = content { return [NumberText.format(n)] }
            return []
        case .freeNumber:
            if case let .number(n) = content { return [NumberText.format(n)] }
            return []
        case .single: return selectedOption.map { [$0.content] } ?? []
        case .multiple: return (selectedOptions ?? []).map(\.content)
        }
    }
}

struct AnswerRequest: Hashable, Sendable, Codable {
    let type: Question.Kind
    let questionId: Int
    let value: AnswerValue

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(type, forKey: .type)
        try c.encode(questionId, forKey: .questionId)
        switch value {
        case let .text(s): try c.encode(s, forKey: .content)
        case let .number(n): try c.encode(n, forKey: .content)
        case let .single(id): try c.encode(id, forKey: .optionId)
        case let .multiple(ids): try c.encode(ids, forKey: .optionIds)
        }
    }

    init(type: Question.Kind, questionId: Int, value: AnswerValue) {
        self.type = type
        self.questionId = questionId
        self.value = value
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        type = try c.decode(Question.Kind.self, forKey: .type)
        questionId = try c.decode(Int.self, forKey: .questionId)
        switch type {
        case .freeText: value = try .text(c.decode(String.self, forKey: .content))
        case .freeNumber: value = try .number(c.decode(Double.self, forKey: .content))
        case .single: value = try .single(c.decode(Int.self, forKey: .optionId))
        case .multiple: value = try .multiple(c.decode([Int].self, forKey: .optionIds))
        }
    }

    enum CodingKeys: String, CodingKey { case type, questionId, content, optionId, optionIds }
}

struct RollCall: Codable, Hashable, Identifiable, Sendable {
    let id: Int
    let name: String
    let description: String
    let options: [String]
    let subjects: [String]
}

struct RollCallReaction: Codable, Hashable, Identifiable, Sendable {
    let id: Int
    let userId: String
    var content: String
}

struct RollCallReactionEvent: Codable, Sendable {
    enum Kind: String, Codable, Sendable { case created, updated, deleted }
    let type: Kind
    let id: Int
    let userId: String
    let content: String?
}

struct Activity: Codable, Hashable, Identifiable, Sendable {
    enum Kind: String, Codable, Sendable {
        case roomCreated = "room_created"
        case paymentCreated = "payment_created"
        case paymentAmountChanged = "payment_amount_changed"
        case paymentPaidChanged = "payment_paid_changed"
        case rollCallCreated = "roll_call_created"
        case questionCreated = "question_created"
    }

    let id: Int
    let type: Kind
    let time: Date
    let amount: Int?
    let rollCallId: Int?
    let name: String?
    let isSubject: Bool?
    var answered: Bool?
    let questionGroupId: Int?
    let due: String?
    var needsResponse: Bool?
}

enum EventColor: String, Codable, CaseIterable, Sendable {
    case orange, green, red, blue, purple, pink
}
