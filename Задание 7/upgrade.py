"""Явное обновление прежней схемы. Приложение при запуске его не выполняет."""
from pathlib import Path
import re
import pyodbc

import db


ROOT = Path(__file__).resolve().parents[1]


def definitions():
    # Берём только затронутые объекты задания 5, без USE и загрузки тестовых данных.
    sql = (ROOT / 'Задание 5' / 'Созданеи представлений процедур тригеров индексов.sql').read_text(
        encoding='utf-8-sig')
    batches = re.split(r'(?im)^\s*GO\s*$', sql)
    for kind, name in [('VIEW', 'vw_СтавкаНДС'), ('VIEW', 'vw_Автомобили'),
                       ('VIEW', 'vw_ЗаказИтоги'), ('VIEW', 'vw_ЗаказНаряды'),
                       ('PROCEDURE', 'usp_СохранитьЗаказНаряд')]:
        marker = f'CREATE OR ALTER {kind} dbo.[{name}]'
        batch, = [s for s in batches if marker in s]
        yield batch[batch.index(marker):]


def upgrade(connection):
    objects = list(definitions())
    cur = connection.cursor()
    try:
        cur.execute('SET XACT_ABORT ON; SET NOCOUNT ON; SET ANSI_NULLS ON; '
                    'SET QUOTED_IDENTIFIER ON; SET LOCK_TIMEOUT 15000; BEGIN TRANSACTION;')
        old, new = cur.execute("""
            SELECT COL_LENGTH(N'dbo.ЗаказНаряд', N'СтавкаНДС'),
                   COL_LENGTH(N'dbo.ЗаказНаряд', N'СтавкаНДСКопия')
        """).fetchone()
        if old is not None and new is None:
            cur.execute("""
                CREATE TABLE dbo.[СтавкаНДС] (
                    [ИД] tinyint NOT NULL CONSTRAINT [PK_СтавкаНДС] PRIMARY KEY,
                    [Ставка] decimal(5,2) NOT NULL,
                    CONSTRAINT [CK_СтавкаНДС_ИД] CHECK ([ИД]=1),
                    CONSTRAINT [CK_СтавкаНДС_Ставка] CHECK ([Ставка] BETWEEN 0 AND 100)
                );
                INSERT dbo.[СтавкаНДС] ([ИД], [Ставка]) VALUES (1, 22.00);
                ALTER TABLE dbo.[ЗаказНаряд] DROP CONSTRAINT [DF_ЗаказНаряд_СтавкаНДС],
                    [CK_ЗаказНаряд_СтавкаНДС];
                EXEC sys.sp_rename N'dbo.ЗаказНаряд.СтавкаНДС', N'СтавкаНДСКопия', N'COLUMN';
            """)
            while cur.nextset():
                pass
            cur.execute("""
                ALTER TABLE dbo.[ЗаказНаряд] ADD [ИДСтавкиНДС] tinyint NOT NULL
                    CONSTRAINT [DF_ПереносСтавки] DEFAULT (1) WITH VALUES;
                ALTER TABLE dbo.[ЗаказНаряд] DROP CONSTRAINT [DF_ПереносСтавки];
            """)
            cur.execute("""
                ALTER TABLE dbo.[ЗаказНаряд] WITH CHECK ADD
                    CONSTRAINT [FK_ЗаказНаряд_СтавкаНДС] FOREIGN KEY ([ИДСтавкиНДС])
                        REFERENCES dbo.[СтавкаНДС] ([ИД]),
                    CONSTRAINT [CK_ЗаказНаряд_СтавкаНДСКопия]
                        CHECK ([СтавкаНДСКопия] BETWEEN 0 AND 100);
            """)
        elif old is not None or new is None:
            raise ValueError('Неизвестная структура заказ-нарядов.')
        for batch in objects:
            cur.execute(batch)
        cur.execute("""
            GRANT SELECT, UPDATE ON dbo.[vw_СтавкаНДС] TO [sto_director];
            GRANT SELECT, INSERT, UPDATE ON dbo.[vw_Автомобили] TO [sto_director], [sto_master];
            GRANT EXECUTE ON OBJECT::dbo.usp_СохранитьЗаказНаряд TO [sto_director], [sto_master];
            DROP PROCEDURE IF EXISTS dbo.[usp_ДобавитьАвтомобиль];
            DROP PROCEDURE IF EXISTS dbo.[usp_ИзменитьАвтомобиль];
            IF NOT EXISTS (SELECT 1 FROM dbo.[СтавкаНДС] WHERE [ИД]=1)
                THROW 51713, N'Справочник ставки НДС пуст.', 1;
            IF (SELECT COUNT_BIG(*) FROM dbo.[ЗаказНаряд]) <>
               (SELECT COUNT_BIG(*) FROM dbo.[vw_ЗаказНаряды])
                THROW 51714, N'Не все заказы доступны в представлении.', 1;
        """)
        while cur.nextset():
            pass
        cur.execute('COMMIT TRANSACTION;')
    except Exception:
        cur.execute('IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;')
        raise
    finally:
        cur.close()


def main():
    connection = db.connect()
    try:
        server, name = connection.execute('SELECT @@SERVERNAME, DB_NAME()').fetchone()
        print(f'Сервер {server}, база {name}. Перед обновлением сохраните резервную копию.')
        print('Будут обновлены НДС, оформление заказов и доступ к автомобилям. '
              'Две прежние процедуры автомобилей будут удалены.')
        if name != 'AutoService' or input('Для обновления введите AutoService: ').strip() != name:
            print('Обновление отменено.')
            return
        upgrade(connection)
        print('База обновлена. Проверьте ставку НДС в справочниках директора.')
    finally:
        connection.close()


if __name__ == '__main__':
    try:
        main()
    except (OSError, ValueError, pyodbc.Error) as error:
        raise SystemExit(f'Не удалось обновить базу. {error}')
