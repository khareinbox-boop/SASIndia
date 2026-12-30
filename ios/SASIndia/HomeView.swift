import SwiftUI

final class HomeModel: ObservableObject {
    @Published var isAdmin = false
}

struct HomeView: View {
    @ObservedObject var model: HomeModel
    let openTab: (MainController.Tab) -> Void
    let openPage: (Site.Link) -> Void
    let openOutside: (URL) -> Void
    let logOut: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                hero
                lists
            }
        }
        .background(
            // Navy shows when pulling down past the top, light grey below the lists.
            VStack(spacing: 0) {
                Color(UIColor.sasNavy)
                Color(UIColor.sasPage)
            }
            .ignoresSafeArea()
        )
    }

    private var hero: some View {
        VStack(spacing: 10) {
            Image("Logo")
                .resizable()
                .scaledToFit()
                .frame(width: 170, height: 141)
                .accessibilityLabel("SAS India, Society for Animal Safety")
            Text("Report animal cruelty in India")
                .font(.title2.bold())
                .foregroundColor(.white)
                .padding(.top, 6)
                .accessibilityAddTraits(.isHeader)
            Text("Protecting Animals. Enforcing Justice.")
                .font(.subheadline)
                .foregroundColor(Color(UIColor.sasGold))
                .padding(.bottom, 10)
            PillButton(title: "Report a case", filled: true) { openTab(.report) }
            PillButton(title: "Track my case") { openTab(.track) }
            PillButton(title: "Donate") { openOutside(Site.donate) }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(EdgeInsets(top: 20, leading: 20, bottom: 28, trailing: 20))
        .background(Color(UIColor.sasNavy))
    }

    private var lists: some View {
        VStack(alignment: .leading, spacing: 0) {
            if model.isAdmin {
                Card(heading: "Staff") {
                    Row(title: "Admin panel") { openTab(.admin) }
                    RowDivider()
                    Row(title: "Log out", action: logOut)
                }
            }
            linkCard("What are you reporting?", Site.categories)
            linkCard("Get involved", Site.join)
            Card(heading: "Talk to us") {
                Row(title: Site.phoneLabel) { openOutside(Site.phone) }
                RowDivider()
                Row(title: Site.emailLabel) { openOutside(Site.email) }
                RowDivider()
                Row(title: "Send us a message") { openPage(Site.contact) }
            }
            linkCard("About & policies", Site.info)
        }
        .padding(EdgeInsets(top: 0, leading: 16, bottom: 24, trailing: 16))
        .background(Color(UIColor.sasPage))
    }

    private func linkCard(_ heading: String, _ links: [Site.Link]) -> some View {
        Card(heading: heading) {
            ForEach(links) { link in
                if link.id != links.first?.id { RowDivider() }
                Row(title: link.title) { openPage(link) }
            }
        }
    }
}

/// Apple allows charity donations to be collected only outside the app (guideline 3.2.2),
/// unless Apple has approved the nonprofit. So this tab hands over to Safari.
struct DonateView: View {
    let open: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "heart.fill")
                .font(.system(size: 48))
                .foregroundColor(Color(UIColor.sasGold))
                .accessibilityHidden(true)
            Text("Donate to SAS India")
                .font(.title2.bold())
                .foregroundColor(Color(UIColor.sasNavy))
                .accessibilityAddTraits(.isHeader)
            Text("The donation page opens in Safari, on sasindia.org.")
                .foregroundColor(Color(UIColor.sasMuted))
                .padding(.bottom, 8)
            PillButton(title: "Open the donation page", filled: true, action: open)
        }
        .multilineTextAlignment(.center)
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(UIColor.sasPage))
    }
}

private struct PillButton: View {
    let title: String
    var filled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .foregroundColor(filled ? Color(UIColor.sasNavy) : .white)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(Capsule().fill(Color(filled ? UIColor.sasGold : UIColor.sasIndigo)))
        }
    }
}

private struct Card<Content: View>: View {
    let heading: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(heading)
                .font(.headline)
                .foregroundColor(Color(UIColor.sasNavy))
                .padding(.horizontal, 4)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) { content() }
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(UIColor.sasLine), lineWidth: 1))
        }
        .padding(.top, 24)
    }
}

private struct Row: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .foregroundColor(Color(UIColor.sasNavy))
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(Color(UIColor.sasMuted))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
    }
}

private struct RowDivider: View {
    var body: some View {
        Rectangle().fill(Color(UIColor.sasLine)).frame(height: 1)
    }
}
