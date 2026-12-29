import ManagedSettings
import ManagedSettingsUI
import UIKit

/// The screen people see when they open an app or website Clasp is shielding.
/// Without this extension, iOS shows a generic "Restricted" screen.
///
/// The class name must match NSExtensionPrincipalClass in Info.plist.
class ShieldConfigurationExtension: ShieldConfigurationDataSource {
    override func configuration(shielding application: Application) -> ShieldConfiguration {
        shield(for: application.localizedDisplayName)
    }

    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration {
        shield(for: application.localizedDisplayName)
    }

    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        shield(for: webDomain.domain)
    }

    override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration {
        shield(for: webDomain.domain)
    }

    /// Clasp's look: plain background, the mark, one way out.
    /// The colors match the app's theme (the same color sets, copied into this target's catalog).
    private func shield(for name: String?) -> ShieldConfiguration {
        let title = name.map { String(localized: "\($0) is locked") } ?? String(localized: "Locked")
        let ink = color("ThemeInk", or: .label)
        let mark = UIImage(named: "ClaspMark")?.withTintColor(ink, renderingMode: .alwaysOriginal)
        return ShieldConfiguration(
            backgroundColor: color("ThemeBackground", or: .systemBackground),
            icon: mark,
            title: ShieldConfiguration.Label(text: title, color: ink),
            subtitle: ShieldConfiguration.Label(
                text: String(localized: "Tap your Clasp card to unlock your apps."),
                color: color("ThemeMuted", or: .secondaryLabel)
            ),
            primaryButtonLabel: ShieldConfiguration.Label(
                text: String(localized: "Close"), color: color("ThemeOnAccent", or: .systemBackground)
            ),
            primaryButtonBackgroundColor: color("ThemeAccent", or: .label)
        )
    }

    private func color(_ name: String, or fallback: UIColor) -> UIColor {
        UIColor(named: name) ?? fallback
    }
}
