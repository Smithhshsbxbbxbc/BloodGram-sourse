import LocalAuthentication
import UIKit

private let bgStore = UserDefaults.standard
private var bgRed: UIColor {
    let colors: [(CGFloat, CGFloat, CGFloat)] = [(0.88, 0.13, 0.26), (0.55, 0.05, 0.12), (0.93, 0.29, 0.55), (0.55, 0.3, 0.9), (0.95, 0.45, 0.1)]
    let c = colors[min(max(bgStore.integer(forKey: "bg_color"), 0), colors.count - 1)]
    return UIColor(red: c.0, green: c.1, blue: c.2, alpha: 1)
}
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
    private let pill = UIButton(type: .custom)
    private let shade = UIView()
    private let vignette = CAGradientLayer()
    private var cover: UIVisualEffectView?
    private var lock: UIButton?
    private var timer: Foundation.Timer?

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
        shade.isUserInteractionEnabled = false
        view.addSubview(shade)
        vignette.type = .radial
        vignette.startPoint = CGPoint(x: 0.5, y: 0.5)
        vignette.endPoint = CGPoint(x: 1.2, y: 1.2)
        view.layer.addSublayer(vignette)
        view.layer.addSublayer(snow)
        button.frame = CGRect(x: view.bounds.width - 58, y: view.bounds.height - 180, width: 46, height: 46)
        button.backgroundColor = bgRed
        button.layer.cornerRadius = 23
        button.setImage(bgIcon("drop.fill", 20, .white), for: .normal)
        button.addTarget(self, action: #selector(openSettings), for: .touchUpInside)
        button.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(drag(_:))))
        pill.setTitle("  BLOODGRAM", for: .normal)
        pill.setImage(bgIcon("drop.fill", 12, bgRed), for: .normal)
        pill.titleLabel?.font = UIFont.boldSystemFont(ofSize: 13)
        pill.backgroundColor = UIColor(red: 0.12, green: 0.03, blue: 0.05, alpha: 0.95)
        pill.layer.cornerRadius = 12
        pill.layer.borderWidth = 1
        pill.layer.borderColor = bgRed.cgColor
        pill.addTarget(self, action: #selector(openSettings), for: .touchUpInside)
        view.addSubview(pill)
        pill.addGestureRecognizer(UILongPressGestureRecognizer(target: self, action: #selector(quickGhost(_:))))
        UIDevice.current.isBatteryMonitoringEnabled = true
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(hideContent), name: UIApplication.willResignActiveNotification, object: nil)
        center.addObserver(self, selector: #selector(showContent), name: UIApplication.didBecomeActiveNotification, object: nil)
        center.addObserver(self, selector: #selector(lockApp), name: UIApplication.didEnterBackgroundNotification, object: nil)
        timer = Foundation.Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.tick() }
        center.addObserver(self, selector: #selector(openSettings), name: Notification.Name("bgOpenSettings"), object: nil)
        lockApp()
        apply()
    }

    private func tick() {
        var text = bgStore.string(forKey: "bg_title") ?? "BLOODGRAM"
        if bgStore.bool(forKey: "bg_clock") {
            let f = DateFormatter()
            f.dateFormat = "HH:mm:ss"
            text = f.string(from: Date())
        }
        if bgStore.bool(forKey: "bg_battery") { text += " \(Int(max(UIDevice.current.batteryLevel, 0) * 100))%" }
        pill.setTitle("  " + text, for: .normal)
        let hour = Calendar.current.component(.hour, from: Date())
        let night = bgStore.bool(forKey: "bg_night") && (hour >= 22 || hour < 7)
        let hidden = bgStore.bool(forKey: "bg_capture") && UIScreen.main.isCaptured
        shade.backgroundColor = hidden ? .black : (night ? UIColor(red: 0.2, green: 0, blue: 0, alpha: 0.3) : .clear)
    }

    private func haptic() {
        if bgStore.bool(forKey: "bg_haptic") { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
    }

    @objc private func quickGhost(_ press: UILongPressGestureRecognizer) {
        if press.state != .began { return }
        BloodGram.setGhost(!bgStore.bool(forKey: "bg_ghost"))
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        pill.backgroundColor = bgStore.bool(forKey: "bg_ghost") ? bgRed : .black
    }

    static func setGhost(_ on: Bool) {
        for key in ["bg_ghost", "bg_read", "bg_typing", "bg_stories"] { bgStore.set(on, forKey: key) }
    }

    @objc private func hideContent() {
        if !bgStore.bool(forKey: "bg_blur") || cover != nil { return }
        let blur = UIVisualEffectView(effect: UIBlurEffect(style: .dark))
        blur.frame = view.bounds
        view.addSubview(blur)
        cover = blur
    }

    @objc private func showContent() {
        cover?.removeFromSuperview()
        cover = nil
    }

    @objc private func lockApp() {
        if !bgStore.bool(forKey: "bg_lock") || lock != nil { return }
        let screen = UIButton(type: .system)
        screen.frame = view.bounds
        screen.backgroundColor = .black
        screen.tintColor = bgRed
        screen.setTitle("Разблокировать BloodGram", for: .normal)
        screen.addTarget(self, action: #selector(unlock), for: .touchUpInside)
        view.addSubview(screen)
        lock = screen
    }

    @objc private func unlock() {
        let context = LAContext()
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Вход в BloodGram") { [weak self] ok, _ in
            DispatchQueue.main.async {
                if !ok { return }
                self?.lock?.removeFromSuperview()
                self?.lock = nil
            }
        }
    }

    override func viewDidLayoutSubviews() {
        shade.frame = view.bounds
        vignette.frame = view.bounds
        super.viewDidLayoutSubviews()
        pill.frame = CGRect(x: view.bounds.midX - 75, y: 6, width: 150, height: 24)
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
        if presentedViewController != nil { return }
        haptic()
        let list = BGSettings(style: .insetGrouped)
        list.onChange = { [weak self] in self?.apply() }
        present(UINavigationController(rootViewController: list), animated: true, completion: nil)
    }

    func apply() {
        pill.isHidden = bgStore.bool(forKey: "bg_nopill")
        button.backgroundColor = bgRed
        pill.layer.borderColor = bgRed.cgColor
        pill.setImage(bgIcon("drop.fill", 12, bgRed), for: .normal)
        UIApplication.shared.isIdleTimerDisabled = bgStore.bool(forKey: "bg_awake")
        vignette.isHidden = !bgStore.bool(forKey: "bg_vignette")
        vignette.colors = [UIColor.clear.cgColor, bgRed.withAlphaComponent(0.35).cgColor]
        tick()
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
        let speed: CGFloat = bgStore.bool(forKey: "bg_fast") ? 2.2 : 1
        cell.lifetime = 14
        cell.velocity = 70 * speed
        cell.velocityRange = 30
        cell.emissionLongitude = .pi
        cell.emissionRange = 0.4
        cell.scale = bgStore.bool(forKey: "bg_big") ? 1.1 : 0.6
        cell.scaleRange = 0.3
        cell.yAcceleration = 8 * speed
        snow.emitterShape = .line
        snow.emitterPosition = CGPoint(x: view.bounds.midX, y: -20)
        snow.emitterSize = CGSize(width: view.bounds.width, height: 1)
        snow.emitterCells = [cell]
    }
}

private final class BGSettings: UITableViewController {
    var onChange: (() -> Void)?
    private let titles = ["Режим призрака", "Внешний вид", "Ярлык в чёлке", "Приватность", "Удобства"]
    private let rows: [[(String, String)]] = [
        [("all", "Включить всё"), ("bg_ghost", "Скрывать «в сети»"), ("bg_read", "Скрывать прочтение"), ("bg_typing", "Скрывать набор и запись"), ("bg_stories", "Скрывать просмотр историй")],
        [("seg:bg_color", "Цвет"), ("seg:bg_font", "Шрифт (после перезапуска)"), ("bg_snow", "Частицы на экране"), ("seg:bg_symbol", "Форма"), ("bg_more", "Густо"), ("bg_big", "Крупные"), ("bg_fast", "Быстрые"), ("bg_vignette", "Цветная виньетка")],
        [("title", "Свой текст"), ("bg_clock", "Часы вместо текста"), ("bg_battery", "Заряд батареи"), ("bg_nopill", "Убрать ярлык")],
        [("bg_lock", "Замок: Face ID или код"), ("bg_blur", "Размытие в переключателе"), ("bg_capture", "Чёрный экран при записи")],
        [("bg_haptic", "Вибрация кнопок"), ("bg_awake", "Не гасить экран"), ("bg_night", "Ночной фильтр с 22 до 7"), ("channel", "Открыть @modvexxis"), ("reset", "Сбросить настройки")]
    ]

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "BloodGram"
        overrideUserInterfaceStyle = .dark
        view.tintColor = bgRed
    }
    override func numberOfSections(in tableView: UITableView) -> Int { return rows.count }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { return rows[section].count }
    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? { return titles[section] }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let (key, name) = rows[indexPath.section][indexPath.row]
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        cell.textLabel?.text = name
        if key.hasPrefix("seg:") {
            let real = String(key.dropFirst(4))
            var items: [Any] = ["Кровь", "Вино", "Роза", "Фиолет", "Огонь"]
            if real == "bg_font" { items = ["Обычный", "Круглый", "Засечки", "Моно"] }
            if real == "bg_symbol" { items = bgIcons.compactMap({ UIImage(systemName: $0) }) }
            let seg = UISegmentedControl(items: items)
            seg.selectedSegmentIndex = bgStore.integer(forKey: real)
            seg.accessibilityIdentifier = real
            seg.accessibilityLabel = name
            seg.addTarget(self, action: #selector(pick(_:)), for: .valueChanged)
            seg.frame = CGRect(x: 12, y: 6, width: cell.contentView.bounds.width - 24, height: 32)
            seg.autoresizingMask = [.flexibleWidth]
            cell.textLabel?.text = nil
            cell.selectionStyle = .none
            cell.contentView.addSubview(seg)
        } else if key == "all" || key.hasPrefix("bg_") {
            let sw = UISwitch()
            sw.onTintColor = bgRed
            sw.accessibilityIdentifier = key
            sw.isOn = key == "all" ? ["bg_ghost", "bg_read", "bg_typing", "bg_stories"].allSatisfy({ bgStore.bool(forKey: $0) }) : bgStore.bool(forKey: key)
            sw.addTarget(self, action: #selector(flip(_:)), for: .valueChanged)
            cell.accessoryView = sw
            cell.selectionStyle = .none
        }
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let key = rows[indexPath.section][indexPath.row].0
        if key == "channel" { dismiss(animated: true, completion: { BloodGram.openChannel() }) }
        if key == "reset" {
            for row in rows.joined() { bgStore.removeObject(forKey: row.0.replacingOccurrences(of: "seg:", with: "")) }
            bgStore.removeObject(forKey: "bg_title")
            changed()
        }
        if key == "title" {
            let alert = UIAlertController(title: "Текст в чёлке", message: nil, preferredStyle: .alert)
            alert.addTextField(configurationHandler: { $0.text = bgStore.string(forKey: "bg_title") })
            alert.addAction(UIAlertAction(title: "Сохранить", style: .default, handler: { [weak self, weak alert] _ in
                let text = String((alert?.textFields?.first?.text ?? "").prefix(14))
                if text.isEmpty { bgStore.removeObject(forKey: "bg_title") } else { bgStore.set(text, forKey: "bg_title") }
                self?.changed()
            }))
            present(alert, animated: true, completion: nil)
        }
    }

    private func changed() {
        view.tintColor = bgRed
        onChange?()
        tableView.reloadData()
    }
    @objc private func flip(_ sw: UISwitch) {
        let key = sw.accessibilityIdentifier ?? ""
        if key == "all" { BloodGram.setGhost(sw.isOn) } else { bgStore.set(sw.isOn, forKey: key) }
        changed()
    }
    @objc private func pick(_ seg: UISegmentedControl) {
        bgStore.set(seg.selectedSegmentIndex, forKey: seg.accessibilityIdentifier ?? "")
        changed()
    }
}
