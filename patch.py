import pathlib, re, subprocess
root = pathlib.Path('tg')

# название
p = root / 'Telegram/BUILD'
s, n = re.subn(r'(<key>CFBundleDisplayName</key>\s*<string>)Telegram(</string>)', r'\1BloodGram\2', p.read_text())
p.write_text(s); print('name:', n)

# значок
n = 0
for f in (root / 'Telegram/Telegram-iOS').rglob('*.png'):
    if any(x.endswith(('.appiconset', '.alticon')) for x in f.parts):
        out = subprocess.check_output(['sips', '-g', 'pixelWidth', str(f)], text=True)
        size = out.split()[-1]
        subprocess.run(['sips', '-z', size, size, 'bloodgram.png', '--out', str(f)], check=True, stdout=subprocess.DEVNULL); n += 1
print('icons:', n)

# невидимка: не показывать «в сети»
n = 0; recon = []
for f in (root / 'submodules').rglob('*.swift'):
    s = f.read_text(errors='ignore')
    s2, k = re.subn(r'account\.updateStatus\(offline: ([^()]+)\)', r'account.updateStatus(offline: UserDefaults.standard.bool(forKey: "bg_ghost") ? .boolTrue : \1)', s)
    if k: f.write_text(s2); n += k
    for i, line in enumerate(s.splitlines(), 1):
        if re.search(r'messages\.readHistory\(|channels\.readHistory\(|setTyping\(|channels\.joinChannel\(|class PeerInfoScreenData|func settingsItems\(', line):
            recon.append(f'{f}:{i}: {line.strip()}')
pathlib.Path('recon.txt').write_text('\n'.join(recon))
print('ghost:', n)
if n == 0: raise SystemExit('::error::не найдено место статуса «в сети»')

# тестовые профили в исходниках просрочены, а IPA всё равно переподписывается
p = root / 'build-system/bazel-rules/rules_apple/tools/plisttool/plisttool.py'
s, n = re.subn(r"expire = self\._profile_metadata\.get\('ExpirationDate'\)",
               'expire = datetime.datetime(2100, 1, 1)', p.read_text())
p.write_text(s); print('profile check:', n)
if n != 1: raise SystemExit('::error::не найдена проверка срока профиля')

# после переподписи нет App Group: берём обычную папку приложения, иначе чёрный экран
n = 0
for top in ('Telegram', 'submodules'):
    for f in (root / top).rglob('*.swift'):
        s = f.read_text(errors='ignore')
        s2, k = re.subn(r'FileManager\.default\.containerURL\(forSecurityApplicationGroupIdentifier: ([^()]+)\)',
                        r'(FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: \1) ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first)', s)
        if k: f.write_text(s2); n += k; print('group:', f, k)
if n == 0: raise SystemExit('::error::не найдено обращение к App Group')

# значки нового формата (Icon Composer): оставляем один слой с нашей картинкой
import json, shutil
icons = [d for d in (root / 'Telegram').rglob('*.icon') if (d / 'icon.json').exists()]
for d in icons:
    (d / 'Assets').mkdir(exist_ok=True)
    shutil.copy('bloodgram.png', d / 'Assets/bloodgram.png')
    (d / 'icon.json').write_text(json.dumps({
        'fill': {'solid': 'srgb:0.55294,0.09804,0.17255,1.00000'},
        'groups': [{'layers': [{'image-name': 'bloodgram.png', 'name': 'bloodgram', 'glass': False}]}],
        'supported-platforms': {'squares': 'shared'}}))
    print('icon:', d)
# для проверки: как значки подключены в сборке
with open('recon.txt', 'a') as r:
    r.write('\nICONS\n' + '\n'.join(map(str, icons)) + '\n')
    r.write('\n'.join(l for l in (root / 'Telegram/BUILD').read_text().splitlines() if re.search(r'app_icon|alticon|\.icon|appiconset', l, re.I)))

