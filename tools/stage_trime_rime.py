"""Stage the built-in Android profile with pinned public dictionaries."""
from pathlib import Path
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
PINS = {
    'wubi': '4d08110b8080f6577dad733ada7e5ae5c5e878fd',
    'pinyin': '0c6861ef7420ee780270ca6d993d18d4101049d0',
    'double': '01a13287cbd27819be1c34fa1ddc1b3643d5001b',
}


def stage(shared: Path, dictionaries: Path):
    def public(repo, filename):
        return subprocess.check_output(
            ['git', '-C', str(dictionaries / repo), 'show', f'{PINS[repo]}:{filename}'],
        )

    wubi, count = re.subn(
        rb'(?ms)^import_tables:.*?(?=^columns:)',
        b'import_tables: []\n\n',
        public('wubi', 'wubi86_jidian.dict.yaml'),
    )
    if count != 1:
        raise ValueError('Unexpected public Wubi dictionary header')

    shared.mkdir(parents=True, exist_ok=True)
    (shared / 'wubi86_jidian.dict.yaml').write_bytes(wubi)
    (shared / 'pinyin_simp.dict.yaml').write_bytes(public('pinyin', 'pinyin_simp.dict.yaml'))
    for repo in ('wubi', 'pinyin'):
        (shared / f'{repo}-dictionary-LICENSE.txt').write_bytes(public(repo, 'LICENSE'))
    (shared / 'flypy-aux-LICENSE.txt').write_bytes(public('double', 'LICENSE'))
    for filename in ('mobile_mint.trime.yaml', 'wubi86_mobile.schema.yaml', 'lua/wubi86_mobile.lua'):
        target = shared / filename
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / 'android' / filename, target)
    shutil.copyfile(ROOT / 'config/flypy_aux.schema.yaml', shared / 'flypy_aux.schema.yaml')


if __name__ == '__main__':
    stage(Path(sys.argv[1]), Path(sys.argv[2]))
