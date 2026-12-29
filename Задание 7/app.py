import secrets
import re
from datetime import date, timedelta
from decimal import Decimal
import pyodbc
from flask import (Flask, abort, flash, g, redirect, render_template, request,
                   session, url_for)
from werkzeug.security import check_password_hash
import access
import db
from schema import (W, Field, entities, labels, lines, numeric_id,
                    options, parse, qty, reports, vat_rate)

app = Flask(__name__)
app.config.update(SECRET_KEY=secrets.token_bytes(32), SESSION_COOKIE_SAMESITE='Strict',
                  SESSION_COOKIE_NAME='sto_session', MAX_CONTENT_LENGTH=65536,
                  PERMANENT_SESSION_LIFETIME=timedelta(hours=8),
                  TRUSTED_HOSTS=['127.0.0.1', 'localhost'])
app.teardown_appcontext(db.close)


@app.before_request
def authorize():
    if request.endpoint == 'static':
        return
    g.role = session.get('role')
    if request.method == 'POST' and ('token' not in session or not secrets.compare_digest(
            request.form.get('_token', '').encode(), session['token'].encode())):
        abort(400)
    if request.endpoint != 'login' and g.role not in access.ROLES:
        return redirect(url_for('login'))
    session.setdefault('token', secrets.token_urlsafe(24))


@app.after_request
def headers(response):
    response.headers['Cache-Control'] = 'no-store'
    response.headers['X-Frame-Options'] = 'DENY'
    response.headers['Referrer-Policy'] = 'same-origin'
    response.headers['Content-Security-Policy'] = (
        "default-src 'self'; style-src 'self' 'unsafe-inline'; frame-ancestors 'none'; "
        "base-uri 'none'; form-action 'self'")
    return response


def allowed_reports():
    if g.role == 'director':
        return reports
    if g.role == 'warehouse':
        return {'stock': reports['stock']}
    return {}


@app.context_processor
def common():
    return dict(roles=access.ROLES, entities=entities, labels=labels, reports=allowed_reports(),
                today=date.today(), can_stock=g.role in W)


@app.template_filter()
def fmt(value, column=''):
    if value is None or value == '':
        return '—'
    if isinstance(value, date):
        return value.strftime('%d.%m.%Y')
    if column in ('Скидка', 'СтавкаНДС', 'Нормочасы', 'ДоляПроцентов'):
        return format(Decimal(value).normalize(), 'f').replace('.', ',')
    if isinstance(value, Decimal):
        return f'{value:,.2f}'.replace(',', '\u00a0').replace('.', ',') + '\u00a0₽'
    if column == 'Телефон' and len(str(value)) == 11:
        return f'+7 {value[1:4]} {value[4:7]}-{value[7:9]}-{value[9:]}'
    return value


@app.route('/login', methods=['GET', 'POST'])
def login():
    if g.role:
        return redirect(url_for('home'))
    if request.method == 'POST':
        role = request.form.get('role')
        hashed = access.passwords().get(role)
        if role in access.ROLES and hashed and check_password_hash(hashed, request.form.get('password', '')):
            session.clear()
            session.permanent = True
            session.update(role=role, token=secrets.token_urlsafe(24))
            return redirect(url_for('home'))
        flash('Неверный пароль для выбранной роли.', 'error')
    return render_template('login.html', title='Вход')


@app.post('/logout')
def logout():
    session.clear()
    return redirect(url_for('login'))


@app.get('/')
def home():
    return redirect(url_for('listing', section='parts' if g.role == 'warehouse' else 'orders'))


def entity(section, write=False):
    e = entities.get(section)
    if not e:
        abort(404)
    if g.role not in (e.write if write else e.read):
        abort(403)
    return e


def get_key(e):
    key = request.args.get('key')
    if e.pk != 'Артикул':
        return numeric_id(key)
    if not key or len(key) > 30:
        abort(404)
    return key


def detail(section, key):
    return url_for('card', section=section, key=key)


