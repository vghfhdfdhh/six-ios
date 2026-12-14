import SwiftUI
import UIKit

private struct Faq: Identifiable {
    var id: Int { question.hashValue }
    var question: String
    var answer: String
}

private let faqs: [Faq] = [
    Faq(question: "How do I save a TikTok song?", answer: "Share the video to Six in TikTok, or paste its link on Home → Save audio. Then pick a quality."),
    Faq(question: "A link didn't work. Now what?", answer: "Some links can't be opened that way. Share the video itself to Six instead — that always works."),
    Faq(question: "Does Six work offline?", answer: "Yes. Your library, covers, lyrics and stats live on your phone. You only need a connection to save something new."),
    Faq(question: "Where do lyrics come from?", answer: "Fetched once when you save a song, then kept on your phone. You can import your own .lrc file from a song's menu in Library."),
    Faq(question: "Can it play in the background?", answer: "Yes — music keeps playing with the screen off and shows in your phone's media controls."),
    Faq(question: "How do I change the player?", answer: "Open a song, tap the chevron, swipe through 8 styles, tap Set. More player options are in Settings."),
    Faq(question: "How do I customise Six?", answer: "Settings: your own font file, text size, photo/GIF/video background, accent colour, glass blur, player and mini-player options."),
    Faq(question: "Is there an account?", answer: "No. Just a local username on this phone. No email, no password, nothing to recover."),
    Faq(question: "Who makes Six?", answer: "Six is made by the team at presssix. Updates and new builds are posted on the channel below first."),
    Faq(question: "How do I delete everything?", answer: "Settings → Clear all data. Deleting the app does the same."),
]

struct SupportView: View {
    @EnvironmentObject var store: AppStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Support")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(.white)
                    telegramCard
                    Text("FAQ")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.top, 8)
                    ForEach(faqs) { faq in
                        DisclosureGroup {
                            Text(faq.answer)
                                .font(.body)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 8)
                        } label: {
                            Text(faq.question)
                                .font(.body.weight(.semibold))
                                .foregroundStyle(.white)
                        }
                        .padding(18)
                        .background(RoundedRectangle(cornerRadius: 22).fill(Color(0xFF141416)))
                        .tint(.white)
                    }
                    Text("Six 1.0.0 · Copyright (c) presssix")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.top, 8)
                    Spacer().frame(height: 130)
                }
                .padding(.horizontal, 22)
                .padding(.top, 18)
            }
            .background(Color.black)
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var telegramCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16).fill(Color(red: 0.13, green: 0.62, blue: 0.85))
                    Image(systemName: "paperplane.fill")
                        .foregroundStyle(.white)
                        .font(.title3)
                }
                .frame(width: 52, height: 52)
                Text("Six updates")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                Spacer()
            }
            Button {
                if let url = URL(string: "https://t.me/presssix") {
                    UIApplication.shared.open(url)
                }
            } label: {
                Text("Join here")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .tint(.white)
            .foregroundStyle(.black)
        }
        .padding(22)
        .background(RoundedRectangle(cornerRadius: 28).fill(Color(0xFF17171A)))
    }
}
