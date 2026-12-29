"""Метаданные экранов. Имена полей совпадают с параметрами SQL и колонками представлений."""
from dataclasses import dataclass, replace
from datetime import date
from decimal import Decimal
import re
from flask import abort, request
import db

D = ('director',)
M = D + ('master',)
W = D + ('warehouse',)
ALL = M + ('warehouse',)


@dataclass(frozen=True)
class Field:
    key: str
    label: str
    size: int = 0
    kind: str = 'text'
    ref: str = ''
    optional: bool = False
    low: int | float = 0
    high: int | float = 2147483647
    step: int | float = 1
    default: str = ''
    hint: str = ''


def ref(key, title, source, optional=False):
    return Field(key, title, ref=source, optional=optional)


def num(key, title, low=0, high=2147483647, step=1, default='', optional=False):
    return Field(key, title, kind='number', low=low, high=high, step=step,
                 default=default, optional=optional)


@dataclass(frozen=True)
class Entity:
    title: str
    singular: str
    view: str
    fields: tuple
    columns: str
    pk: str = 'Код'
    read: tuple = M
    write: tuple = D
    target: str = ''
    hint: str = 'Название'
    label: str = '{Наименование}'

    def editable(self, key):
        return [f for f in self.fields if key is None or f.key not in (self.pk, 'Остаток')]


name = Field('Наименование', 'Название', 20)
article = Field('Артикул', 'Артикул', 30)
phone = Field('Телефон', 'Телефон', 24, 'tel', hint='+7 (900) 000-00-00')
discount = num('Скидка', 'Скидка, %', 0, 100, .01, '0')
vat_rate = num('Ставка', 'Ставка НДС, %', 0, 100, .01)
qty = num('Количество', 'Количество', 1, 32767, default='1')
period = (Field('ДатаС', 'С', kind='date'), Field('ДатаПо', 'По', kind='date'))

