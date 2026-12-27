import UIKit

private let bgRed = UIColor(red: 0.88, green: 0.13, blue: 0.26, alpha: 1)
private let bgStore = UserDefaults.standard
private let bgIcons = ["snowflake", "drop.fill", "sparkles", "heart.fill"]

private func bgIcon(_ name: String, _ size: CGFloat, _ color: UIColor) -> UIImage? {
    return UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: size))?.withTintColor(color, renderingMode: .alwaysOriginal)
}

extension UIFont {
    private static func bgStyled(_ font: UIFont) -> UIFont {
        let designs: [UIFontDescriptor.SystemDesign] = [.default, .rounded, .serif, .monospaced]
        let i = bgStore.integer(forKey: "bg_font")
        guard i > 0, i < designs.count, let d = font.fontDescriptor.withDesign(designs[i]) else { return font }
        return UIFont(descriptor: d, size: font.pointSize)
    }
    @objc class func bgRegular(_ size: CGFloat) -> UIFont { return bgStyled(bgRegular(size)) }
    @objc class func bgBold(_ size: CGFloat) -> UIFont { return bgStyled(bgBold(size)) }
    @objc class func bgWeighted(_ size: CGFloat, weight: CGFloat) -> UIFont { return bgStyled(bgWeighted(size, weight: weight)) }
}

private final class BGWindow: UIWindow {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let view = super.hitTest(point, with: event)
        return (view === self || view === rootViewController?.view) ? nil : view
    }
}

final class BloodGram: UIViewController {
    private static var window: UIWindow?
    private let button = UIButton(type: .custom)
    private let snow = CAEmitterLayer()

    static func start() {
        for (old, new) in [("systemFontOfSize:", "bgRegular:"), ("boldSystemFontOfSize:", "bgBold:"), ("systemFontOfSize:weight:", "bgWeighted:weight:")] {
            if let a = class_getClassMethod(UIFont.self, NSSelectorFromString(old)), let b = class_getClassMethod(UIFont.self, NSSelectorFromString(new)) {
                method_exchangeImplementations(a, b)
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            let w = BGWindow(frame: UIScreen.main.bounds)
            w.windowScene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first
            w.windowLevel = UIWindow.Level(rawValue: UIWindow.Level.alert.rawValue - 1)
            w.rootViewController = BloodGram()
            w.isHidden = false
            window = w
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        view.layer.addSublayer(snow)
        button.frame = CGRect(x: view.bounds.width - 58, y: view.bounds.height - 180, width: 46, height: 46)
        button.backgroundColor = bgRed
        button.layer.cornerRadius = 23
        button.setImage(bgIcon("drop.fill", 20, .white), for: .normal)
        button.addTarget(self, action: #selector(openSettings), for: .touchUpInside)
        button.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(drag(_:))))
        view.addSubview(button)
        apply()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if bgStore.bool(forKey: "bg_asked") { return }
        bgStore.set(true, forKey: "bg_asked")
        let alert = UIAlertController(title: "BloodGram", message: "Открыть канал @modvexxis, чтобы подписаться?", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Открыть", style: .default, handler: { _ in BloodGram.openChannel() }))
        alert.addAction(UIAlertAction(title: "Не сейчас", style: .cancel, handler: nil))
        present(alert, animated: true, completion: nil)
    }

    static func openChannel() {
        if let url = URL(string: "tg://resolve?domain=modvexxis") {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
    }

    @objc private func drag(_ pan: UIPanGestureRecognizer) { button.center = pan.location(in: view) }

    @objc private func openSettings() {
        let list = BGSettings(style: .insetGrouped)
        list.onChange = { [weak self] in self?.apply() }
        present(UINavigationController(rootViewController: list), animated: true, completion: nil)
    }

    func apply() {
        snow.emitterCells = nil
        guard bgStore.bool(forKey: "bg_snow") else { return }
        let index = min(max(bgStore.integer(forKey: "bg_symbol"), 0), 3)
        let color = index == 0 ? UIColor.white : bgRed
        let image = UIGraphicsImageRenderer(size: CGSize(width: 24, height: 24)).image { _ in
            bgIcon(bgIcons[index], 18, color)?.draw(in: CGRect(x: 2, y: 2, width: 20, height: 20))
        }
        let cell = CAEmitterCell()
        cell.contents = image.cgImage
        cell.birthRate = bgStore.bool(forKey: "bg_more") ? 12 : 4
        cell.lifetime = 14
        cell.velocity = 70
        cell.velocityRange = 30
        cell.emissionLongitude = .pi
        cell.emissionRange = 0.4
        cell.scale = 0.6
        cell.scaleRange = 0.3
        cell.yAcceleration = 8
        snow.emitterShape = .line
        snow.emitterPosition = CGPoint(x: view.bounds.midX, y: -20)
        snow.emitterSize = CGSize(width: view.bounds.width, height: 1)
        snow.emitterCells = [cell]
    }
}

private final class BGSettings: UITableViewController {
    var onChange: (() -> Void)?
    private let toggles = [("bg_ghost", "Невидимка: не в сети"), ("bg_typing", "Скрывать набор текста"), ("bg_snow", "Снегопад"), ("bg_more", "Много частиц")]

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Настройки BloodGram"
        overrideUserInterfaceStyle = .dark
        view.tintColor = bgRed
    }
    override func numberOfSections(in tableView: UITableView) -> Int { return 4 }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { return section == 0 ? toggles.count : 1 }
    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        return ["Приватность и эффекты", "Что падает", "Стиль текста (после перезапуска)", "Канал"][section]
    }
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        cell.selectionStyle = .none
        if indexPath.section == 0 {
            cell.textLabel?.text = toggles[indexPath.row].1
            let sw = UISwitch()
            sw.onTintColor = bgRed
            sw.tag = indexPath.row
            sw.isOn = bgStore.bool(forKey: toggles[indexPath.row].0)
            sw.addTarget(self, action: #selector(flip(_:)), for: .valueChanged)
            cell.accessoryView = sw
        } else if indexPath.section == 3 {
            cell.textLabel?.text = "Открыть @modvexxis"
        } else {
            let items: [Any] = indexPath.section == 1 ? bgIcons.compactMap({ UIImage(systemName: $0) }) : ["Обычный", "Круглый", "Засечки", "Моно"]
            let seg = UISegmentedControl(items: items)
            seg.tag = indexPath.section
            seg.selectedSegmentIndex = bgStore.integer(forKey: indexPath.section == 1 ? "bg_symbol" : "bg_font")
            seg.addTarget(self, action: #selector(pick(_:)), for: .valueChanged)
            seg.frame = CGRect(x: 12, y: 6, width: cell.contentView.bounds.width - 24, height: 32)
            seg.autoresizingMask = [.flexibleWidth]
            cell.contentView.addSubview(seg)
        }
        return cell
    }
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        if indexPath.section == 3 { dismiss(animated: true, completion: { BloodGram.openChannel() }) }
    }
    @objc private func flip(_ sw: UISwitch) { bgStore.set(sw.isOn, forKey: toggles[sw.tag].0); onChange?() }
    @objc private func pick(_ seg: UISegmentedControl) {
        bgStore.set(seg.selectedSegmentIndex, forKey: seg.tag == 1 ? "bg_symbol" : "bg_font")
        onChange?()
    }
}
