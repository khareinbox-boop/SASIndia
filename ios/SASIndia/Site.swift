import UIKit

/// Every address, phone number and list shown in the app. Change content here.
enum Site {
    static let base = "https://sasindia.org"

    struct Link: Identifiable {
        let title: String
        let path: String
        var id: String { path }
    }

    static let categories = [
        Link(title: "Pet negligence", path: "/report/pet-negligence"),
        Link(title: "Illegal breeding & selling", path: "/report/illegal-breeding-selling"),
        Link(title: "Relocation", path: "/report/relocation"),
        Link(title: "Feeder harassment", path: "/report/feeder-harassment"),
        Link(title: "Pet parent harassment", path: "/report/pet-parent-harassment"),
        Link(title: "Illegal transportation", path: "/report/illegal-transportation"),
        Link(title: "Illegal slaughter", path: "/report/illegal-slaughter"),
        Link(title: "Illegal hitting or killing", path: "/report/illegal-hitting-or-killing"),
    ]
    static let join = [
        Link(title: "Join as a volunteer", path: "/volunteer"),
        Link(title: "Apply as an intern", path: "/intern"),
        Link(title: "Merchandise store", path: "/store"),
    ]
    static let info = [
        Link(title: "About SAS India", path: "/about"),
        Link(title: "Where we work", path: "/presence"),
        Link(title: "FAQ", path: "/faq"),
        Link(title: "Case reporting policy", path: "/policies/case-reporting"),
        Link(title: "Privacy policy", path: "/policies/privacy"),
        Link(title: "Terms & conditions", path: "/policies/terms"),
        Link(title: "Refund policy", path: "/policies/refund"),
    ]
    static let contact = Link(title: "Contact us", path: "/contact")

    static let phoneLabel = "Call +91 91685 66660"
    static let phone = URL(string: "tel:+919168566660")!
    static let emailLabel = "Email mail.sasindia@gmail.com"
    static let email = URL(string: "mailto:mail.sasindia@gmail.com")!
    static let donate = url("/donate")

    static func url(_ path: String) -> URL { URL(string: base + path)! }

    static func isOwn(_ url: URL?) -> Bool {
        url?.scheme?.lowercased() == "https" && host(url, isIn: "sasindia.org")
    }

    static func isDonate(_ url: URL?) -> Bool {
        guard isOwn(url), let path = url?.path else { return false }
        return path == "/donate" || path.hasPrefix("/donate/")
    }

    static func host(_ url: URL?, isIn domain: String) -> Bool {
        guard let host = url?.host?.lowercased() else { return false }
        return host == domain || host.hasSuffix("." + domain)
    }
}

extension UIColor {
    convenience init(hex: Int) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }

    static let sasNavy = UIColor(hex: 0x0A0E4E)
    static let sasIndigo = UIColor(hex: 0x282B79)
    static let sasGold = UIColor(hex: 0xEFB32B)
    static let sasPage = UIColor(hex: 0xF7F7FA)
    static let sasMuted = UIColor(hex: 0x475569)
    static let sasLine = UIColor(hex: 0xD9DCE8)
    static let sasTabOff = UIColor(hex: 0xAEB4DC)
}

extension UIViewController {
    func showMessage(_ title: String, _ text: String? = nil) {
        guard presentedViewController == nil else { return }
        let alert = UIAlertController(title: title, message: text, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }

    /// Opens Safari, the phone dialler, Mail and UPI apps.
    func openOutside(_ url: URL) {
        UIApplication.shared.open(url, options: [:]) { [weak self] opened in
            if !opened { self?.showMessage("No app on this phone can open that.") }
        }
    }
}
