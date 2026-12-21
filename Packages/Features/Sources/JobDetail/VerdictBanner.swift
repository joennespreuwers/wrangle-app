import Core
import DesignSystem
import SwiftUI

/// The one thing that has to be right at a glance: can this card be formatted?
///
/// It only says yes when the daemon said so for a run that has ended.
struct VerdictBanner: View {
    private let job: Job

    init(job: Job) {
        self.job = job
    }

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: symbol)
                .font(.system(size: 40))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.title.bold())

                ForEach(details, id: \.self) { detail in
                    Text(detail)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .textSelection(.enabled)

            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .padding(20)
        .background(color, in: .rect(cornerRadius: 14))
        .accessibilityElement(children: .combine)
    }

    private var symbol: String {
        if job.isSafeToFormat {
            "checkmark.shield.fill"
        } else if job.isActive {
            "hourglass"
        } else {
            "xmark.shield.fill"
        }
    }

    private var title: LocalizedStringKey {
        if job.isSafeToFormat {
            "Safe to Format"
        } else if job.isActive {
            "Don’t Remove the Card"
        } else {
            "Not Safe to Format"
        }
    }

    /// Dark enough for white text, in light and dark mode.
    private var color: Color {
        if job.isSafeToFormat {
            Color(
                red: 0.07,
                green: 0.45,
                blue: 0.22
            )
        } else if job.isActive {
            Color(
                red: 0.16,
                green: 0.33,
                blue: 0.60
            )
        } else {
            Color(
                red: 0.70,
                green: 0.14,
                blue: 0.12
            )
        }
    }

    private var details: [String] {
        if job.isActive {
            return ["The offload is still going. It continues when you quit the app."]
        }

        if job.isSafeToFormat, let verdict = job.verdict {
            let person = verdict.unknownDevicesSignOff ?? "someone"
            return ["\(verdict.countedCopies) verified copies with MHL, on separate drives."]
                + verdict.countedOnSignOff.map({ "\($0) has no identity. It counts because \(person) signed off." })
        }

        if let refusal = job.refusal {
            return ["Nothing was copied.", refusal.message.capitalizedSentence]
        }

        let reasons = job.verdict?.reasons.map(\.capitalizedSentence) ?? []
        if reasons.isEmpty {
            return [job.reason?.capitalizedSentence ?? "The engine hasn’t confirmed enough verified copies."]
        }
        return reasons
    }
}
