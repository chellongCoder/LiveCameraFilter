import GoogleMobileAds
import SwiftUI

enum NativeAdSlotStyle {
    case compact
    case medium
    case expanded

    var height: CGFloat {
        switch self {
        case .compact:
            64
        case .medium:
            92
        case .expanded:
            132
        }
    }

    var showsMedia: Bool {
        self == .expanded
    }
}

struct NativeAdSlotView: View {
    @StateObject private var loader: NativeAdLoader

    private let style: NativeAdSlotStyle

    init(style: NativeAdSlotStyle, storage: UserDefaultsService = .shared) {
        self.style = style
        _loader = StateObject(wrappedValue: NativeAdLoader(storage: storage))
    }

    var body: some View {
        Group {
            if loader.shouldShowAds, let nativeAd = loader.nativeAd {
                AdMobNativeAdRepresentable(nativeAd: nativeAd, style: style)
                    .frame(height: style.height)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            } else {
                Color.clear.frame(height: 0)
            }
        }
        .task {
            loader.loadIfNeeded()
        }
    }
}

private struct AdMobNativeAdRepresentable: UIViewRepresentable {
    let nativeAd: NativeAd
    let style: NativeAdSlotStyle

    func makeUIView(context: Context) -> ProgrammaticNativeAdView {
        ProgrammaticNativeAdView(style: style)
    }

    func updateUIView(_ uiView: ProgrammaticNativeAdView, context: Context) {
        uiView.configure(with: nativeAd)
    }
}

private final class ProgrammaticNativeAdView: GoogleMobileAds.NativeAdView {
    private let style: NativeAdSlotStyle
    private let contentStack = UIStackView()
    private let copyStack = UIStackView()
    private let headlineLabel = UILabel()
    private let bodyLabel = UILabel()
    private let callToActionButton = UIButton(type: .system)
    private let iconImageView = UIImageView()
    private let adBadgeLabel = UILabel()
    private let adMediaView = MediaView()

    init(style: NativeAdSlotStyle) {
        self.style = style
        super.init(frame: .zero)
        setupView()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }

    func configure(with nativeAd: NativeAd) {
        self.nativeAd = nil

        headlineLabel.text = nativeAd.headline
        bodyLabel.text = nativeAd.body
        bodyLabel.isHidden = nativeAd.body == nil || style == .compact

        callToActionButton.setTitle(nativeAd.callToAction, for: .normal)
        callToActionButton.isHidden = nativeAd.callToAction == nil

        iconImageView.image = nativeAd.icon?.image
        iconImageView.isHidden = nativeAd.icon == nil

        adMediaView.mediaContent = nativeAd.mediaContent
        adMediaView.isHidden = !style.showsMedia

        self.nativeAd = nativeAd
    }

    private func setupView() {
        backgroundColor = UIColor.white.withAlphaComponent(0.92)
        layer.borderColor = UIColor.black.withAlphaComponent(0.08).cgColor
        layer.borderWidth = 1
        clipsToBounds = true

        setupRegisteredViews()
        setupTypography()
        setupLayout()
    }

    private func setupRegisteredViews() {
        mediaView = adMediaView
        headlineView = headlineLabel
        bodyView = bodyLabel
        callToActionView = callToActionButton
        iconView = iconImageView

        callToActionButton.isUserInteractionEnabled = false
    }

    private func setupTypography() {
        headlineLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        headlineLabel.textColor = .black
        headlineLabel.numberOfLines = 2

        bodyLabel.font = .systemFont(ofSize: 12, weight: .regular)
        bodyLabel.textColor = UIColor.black.withAlphaComponent(0.66)
        bodyLabel.numberOfLines = 2

        adBadgeLabel.text = "Ad"
        adBadgeLabel.font = .systemFont(ofSize: 10, weight: .bold)
        adBadgeLabel.textColor = UIColor.black.withAlphaComponent(0.72)
        adBadgeLabel.backgroundColor = UIColor.systemYellow.withAlphaComponent(0.85)
        adBadgeLabel.textAlignment = .center
        adBadgeLabel.layer.cornerRadius = 3
        adBadgeLabel.clipsToBounds = true

        callToActionButton.titleLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
        callToActionButton.tintColor = .white
        callToActionButton.backgroundColor = .black
        callToActionButton.contentEdgeInsets = UIEdgeInsets(top: 7, left: 12, bottom: 7, right: 12)
        callToActionButton.layer.cornerRadius = 6
        callToActionButton.clipsToBounds = true

        iconImageView.contentMode = .scaleAspectFill
        iconImageView.layer.cornerRadius = 8
        iconImageView.clipsToBounds = true
        adMediaView.contentMode = .scaleAspectFill
    }

    private func setupLayout() {
        contentStack.axis = .horizontal
        contentStack.alignment = .center
        contentStack.spacing = 10
        contentStack.translatesAutoresizingMaskIntoConstraints = false

        copyStack.axis = .vertical
        copyStack.spacing = 3
        copyStack.alignment = .leading

        let headlineRow = UIStackView(arrangedSubviews: [adBadgeLabel, headlineLabel])
        headlineRow.axis = .horizontal
        headlineRow.spacing = 6
        headlineRow.alignment = .center

        copyStack.addArrangedSubview(headlineRow)
        copyStack.addArrangedSubview(bodyLabel)

        addSubview(contentStack)
        contentStack.addArrangedSubview(iconImageView)

        if style.showsMedia {
            contentStack.addArrangedSubview(adMediaView)
        }

        contentStack.addArrangedSubview(copyStack)
        contentStack.addArrangedSubview(callToActionButton)

        NSLayoutConstraint.activate([
            contentStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            contentStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            contentStack.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            contentStack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),

            iconImageView.widthAnchor.constraint(equalToConstant: 42),
            iconImageView.heightAnchor.constraint(equalToConstant: 42),

            adBadgeLabel.widthAnchor.constraint(equalToConstant: 24),
            adBadgeLabel.heightAnchor.constraint(equalToConstant: 16),

            callToActionButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 30),
            callToActionButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 72)
        ])

        if style.showsMedia {
            NSLayoutConstraint.activate([
                adMediaView.widthAnchor.constraint(equalToConstant: 92),
                adMediaView.heightAnchor.constraint(equalToConstant: 92)
            ])
        }

        copyStack.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        headlineLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        callToActionButton.setContentCompressionResistancePriority(.required, for: .horizontal)
    }
}
