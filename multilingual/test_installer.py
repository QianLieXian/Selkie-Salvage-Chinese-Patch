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
        assert locales[:2] == ['zh-CN','en']
        def invoke(locale=None, disable=False, ok=True, contains=None, number=None):
            args=['-Disable'] if disable else ([] if number is not None else ['-Locale',locale or locales[0]])
            result=subprocess.run([pwsh,'-NoLogo','-NoProfile','-File',str(installer),
                '-GamePath',str(game),*args],input=str(number)+'\n' if number is not None else None,
                capture_output=True,text=True,timeout=45)
            if (result.returncode==0)!=ok or (contains and contains not in result.stdout+result.stderr):
                raise RuntimeError(f'{args}: expected success={ok}; got {result.returncode}\n{result.stdout}{result.stderr}')
        invoke(number=1,ok=False,contains='Unsupported Selkie.pck')
        invoke(number=2,ok=False,contains='Unsupported Selkie.pck')
        assert not cfg.exists() and not language_dir.exists()
        catalog['game_sha256']=sha256(dummy).hexdigest()
        catalog_path.write_text(json.dumps(catalog),encoding='utf-8')
        cfg.write_bytes(b'; third-party config\n')
        for num in (1,2,3):
            invoke(number=num,ok=False,contains='belongs to another patch')
            assert cfg.read_bytes()==b'; third-party config\n'
        cfg.unlink()
        legacy=game/'Selkie-ZH'
        legacy.mkdir()
        (legacy/'Selkie-ZH.version').write_text('; Selkie-ZH v1.0.2')
        (legacy/'cn.gd').write_bytes(b'legacy files remain unchanged')
        (legacy/'disable-cues.txt').touch()
        legacy_bytes={p.name:p.read_bytes() for p in legacy.iterdir()}
        old_config=('; Selkie-ZH v1.0.2\n[autoload]\nSelkieChinese="*'+legacy.as_posix()+'/cn.gd"\n').encode()
        cfg.write_bytes(old_config)
        invoke(number=3)
        assert '/'+locales[2]+'/locale.gd"' in cfg.read_text()
        assert any(p.read_bytes()==old_config for p in game.glob('override.cfg.old-*'))
        assert {p.name:p.read_bytes() for p in legacy.iterdir()}==legacy_bytes
        # Format and actual numeric menu order, including the exact CN files and original English.
        for number,locale in enumerate(locales,1):
            invoke(number=number)
            if locale=='en':
                assert not cfg.exists()
                continue
            dest=language_dir/locale
            if locale=='zh-CN':
                assert '/zh-CN/cn.gd"' in cfg.read_text()
                for asset in ('cn.gd','zh-CN.json','art.json','hand.ttf','pixel.ttf','OFL-Pixel.txt','OFL-ZCOOLKuaiLe.txt'):
                    assert (dest/asset).read_bytes()==(payload/'lang/zh-CN'/asset).read_bytes()
                assert (dest/'disable-cues.txt').is_file()
            else:
                assert ('/'+locale+'/locale.gd"') in cfg.read_text()
                assert (dest/'locale.gd').is_file() and (dest/'pixel.ttf').is_file()
        invoke(number=1)
        assert (language_dir/'zh-CN'/'disable-cues.txt').is_file()
        invoke(number=2)
        assert not cfg.exists() and list(game.glob('override.cfg.disabled-*'))
        # Old Chinese direct restoration also works without deleting the old patch files.
        cfg.write_bytes(old_config)
        invoke(number=2)
        assert not cfg.exists() and {p.name:p.read_bytes() for p in legacy.iterdir()}==legacy_bytes
        invoke(disable=True,contains='No active language patch')
        assert exe.read_bytes()==b'not an executable' and pck.read_bytes()==dummy
        print('PASS: PowerShell numeric menu all languages, exact Chinese bytes, original English, legacy migration/restoration, wrong-build and foreign-config refusal; game inputs unchanged.')

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('bat',type=Path)
    p.add_argument('--pwsh',default='pwsh')
    a=p.parse_args()
    check(a.bat,a.pwsh)
