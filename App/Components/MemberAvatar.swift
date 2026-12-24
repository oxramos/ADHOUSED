import ADHOUSEDCore
import SwiftUI

/// Someone in the household: their emoji on a tint of their color.
struct MemberAvatar: View {
    let member: HouseholdMember
    var size: CGFloat = 34

    var body: some View {
        Text(member.emoji)
            .font(.system(size: size * 0.54))
            .frame(width: size, height: size)
            .background(Color(hex: member.accentHex).opacity(0.24), in: .circle)
            .overlay { Circle().strokeBorder(Color(hex: member.accentHex).opacity(0.6), lineWidth: 1) }
            .accessibilityLabel(member.displayName)
    }
}
