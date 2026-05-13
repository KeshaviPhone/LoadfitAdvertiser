//
//  ViewController.swift
//  Loadfit-Advertiser
//
//  Created by Dharmesh on 13/02/26.
//
//  UI built with UIScrollView + UIStackView (no UITableView) for reliable rendering.
//

import UIKit

// MARK: - ChannelRowView

/// A single row for one channel: label + Advertise switch + Error switch.
final class ChannelRowView: UIView {
    let channelID: String

    private let nameLabel: UILabel = {
        let l = UILabel()
        l.translatesAutoresizingMaskIntoConstraints = false
        l.font = .preferredFont(forTextStyle: .body)
        return l
    }()

    let advertiseSwitch: UISwitch = {
        let s = UISwitch()
        s.translatesAutoresizingMaskIntoConstraints = false
        return s
    }()

    let errorSwitch: UISwitch = {
        let s = UISwitch()
        s.translatesAutoresizingMaskIntoConstraints = false
        s.isEnabled = false
        return s
    }()

    private let advertiseLabel: UILabel = {
        let l = UILabel()
        l.translatesAutoresizingMaskIntoConstraints = false
        l.text = "Advertise"
        l.font = .preferredFont(forTextStyle: .caption1)
        l.textColor = .secondaryLabel
        return l
    }()

    private let errorLabel: UILabel = {
        let l = UILabel()
        l.translatesAutoresizingMaskIntoConstraints = false
        l.text = "Error"
        l.font = .preferredFont(forTextStyle: .caption1)
        l.textColor = .secondaryLabel
        return l
    }()

