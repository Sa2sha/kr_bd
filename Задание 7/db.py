"""Каждый запрос приложения работает в контексте одного пользователя БД."""
import os
import re
import pyodbc
from flask import abort, g, session

pyodbc.pooling = False
USERS = {'director': 'test_sto_director', 'master': 'test_sto_master',
         'warehouse': 'test_sto_warehouse'}


def connect():
    server = os.getenv('STO_SERVER', r'lpc:.\SQLEXPRESS')
    database = os.getenv('STO_DATABASE', 'AutoService')
    return pyodbc.connect(
        f'DRIVER={{ODBC Driver 18 for SQL Server}};SERVER={server};DATABASE={database};'
        'Trusted_Connection=yes;Encrypt=yes;TrustServerCertificate=yes;APP=STO Flask',
        timeout=5, autocommit=True)


def close(error=None):
    connection = g.pop('sql', None)
    if connection is not None:
        try:
            connection.execute('REVERT')
        finally:
            connection.close()


def query(sql, *values):
    if 'sql' not in g:
        user = USERS[session['role']]
        connection = connect()
        try:
            connection.timeout = 15
            connection.execute(f"EXECUTE AS USER = N'{user}'; SET NOCOUNT ON; SET XACT_ABORT ON;")
        except Exception:
            connection.close()
            raise
        g.sql = connection
    cursor = g.sql.cursor()
    try:
        cursor.execute(sql, *values)
        result = []
        while True:
            if cursor.description:
                keys = [x[0] for x in cursor.description]
                result = [dict(zip(keys, row)) for row in cursor.fetchall()]
            if not cursor.nextset():
                return result
    finally:
        cursor.close()


# Идентификаторы берутся только из описания форм, содержимое полей — через параметры.
def procedure(name, **fields):
    params = ', '.join(f'@{key}=?' for key in fields)
    return query(f'EXEC dbo.[usp_{name}] {params}', *fields.values())


def save_order(key, number, fields):
    # При изменении номер берём из карточки БД, а не из запроса браузера.
    # Имена параметров заданы в schema.py.
    params = ', '.join(f'@{name}=?' for name in fields)
    rows = query(f"""
        IF OBJECT_ID(N'dbo.vw_Автомобили', N'V') IS NULL OR EXISTS (
            SELECT 1 FROM sys.parameters
            WHERE object_id = OBJECT_ID(N'dbo.usp_СохранитьЗаказНаряд') AND name = N'@СтавкаНДС'
        ) THROW 51710, N'Требуется обновить базу автосервиса.', 1;

        DECLARE @id int = ?, @number nvarchar(30) = ?;
        BEGIN TRY
            BEGIN TRANSACTION;
            IF @id IS NULL
            BEGIN
                -- Один и тот же ресурс блокируется для всех экземпляров приложения.
                DECLARE @lock int, @next decimal(28,0);
                EXEC @lock = sys.sp_getapplock @Resource=N'AutoService.OrderNumber',
                    @LockMode='Exclusive', @LockOwner='Transaction', @LockTimeout=10000;
                IF @lock < 0 THROW 51711, N'Не удалось получить номер заказа.', 1;

                SELECT @next = COALESCE(MAX(TRY_CONVERT(decimal(28,0),
                    SUBSTRING([Номер], 4, 27))), 0) + 1
                FROM dbo.[vw_ЗаказНаряды]
                WHERE [Номер] LIKE N'ЗН-[0-9]%'
                  AND SUBSTRING([Номер], 4, 27) NOT LIKE N'%[^0-9]%';
                IF @next >= 1E27 THROW 51712, N'Достигнут предел нумерации.', 1;
                SET @number = N'ЗН-' + FORMAT(@next, '000000', 'en-US');
            END;
            EXEC dbo.[usp_СохранитьЗаказНаряд] @ИД=@id, @Номер=@number, {params};
            COMMIT TRANSACTION;
        END TRY
        BEGIN CATCH
            IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
            THROW;
        END CATCH;
    """, key, number, *fields.values())
    return rows[0]['ИДЗаказНаряда']


def record(entity, key):
    rows = query(f'SELECT * FROM dbo.[vw_{entity.view}] WHERE [{entity.pk}]=?', key)
    if not rows:
        abort(404)
    return rows[0]


def save_catalog(entity, key, data):
    view = f'dbo.[vw_{entity.target or entity.view}]'
    if key is None:
        fields = ','.join(f'[{k}]' for k in data)
        values = ','.join('?' for k in data)
        return query(f'INSERT INTO {view} ({fields}) OUTPUT inserted.[{entity.pk}] '
                     f'VALUES ({values})', *data.values())[0][entity.pk]
    changes = ', '.join(f'[{k}]=?' for k in data)
    if not query(f'UPDATE {view} SET {changes} OUTPUT inserted.[{entity.pk}] '
                 f'WHERE [{entity.pk}]=?', *data.values(), key):
        abort(404)
    return key


def delete_catalog(entity, key):
    query(f'DELETE FROM dbo.[vw_{entity.target or entity.view}] WHERE [{entity.pk}]=?', key)


def message(error):
    raw = str(error)
    if '(208)' in raw and ('vw_СтавкаНДС' in raw or 'vw_Автомобили' in raw):
        return 'В базе нет новых представлений. Проверьте обновление базы по README.md.'
    for code, text in {
        51710: 'Установлена старая схема. Обновите базу по инструкции в README.md.',
        51711: 'Сейчас оформляется другой заказ. Повторите сохранение.',
        51712: 'Серия номеров заказов исчерпана.',
        51525: 'Ставка НДС не задана. Обратитесь к директору.',
        51504: 'Недостаточно запчастей или остаток превысит 32 767. Проверьте количество.',
        51515: 'Проверьте артикул и количество. Максимальный остаток — 32 767.',
        51526: 'Работа или строка уже не существует. Обновите заказ.',
        51527: 'Запчасть, источник или строка уже не существует. Обновите заказ.',
        51530: 'Конец периода должен быть не раньше начала.',
        51540: 'Заказ уже закрыт или не найден.',
        51524: 'Изменить можно только открытый заказ.',
        51501: 'Заказ уже закрыт. Изменить смету нельзя.',
        51502: 'Заказ уже закрыт. Изменить смету нельзя.',
        229: 'У роли нет прав на эту операцию в SQL Server.',
        547: 'Проверьте ограничения и связи. Используемую запись удалить нельзя.',
        15517: 'Проверьте тестовых пользователей и право IMPERSONATE в AutoService.',
    }.items():
        if f'({code})' in raw:
            return text
    if re.search(r'\((2601|2627)\)', raw):
        if 'СтрокаЗапчасти' in raw:
            return 'Эта запчасть уже есть в заказе из того же источника. Измените количество.'
        return 'Запись с таким ключом уже есть. Проверьте номер, VIN, артикул или название.'
    return 'Не удалось выполнить операцию. Проверьте соединение с SQL Server и версию объектов базы.'
