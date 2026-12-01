@testable import Leap
import Testing

@Suite("Accessibility startup")
struct AccessibilityTests {
    @Test("requests permission on the first untrusted launch")
    func requestsOnFirstUntrustedLaunch() {
        #expect(Accessibility.shouldRequestOnLaunch(
            isTrusted: false,
            hasCompletedOnboarding: false
        ))
    }

    @Test("does not request permission when already trusted")
    func skipsTrustedLaunch() {
        #expect(!Accessibility.shouldRequestOnLaunch(
            isTrusted: true,
            hasCompletedOnboarding: false
        ))
    }

    @Test("does not repeat a declined or dismissed request")
    func skipsCompletedOnboarding() {
        #expect(!Accessibility.shouldRequestOnLaunch(
            isTrusted: false,
            hasCompletedOnboarding: true
        ))
    }
}
