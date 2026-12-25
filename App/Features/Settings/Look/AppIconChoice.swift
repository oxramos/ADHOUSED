import UIKit

/// The icons the app can have on the Home Screen, named after the themes they go with.
enum AppIconChoice: CaseIterable, Identifiable {
    case original, linen, tokyoNight, catppuccin, matteBlack, cyberpunk, amber, slate

    var id: Self { self }

    @MainActor
    static var current: AppIconChoice {
        let name = UIApplication.shared.alternateIconName
        return allCases.first { $0.iconName == name } ?? .original
    }

    var title: String {
        switch self {
        case .original: "Original"
        case .linen: "Linen"
        case .tokyoNight: "Tokyo Night"
        case .catppuccin: "Catppuccin"
        case .matteBlack: "Matte Black"
        case .cyberpunk: "Cyberpunk"
        case .amber: "Amber"
        case .slate: "Slate"
        }
    }

    /// What iOS calls it. The original has no name.
    var iconName: String? {
        switch self {
        case .original: nil
        case .linen: "AppIconQuietLinen"
        case .tokyoNight: "AppIconOmarchyTokyo"
        case .catppuccin: "AppIconOmarchyCatppuccin"
        case .matteBlack: "AppIconOmarchyMatte"
        case .cyberpunk: "AppIconOmarchyCyberpunk"
        case .amber: "AppIconOmarchyAmber"
        case .slate: "AppIconQuattroMinimal"
        }
    }

    /// An app can't show its own icons, so `AppIconPictures` has a small copy of each.
    var pictureName: String {
        switch self {
        case .original: "IconOriginal"
        case .linen: "IconLinen"
        case .tokyoNight: "IconTokyoNight"
        case .catppuccin: "IconCatppuccin"
        case .matteBlack: "IconMatteBlack"
        case .cyberpunk: "IconCyberpunk"
        case .amber: "IconAmber"
        case .slate: "IconSlate"
        }
    }
}