# iCloud после переподписи недоступен: CKContainer роняет приложение при запуске
n = 0
for f in (root / 'submodules').rglob('*.swift'):
    s = f.read_text(errors='ignore')
    s2, k = re.subn(r'(func makeCloudDataContext\([^)]*\)\s*->\s*CloudDataContext\?\s*\{)',
                    r'\1\n    if Bundle.main.bundleIdentifier != nil { return nil }', s)
    if k: f.write_text(s2); n += k; print('icloud:', f)
if n == 0: raise SystemExit('::error::не найдена makeCloudDataContext')

# меню BloodGram: дописываем код в AppDelegate и запускаем при старте
p = root / 'submodules/TelegramUI/Sources/AppDelegate.swift'
s, n = re.subn(r'(didFinishLaunchingWithOptions[^{]*\{)', r'\1\n        BloodGram.start()', p.read_text(), count=1)
if n != 1: raise SystemExit('::error::не найден запуск приложения')
p.write_text(s + '\n' + pathlib.Path('BloodGram.swift').read_text()); print('menu: ok')

# фирменный красный вместо синего в стандартных темах
n = 0
for f in (root / 'submodules/TelegramPresentationData/Sources').rglob('*.swift'):
    s, k = re.subn(r'0x(007aff|0088ff|007ee5|3e88f7|2ea6ff)\b', '0xe02042', f.read_text(), flags=re.I)
    if k: f.write_text(s); n += k
print('red:', n)
if n == 0: raise SystemExit('::error::не найдены цвета темы')

# призрак: не отправляем на сервер отметки о прочтении, наборе и просмотре историй
guard = """
        let bgName = String(describing: data.0)
        let bgRules = [("bg_read", ["messages.readHistory", "channels.readHistory", "messages.readDiscussion", "messages.readMessageContents", "channels.readMessageContents"]),
                       ("bg_typing", ["messages.setTyping"]), ("bg_stories", ["stories.readStories", "stories.incrementStoryViews"])]
        for (key, names) in bgRules where UserDefaults.standard.bool(forKey: key) {
            if names.contains(where: { bgName.contains($0) }) { return .complete() }
        }"""
n = 0
for f in (root / 'submodules/TelegramCore/Sources').rglob('*.swift'):
    s, k = re.subn(r'(func request<T>\(_ data: \(FunctionDescription, Buffer, DeserializeFunctionResponse<T>\)[^{]*->\s*Signal<T, MTRpcError>\s*\{)',
                   lambda m: m.group(1) + guard, f.read_text())
    if k: f.write_text(s); n += k; print('ghost hook:', f, k)
if n == 0: raise SystemExit('::error::не найден сетевой запрос для призрака')

# тёмная тема в цветах BloodStore
colors = {'000000': '0e0507', '1c1c1d': '1d0b10', '1c1c1e': '1d0b10', '121212': '150709', '0a0a0a': '120609', '2c2c2e': '2e1219'}
n = 0
for f in (root / 'submodules/TelegramPresentationData/Sources').rglob('DefaultDark*.swift'):
    s, k = re.subn(r'0x(' + '|'.join(colors) + r')\b', lambda m: '0x' + colors[m.group(1).lower()], f.read_text(), flags=re.I)
    if k: f.write_text(s); n += k
print('dark:', n)
if n == 0: raise SystemExit('::error::не найдены цвета тёмной темы')

# кнопка «Настройки BloodGram» внутри настроек Telegram
done = False
for f in (root / 'submodules/TelegramUI/Components/PeerInfo').rglob('*.swift'):
    t = f.read_text()
    a = t.find('func settingsItems(')
    if a < 0: continue
    b = t.find('return result', a)
    if b < 0: break
    item = 'result.insert((AnyHashable("bloodgram"), [PeerInfoScreenDisclosureItem(id: 900, text: "Настройки BloodGram", icon: UIImage(systemName: "drop.fill"), action: { NotificationCenter.default.post(name: Notification.Name("bgOpenSettings"), object: nil) })]), at: min(1, result.count))\n    '
    f.write_text(t[:b] + item + t[b:]); done = True; print('settings button:', f)
    break
if not done: raise SystemExit('::error::не найдено место в настройках Telegram')
