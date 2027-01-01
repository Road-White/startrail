"""Black-box check of the pinned APK on the workflow's disposable AVD only."""
import sys
import os
from pathlib import Path
import re
import subprocess
import time
import xml.etree.ElementTree as ET

APP = 'dev.roadwhite.startrail'
TITLE = 'OrbitQA'
NOTE = 'FIFOqueue'


def require(ok, message):
    if not ok:
        raise RuntimeError(message)


def adb(*args, timeout=20):
    return subprocess.check_output(
        ['adb', '-s', 'emulator-5554', *map(str, args)], timeout=timeout
    )


def shell(*args):
    return adb('shell', *args).decode().strip()


def focus():
    return next((line for line in shell('dumpsys', 'window').splitlines()
                 if 'mCurrentFocus=' in line), '')


def guard():
    require(os.getenv('GITHUB_ACTIONS') == 'true' and
            os.getenv('RUNNER_ENVIRONMENT') == 'github-hosted' and
            os.getenv('ANDROID_SERIAL') == 'emulator-5554', 'CI emulator only')
    adb('wait-for-device', timeout=90)
    require(adb('emu', 'avd', 'name').splitlines()[0] == b'startrail35', 'AVD')
    for key, value in [('ro.kernel.qemu', '1'), ('ro.build.version.sdk', '35'),
                       ('ro.product.cpu.abi', 'x86_64')]:
        require(shell('getprop', key) == value, key)
    for _ in range(90):
        if shell('getprop', 'sys.boot_completed') == '1' and 'launcher' in focus().lower():
            break
        time.sleep(2)
    else:
        raise RuntimeError('No focused launcher after boot')
    print('API 35 x86_64 startrail35 booted')
    require(not shell('pm', 'list', 'packages', APP), 'Expected a clean install')
    shell('settings', 'put', 'secure', 'show_ime_with_hard_keyboard', '0')
    shell('wm', 'density', '320')
    require(b'Success' in adb('install', 'release.apk', timeout=60), 'Install')


def foreground():
    require(APP + '/' in focus(), 'App lost focus or system dialog appeared')


def screenshot(name):
    foreground()
    png = adb('exec-out', 'screencap', '-p')
    foreground()
    require(png.startswith(b'\x89PNG'), 'Screenshot failed')
    Path('evidence', name + '.png').write_bytes(png)


def screen():
    time.sleep(.6)
    foreground()
    raw = adb('exec-out', 'uiautomator', 'dump', '/dev/tty')
    require(b'</hierarchy>' in raw, 'No UI hierarchy')
    tree = ET.fromstring(raw.split(b'</hierarchy>')[0] + b'</hierarchy>')
    return [n.attrib for n in tree.iter('node') if n.get('package') == APP]


def label(node):
    return ' '.join((node['text'] + ' ' + node['content-desc']).split())


def visible(*expected):
    for _ in range(4):
        nodes = screen()
        if all(any(s in label(n) for n in nodes) for s in expected):
            return nodes
    raise RuntimeError(f'Missing visible content: {expected}')


def tap(n):
    foreground()
    x, y, r, b = map(int, re.findall(r'-?\d+', n['bounds']))
    require(0 <= x < r and 0 <= y < b and n['enabled'] == 'true', 'Invalid target')
    shell('input', 'tap', (x+r)//2, (y+b)//2)
    time.sleep(.5)


def button(text):
    nodes = visible(text)
    hits = [n for n in nodes if label(n) == text or label(n).startswith(text+' ')]
    require(len(hits) == 1, 'Ambiguous control: ' + text)
    tap(hits[0])


def edit(action, first, second):
    for index, value in enumerate([first, second]):
        fields = [n for n in visible(action) if n['class'] == 'android.widget.EditText']
        require(len(fields) == 2, 'Expected two visible editor fields')
        tap(fields[index])
        shell('input', 'keyevent', 'KEYCODE_MOVE_END', 'KEYCODE_DEL', 'KEYCODE_DEL')
        shell('input', 'text', value)
        visible(value)
    button(action)


def launch():
    require(not shell('pidof', APP, '||', 'true'), 'Process still alive')
    output = shell('am', 'start', '-W', '-n', APP + '/.MainActivity')
    require('Status: ok' in output and 'LaunchState: COLD' in output, 'Not cold')
    pid = shell('pidof', APP)
    require(pid.isdigit(), 'Missing PID')
    foreground()
    return pid


def run():
    guard()
    Path('evidence').mkdir()
    pid = launch()
    start = time.monotonic()
    while time.monotonic()-start < 30:
        time.sleep(2)
        foreground()
        require(shell('pidof', APP) == pid, 'Unexpected restart')
    print('Cold launch stable >=30s, PID', pid)
    button('读一本想读的书')
    edit('开启轨道', TITLE, '10')
    visible(TITLE, '0 / 10 页')
    button('推进')
    edit('点亮一颗星', '2', NOTE)
    visible(TITLE, '2 / 10 页', '累计 1 次推进')
    screenshot('saved')
    print('Saved OrbitQA 2/10, 1 event')
    shell('am', 'force-stop', APP)
    shell('cmd', 'connectivity', 'airplane-mode', 'enable')
    shell('svc', 'wifi', 'disable')
    time.sleep(3)
    require(shell('settings', 'get', 'global', 'airplane_mode_on') == '1' and
            'Active default network: none' in shell('dumpsys', 'connectivity'),
            'Offline state unverified')
    new = launch()
    require(new != pid, 'Expected a different PID')
    visible(TITLE, '2 / 10 页', '累计 1 次推进')
    screenshot('reopened')
    button('足迹')
    visible(TITLE, '+2 页', NOTE)
    screenshot('journal')
    print('Offline cold launch PID', new, 'restored OrbitQA 2/10, +2 pages, FIFOqueue')


if __name__ == '__main__':
    sys.tracebacklimit = 0
    try:
        run()
    except Exception:
        if Path('evidence').is_dir():
            screenshot('failure')
        raise