    init(channelID: String) {
        self.channelID = channelID
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = .secondarySystemBackground

        nameLabel.text = "Channel \(channelID)"

        addSubview(nameLabel)
        addSubview(advertiseLabel)
        addSubview(advertiseSwitch)
        addSubview(errorLabel)
        addSubview(errorSwitch)

        NSLayoutConstraint.activate([
            nameLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            nameLabel.centerYAnchor.constraint(equalTo: centerYAnchor),

            advertiseLabel.leadingAnchor.constraint(equalTo: nameLabel.trailingAnchor, constant: 16),
            advertiseLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            advertiseSwitch.leadingAnchor.constraint(equalTo: advertiseLabel.trailingAnchor, constant: 4),
            advertiseSwitch.centerYAnchor.constraint(equalTo: centerYAnchor),

            errorSwitch.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            errorSwitch.centerYAnchor.constraint(equalTo: centerYAnchor),
            errorLabel.trailingAnchor.constraint(equalTo: errorSwitch.leadingAnchor, constant: -4),
            errorLabel.centerYAnchor.constraint(equalTo: centerYAnchor),

            heightAnchor.constraint(equalToConstant: 52),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

// MARK: - TotalErrorRowView

private final class TotalErrorRowView: UIView {
    let titleLabel: UILabel = {
        let l = UILabel()
        l.translatesAutoresizingMaskIntoConstraints = false
        l.font = .preferredFont(forTextStyle: .subheadline)
        return l
    }()

    let errorSwitch: UISwitch = {
        let s = UISwitch()
        s.translatesAutoresizingMaskIntoConstraints = false
        return s
    }()

    init(title: String) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = title
        addSubview(titleLabel)
        addSubview(errorSwitch)
        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            errorSwitch.trailingAnchor.constraint(equalTo: trailingAnchor),
            errorSwitch.centerYAnchor.constraint(equalTo: centerYAnchor),
            heightAnchor.constraint(equalToConstant: 44),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

// MARK: - ViewController

final class ViewController: UIViewController {

    private var channels: [AdvertiserChannel] = makeDefaultChannels()
    private var gwtSendError = false
    private var nttSendError = false
    private var channelRows: [ChannelRowView] = []

    // 1. Header — Status Label
    private let statusLabel: UILabel = {
        let l = UILabel()
        l.translatesAutoresizingMaskIntoConstraints = false
        l.numberOfLines = 0
        l.textAlignment = .center
        l.text = "Tap Start to advertise as K4-Mock"
        l.font = .preferredFont(forTextStyle: .body)
        return l
    }()

    // 2. Main Action — Start/Stop Button
    private let startStopButton: UIButton = {
        let b = UIButton(type: .system)
        b.translatesAutoresizingMaskIntoConstraints = false
        b.setTitle("Start advertising", for: .normal)
        b.titleLabel?.font = .preferredFont(forTextStyle: .headline)
        return b
    }()

    // 3. Global Controls — GWT Error
    private let gwtErrorRow: TotalErrorRowView = {
        let r = TotalErrorRowView(title: "GWT (Gross Total) Error")
        r.translatesAutoresizingMaskIntoConstraints = false
        return r
    }()

    // 4. Global Controls — NTT Error
    private let nttErrorRow: TotalErrorRowView = {
        let r = TotalErrorRowView(title: "NTT (Net Total) Error")
        r.translatesAutoresizingMaskIntoConstraints = false
        return r
    }()

    // 5. Channel List — ScrollView + StackView (replaces UITableView)
    private let scrollView: UIScrollView = {
        let s = UIScrollView()
        s.translatesAutoresizingMaskIntoConstraints = false
        s.backgroundColor = .systemGroupedBackground
        s.showsVerticalScrollIndicator = true
        s.alwaysBounceVertical = true
        return s
    }()

    private let channelStackView: UIStackView = {
        let s = UIStackView()
        s.translatesAutoresizingMaskIntoConstraints = false
        s.axis = .vertical
        s.spacing = 4
        s.alignment = .fill
        s.distribution = .fill
        return s
    }()

    private let channelListHeaderLabel: UILabel = {
        let l = UILabel()
        l.translatesAutoresizingMaskIntoConstraints = false
        l.text = "Channels (A–L)"
        l.font = .preferredFont(forTextStyle: .headline)
        l.textColor = .secondaryLabel
        return l
    }()

    private lazy var bleManager: BLEPeripheralManager = {
        let m = BLEPeripheralManager()
        m.frameGenerator = { [weak self] in
            guard let self else { return "" }
            return buildPayloadFrame(
                channels: self.channels,
                gwtSendError: self.gwtSendError,
                nttSendError: self.nttSendError,
                unit: "kg"
            )
        }
        return m
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        title = "BLE Advertiser"

        // Add all views to hierarchy
        view.addSubview(statusLabel)
        view.addSubview(startStopButton)
        view.addSubview(gwtErrorRow)
        view.addSubview(nttErrorRow)
        view.addSubview(scrollView)
        scrollView.addSubview(channelStackView)
        channelStackView.addArrangedSubview(channelListHeaderLabel)

        // Build 12 channel rows and wire them to channel state
        for (index, channel) in channels.enumerated() {
            let row = ChannelRowView(channelID: channel.channelID)
            row.advertiseSwitch.isOn = channel.isAdvertised
            row.errorSwitch.isOn = channel.sendError
            row.errorSwitch.isEnabled = channel.isAdvertised

            row.advertiseSwitch.addTarget(self, action: #selector(advertiseSwitchChanged(_:)), for: .valueChanged)
            row.errorSwitch.addTarget(self, action: #selector(errorSwitchChanged(_:)), for: .valueChanged)

            row.advertiseSwitch.tag = index
            row.errorSwitch.tag = index

            channelRows.append(row)
            channelStackView.addArrangedSubview(row)
        }

        gwtErrorRow.errorSwitch.addTarget(self, action: #selector(gwtErrorChanged), for: .valueChanged)
        nttErrorRow.errorSwitch.addTarget(self, action: #selector(nttErrorChanged), for: .valueChanged)
        startStopButton.addTarget(self, action: #selector(toggleAdvertising), for: .touchUpInside)

        NSLayoutConstraint.activate([
            // 1. Status Label
            statusLabel.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            statusLabel.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            statusLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),

            // 2. Start/Stop Button
            startStopButton.centerXAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerXAnchor),
            startStopButton.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 12),

            // 3. GWT Error Row
            gwtErrorRow.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            gwtErrorRow.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            gwtErrorRow.topAnchor.constraint(equalTo: startStopButton.bottomAnchor, constant: 16),

            // 4. NTT Error Row
            nttErrorRow.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            nttErrorRow.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            nttErrorRow.topAnchor.constraint(equalTo: gwtErrorRow.bottomAnchor, constant: 8),

            // 5. Scroll View — fills remaining space
            scrollView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: nttErrorRow.bottomAnchor, constant: 12),
            scrollView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),

            // Stack inside scroll view
            channelStackView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor, constant: 16),
            channelStackView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor, constant: -16),
            channelStackView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 8),
            channelStackView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -16),
            channelStackView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -32),
        ])

        bleManager.onStateChange = { [weak self] text in
            self?.statusLabel.text = text
        }
    }

    @objc private func advertiseSwitchChanged(_ sender: UISwitch) {
        let index = sender.tag
        guard index >= 0, index < channels.count else { return }
        channels[index].isAdvertised = sender.isOn
        channelRows[index].errorSwitch.isEnabled = sender.isOn
    }

    @objc private func errorSwitchChanged(_ sender: UISwitch) {
        let index = sender.tag
        guard index >= 0, index < channels.count else { return }
        channels[index].sendError = sender.isOn
    }

    @objc private func gwtErrorChanged() {
        gwtSendError = gwtErrorRow.errorSwitch.isOn
    }

    @objc private func nttErrorChanged() {
        nttSendError = nttErrorRow.errorSwitch.isOn
    }

    @objc private func toggleAdvertising() {
        if bleManager.isAdvertising {
            bleManager.stopAdvertising()
            startStopButton.setTitle("Start advertising", for: .normal)
        } else {
            bleManager.startAdvertising()
            startStopButton.setTitle("Stop advertising", for: .normal)
        }
    }
}