entities = {
    'orders': Entity('Заказ-наряды', 'Заказ-наряд', 'ЗаказНаряды', (
        Field('ДатаОткрытия', 'Дата открытия', kind='date'),
        ref('ИДАвтомобиля', 'Автомобиль', 'cars'), num('ПробегПриПриёмке', 'Пробег, км'),
        ref('ИДЗаказчика', 'Заказчик', 'clients'), ref('ИДПлательщика', 'Плательщик', 'clients'),
        ref('ИДПринявшего', 'Принял автомобиль', 'staff'),
        ref('КодСпособаОплаты', 'Способ оплаты', 'payments'),
        Field('ПричинаОбращения', 'Причина обращения', 500, 'textarea', optional=True)),
        'Номер ДатаОткрытия Автомобиль Заказчик Статус СуммаКОплате', 'ИД', M, M,
        hint='Номер заказа, клиент, марка, госномер или VIN'),
    'clients': Entity('Клиенты', 'Клиент', 'Контрагенты', (
        Field('Наименование', 'ФИО или название организации', 100), replace(phone, optional=True),
        Field('КПП', 'КПП', 9, optional=True), Field('Адрес', 'Адрес', 250, optional=True)),
        'Наименование Телефон КПП Адрес', 'ИД', M, M, hint='Имя, организация, телефон, КПП или адрес',
        label='{Наименование} · {Телефон}'),
    'cars': Entity('Автомобили', 'Автомобиль', 'ПросмотрАвтомобили', (
        ref('ИДВладельца', 'Владелец', 'clients'), ref('КодМодели', 'Марка и модель', 'models'),
        ref('КодТипаКузова', 'Тип кузова', 'bodies'),
        Field('Госномер', 'Госномер', 16, hint='А123ВС77'), Field('VIN', 'VIN', 17, hint='17 символов'),
        num('ГодВыпуска', 'Год выпуска', 1950, date.today().year, optional=True),
        Field('Цвет', 'Цвет', 20, optional=True), Field('НомерДвигателя', 'Номер двигателя', 40, optional=True),
        Field('НомерКузова', 'Номер кузова', 40, optional=True),
        Field('НомерТехпаспорта', 'Номер техпаспорта', 40, optional=True)),
        'Госномер Автомобиль ГодВыпуска VIN Владелец', 'ИД', M, M, target='Автомобили',
        hint='Госномер, VIN, марка, модель или владелец', label='{Госномер} · {Марка} {Модель} · {Владелец} · {VIN}'),
    'parts': Entity('Запчасти', 'Запчасть', 'ПросмотрЗапчасти', (
        article, Field('Наименование', 'Название', 100), ref('КодЕдиницыИзмерения', 'Единица измерения', 'units'),
        num('Цена', 'Цена, ₽', 0, 9999999.99, .01), num('Остаток', 'Начальный остаток', 0, 32767, default='0')),
        'Наименование Артикул Цена Остаток Сокращение', 'Артикул', ALL, W, 'Запчасти',
        'Название или артикул', '{Наименование} · {Артикул} · {Цена} ₽ · в наличии {Остаток} {Сокращение}'),
    'work': Entity('Работы', 'Работа', 'Работы', (
        article, Field('Наименование', 'Название', 100), num('ЦенаНормочаса', 'Цена нормо-часа, ₽', 0, 9999999.99, .01)),
        'Наименование Артикул ЦенаНормочаса', 'Артикул', hint='Название или артикул',
        label='{Наименование} · {Артикул} · {ЦенаНормочаса} ₽/ч'),
    'staff': Entity('Механики', 'Механик', 'Механики', (Field('ФИО', 'ФИО', 100), phone),
                    'ФИО Телефон', 'ИД', hint='ФИО или телефон', label='{ФИО} · {Телефон}'),
    'brands': Entity('Марки', 'Марка', 'Марки', (name,), 'Наименование', write=M),
    'models': Entity('Модели', 'Модель', 'ПросмотрМодели',
                     (ref('КодМарки', 'Марка', 'brands'), Field('Наименование', 'Модель', 50)),
                     'Наименование Марка', write=M, target='Модели', label='{Марка} {Наименование}'),
    'bodies': Entity('Типы кузова', 'Тип кузова', 'ТипыКузова', (name,), 'Наименование'),
    'payments': Entity('Способы оплаты', 'Способ оплаты', 'СпособыОплаты', (name,), 'Наименование'),
    'units': Entity('Единицы измерения', 'Единица измерения', 'ЕдиницыИзмерения',
                    (name, Field('Сокращение', 'Сокращение', 5)), 'Наименование Сокращение', read=ALL),
    'sources': Entity('Источники запчастей', 'Источник запчастей', 'ИсточникиЗапчастей',
                      (num('Код', 'Код', 1, 2), Field('Наименование', 'Название', 10)),
                      'Наименование Код', read=ALL)
}

lines = {
    'labor': ('Работы', 'СтрокиРаботСтоимость', 'СохранитьСтрокуРабот', (
        ref('АртикулРаботы', 'Работа', 'work'), ref('ИДМеханика', 'Исполнитель', 'staff'),
        num('Нормочасы', 'Нормо-часы', .001, 999999.999, .001, '1'), discount)),
    'item': ('Запчасти', 'СтрокиЗапчастейСтоимость', 'СохранитьСтрокуЗапчастей', (
        ref('АртикулЗапчасти', 'Запчасть', 'parts'), ref('КодИсточника', 'Источник', 'sources'), qty, discount))
}

reports = {
    'revenue': ('Выручка по неделям', 'ВыручкаПоНеделям', period, 'НачалоНедели ВыручкаСНДС ОплаченныхЗаказов СреднийЧекСНДС'),
    'hours': ('Загрузка механиков', 'РаботыИНормочасыМехаников', period + (ref('ИДМеханика', 'Механик', 'staff', True),),
              'ФИО Нормочасы СтрокРабот ЗаказНарядов'),
    'stock': ('Дефицит запчастей', 'ЗапчастиНижеПорога', (num('ПорогОстатка', 'Остаток ниже', 1, 32767, default='10'),),
              'Наименование НеХватает Остаток ЕдиницаИзмерения Артикул'),
    'visits': ('Частота визитов', 'ЧастотаВизитов', period + (ref('ИДЗаказчика', 'Клиент', 'clients', True),),
               'ЧастотаВизитов Клиентов ДоляПроцентов'),
    'rate': ('Стоимость нормо-часа', 'СтоимостьРаботНаНормочас', period + (num('МинимумСтрок', 'Минимум строк', 1, default='1'),),
             'Работа СтоимостьНаНормочас СтрокРабот Нормочасы СтоимостьРаботБезНДС АртикулРаботы')
}

