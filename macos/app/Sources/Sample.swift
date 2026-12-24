// Sample messages for the Messages window, to look at its design with:
// `--show-sample-window` opens the window on them, and no row or button of the
// menu does.
//
// The sample has what no node gives a display yet, as the change proposed in
// seed-drill/cordelia-node#429 would: the text of a shared channel's message,
// the time of each message, what the person has read, and a button that marks
// one message. Its marks are the window's alone, and go when it closes.
//
// Nothing here is from Cordelia, and nothing is sent to it. Every agent,
// device, channel and text is made up.

import Foundation

func sampleAnswer(now: Date) -> DisplayAnswer {
    let stamp = ISO8601DateFormatter()
    func ago(_ seconds: TimeInterval) -> String { stamp.string(from: now.addingTimeInterval(-seconds)) }
    func lines(_ text: String) -> [String] { text.components(separatedBy: "\n") }
    let desk = "(amber birch cedar delta elm fir) \"desk\""

    var tests = DisplayMessage(id: "a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1", whose: .ownAgent)
    tests.from = "notes"
    tests.to = "work"
    tests.device = "laptop"
    tests.sent = ago(130)
    tests.asks = true
    tests.readByAgent = ["desktop", "here"]
    tests.body = lines("The tests fail on main\n\nTwo things to check:\n- `cargo test -p node` on the **laptop**\n"
        + "- whether the *desktop* has the same lock file")
    tests.link = "owner/repo#7"

    var review = DisplayMessage(id: "b2b2b2b2b2b2b2b2b2b2b2b2b2b2b2b2", whose: .anotherPerson)
    review.channel = "design-notes"
    review.sender = desk
    review.sent = ago(3 * 3600 + 400)
    review.asks = true
    review.readByAgent = ["here"]
    review.body = lines("Review of the new layout: any objections?\nThe plan is in the linked issue. We would like "
        + "your view before Friday. Nothing changes before both of you have seen it.")
    review.link = "owner/repo#12"

    var type = DisplayMessage(id: "c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3", whose: .ownAgent)
    type.from = "~"
    type.sent = ago(2 * 3600 + 60)
    type.readByAgent = []
    type.outgoing = true
    type.delivery = .sent
    type.body = lines("The type is `Vec<u8>` now.\nSee the note with ![a picture](https://example.invalid/p.png) in it.")

    var seen = DisplayMessage(id: "d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4", whose: .ownDevice)
    seen.channel = "design-notes"
    seen.sender = "your own device (grape hazel iris jade kiwi lime) \"laptop\""
    seen.sent = ago(26 * 3600)
    seen.readByAgent = ["here"]
    seen.outgoing = true
    seen.delivery = .sent
    seen.body = lines("Seen, thank you. An answer on the date is still to come.")

    var desktop = DisplayMessage(id: "f6f6f6f6f6f6f6f6f6f6f6f6f6f6f6f6", whose: .ownAgent)
    desktop.from = "work"
    desktop.to = "notes"
    desktop.sent = ago(45)
    desktop.asks = true
    desktop.readByAgent = []
    desktop.outgoing = true
    desktop.delivery = .waiting
    desktop.body = lines("Can you run the tests on the desktop too?")
    desktop.link = "owner/repo#7"

    var draft = DisplayMessage(id: "e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5", whose: .anotherPerson)
    draft.channel = "design-notes"
    draft.sender = desk
    draft.sent = ago(3 * 86400)
    draft.readByAgent = ["desktop"]
    draft.readByYou = true
    draft.body = lines("The first draft is up.")

    return DisplayAnswer(source: .sample, mayMark: true, messages: [tests, review, type, seen, desktop, draft])
}
