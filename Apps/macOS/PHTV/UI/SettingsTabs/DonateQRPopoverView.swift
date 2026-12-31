import SwiftUI

/// The system popover supplies the glass surface; the QR stays opaque for scanning.
struct DonateQRPopoverView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 18) {
            HStack(alignment: .center, spacing: 12) {
                Text(L("Ủng hộ PHTV"))
                    .font(.headline)

                Spacer(minLength: 0)

                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 16, height: 16)
                }
                .adaptiveBorderedButtonStyle()
                .buttonBorderShape(.circle)
                .controlSize(.regular)
                .keyboardShortcut(.cancelAction)
                .help(L("Đóng"))
                .accessibilityLabel(L("Đóng mã QR ủng hộ"))
            }

            // What costs nothing comes first.
            HStack(spacing: 12) {
                SupportTile(
                    title: L("Tặng 1 sao"), place: "GitHub", icon: "star.fill", color: .yellow,
                    destination: PHTVCommunityLinks.sourceCode)
                    .help(L("Mở mã nguồn của PHTV trên GitHub rồi bấm Star ở góc trên"))
                    .accessibilityLabel(L("Tặng 1 sao cho mã nguồn của PHTV trên GitHub"))
                SupportTile(
                    title: L("Đăng ký kênh"), place: "YouTube", icon: "play.rectangle.fill", color: .red,
                    destination: PHTVCommunityLinks.youtube)
                    .help(L("Theo dõi kênh YouTube của Phạm Hùng Tiến để ủng hộ PHTV"))
                    .accessibilityLabel(L("Đăng ký kênh YouTube"))
            }

            qrCode

            Text(L("Quét bằng ngân hàng hoặc MoMo"))
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Link(destination: URL(string: "https://www.paypal.com/paypalme/phamhungtien1404")!) {
                Label(L("Ủng hộ qua PayPal"), systemImage: "arrow.up.right")
                    .frame(maxWidth: .infinity)
            }
            .adaptiveBorderedButtonStyle()
            .controlSize(.large)
            .help(L("Mở trang PayPal của Phạm Hùng Tiến trong trình duyệt"))
        }
        .padding(20)
        .frame(width: 336)
    }

    @ViewBuilder
    private var qrCode: some View {
        if let image = NSImage(named: "donate") {
            Image(nsImage: image)
                .resizable()
                .interpolation(.none)
                .scaledToFit()
                .frame(width: 272, height: 272)
                .padding(12)
                .background(.white, in: RoundedRectangle(cornerRadius: 12))
                .overlay {
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(.primary.opacity(0.08), lineWidth: 1)
                }
                .accessibilityLabel(L("Mã VietQR ủng hộ PHTV qua TPBank"))
        } else {
            ContentUnavailableView(
                L("Không tìm thấy mã QR"),
                systemImage: "qrcode",
                description: Text(L("Vui lòng đóng và mở lại cửa sổ này."))
            )
            .frame(height: 296)
        }
    }
}

/// Opens a page where supporting PHTV takes one click.
private struct SupportTile: View {
    let title: String
    let place: String
    let icon: String
    let color: Color
    let destination: URL

    var body: some View {
        Link(destination: destination) {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 20))
                    .foregroundStyle(color)
                    .frame(height: 26)
                    .accessibilityHidden(true)
                Text(title)
                    .fontWeight(.medium)
                Text(place)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .contentShape(.rect)
        }
        .supportTileSurface()
    }
}

private extension View {
    @ViewBuilder
    func supportTileSurface() -> some View {
        if #available(macOS 26.0, *) {
            self.buttonStyle(.glass)
                .buttonBorderShape(.roundedRectangle(radius: 14))
        } else {
            self.buttonStyle(SupportTileButtonStyle())
        }
    }
}

/// The bordered button of macOS 14 and 15 is made for one line of text.
private struct SupportTileButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(.quaternary.opacity(configuration.isPressed ? 1 : 0.6), in: .rect(cornerRadius: 12))
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(.primary.opacity(0.08), lineWidth: 1)
            }
    }
}

#Preview {
    DonateQRPopoverView()
}