labels = dict(ДатаОткрытия='Открыт', СуммаКОплате='Сумма', Наименование='Название', Сокращение='Ед. изм.',
              ГодВыпуска='Год', ЦенаНормочаса='За нормо-час', НачалоНедели='Начало недели',
              ВыручкаСНДС='Выручка с НДС', ОплаченныхЗаказов='Оплачено заказов', СреднийЧекСНДС='Средний чек',
              Нормочасы='Нормо-часы', СтрокРабот='Строк работ', ЗаказНарядов='Заказов', НеХватает='Не хватает',
              ЕдиницаИзмерения='Ед. изм.', ЧастотаВизитов='Частота визитов', ДоляПроцентов='Доля, %',
              СтоимостьНаНормочас='За нормо-час', СтоимостьРаботБезНДС='Всего без НДС', АртикулРаботы='Артикул')


def options(fields):
    result = {}
    for field in fields:
        if not field.ref or field.ref in result:
            continue
        e = entities[field.ref]
        rows = db.query(f'SELECT * FROM dbo.[vw_{e.view}]')
        result[field.ref] = sorted(
            [(str(r[e.pk]), e.label.format(**{k: '' if v is None else v for k, v in r.items()}).rstrip(' ·'),
              r.get('ИДВладельца', '')) for r in rows],
            key=lambda item: item[1].casefold())
    return result


def numeric_id(raw):
    if not re.fullmatch('[0-9]{1,10}', str(raw)) or int(raw) > 2147483647:
        abort(404)
    return int(raw)


def parse(fields, source=None):
    if source is None:
        source = request.form
    values = {}
    for f in fields:
        value = str(source.get(f.key, '')).strip()
        if not value:
            if f.optional:
                values[f.key] = None
                continue
            raise ValueError(f'Заполните поле «{f.label}».')
        if f.ref:
            if entities[f.ref].pk != 'Артикул':
                value = numeric_id(value)
            elif len(value) > 30:
                raise ValueError('Некорректный артикул.')
        elif f.kind == 'number':
            value = value.replace(',', '.')
            if not re.fullmatch(r'[0-9]{1,10}(?:\.[0-9]{1,3})?', value):
                raise ValueError(f'Проверьте число в поле «{f.label}».')
            value = Decimal(value)
            if not Decimal(str(f.low)) <= value <= Decimal(str(f.high)) or value % Decimal(str(f.step)):
                raise ValueError(f'«{f.label}» — от {f.low} до {f.high} с шагом {f.step}.')
            if f.step == 1:
                value = int(value)
        elif f.kind == 'date':
            try:
                value = date.fromisoformat(value)
            except ValueError:
                raise ValueError(f'Проверьте дату в поле «{f.label}».') from None
        elif f.kind == 'tel':
            value = re.sub(r'[+()\s-]', '', value)
            if value.startswith('8'):
                value = '7' + value[1:]
            if not re.fullmatch(r'7[0-9]{10}', value):
                raise ValueError('Укажите телефон с кодом страны, например +7 900 000-00-00.')
        elif f.key == 'VIN':
            value = value.upper()
            if not re.fullmatch('[A-HJ-NPR-Z0-9]{17}', value):
                raise ValueError('VIN должен содержать 17 латинских букв и цифр без I, O и Q.')
        elif f.key == 'Госномер':
            value = value.upper().replace(' ', '').translate(str.maketrans('ABEKMHOPCTYX', 'АВЕКМНОРСТУХ'))
            if not re.fullmatch('[АВЕКМНОРСТУХ][0-9]{3}[АВЕКМНОРСТУХ]{2}[0-9]{2,3}', value):
                raise ValueError('Введите госномер в формате А123ВС77 или А123ВС777.')
        elif f.size and len(value.encode('utf-16-le')) > 2 * f.size:
            raise ValueError(f'«{f.label}» — максимум {f.size} символов.')
        values[f.key] = value
    return values