@app.get('/<section>')
def listing(section):
    e = entity(section)
    q = request.args.get('q', '').strip()[:100]
    search = q
    if section in ('clients', 'staff') and re.fullmatch(r'[+0-9()\s-]+', q):
        search = re.sub(r'[^0-9]', '', q)
        if len(search) == 11 and search.startswith('8'):
            search = '7' + search[1:]
    status = request.args.get('status', '')
    conditions, params = [], []
    if search:
        columns = {
            'orders': 'Номер Заказчик Плательщик Принявший Марка Модель Госномер VIN ПричинаОбращения',
            'cars': 'Марка Модель Владелец Госномер VIN Цвет ГодВыпуска ТипКузова',
            'parts': 'Наименование Артикул ЕдиницаИзмерения',
        }.get(section, e.columns)
        expr = ','.join(f'COALESCE(CONVERT(nvarchar(500),[{c}]),N\'\')' for c in columns.split())
        for part in search.split()[:8]:
            if len(columns.split()) > 1:
                haystack = f"CONCAT_WS(N' ',{expr})"
            else:
                haystack = expr
            conditions.append(f'CHARINDEX(?,{haystack})>0')
            params.append(part)
    if section == 'orders' and status in ('open', 'closed'):
        conditions.append('[ДатаЗакрытия] IS ' + ('NULL' if status == 'open' else 'NOT NULL'))
    where = ' WHERE ' + ' AND '.join(conditions) if conditions else ''
    source = f'dbo.[vw_{e.view}]' + where
    sort = {'orders': '[ДатаОткрытия] DESC, [ИД] DESC', 'cars': '[ИД] DESC',
            'staff': '[ФИО], [ИД]', 'clients': '[Наименование], [ИД]'}.get(section, f'[Наименование], [{e.pk}]')
    total = db.query(f'SELECT COUNT(*) AS n FROM {source}', *params)[0]['n']
    pages = max(1, (total + 19) // 20)
    page = max(1, min(pages, request.args.get('page', 1, type=int)))
    rows = db.query(f'SELECT * FROM {source} ORDER BY {sort} OFFSET ? ROWS FETCH NEXT 20 ROWS ONLY',
                    *params, (page-1)*20)
    return render_template('list.html', title=e.title, section=section, e=e, rows=rows,
                           q=q, status=status, total=total, page=page, pages=pages)


@app.get('/<section>/card')
def card(section):
    e = entity(section)
    key = get_key(e)
    row = db.record(e, key)
    if section == 'orders':
        items = {k: db.query(f'SELECT * FROM dbo.[vw_{view}] WHERE [ИДЗаказНаряда]=? ORDER BY [ИД]', key)
                 for k, (_, view, _, _) in lines.items()}
        return render_template('order.html', title='Заказ № ' + row['Номер'], section=section,
                               row=row, key=key, items=items, lines=lines)
    cars, orders = [], []
    if section == 'clients':
        cars = db.query('SELECT * FROM dbo.[vw_ПросмотрАвтомобили] WHERE [ИДВладельца]=?', key)
        orders = db.query('SELECT * FROM dbo.[vw_ЗаказНаряды] WHERE [ИДЗаказчика]=? OR [ИДПлательщика]=? '
                          'ORDER BY [ДатаОткрытия] DESC, [ИД] DESC', key, key)
    if section == 'cars':
        orders = db.query('SELECT * FROM dbo.[vw_ЗаказНаряды] WHERE [ИДАвтомобиля]=? '
                          'ORDER BY [ДатаОткрытия] DESC, [ИД] DESC', key)
    title = row.get('Наименование') or row.get('ФИО') or f"{row['Марка']} {row['Модель']} · {row['Госномер']}"
    return render_template('card.html', title=title, section=section, e=e, key=key,
                           row=row, cars=cars, orders=orders)


def editor(section, title, fields, values, back, save, button='Сохранить', note=''):
    if request.method == 'POST':
        try:
            target = save(parse(fields))
            flash('Изменения сохранены.', 'ok')
            return redirect(target)
        except (ValueError, pyodbc.Error) as error:
            flash(db.message(error) if isinstance(error, pyodbc.Error) else str(error), 'error')
            values = request.form
    return render_template('form.html', section=section, title=title, fields=fields,
                           options=options(fields), values=values, back=back, button=button, note=note)


@app.route('/<section>/edit', methods=['GET', 'POST'])
def edit(section):
    e = entity(section, True)
    key = get_key(e) if 'key' in request.args else None
    values = db.record(e, key) if key is not None else {}
    if values.get('ДатаЗакрытия'):
        abort(409)
    if key is None:
        if section == 'orders':
            values.update(ДатаОткрытия=date.today())
            if 'car' in request.args:
                car = db.record(entities['cars'], numeric_id(request.args['car']))
                values.update(ИДАвтомобиля=car['ИД'], ИДЗаказчика=car['ИДВладельца'], ИДПлательщика=car['ИДВладельца'])
        if section == 'cars' and 'owner' in request.args:
            values['ИДВладельца'] = numeric_id(request.args['owner'])

    def save(data):
        if section == 'orders':
            result = db.save_order(key, values.get('Номер'), data)
        else:
            if section == 'sources' and data['Наименование'] != {1: 'Склад', 2: 'Клиент'}.get(key or data.get('Код')):
                raise ValueError('Процедуры и триггер требуют названия «Склад» для кода 1 и «Клиент» для кода 2.')
            result = db.save_catalog(e, key, data)
        return detail(section, result)

    note = ''
    if section == 'orders':
        if key is None:
            note = 'При сохранении система присвоит номер заказа и подставит действующую ставку НДС.'
        else:
            note = f"Заказ № {values['Номер']} · НДС {fmt(values['СтавкаНДС'], 'СтавкаНДС')}%"
    back = detail(section, key) if key is not None else url_for('listing', section=section)
    return editor(section, e.singular + (' · создание' if key is None else ' · изменение'),
                  e.editable(key), values, back, save, note=note)


@app.route('/vat', methods=['GET', 'POST'])
def vat():
    if g.role != 'director':
        abort(403)
    current = db.query('SELECT [Ставка] FROM dbo.[vw_СтавкаНДС] WHERE [ИД]=1')
    if not current:
        return render_template('error.html', title='Ставка НДС не задана',
                               message='В справочнике отсутствует запись с ИД = 1.'), 503

    def save(data):
        if not db.query('UPDATE dbo.[vw_СтавкаНДС] SET [Ставка]=? OUTPUT inserted.[ИД] '
                        'WHERE [ИД]=1 AND [Ставка]=?', data['Ставка'], current[0]['Ставка']):
            raise ValueError('Ставка изменилась. Обновите страницу.')
        return url_for('vat')

    return editor('vat', 'Ставка НДС', (vat_rate,), current[0], url_for('home'), save,
                  'Сохранить ставку', 'Новая ставка действует только для новых заказов. '
                  'В уже оформленных заказах сохраняется прежний процент.')


@app.post('/<section>/delete')
def delete(section):
    e = entity(section, True)
    if g.role != 'director' or section in ('cars', 'orders'):
        abort(403)
    key = get_key(e)
    try:
        db.delete_catalog(e, key)
    except pyodbc.Error as error:
        flash(db.message(error), 'error')
        return redirect(detail(section, key))
    flash('Запись удалена.', 'ok')
    return redirect(url_for('listing', section=section))


@app.route('/receive', methods=['GET', 'POST'])
def receive():
    e = entity('parts', True)
    key = get_key(e)
    row = db.record(e, key)

    def save(data):
        db.procedure('ДобавитьЗапчастиНаСклад', Артикул=key, **data)
        return detail('parts', key)

    return editor('parts', 'Приход на склад', (qty,), {}, detail('parts', key), save, 'Оприходовать',
                  f"{row['Наименование']} · {key} · в наличии {row['Остаток']} {row['Сокращение']}")


def open_order(key):
    order = db.record(entity('orders', True), numeric_id(key))
    if order['ДатаЗакрытия']:
        abort(409)
    return order


@app.route('/orders/<int:key>/<kind>/line', methods=['GET', 'POST'])
def line(key, kind):
    order = open_order(key)
    if kind not in lines:
        abort(404)
    title, view, proc, fields = lines[kind]
    line_id = numeric_id(request.args['line']) if 'line' in request.args else None
    back = detail('orders', key)
    values = {'ИДМеханика': order['ИДПринявшего'], 'КодИсточника': 1}
    note = 'Заказ № ' + order['Номер']
    if line_id is not None:
        found = db.query(f'SELECT * FROM dbo.[vw_{view}] WHERE [ИДЗаказНаряда]=? AND [ИД]=?', key, line_id)
        if not found:
            abort(404)
        values = found[0]
        note += ' · ' + values['НаименованиеКопия']
        fields = fields[1:] if kind == 'labor' else fields[2:]
        if request.method == 'POST' and request.form.get('delete'):
            db.procedure(proc, ИДЗаказНаряда=key, ИДСтроки=line_id, Удалить=1)
            flash('Строка удалена.', 'ok')
            return redirect(back)
    elif kind == 'item':
        note += ' · Запчасти клиента не списываются со склада и не входят в сумму.'

    def save(data):
        db.procedure(proc, ИДЗаказНаряда=key, ИДСтроки=line_id, **data)
        return back

    return editor('orders', title + (' · изменение' if line_id is not None else ' · добавление'),
                  fields, values, back, save, note=note)


@app.route('/orders/<int:key>/pay', methods=['GET', 'POST'])
def pay(key):
    order = open_order(key)
    back = detail('orders', key)

    def save(data):
        if data['ДатаОплаты'] < order['ДатаОткрытия']:
            raise ValueError('Дата оплаты не может быть раньше даты открытия.')
        db.procedure('ОплатитьЗаказНаряд', ИД=key, **data)
        return back

    return editor('orders', 'Оплата заказа № ' + order['Номер'], (Field('ДатаОплаты', 'Дата оплаты', kind='date'),),
                  {'ДатаОплаты': date.today()}, back, save, 'Подтвердить оплату',
                  f"{fmt(order['СуммаКОплате'])} · {order['СпособОплаты']}. После оплаты изменить заказ будет нельзя.")


@app.get('/reports/<name>')
def report(name):
    if name not in allowed_reports():
        abort(403)
    title, proc, fields, cols = reports[name]
    values = {**{f.key: f.default for f in fields}, 'ДатаС': date.today()-timedelta(days=90),
              'ДатаПо': date.today(), **request.args.to_dict()}
    try:
        rows = db.procedure(proc, **parse(fields, values))
    except (ValueError, pyodbc.Error) as error:
        flash(db.message(error) if isinstance(error, pyodbc.Error) else str(error), 'error')
        rows = []
    cols = cols.split()
    peak = max((r[cols[1]] for r in rows), default=0) or 1
    return render_template('report.html', section='reports', name=name, title=title, fields=fields,
                           values=values, options=options(fields), rows=rows, cols=cols, peak=peak)


@app.errorhandler(pyodbc.Error)
def database_error(error):
    return render_template('error.html', title='Ошибка базы данных', message=db.message(error)), 503


@app.errorhandler(400)
@app.errorhandler(403)
@app.errorhandler(404)
@app.errorhandler(409)
def http_error(error):
    message = {400: 'Сеанс устарел. Откройте страницу заново.', 403: 'У вашей роли нет доступа.',
               404: 'Страница или запись не найдена.', 409: 'Заказ закрыт. Изменения недоступны.'}
    return render_template('error.html', title='Действие недоступно', message=message[error.code]), error.code


if __name__ == '__main__':
    import sys
    access.setup()
    if '--open' in sys.argv:
        import webbrowser
        from threading import Timer
        Timer(1, webbrowser.open, args=('http://127.0.0.1:5050/',)).start()
    app.run(host='127.0.0.1', port=5050, debug=False)
