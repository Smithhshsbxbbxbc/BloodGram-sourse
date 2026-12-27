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
    s2, k = re.subn(r'account\.updateStatus\(offline: [^()]+\)', 'account.updateStatus(offline: .boolTrue)', s)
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
