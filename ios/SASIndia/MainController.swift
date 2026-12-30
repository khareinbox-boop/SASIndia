import SwiftUI
import UIKit
import WebKit

/// Native home screen and tab bar around the live pages of sasindia.org.
final class MainController: UITabBarController, UITabBarControllerDelegate,
                            UINavigationControllerDelegate {

    enum Tab: Int { case home, report, track, donate, admin }

    private let homeModel = HomeModel()
    private let homeNav = UINavigationController()
    private let adminNav = UINavigationController()
    private var splash: UIView?

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }
    override var childForStatusBarStyle: UIViewController? { nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        delegate = self
        view.backgroundColor = .sasNavy
        styleBars()

        let home = UIHostingController(rootView: HomeView(
            model: homeModel,
            openTab: { [weak self] in self?.show($0) },
            openPage: { [weak self] in self?.openFromHome($0) },
            openOutside: { [weak self] in self?.openOutside($0) },
            logOut: { [weak self] in self?.confirmLogout() }))
        home.view.backgroundColor = .sasNavy
        homeNav.delegate = self
        homeNav.setNavigationBarHidden(true, animated: false)
        homeNav.viewControllers = [home]
        homeNav.tabBarItem = item("Home", "house.fill")

        let donate = UIHostingController(rootView: DonateView(
            open: { [weak self] in self?.openOutside(Site.donate) }))
        donate.view.backgroundColor = .sasPage
        donate.tabBarItem = item("Donate", "heart.fill")

        adminNav.viewControllers = [makeAdminPane()]
        adminNav.tabBarItem = item("Login", "person.fill")

        viewControllers = [
            homeNav,
            webTab("Report", "Report a case", "/cases/register", "exclamationmark.triangle.fill"),
            webTab("Track", "Track my case", "/cases/track", "magnifyingglass"),
            donate,
            adminNav,
        ]
        refreshStaffViews()

        NotificationCenter.default.addObserver(self, selector: #selector(openAdminFromAlert),
                                               name: AdminSession.openPanel, object: nil)
        if AdminSession.openPanelRequested {
            openAdminFromAlert()
        } else {
            showSplash()
        }
    }

    // MARK: Tabs

    private func item(_ title: String, _ symbol: String) -> UITabBarItem {
        UITabBarItem(title: title, image: UIImage(systemName: symbol), selectedImage: nil)
    }

    private func webTab(_ tab: String, _ title: String, _ path: String,
                        _ symbol: String) -> UIViewController {
        let nav = UINavigationController(rootViewController: WebPane(title: title, path: path))
        nav.tabBarItem = item(tab, symbol)
        return nav
    }

    private func makeAdminPane() -> WebPane {
        let pane = WebPane(title: "Admin panel", path: "/admin")
        pane.onPageShown = { [weak self] pane, url in self?.checkLogin(pane, url) }
        return pane
    }

    private func show(_ tab: Tab) {
        selectedIndex = tab.rawValue
    }

    private func openFromHome(_ link: Site.Link) {
        let pane = WebPane(title: link.title, path: link.path)
        pane.onClose = { [weak self] in self?.homeNav.popToRootViewController(animated: true) }
        homeNav.pushViewController(pane, animated: true)
    }

    /// The home screen has its own header, so only pages opened from it get a title bar.
    func navigationController(_ nav: UINavigationController, willShow page: UIViewController,
                              animated: Bool) {
        nav.setNavigationBarHidden(page === nav.viewControllers.first, animated: animated)
    }

    func tabBarController(_ tabBarController: UITabBarController,
                          didSelect viewController: UIViewController) {
        if viewController === homeNav { homeNav.popToRootViewController(animated: false) }
    }

    private func styleBars() {
        let tabs = UITabBarAppearance()
        tabs.configureWithOpaqueBackground()
        tabs.backgroundColor = .sasNavy
        tabs.stackedLayoutAppearance.normal.iconColor = .sasTabOff
        tabs.stackedLayoutAppearance.normal.titleTextAttributes = [.foregroundColor: UIColor.sasTabOff]
        tabs.stackedLayoutAppearance.selected.iconColor = .sasGold
        tabs.stackedLayoutAppearance.selected.titleTextAttributes = [.foregroundColor: UIColor.sasGold]
        tabBar.standardAppearance = tabs
        tabBar.scrollEdgeAppearance = tabs

        let bar = UINavigationBarAppearance()
        bar.configureWithOpaqueBackground()
        bar.backgroundColor = .sasNavy
        bar.titleTextAttributes = [.foregroundColor: UIColor.white]
        UINavigationBar.appearance().standardAppearance = bar
        UINavigationBar.appearance().scrollEdgeAppearance = bar
        UINavigationBar.appearance().tintColor = .white
    }

    // MARK: Admin login

    /// The website sends signed-out visitors from /admin to /admin/login, so the address
    /// shows whether an admin is signed in.
    private func checkLogin(_ pane: WebPane, _ url: URL) {
        guard Site.isOwn(url) else { return }
        if url.path.hasPrefix("/admin/login") {
            setLoggedIn(false)
        } else if url.path == "/admin" || url.path.hasPrefix("/admin/") {
            // Wait a moment in case the page is about to redirect to the login form.
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self, weak pane] in
                guard let self = self, let pane = pane, pane.isShowing(url),
                      self.adminNav.viewControllers.first === pane else { return }
                self.setLoggedIn(true)
            }
        }
    }

    private func setLoggedIn(_ loggedIn: Bool) {
        guard AdminSession.isLoggedIn != loggedIn else { return }
        AdminSession.isLoggedIn = loggedIn
        refreshStaffViews()
        if loggedIn {
            AdminSession.startAlerts()
        } else {
            AdminSession.stopAlerts()
        }
    }

    private func refreshStaffViews() {
        homeModel.isAdmin = AdminSession.isLoggedIn
        adminNav.tabBarItem.title = AdminSession.isLoggedIn ? "Admin" : "Login"
    }

    private func confirmLogout() {
        let alert = UIAlertController(title: "Log out of the admin panel?",
                                      message: "New case alerts will stop on this phone.",
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Log out", style: .destructive) { [weak self] _ in
            self?.logOut()
        })
        present(alert, animated: true)
    }

    private func logOut() {
        setLoggedIn(false)
        // Remove the old page first so it can't act on the login while data is cleared.
        adminNav.viewControllers = [UIViewController()]
        WKWebsiteDataStore.default().removeData(
            ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast
        ) { [weak self] in
            guard let self = self else { return }
            self.adminNav.viewControllers = [self.makeAdminPane()]
            self.homeNav.popToRootViewController(animated: false)
            self.show(.home)
            self.showMessage("You are logged out.")
        }
    }

    @objc private func openAdminFromAlert() {
        AdminSession.openPanelRequested = false
        closeSplash()
        // Start fresh so the case that triggered the alert is in the list.
        adminNav.viewControllers = [makeAdminPane()]
        show(.admin)
    }

    // MARK: Opening screen

    private func showSplash() {
        let cover = UIView(frame: view.bounds)
        cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        cover.backgroundColor = .sasNavy

        let logo = UIImageView(image: UIImage(named: "Logo"))
        logo.contentMode = .scaleAspectFit
        logo.widthAnchor.constraint(equalToConstant: 230).isActive = true
        logo.heightAnchor.constraint(equalToConstant: 191).isActive = true

        let stack = UIStackView(arrangedSubviews: [
            logo,
            label("Society for Animal Safety (SAS) India", .title2, .white),
            label("A core Animal Welfare litigation Organization", .callout, .sasGold),
        ])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 8
        stack.setCustomSpacing(28, after: logo)
        stack.translatesAutoresizingMaskIntoConstraints = false
        cover.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerYAnchor.constraint(equalTo: cover.centerYAnchor),
            stack.leadingAnchor.constraint(equalTo: cover.leadingAnchor, constant: 32),
            stack.trailingAnchor.constraint(equalTo: cover.trailingAnchor, constant: -32),
        ])

        cover.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(closeSplash)))
        view.addSubview(cover)
        splash = cover
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in self?.closeSplash() }
    }

    private func label(_ text: String, _ style: UIFont.TextStyle, _ color: UIColor) -> UILabel {
        let label = UILabel()
        label.text = text
        label.textColor = color
        label.font = .preferredFont(forTextStyle: style)
        label.adjustsFontForContentSizeCategory = true
        label.textAlignment = .center
        label.numberOfLines = 0
        return label
    }

    @objc private func closeSplash() {
        guard let cover = splash else { return }
        splash = nil
        UIView.animate(withDuration: 0.25, animations: { cover.alpha = 0 },
                       completion: { _ in cover.removeFromSuperview() })
    }
}
