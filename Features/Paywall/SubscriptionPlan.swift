import Foundation

struct SubscriptionPlan: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let price: String
    let subPrice: String?     // e.g. "$0.38/week"
    let isBestOffer: Bool

    static let mockPlans: [SubscriptionPlan] = [
        SubscriptionPlan(title: "Yearly",  price: "$19.99", subPrice: "$0.38/week", isBestOffer: false),
        SubscriptionPlan(title: "Weekly",  price: "$3.99",  subPrice: nil,          isBestOffer: true),
        SubscriptionPlan(title: "Monthly", price: "$5.99",  subPrice: "$1.49/week", isBestOffer: false)
    ]
}
