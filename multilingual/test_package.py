#!/usr/bin/env python3
"""Verify and exercise a built BAT without touching a copy of the game."""
import argparse
import base64
from hashlib import sha256
from io import BytesIO
import json
import os
from pathlib import Path
import re
import subprocess
from tempfile import TemporaryDirectory
from zipfile import ZipFile

HERE = Path(__file__).resolve().parent


def check_bat(path, godot=None):
    bat = path.read_bytes()
    assert not re.search(rb'(?<!\r)\n', bat), 'BAT is not CRLF'
    assert max(map(len, bat.splitlines())) < 8191, 'Command exceeds cmd.exe limits'
    header, body = bat.split(b'\r\n::DATA::\r\n', 1)
    body = base64.b64decode(b''.join(body.splitlines()), validate=True)
    assert sha256(body).hexdigest().upper().encode() in header, 'BAT digest does not match payload'
    with ZipFile(BytesIO(body)) as archive:
        assert archive.testzip() is None, 'ZIP CRC failure'
        assert all(n == Path(n).as_posix() and '..' not in Path(n).parts for n in archive.namelist())
        catalog = json.loads(archive.read('catalog.json'))
        assert catalog['game_build'] == 26396432 and re.fullmatch(r'[A-F0-9]{64}', catalog['game_sha256'])
        assert [x['id'] for x in catalog['locales'][:2]] == ['zh-CN','en']
        for asset in ('cn.gd','zh-CN.json','art.json','hand.ttf','pixel.ttf','OFL-Pixel.txt','OFL-ZCOOLKuaiLe.txt'):
            assert archive.read('lang/zh-CN/'+asset) == (HERE.parent/'src'/asset).read_bytes(), asset
        assert not any(x.startswith('lang/en/') for x in archive.namelist())
        for locale in catalog['locales'][2:]:
            tag = locale['id']
            prefix = f'lang/{tag}/'
            data = json.loads(archive.read(prefix+'locale.json'))
            assert data['locale'] == tag and len(data['words']) == 420 and len(data['cues']) == 9
            art = json.loads(archive.read(prefix+'art.json'))
            assert len(art) == 7 and sum(len(x[3]) for x in art.values()) == 46
            if godot:
                with TemporaryDirectory(prefix='selkie-fixture-') as tmp:
                    p=Path(tmp)
                    for name in ('locale.gd','locale.json','art.json'):
                        (p/name).write_bytes(archive.read(prefix+name))
                    for name in ('hand.ttf','pixel.ttf'):
                        (p/name).write_bytes(archive.read('fonts/'+name))
                    (p/'project.godot').write_text('config_version=5\n')
                    (p/'ScMouseTalk.gd').write_text('extends Node\nvar _text_array = ["Yes", "No"]\nvar dialogue_node: Label\n')
                    (p/'test.gd').write_bytes((HERE/'test_runtime.gd').read_bytes())
                    env=dict(os.environ,GODOT_SILENCE_ROOT_WARNING='1',XDG_CACHE_HOME=tmp,XDG_DATA_HOME=tmp)
                    result=subprocess.run([godot,'--headless','--path',tmp,'--script','res://test.gd'],env=env,
                        capture_output=True,text=True,timeout=45,check=True)
                    if 'PASS:' not in result.stdout or 'SCRIPT ERROR' in result.stderr or 'Parse Error' in result.stderr:
                        raise RuntimeError(f'{tag}: {result.stdout}\n{result.stderr}')
                    print(tag,result.stdout.strip().splitlines()[-1])
        print(f'{path.name}: CRC, manifest, script, and structure OK for {len(catalog["locales"])} languages')


if __name__ == '__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('bat',type=Path)
    cli.add_argument('--godot',help='path to Godot for optional headless runtime smoke test')
    args=cli.parse_args()
    check_bat(args.bat,args.godot)
