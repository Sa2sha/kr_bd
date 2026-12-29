import json
import os
from getpass import getpass
from pathlib import Path
from werkzeug.security import generate_password_hash

ROLES = {'master': 'Мастер-приёмщик', 'warehouse': 'Кладовщик', 'director': 'Директор'}
FILE = Path(os.environ.get('LOCALAPPDATA', Path.home())) / 'STO-KR' / 'roles.json'


def passwords():
    return json.loads(FILE.read_text(encoding='utf-8')) if FILE.is_file() else {}


def setup(change=False):
    hashes = passwords()
    if hashes and not change:
        return
    print('Настройка доступа к автосервису. При вводе пароль не отображается.')
    if change:
        for i, title in enumerate(ROLES.values(), 1):
            print(i, title)
        choice = input('Номер роли или Enter для всех ролей: ').strip()
        if choice not in ('', '1', '2', '3'):
            raise SystemExit('Неверный номер роли.')
    else:
        choice = ''
    for i, (key, title) in enumerate(ROLES.items(), 1):
        if choice and str(i) != choice:
            continue
        while True:
            password = getpass(f'{title} — новый пароль (от 8 символов): ')
            if len(password.strip()) >= 8 and password == getpass('Повторите пароль: '):
                hashes[key] = generate_password_hash(password)
                break
            print('Пароль слишком короткий или пароли не совпали.')
    FILE.parent.mkdir(parents=True, exist_ok=True)
    tmp = FILE.with_suffix('.tmp')
    tmp.write_text(json.dumps(hashes), encoding='utf-8')
    tmp.replace(FILE)
    print('Пароли сохранены в виде хешей.')


if __name__ == '__main__':
    setup(change=bool(passwords()))
