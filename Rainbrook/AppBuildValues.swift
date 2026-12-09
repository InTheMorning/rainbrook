import Foundation
import RainbrookCore
import RainbrookBuildValues

/// musicindex ADR 0083: the build values of this build. Each surface uses this value.
/// The version comes from `CFBundleShortVersionString`. The plugin `BuildValuesPlugin` gives the git revision and
/// the build time through the module `RainbrookBuildValues`, in the xtool build and in the Xcode build.
enum AppBuildValues {
    static let current: BuildValues = {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
        return BuildValues(
            name: "Rainbrook", version: version,
            gitRevision: GeneratedBuildValues.gitRevision, builtAt: GeneratedBuildValues.builtAt
        )
    }()
}
