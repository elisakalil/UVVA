import DesignSystem
import SwiftUI

/// The empty tab's call (FRI-R06): the engraved grapes, "Find out what your friends like to drink" in the brush
/// lettering, and "Invite friends", which opens the contacts list of the Onboarding.
/// With the contacts refused, the button opens the Settings and says why underneath.
struct FriendsCompareCall: View {
    var resources: FriendsResourcesUIModel
    var isDenied: Bool
    var onAdd: () -> Void
    var onOpenSettings: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            UVVAIllustration.grape(4)
                .resizable()
                .scaledToFit()
                .frame(width: 64, height: 90)
                .accessibilityHidden(true)
            Text(resources.compareTitleText.uppercased())
                .font(UVVAFont.redGrapes(18))
                .tracking(0.4)
                .lineSpacing(3)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                // Narrow enough to break into two even lines, in English and in Portuguese.
                .frame(maxWidth: 240)
                .padding(.top, 20)
                .accessibilityAddTraits(.isHeader)
            // The small outline pill of Quick add, not the tall filled one: the call invites, it does not push.
            FriendsPillButton(title: isDenied ? resources.openSettingsText : resources.addFriendsText,
                              isSolid: false, action: isDenied ? onOpenSettings : onAdd)
                .padding(.top, 18)
            if isDenied {
                Text(resources.deniedAccessText)
                    .font(UVVAFont.sans(11.5))
                    .lineSpacing(3)
                    .opacity(0.7)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 14)
            }
        }
        .frame(maxWidth: .infinity)
    }
}
