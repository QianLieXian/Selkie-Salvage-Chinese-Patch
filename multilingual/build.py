#!/usr/bin/env python3
"""Build a standalone Windows BAT without acquiring any game files."""
import argparse
import base64
from hashlib import sha256
from io import BytesIO
import json
from pathlib import Path
import re
from textwrap import wrap
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
SOURCE = ROOT / 'src'
TRANSLATIONS = HERE / 'translations'
GAME_BUILD = 26396432
GAME_SHA256 = 'B9C8DEC6109D3C222DB60575130D583F5C1802A5093273F5115D21B29AE01E84'
CUES = (
    'snd_bait_ready', 'snd_fishnet_ready', 'snd_cell_cleared_test',
    'snd_outofammo', 'snd_treasureout', 'snd_bait_perfect_catch',
    'snd_bait_perfect_catch_prime', 'snd_boat_announcement_start',
    'snd_boat_announcement_stop',
)
PRESERVE = re.compile(r'\[[^\]\n]+\]|%[sdif]|%%|\{[a-zA-Z0-9_]+\}')
# Decimal punctuation and numeric typography can be localized. Preserve explicitly decorated modifiers.
PERCENT = re.compile(r'([+-]?)(?:[%％]\s*(\d+(?:[.,]\d+)?)|(\d+(?:[.,]\d+)?)\s*[%％])')
NEGATIVE = re.compile(r'-\d+(?:[.,]\d+)?')
DYNAMIC_KEY = {
    'zh-TW': '按 {key} {action}',
    'ja': '{key}：{action}',
    'ko': '{key} 키: {action}',
    'ru': 'Клавиша {key}: {action}',
    'de': 'Taste {key}: {action}',
    'fr': 'Touche {key} : {action}',
    'es': 'Tecla {key}: {action}',
    'pt-BR': 'Tecla {key}: {action}',
    'tr': '{key} tuşu: {action}',
}
FONTS = ('hand.ttf', 'pixel.ttf', 'OFL-Pixel.txt', 'OFL-ZCOOLKuaiLe.txt')


def unique_pairs(pairs):
    out = {}
    for key, value in pairs:
        if key in out:
            raise ValueError(f'duplicate JSON key: {key}')
        out[key] = value
    return out


def read(path):
    return json.loads(path.read_text(encoding='utf-8'), object_pairs_hook=unique_pairs)


def dump(data):
    return (json.dumps(data, ensure_ascii=False, indent=2) + '\n').encode('utf-8')


def validate_line(source, target, where, preserve_newlines=True):
    if not isinstance(target, str) or bool(source.strip()) != bool(target.strip()):
        raise ValueError(f'{where}: empty or invalid entry')
    if '\ufffd' in target or any(ord(c) < 32 and c not in '\n\t' for c in target):
        raise ValueError(f'{where}: malformed text')
    # Don't use a number or BBCode format mismatch as a silently accepted translation.
    if PRESERVE.findall(source) != PRESERVE.findall(target) or (preserve_newlines and source.count('\n') != target.count('\n')):
        raise ValueError(f'{where}: control, number or newline changed')
    def modifiers(value):
        percentages = [('-' if sign=='-' else '')+(before or after).replace(',','.')+'%' for sign,before,after in PERCENT.findall(value)]
        return sorted(percentages+[x.replace(',','.') for x in NEGATIVE.findall(PERCENT.sub('',value))])
    if modifiers(source) != modifiers(target):
        raise ValueError(f'{where}: numeric modifier changed')
    # Exactly preserve boundary whitespace of dynamic concatenation fragments.
    if source != source.strip(' ') and (source.startswith(' ') != target.startswith(' ') or source.endswith(' ') != target.endswith(' ')):
        raise ValueError(f'{where}: dynamic spacing changed')


