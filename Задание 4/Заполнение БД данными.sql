USE [AutoService];
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    -- Очистка
    DELETE FROM dbo.[СтрокаЗапчасти];
    DELETE FROM dbo.[СтрокаРабот];
    DELETE FROM dbo.[ЗаказНаряд];
    DELETE FROM dbo.[СтавкаНДС];
    DELETE FROM dbo.[Автомобиль];
    DELETE FROM dbo.[Механик];
    DELETE FROM dbo.[Контрагент];
    DELETE FROM dbo.[Запчасть];
    DELETE FROM dbo.[Работа];
    DELETE FROM dbo.[ТипИсточника];
    DELETE FROM dbo.[СпособОплаты];
    DELETE FROM dbo.[ЕдиницаИзмерения];
    DELETE FROM dbo.[ТипКузова];
    DELETE FROM dbo.[Модель];
    DELETE FROM dbo.[Марка];

    -- Сброс сохраняет диапазон IDENTITY небольших справочников при повторных загрузках.
    DBCC CHECKIDENT ('dbo.[СтрокаЗапчасти]', RESEED, 0) WITH NO_INFOMSGS;
    DBCC CHECKIDENT ('dbo.[СтрокаРабот]', RESEED, 0) WITH NO_INFOMSGS;
    DBCC CHECKIDENT ('dbo.[ЗаказНаряд]', RESEED, 0) WITH NO_INFOMSGS;
    DBCC CHECKIDENT ('dbo.[Автомобиль]', RESEED, 0) WITH NO_INFOMSGS;
    DBCC CHECKIDENT ('dbo.[Механик]', RESEED, 0) WITH NO_INFOMSGS;
    DBCC CHECKIDENT ('dbo.[Контрагент]', RESEED, 0) WITH NO_INFOMSGS;
    DBCC CHECKIDENT ('dbo.[Марка]', RESEED, 0) WITH NO_INFOMSGS;
    DBCC CHECKIDENT ('dbo.[Модель]', RESEED, 0) WITH NO_INFOMSGS;
    DBCC CHECKIDENT ('dbo.[ТипКузова]', RESEED, 0) WITH NO_INFOMSGS;
    DBCC CHECKIDENT ('dbo.[ЕдиницаИзмерения]', RESEED, 0) WITH NO_INFOMSGS;
    DBCC CHECKIDENT ('dbo.[СпособОплаты]', RESEED, 0) WITH NO_INFOMSGS;

    -- 1. Справочники
    INSERT INTO dbo.[СтавкаНДС] ([ИД], [Ставка]) VALUES (1, 22.00);

    INSERT INTO dbo.[Марка] ([Наименование]) VALUES
        (N'Toyota'), 
        (N'Volkswagen'), 
        (N'BMW'), 
        (N'Mercedes-Benz'),
        (N'Lada'), 
        (N'Kia'), 
        (N'Hyundai'), 
        (N'Ford'),
        (N'Nissan'), 
        (N'Renault'), 
        (N'Skoda'), 
        (N'Mazda');

    INSERT INTO dbo.[Модель] ([КодМарки], [Наименование])
    SELECT m.[Код], v.[Наименование]
    FROM dbo.[Марка] m
    JOIN (VALUES
        (N'Toyota', N'Camry'), (N'Toyota', N'Corolla'), (N'Toyota', N'RAV4'),
        (N'Volkswagen', N'Polo'), (N'Volkswagen', N'Tiguan'), (N'Volkswagen', N'Passat'),
        (N'BMW', N'3 series'), (N'BMW', N'5 series'), (N'BMW', N'X5'),
        (N'Mercedes-Benz', N'C-class'), (N'Mercedes-Benz', N'E-class'), (N'Mercedes-Benz', N'GLC'),
        (N'Lada', N'Vesta'), (N'Lada', N'Granta'), (N'Lada', N'Niva'),
        (N'Kia', N'Rio'), (N'Kia', N'Sportage'), (N'Kia', N'K5'),
        (N'Hyundai', N'Solaris'), (N'Hyundai', N'Creta'), (N'Hyundai', N'Tucson'),
        (N'Ford', N'Focus'), (N'Ford', N'Kuga'), (N'Ford', N'Mondeo'),
        (N'Nissan', N'Qashqai'), (N'Nissan', N'X-Trail'), (N'Nissan', N'Almera'),
        (N'Renault', N'Logan'), (N'Renault', N'Duster'), (N'Renault', N'Kaptur'),
        (N'Skoda', N'Octavia'), (N'Skoda', N'Rapid'), (N'Skoda', N'Kodiaq'),
        (N'Mazda', N'3'), (N'Mazda', N'6'), (N'Mazda', N'CX-5')
    ) AS v([Марка], [Наименование]) ON v.[Марка] = m.[Наименование];

    INSERT INTO dbo.[ТипКузова] ([Наименование]) VALUES
        (N'Седан'), (N'Хэтчбек'), (N'Универсал'), (N'Внедорожник'),
        (N'Купе'), (N'Минивэн'), (N'Пикап');

    INSERT INTO dbo.[ЕдиницаИзмерения] ([Наименование], [Сокращение]) VALUES
        (N'Штука', N'шт'), (N'Комплект', N'компл'), (N'Литр', N'л'),
        (N'Набор', N'набор'), (N'Метр', N'м'), (N'Килограмм', N'кг');

    INSERT INTO dbo.[СпособОплаты] ([Наименование]) VALUES
        (N'Наличные'), (N'Безналичный расчёт');

    INSERT INTO dbo.[ТипИсточника] ([Код], [Наименование]) VALUES
        (1, N'Склад'), (2, N'Клиент');

    DECLARE @WarehouseSource tinyint = (SELECT [Код] FROM dbo.[ТипИсточника] WHERE [Наименование] = N'Склад');
    DECLARE @CustomerSource tinyint = (SELECT [Код] FROM dbo.[ТипИсточника] WHERE [Наименование] = N'Клиент');

    -- 2. Механики
    INSERT INTO dbo.[Механик] ([ФИО], [Телефон]) VALUES
        (N'Иванов Иван Иванович', N'79161234567'),
        (N'Петров Пётр Петрович', N'79162345678'),
        (N'Сидоров Алексей Сергеевич', N'79163456789');

    -- 3. Работы
    INSERT INTO dbo.[Работа] ([Артикул], [Наименование], [ЦенаНормочаса]) VALUES
        (N'WORK-001', N'Замена масла в двигателе', 800.00),
        (N'WORK-002', N'Замена масляного фильтра', 400.00),
        (N'WORK-003', N'Замена воздушного фильтра', 350.00),
        (N'WORK-004', N'Замена свечей зажигания', 1200.00),
        (N'WORK-005', N'Замена тормозных колодок передних', 1500.00),
        (N'WORK-006', N'Замена тормозных колодок задних', 1400.00),
        (N'WORK-007', N'Замена тормозной жидкости', 900.00),
        (N'WORK-008', N'Диагностика ходовой части', 1000.00),
        (N'WORK-009', N'Замена ремня ГРМ', 4500.00),
        (N'WORK-010', N'Замена амортизаторов', 2500.00),
        (N'WORK-011', N'Замена радиатора охлаждения', 3500.00),
        (N'WORK-012', N'Замена сцепления', 6000.00),
        (N'WORK-013', N'Компьютерная диагностика двигателя', 1500.00),
        (N'WORK-014', N'Замена генератора', 3000.00),
        (N'WORK-015', N'Замена стартера', 2800.00),
        (N'WORK-016', N'Развал-схождение', 1800.00),
        (N'WORK-017', N'Замена антифриза', 700.00),
        (N'WORK-018', N'Замена тормозного диска', 2200.00),
        (N'WORK-019', N'Ремонт выхлопной системы', 3200.00),
        (N'WORK-020', N'Замена лампы освещения', 200.00);

    -- 4. Запчасти
    INSERT INTO dbo.[Запчасть] ([Артикул], [КодЕдиницыИзмерения], [Наименование], [Цена], [Остаток])
    SELECT p.[Артикул], u.[Код], p.[Наименование], p.[Цена], p.[Остаток]
    FROM (VALUES
        (N'PART-001', N'Штука', N'Масляный фильтр', 450.00, 200),
        (N'PART-002', N'Литр', N'Масло моторное 5W-40', 650.00, 500),
        (N'PART-003', N'Штука', N'Воздушный фильтр', 550.00, 150),
        (N'PART-004', N'Штука', N'Свеча зажигания', 350.00, 300),
        (N'PART-005', N'Комплект', N'Тормозные колодки передние', 3200.00, 80),
        (N'PART-006', N'Комплект', N'Тормозные колодки задние', 2800.00, 70),
        (N'PART-007', N'Литр', N'Тормозная жидкость DOT-4', 400.00, 120),
        (N'PART-008', N'Штука', N'Ремень ГРМ', 2500.00, 40),
        (N'PART-009', N'Штука', N'Амортизатор передний', 4500.00, 35),
        (N'PART-010', N'Штука', N'Радиатор охлаждения', 7500.00, 20),
        (N'PART-011', N'Комплект', N'Сцепление в сборе', 12000.00, 15),
        (N'PART-012', N'Штука', N'Генератор', 11000.00, 12),
        (N'PART-013', N'Штука', N'Стартер', 9500.00, 12),
        (N'PART-014', N'Штука', N'Тормозной диск', 3800.00, 50),
        (N'PART-015', N'Литр', N'Антифриз', 500.00, 80),
        (N'PART-016', N'Штука', N'Лампа H7', 250.00, 150),
        (N'PART-017', N'Штука', N'Глушитель', 6500.00, 18),
        (N'PART-018', N'Штука', N'Свечной ключ', 800.00, 200)
    ) AS p([Артикул], [ЕдИзм], [Наименование], [Цена], [Остаток])
    JOIN dbo.[ЕдиницаИзмерения] u ON u.[Наименование] = p.[ЕдИзм];

    -- 5. Контрагенты 400
    ;WITH Nums AS (
        SELECT TOP (400) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
        FROM sys.all_objects a CROSS JOIN sys.all_objects b
    ),
    Surnames AS (
        SELECT v.s, ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS rn
        FROM (VALUES
            (N'Иванов'),(N'Петров'),(N'Сидоров'),(N'Кузнецов'),(N'Смирнов'),
            (N'Попов'),(N'Васильев'),(N'Соколов'),(N'Михайлов'),(N'Новиков'),
            (N'Фёдоров'),(N'Морозов'),(N'Волков'),(N'Алексеев'),(N'Лебедев'),
            (N'Семёнов'),(N'Егоров'),(N'Павлов'),(N'Козлов'),(N'Степанов')
        ) AS v(s)
    ),
    Names AS (
        SELECT v.s, ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS rn
        FROM (VALUES
            (N'Иван'),(N'Пётр'),(N'Сергей'),(N'Алексей'),(N'Дмитрий'),
            (N'Андрей'),(N'Михаил'),(N'Николай'),(N'Владимир'),(N'Александр'),
            (N'Максим'),(N'Егор'),(N'Роман'),(N'Виктор'),(N'Олег'),
            (N'Павел'),(N'Антон'),(N'Игорь'),(N'Вадим'),(N'Геннадий')
        ) AS v(s)
    ),
    Patronymics AS (
        SELECT v.s, ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS rn
        FROM (VALUES
            (N'Иванович'),(N'Петрович'),(N'Сергеевич'),(N'Алексеевич'),(N'Дмитриевич'),
            (N'Андреевич'),(N'Михайлович'),(N'Николаевич'),(N'Владимирович'),(N'Александрович'),
            (N'Максимович'),(N'Егорович'),(N'Романович'),(N'Викторович'),(N'Олегович'),
            (N'Павлович'),(N'Антонович'),(N'Игоревич'),(N'Вадимович'),(N'Геннадьевич')
        ) AS v(s)
    ),
    Streets AS (
        SELECT v.s, ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS rn
        FROM (VALUES
            (N'ул. Ленина'),(N'ул. Мира'),(N'ул. Советская'),(N'ул. Центральная'),
            (N'ул. Садовая'),(N'ул. Тверская'),(N'ул. Арбат'),(N'пр. Мира'),
            (N'ул. Гоголя'),(N'ул. Кирова'),(N'ул. Пушкина'),(N'ул. Гагарина'),
            (N'ул. Победы'),(N'ул. Молодёжная'),(N'ул. Школьная'),(N'ул. Новая'),
            (N'ул. Заречная'),(N'ул. Лесная'),(N'ул. Степная'),(N'ул. Полевая')
        ) AS v(s)
    ),
    House AS (
        SELECT v.s, ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS rn
        FROM (VALUES
            (N'г. Москва'),(N'г. Санкт-Петербург'),(N'г. Казань'),(N'г. Екатеринбург'),
            (N'г. Новосибирск'),(N'г. Нижний Новгород'),(N'г. Самара'),(N'г. Омск'),
            (N'г. Челябинск'),(N'г. Ростов-на-Дону'),(N'г. Уфа'),(N'г. Красноярск'),
            (N'г. Воронеж'),(N'г. Пермь'),(N'г. Волгоград'),(N'г. Саратов'),
            (N'г. Тюмень'),(N'г. Тольятти'),(N'г. Ижевск'),(N'г. Барнаул')
        ) AS v(s)
    ),
    Houses AS (
        SELECT TOP (120) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS rn
        FROM sys.all_objects
    ),
    Base AS (
        SELECT
            n.n,
            s.s AS Surname,
            nm.s AS Name,
            p.s AS Patronymic,
            st.s AS Street,
            h.rn AS HouseNumber
        FROM Nums n
        JOIN Surnames s ON s.rn = 1 + ((n.n - 1) % 20)
        JOIN Names nm ON nm.rn = 1 + (((n.n - 1) / 20) % 20)
        JOIN Patronymics p ON p.rn = 1 + (((n.n - 1) / 400) % 20)
        JOIN Streets st ON st.rn = 1 + (((n.n - 1) / 3) % 20)
        JOIN Houses h ON h.rn = 1 + (n.n % 120)
    )
    INSERT INTO dbo.[Контрагент] ([Наименование], [КПП], [Телефон], [Адрес])
    SELECT
        CASE
            WHEN b.n % 3 = 0 THEN N'ООО «' + b.Surname + N'»'
            ELSE b.Surname + N' ' + LEFT(b.Name, 1) + N'.' + LEFT(b.Patronymic, 1) + N'.'
        END,
        CASE WHEN b.n % 4 = 0
             THEN '77' + RIGHT('0000' + CAST((b.n % 1000) AS varchar(4)), 4) + '001'
             ELSE NULL
        END,
        N'79' + RIGHT('000000000' + CAST(100000000 + b.n AS nvarchar(10)), 9), b.Street + N', ' + CAST(b.HouseNumber AS nvarchar(5))
    FROM Base b;
    IF @@ROWCOUNT <> 400 THROW 51040, N'Ожидалось 400 контрагентов.', 1;

    -- 6. Автомобили 300
    ;WITH Numbers AS (
        SELECT TOP (300) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
        FROM sys.all_objects a CROSS JOIN sys.all_objects b
    ),
    Owners AS (
        SELECT [ИД], ROW_NUMBER() OVER (ORDER BY [ИД]) AS rn, COUNT_BIG(*) OVER () AS total
        FROM dbo.[Контрагент]
    ),
    Models AS (
        SELECT [Код], ROW_NUMBER() OVER (ORDER BY [Код]) AS rn, COUNT_BIG(*) OVER () AS total
        FROM dbo.[Модель]
    ),
    BodyTypes AS (
        SELECT [Код], ROW_NUMBER() OVER (ORDER BY [Код]) AS rn, COUNT_BIG(*) OVER () AS total
        FROM dbo.[ТипКузова]
    )
    INSERT INTO dbo.[Автомобиль] (
        [ИДВладельца], [КодМодели], [КодТипаКузова], [VIN], [Госномер],
        [ГодВыпуска], [Цвет], [НомерДвигателя], [НомерКузова], [НомерТехпаспорта]
    )
    SELECT
        o.[ИД],
        m.[Код],
        b.[Код],
        -- VIN: 17 символов, без I,O,Q; уникальный
        'X' + RIGHT('0000000000000000' + CAST(n AS varchar(10)), 16),
        -- Госномер: 1 буква + 3 цифры + 2 буквы + 2 цифры региона
        N'А' + RIGHT('000' + CAST(100 + (n * 7) % 900 AS nvarchar(3)), 3)
            + N'ВС' + RIGHT('00' + CAST((n % 99) AS nvarchar(2)), 2),
        2010 + (n % 15),
        CASE n % 6
            WHEN 0 THEN N'Белый'
            WHEN 1 THEN N'Чёрный'
            WHEN 2 THEN N'Серый'
            WHEN 3 THEN N'Синий'
            WHEN 4 THEN N'Красный'
            ELSE N'Серебристый'
        END,
        N'ENG' + CAST(100000 + n AS nvarchar(10)),
        N'BODY' + CAST(200000 + n AS nvarchar(10)),
        N'PTS' + CAST(300000 + n AS nvarchar(10))
    FROM Numbers
    JOIN Owners o ON o.rn = 1 + ((n - 1) % o.total)
    JOIN Models m ON m.rn = 1 + ((n - 1) % m.total)
    JOIN BodyTypes b ON b.rn = 1 + ((n - 1) % b.total);
    IF @@ROWCOUNT <> 300 THROW 51041, N'Ожидалось 300 автомобилей.', 1;

    -- 7. Заказ-наряды 500
    DECLARE @StartDate date = DATEADD(DAY, -90, CAST(GETDATE() AS date));
    DECLARE @EndDate   date = CAST(GETDATE() AS date);

    ;WITH DayList AS (
        SELECT @StartDate AS d
        UNION ALL
        SELECT DATEADD(DAY, 1, d) FROM DayList WHERE d < @EndDate
    ),
    Slots AS (
        SELECT d, v.n
        FROM DayList
        CROSS APPLY (VALUES (1),(2),(3),(4),(5),(6)) AS v(n)
        WHERE v.n <= 5 + (DATEDIFF(DAY, @StartDate, d) % 2)
    ),
    Numbered AS (
        SELECT d, ROW_NUMBER() OVER (ORDER BY d, n) AS rn
        FROM Slots
    ),
    Vehicles AS (
        SELECT [ИД], ROW_NUMBER() OVER (ORDER BY [ИД]) AS rn, COUNT_BIG(*) OVER () AS total
        FROM dbo.[Автомобиль]
    ),
    Customers AS (
        SELECT [ИД], ROW_NUMBER() OVER (ORDER BY [ИД]) AS rn, COUNT_BIG(*) OVER () AS total
        FROM dbo.[Контрагент]
    ),
    Mechanics AS (
        SELECT [ИД], ROW_NUMBER() OVER (ORDER BY [ИД]) AS rn, COUNT_BIG(*) OVER () AS total
        FROM dbo.[Механик]
    ),
    PaymentMethods AS (
        SELECT [Код], ROW_NUMBER() OVER (ORDER BY [Код]) AS rn, COUNT_BIG(*) OVER () AS total
        FROM dbo.[СпособОплаты]
    )
    INSERT INTO dbo.[ЗаказНаряд] (
        [Номер], [ИДАвтомобиля], [ИДЗаказчика], [ИДПлательщика], [ИДПринявшего],
        [КодСпособаОплаты], [ДатаОткрытия], [ДатаЗакрытия], [ПричинаОбращения],
        [ИДСтавкиНДС], [СтавкаНДСКопия], [ДатаОплаты], [ПробегПриПриёмке]
    )
    SELECT
        N'ЗН-' + FORMAT(o.rn, '000000'),
        v.[ИД],
        c.[ИД],
        c.[ИД],
        m.[ИД],
        p.[Код],
        o.d,
        DATEADD(DAY, o.rn % 4, dates.[ДатаОплаты]),
        CASE o.rn % 7
            WHEN 0 THEN N'Плановое ТО'
            WHEN 1 THEN N'Замена масла'
            WHEN 2 THEN N'Стук в подвеске'
            WHEN 3 THEN N'Не запускается двигатель'
            WHEN 4 THEN N'Скрип тормозов'
            WHEN 5 THEN N'Плановое ТО'
            ELSE N'Диагностика'
        END,
        vat.[ИД], vat.[Ставка],
        dates.[ДатаОплаты],
        10000 + (o.rn * 137) % 200000
    FROM Numbered o
    CROSS JOIN dbo.[СтавкаНДС] AS vat
    JOIN Vehicles v ON v.rn = 1 + ((o.rn - 1) % v.total)
    JOIN Customers c ON c.rn = 1 + ((o.rn - 1) % c.total)
    JOIN Mechanics m ON m.rn = 1 + ((o.rn - 1) % m.total)
    JOIN PaymentMethods p ON p.rn = 1 + ((o.rn - 1) % p.total)
    CROSS APPLY (VALUES (
        CASE WHEN o.rn % 10 < 7 THEN DATEADD(DAY, (o.rn % 3) + 2, o.d) END
    )) AS dates([ДатаОплаты]);
    IF @@ROWCOUNT <> 500 THROW 51042, N'Ожидалось 500 заказ-нарядов.', 1;

    -- 8. СтрокаРабот
    ;WITH Orders AS (
        SELECT [ИД], ROW_NUMBER() OVER (ORDER BY [ИД]) AS rn
        FROM dbo.[ЗаказНаряд]
    ),
    WorkList AS (
        SELECT [Артикул], [Наименование], [ЦенаНормочаса],
               ROW_NUMBER() OVER (ORDER BY [Артикул]) AS wrn, COUNT_BIG(*) OVER () AS total
        FROM dbo.[Работа]
    ),
    Mechanics AS (
        SELECT [ИД], ROW_NUMBER() OVER (ORDER BY [ИД]) AS rn, COUNT_BIG(*) OVER () AS total
        FROM dbo.[Механик]
    ),
    Lines AS (
        SELECT o.[ИД] AS OrderId, o.rn, v.n
        FROM Orders o
        CROSS APPLY (VALUES (1),(2),(3),(4)) AS v(n)
        WHERE v.n <= 1 + (ABS(CONVERT(bigint, CHECKSUM(NEWID()))) % 4)
    )
    INSERT INTO dbo.[СтрокаРабот] (
        [ИДЗаказНаряда], [АртикулРаботы], [ИДМеханика],
        [НаименованиеКопия], [ЦенаНормочасаКопия], [Нормочасы], [Скидка]
    )
    SELECT
        l.OrderId,
        w.[Артикул],
        m.[ИД],
        w.[Наименование],
        w.[ЦенаНормочаса],
        CAST(0.5 + (ABS(CONVERT(bigint, CHECKSUM(NEWID()))) % 40) / 10.0 AS decimal(9,3)),
        CASE WHEN ABS(CONVERT(bigint, CHECKSUM(NEWID()))) % 5 = 0 THEN 10 ELSE 0 END
    FROM Lines l
    JOIN WorkList w ON w.wrn = 1 + ((l.rn * 3 + l.n) % w.total)
    JOIN Mechanics m ON m.rn = 1 + ((l.rn + l.n - 2) % m.total);

    -- 9. СтрокаЗапчасти — 1..4 строки на заказ
    ;WITH Orders AS (
        SELECT [ИД], ROW_NUMBER() OVER (ORDER BY [ИД]) AS rn
        FROM dbo.[ЗаказНаряд]
    ),
    Parts AS (
        SELECT p.[Артикул], p.[Наименование], p.[Цена],
               u.[Наименование] AS UnitName,
               ROW_NUMBER() OVER (ORDER BY p.[Артикул]) AS prn, COUNT_BIG(*) OVER () AS total
        FROM dbo.[Запчасть] p
        JOIN dbo.[ЕдиницаИзмерения] u ON u.[Код] = p.[КодЕдиницыИзмерения]
    ),
    Lines AS (
        SELECT o.[ИД] AS OrderId, o.rn, v.n
        FROM Orders o
        CROSS APPLY (VALUES (1),(2),(3),(4)) AS v(n)
        WHERE v.n <= 1 + (ABS(CONVERT(bigint, CHECKSUM(NEWID()))) % 4)
    ),
    Raw AS (
        SELECT
            l.OrderId,
            l.rn,
            l.n,
            p.[Артикул],
            p.[Наименование],
            p.[Цена],
            p.UnitName,
            CASE WHEN (l.rn + l.n) % 5 = 0 THEN @CustomerSource ELSE @WarehouseSource END AS src
        FROM Lines l
        JOIN Parts p ON p.prn = 1 + ((l.rn * 5 + l.n) % p.total)
    ),
    Dedup AS (
        SELECT *,
               ROW_NUMBER() OVER (PARTITION BY OrderId, [Артикул], src ORDER BY n) AS dup_rn
        FROM Raw
    )
    INSERT INTO dbo.[СтрокаЗапчасти] (
        [ИДЗаказНаряда], [АртикулЗапчасти], [КодИсточника],
        [НаименованиеКопия], [ЕдиницаИзмерения], [ЦенаКопия],
        [Количество], [Скидка]
    )
    SELECT
        d.OrderId,
        d.[Артикул],
        d.src,
        d.[Наименование],
        d.UnitName,
        CASE WHEN d.src = @CustomerSource THEN CAST(0 AS decimal(9,2)) ELSE d.[Цена] END,
        1 + (ABS(CONVERT(bigint, CHECKSUM(NEWID()))) % 3),
        CASE WHEN ABS(CONVERT(bigint, CHECKSUM(NEWID()))) % 6 = 0 THEN 5 ELSE 0 END
    FROM Dedup d
    WHERE d.dup_rn = 1;

    -- 10. Обновление остатков
    UPDATE p
    SET p.[Остаток] = CASE
            WHEN p.[Остаток] - x.qty > 0 THEN p.[Остаток] - x.qty
            ELSE 0
        END
    FROM dbo.[Запчасть] p
    JOIN (
        SELECT [АртикулЗапчасти], SUM([Количество]) AS qty
        FROM dbo.[СтрокаЗапчасти]
        WHERE [КодИсточника] = @WarehouseSource
        GROUP BY [АртикулЗапчасти]
    ) x ON x.[АртикулЗапчасти] = p.[Артикул];

    COMMIT TRANSACTION;
    PRINT N'Данные загружены: 400 контрагентов, 300 автомобилей, 500 заказов.';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO