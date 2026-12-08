import DesignSystem
import SwiftUI

/// Every launch starts here (ONB-R01): the grape bunches over the green, no text.
public struct SplashView: View {
    public init() {}

    public var body: some View {
        ZStack {
            PageBackground(photoOpacity: OnboardingView.photoOpacity)
            GrapeLoop(.screen)
        }
    }
}