def prepare(locale, settings, base, art_base):
    value = read(TRANSLATIONS / (locale + '.json'))
    words = value['words']
    if isinstance(words, list):
        distinct_values = tuple(dict.fromkeys(base.values()))
        if len(words) != len(distinct_values):
            raise ValueError(f'{locale}: expected {len(distinct_values)} distinct entries, got {len(words)}')
        table = dict(zip(distinct_values, words))
        words = {key: table[source] for key, source in base.items()}
    if set(words) != set(base):
        raise ValueError(f'{locale}: key set does not match reference')
    for key, source in base.items():
        validate_line(source, words[key], f'{locale}:{key}:{source!r}')
        for name in ('uglycoal', 'Vivanilla Monkey XD', 'Splattie', 'Metacrumb'):
            if source.count(name) != words[key].count(name):
                raise ValueError(f'{locale}:{key}: proper name changed ({name})')
    art = value['art']
    if set(art) != set(art_base):
        raise ValueError(f'{locale}: texture set does not match reference')
    for image, template in art_base.items():
        rows = template[3]
        if len(art[image]) != len(rows):
            raise ValueError(f'{locale}:{image}: wrong number of art strings')
        for i, row in enumerate(rows):
            validate_line(row[-1], art[image][i], f'{locale}:{image}:{i}', preserve_newlines=False)
            row[-1] = art[image][i]
    cues = value['cues']
    if len(cues) != len(CUES) + 1 or any(not isinstance(x,str) or not x.strip() or '\n' in x for x in cues):
        raise ValueError(f'{locale}: sound cues incomplete or malformed')
    press = value['press']
    if not isinstance(press, str) or not press.strip() or '\n' in press:
        raise ValueError(f'{locale}: missing dynamic Press label')
    return {
        'locale': locale, 'fonts': settings['fonts'], 'words': words,
        'cues': dict(zip(CUES,cues)), 'radio': cues[-1], 'key_template': DYNAMIC_KEY[locale]
    }, art_base


def build(dest):
    locales = read(HERE / 'locales.json')
    base = read(SOURCE / 'zh-CN.json')
    if not base or any(not re.fullmatch('[0-9a-f]{64}', key) for key in base):
        raise ValueError('Unexpected Chinese reference format')
    selected = [key for key in locales if (TRANSLATIONS / (key + '.json')).is_file()]
    if not selected:
        raise ValueError('No complete language dictionaries found')
    extras = {path.stem for path in TRANSLATIONS.glob('*.json')} - set(locales)
    if extras:
        raise ValueError(f'Unregistered locale: {extras}')
    assets = {
        'install.ps1': b'\xef\xbb\xbf' + (HERE / 'install.ps1').read_bytes(),
        'catalog.json': dump({'game_build':GAME_BUILD, 'game_sha256':GAME_SHA256,
                              'locales':[{'id':'zh-CN','name':'简体中文'}, {'id':'en','name':'English (original)'}]+[{'id':key, 'name':locales[key]['name']} for key in selected]}),
    }
    for name in ('cn.gd','zh-CN.json','art.json',*FONTS):
        assets['lang/zh-CN/'+name] = (SOURCE / name).read_bytes()
    for font in FONTS:
        assets['fonts/'+font] = (SOURCE / font).read_bytes()
    for locale in selected:
        config, art = prepare(locale, locales[locale], base, read(SOURCE / 'art.json'))
        prefix = f'lang/{locale}/'
        assets[prefix+'locale.json'] = dump(config)
        assets[prefix+'art.json'] = dump(art)
        assets[prefix+'locale.gd'] = (HERE / 'locale.gd').read_bytes()
        print(f'{locale}: {len(config["words"])} IDs; {len(art)} textures; {len(config["cues"])+1} sound cues')

    archive = BytesIO()
    with ZipFile(archive,'w',ZIP_DEFLATED,compresslevel=9) as bundle:
        # Keep ZIP paths Windows/Java/Python compatible and outputs reproducible.
        for name, data in sorted(assets.items()):
            bundle.writestr(ZipInfo(name), data, compress_type=ZIP_DEFLATED, compresslevel=9)
    body = archive.getvalue()
    header = (HERE / 'install.bat.in').read_text(encoding='ascii').replace('ZIP_DIGEST',sha256(body).hexdigest().upper())
    installer = '\r\n'.join(header.splitlines()+wrap(base64.b64encode(body).decode('ascii'), width=112)+[''])
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_bytes(installer.encode('ascii'))
    print(f'{dest.name}: {sha256(dest.read_bytes()).hexdigest()}')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output', type=Path, nargs='?', default=ROOT / 'dist' / 'Selkie-Salvage-Languages.bat')
    build(parser.parse_args().output)
