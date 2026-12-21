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

    /// Clasp's look: plain background, a closed ring, one way out.
    private func shield(for name: String?) -> ShieldConfiguration {
        let title = name.map { String(localized: "\($0) is clasped") } ?? String(localized: "Clasped")
        let ring = UIImage(systemName: "circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 48, weight: .bold))?
            .withTintColor(.label, renderingMode: .alwaysOriginal)
        return ShieldConfiguration(
            backgroundColor: .systemBackground,
            icon: ring,
            title: ShieldConfiguration.Label(text: title, color: .label),
            subtitle: ShieldConfiguration.Label(
                text: String(localized: "Tap your Clasp card to release your apps."),
                color: .secondaryLabel
            ),
            primaryButtonLabel: ShieldConfiguration.Label(text: String(localized: "Close"), color: .systemBackground),
            primaryButtonBackgroundColor: .label
        )
    }
}
