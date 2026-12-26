#!/usr/bin/env python3
"""Run PowerShell installer transactions on disposable stand-ins, never the game."""
import argparse
import base64
from hashlib import sha256
from io import BytesIO
import json
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
from zipfile import ZipFile

def check(bat, pwsh):
    with TemporaryDirectory(prefix='selkie-transaction-') as temp:
        root=Path(temp)
        game=root/"假 Game's & files"
        game.mkdir()
        payload=root/'payload'
        raw=bat.read_bytes().split(b'\r\n::DATA::\r\n', 1)[1]
        with ZipFile(BytesIO(base64.b64decode(raw))) as archive:
            archive.extractall(payload)
        cfg=game/'override.cfg'
        language_dir=game/'Selkie-Languages'
        installer=payload/'install.ps1'
        catalog_path=payload/'catalog.json'
        catalog=json.loads(catalog_path.read_bytes())
        locales=[x['id'] for x in catalog['locales']]
        dummy=b'Fixture PCK only; no game or game resources.'
        exe=game/'Selkie.exe'
        pck=game/'Selkie.pck'
        exe.write_bytes(b'not an executable')
        pck.write_bytes(dummy)
        def invoke(locale=None, disable=False, ok=True, contains=None):
            args=['-Disable'] if disable else ['-Locale',locale or locales[0]]
            result=subprocess.run([pwsh,'-NoLogo','-NoProfile','-File',str(installer),
                '-GamePath',str(game),*args],capture_output=True,text=True,timeout=30)
            if (result.returncode==0)!=ok or (contains and contains not in result.stdout+result.stderr):
                raise RuntimeError(f'{args}: expected success={ok}; got {result.returncode}\n{result.stdout}{result.stderr}')
        invoke(ok=False,contains='Unsupported Selkie.pck')
        assert not cfg.exists() and not language_dir.exists()
        cfg.write_bytes(b'; third-party config\n')
        invoke(ok=False,contains='belongs to another patch')
        assert cfg.read_bytes()==b'; third-party config\n'
        cfg.unlink()
        # Modify the extracted fixture catalog only to exercise the success branch.
        catalog['game_sha256']=sha256(dummy).hexdigest()
        catalog_path.write_text(json.dumps(catalog),encoding='utf-8')
        invoke()
        assert 'SelkieCommunityLanguages' in cfg.read_text()
        dest=language_dir/locales[0]
        assert (dest/'locale.gd').is_file() and (dest/'pixel.ttf').is_file()
        (dest/'disable-cues.txt').touch()
        invoke()
        assert (dest/'disable-cues.txt').is_file()
        if len(locales)>1:
            invoke(locale=locales[-1])
            assert ('/'+locales[-1]+'/locale.gd"') in cfg.read_text()
        invoke(disable=True)
        assert not cfg.exists() and list(game.glob('override.cfg.disabled-*'))
        invoke(disable=True,contains='No active multilingual patch')
        assert exe.read_bytes()==b'not an executable' and pck.read_bytes()==dummy
        print('PASS: PowerShell wrong-build refusal, foreign-config refusal, install, re-install, switch and disable; game inputs unchanged.')

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('bat',type=Path)
    p.add_argument('--pwsh',default='pwsh')
    a=p.parse_args()
    check(a.bat,a.pwsh)
