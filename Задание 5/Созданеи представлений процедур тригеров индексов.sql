USE [AutoService];
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- Директор может изменить процент в единственной записи справочника.
CREATE OR ALTER VIEW dbo.[vw_СтавкаНДС]
AS
SELECT [ИД], [Ставка]
FROM dbo.[СтавкаНДС];
GO

-- модифицировать может только директор
CREATE OR ALTER VIEW dbo.[vw_ЕдиницыИзмерения]
AS
SELECT [Код], [Наименование], [Сокращение]
FROM dbo.[ЕдиницаИзмерения];
GO

CREATE OR ALTER VIEW dbo.[vw_Механики]
AS
SELECT [ИД], [ФИО], [Телефон]
FROM dbo.[Механик];
GO

CREATE OR ALTER VIEW dbo.[vw_Работы]
AS
SELECT [Артикул], [Наименование], [ЦенаНормочаса]
FROM dbo.[Работа];
GO

CREATE OR ALTER VIEW dbo.[vw_СпособыОплаты]
AS
SELECT [Код], [Наименование]
FROM dbo.[СпособОплаты];
GO

CREATE OR ALTER VIEW dbo.[vw_ИсточникиЗапчастей]
AS
SELECT [Код], [Наименование]
FROM dbo.[ТипИсточника];
GO

CREATE OR ALTER VIEW dbo.[vw_ТипыКузова]
AS
SELECT [Код], [Наименование]
FROM dbo.[ТипКузова];
GO

-- модифицируют механики
CREATE OR ALTER VIEW dbo.[vw_Марки]
AS
SELECT [Код], [Наименование]
FROM dbo.[Марка];
GO

CREATE OR ALTER VIEW dbo.[vw_Модели]
AS
SELECT m.[Код], m.[КодМарки], m.[Наименование]
FROM dbo.[Модель] AS m
GO

CREATE OR ALTER VIEW dbo.[vw_Контрагенты]
AS
SELECT [ИД], [Наименование], [КПП], [Телефон], [Адрес]
FROM dbo.[Контрагент];
GO

-- Директор и мастер добавляют и изменяют автомобили по ИД.
CREATE OR ALTER VIEW dbo.[vw_Автомобили]
AS
SELECT [ИД], [ИДВладельца], [КодМодели], [КодТипаКузова],
       [VIN], [Госномер], [ГодВыпуска], [Цвет],
       [НомерДвигателя], [НомерКузова], [НомерТехпаспорта]
FROM dbo.[Автомобиль];
GO

CREATE OR ALTER VIEW dbo.[vw_Запчасти]
AS
SELECT p.[Артикул], p.[Наименование], p.[Цена], p.[Остаток],
       p.[КодЕдиницыИзмерения]
FROM dbo.[Запчасть] AS p
GO



-- для просмотра
CREATE OR ALTER VIEW dbo.[vw_ПросмотрМодели]
AS
SELECT m.[Код], m.[КодМарки], b.[Наименование] AS [Марка],
       m.[Наименование]
FROM dbo.[Модель] AS m
JOIN dbo.[Марка] AS b ON b.[Код] = m.[КодМарки];
GO

CREATE OR ALTER VIEW dbo.[vw_ПросмотрАвтомобили]
AS
SELECT a.[ИД], a.[ИДВладельца], c.[Наименование] AS [Владелец],
       m.[КодМарки], mr.[Наименование] AS Марка, a.[КодМодели], m.[Наименование] AS [Модель],
       a.[КодТипаКузова], b.[Наименование] AS [ТипКузова],
       a.[VIN], a.[Госномер], a.[ГодВыпуска], a.[Цвет],
       a.[НомерДвигателя], a.[НомерКузова], a.[НомерТехпаспорта]
FROM dbo.[Автомобиль] AS a
LEFT JOIN dbo.[Контрагент] AS c ON c.[ИД] = a.[ИДВладельца]
LEFT JOIN dbo.[Модель] AS m ON m.[Код] = a.[КодМодели]
LEFT JOIN dbo.[Марка] AS mr ON mr.[Код] = m.[КодМарки]
LEFT JOIN dbo.[ТипКузова] AS b ON b.[Код] = a.[КодТипаКузова];
GO

CREATE OR ALTER VIEW dbo.[vw_ПросмотрЗапчасти]
AS
SELECT p.[Артикул], p.[Наименование], p.[Цена], p.[Остаток],
       p.[КодЕдиницыИзмерения], u.[Наименование] AS [ЕдиницаИзмерения],
       u.[Сокращение]
FROM dbo.[Запчасть] AS p
JOIN dbo.[ЕдиницаИзмерения] AS u ON u.[Код] = p.[КодЕдиницыИзмерения];
GO

CREATE OR ALTER VIEW dbo.[vw_СтрокиРаботСтоимость]
AS
SELECT w.[ИД], w.[ИДЗаказНаряда], w.[АртикулРаботы],
       w.[ИДМеханика], m.[ФИО] AS [Механик],
       w.[НаименованиеКопия], w.[ЦенаНормочасаКопия], w.[Нормочасы], w.[Скидка],
       CAST(w.[ЦенаНормочасаКопия] * w.[Нормочасы] * (1 - w.[Скидка] / 100.00) AS decimal(19,2)) AS [СуммаБезНДС]
FROM dbo.[СтрокаРабот] AS w
LEFT JOIN dbo.[Механик] AS m ON m.[ИД] = w.[ИДМеханика];
GO

CREATE OR ALTER VIEW dbo.[vw_СтрокиЗапчастейСтоимость]
AS
SELECT p.[ИД], p.[ИДЗаказНаряда], p.[АртикулЗапчасти],
       p.[КодИсточника], s.[Наименование] AS [Источник],
       p.[НаименованиеКопия], p.[ЕдиницаИзмерения], p.[ЦенаКопия],
       p.[Количество], p.[Скидка],
       CAST(p.[ЦенаКопия] * p.[Количество] * (1 - p.[Скидка] / 100.00) AS decimal(19,2)) AS [СуммаБезНДС]
FROM dbo.[СтрокаЗапчасти] AS p
LEFT JOIN dbo.[ТипИсточника] AS s ON s.[Код] = p.[КодИсточника];
GO

CREATE OR ALTER VIEW dbo.[vw_ЗаказИтоги]
AS
WITH WorkTotals AS (
    SELECT [ИДЗаказНаряда], SUM([СуммаБезНДС]) AS [Сумма]
    FROM dbo.[vw_СтрокиРаботСтоимость]
    GROUP BY [ИДЗаказНаряда]
),
PartTotals AS (
    SELECT [ИДЗаказНаряда], SUM([СуммаБезНДС]) AS [Сумма]
    FROM dbo.[vw_СтрокиЗапчастейСтоимость]
    GROUP BY [ИДЗаказНаряда]
)
SELECT o.[ИД] AS [ИДЗаказНаряда],
       totals.[СуммаРабот], totals.[СуммаЗапчастей],
       amount.[СуммаБезНДС], tax.[СуммаНДС],
       CAST(amount.[СуммаБезНДС] + tax.[СуммаНДС] AS decimal(19,2)) AS [СуммаКОплате]
FROM dbo.[ЗаказНаряд] AS o
LEFT JOIN WorkTotals AS w ON w.[ИДЗаказНаряда] = o.[ИД]
LEFT JOIN PartTotals AS p ON p.[ИДЗаказНаряда] = o.[ИД]
CROSS APPLY (VALUES (
    CAST(COALESCE(w.[Сумма], 0) AS decimal(19,2)),
    CAST(COALESCE(p.[Сумма], 0) AS decimal(19,2))
)) AS totals([СуммаРабот], [СуммаЗапчастей])
CROSS APPLY (VALUES (CAST(totals.[СуммаРабот] + totals.[СуммаЗапчастей] AS decimal(19,2)))) AS amount([СуммаБезНДС])
CROSS APPLY (VALUES (CAST(amount.[СуммаБезНДС] * o.[СтавкаНДСКопия] / 100.00 AS decimal(19,2)))) AS tax([СуммаНДС]);
GO

CREATE OR ALTER VIEW dbo.[vw_ЗаказНаряды]
AS
SELECT o.[ИД], o.[Номер], o.[ИДАвтомобиля], a.[VIN], a.[Госномер], a.[Марка], a.[Модель],
       o.[ИДЗаказчика], c.[Наименование] AS [Заказчик],
       o.[ИДПлательщика], p.[Наименование] AS [Плательщик],
       o.[ИДПринявшего], m.[ФИО] AS [Принявший],
       o.[КодСпособаОплаты], pm.[Наименование] AS [СпособОплаты],
       o.[ДатаОткрытия], o.[ДатаОплаты], o.[ДатаЗакрытия], o.[ПричинаОбращения],
       o.[ПробегПриПриёмке], o.[СтавкаНДСКопия] AS [СтавкаНДС],
       t.[СуммаРабот], t.[СуммаЗапчастей], t.[СуммаБезНДС], t.[СуммаНДС], t.[СуммаКОплате]
FROM dbo.[ЗаказНаряд] AS o
JOIN dbo.[vw_ПросмотрАвтомобили] AS a ON a.[ИД] = o.[ИДАвтомобиля]
JOIN dbo.[Контрагент] AS c ON c.[ИД] = o.[ИДЗаказчика]
JOIN dbo.[Контрагент] AS p ON p.[ИД] = o.[ИДПлательщика]
JOIN dbo.[Механик] AS m ON m.[ИД] = o.[ИДПринявшего]
JOIN dbo.[СпособОплаты] AS pm ON pm.[Код] = o.[КодСпособаОплаты]
JOIN dbo.[vw_ЗаказИтоги] AS t ON t.[ИДЗаказНаряда] = o.[ИД];
GO








--тригеры
-----------------------------------------------------------------------
CREATE OR ALTER TRIGGER dbo.[trg_СтрокаРабот_ОткрытыйЗаказ]
ON dbo.[СтрокаРабот]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM dbo.[ЗаказНаряд] AS o WITH (UPDLOCK, HOLDLOCK)
        JOIN (
            SELECT [ИДЗаказНаряда] FROM inserted
            UNION
            SELECT [ИДЗаказНаряда] FROM deleted
        ) AS changed ON changed.[ИДЗаказНаряда] = o.[ИД]
        WHERE o.[ДатаЗакрытия] IS NOT NULL
    )
        THROW 51501, N'Строки работ закрытого заказ-наряда изменять нельзя.', 1;
END;
GO

CREATE OR ALTER TRIGGER dbo.[trg_СтрокаЗапчасти_ОткрытыйЗаказ]
ON dbo.[СтрокаЗапчасти]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM dbo.[ЗаказНаряд] AS o WITH (UPDLOCK, HOLDLOCK)
        JOIN (
            SELECT [ИДЗаказНаряда] FROM inserted
            UNION
            SELECT [ИДЗаказНаряда] FROM deleted
        ) AS changed ON changed.[ИДЗаказНаряда] = o.[ИД]
        WHERE o.[ДатаЗакрытия] IS NOT NULL
    )
        THROW 51502, N'Строки запчастей закрытого заказ-наряда изменять нельзя.', 1;
END;
GO

-- автоматически вычитает остаток запчасти
CREATE OR ALTER TRIGGER dbo.[trg_СтрокаЗапчасти_ОстатокСклада]
ON dbo.[СтрокаЗапчасти]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Склад tinyint = (SELECT [Код] FROM dbo.[ТипИсточника] WHERE [Наименование] = N'Склад');

    IF @Склад IS NULL
        THROW 51503, N'В справочнике отсутствует источник «Склад».', 1;

    DECLARE @Изменения TABLE ([Артикул] nvarchar(30) COLLATE DATABASE_DEFAULT PRIMARY KEY, [Дельта] bigint NOT NULL);

    INSERT INTO @Изменения ([Артикул], [Дельта])
    SELECT changes.[Артикул], SUM(changes.[Дельта])
    FROM (
        SELECT [АртикулЗапчасти] AS [Артикул], -CAST([Количество] AS bigint) AS [Дельта]
        FROM inserted
        WHERE [КодИсточника] = @Склад

        UNION ALL

        SELECT [АртикулЗапчасти], CAST([Количество] AS bigint)
        FROM deleted
        WHERE [КодИсточника] = @Склад
    ) AS changes
    GROUP BY changes.[Артикул]
    HAVING SUM(changes.[Дельта]) <> 0;

    UPDATE p
    SET [Остаток] = p.[Остаток] + c.[Дельта]
    FROM dbo.[Запчасть] AS p
    JOIN @Изменения AS c ON c.[Артикул] = p.[Артикул]
    WHERE p.[Остаток] + c.[Дельта] BETWEEN 0 AND 32767;

    IF @@ROWCOUNT <> (SELECT COUNT(*) FROM @Изменения)
        THROW 51504, N'Запчастей на складе недостаточно или превышен допустимый остаток.', 1;
END;
GO










-- процедеры
-----------------------------------------------------------------------
CREATE OR ALTER PROCEDURE dbo.[usp_ДобавитьЗапчастиНаСклад]
    @Артикул nvarchar(30),
    @Количество int
AS
BEGIN
    SET NOCOUNT ON;

    IF @Количество IS NULL OR @Количество NOT BETWEEN 1 AND 32767
        THROW 51514, N'Количество для прихода должно быть от 1 до 32767.', 1;

    UPDATE dbo.[Запчасть]
    SET [Остаток] = [Остаток] + @Количество
    OUTPUT inserted.[Артикул], inserted.[Остаток]
    WHERE [Артикул] = @Артикул
      AND [Остаток] + @Количество <= 32767;

    IF @@ROWCOUNT = 0
        THROW 51515, N'Запчасть не найдена или превышен допустимый остаток.', 1;
END;
GO

CREATE OR ALTER PROCEDURE dbo.[usp_ОплатитьЗаказНаряд]
    @ИД int,
    @ДатаОплаты date = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @ДатаОплаты = COALESCE(@ДатаОплаты, CONVERT(date, GETDATE()));

    UPDATE dbo.[ЗаказНаряд]
    SET [ДатаОплаты] = @ДатаОплаты,
        [ДатаЗакрытия] = @ДатаОплаты
    WHERE [ИД] = @ИД AND [ДатаЗакрытия] IS NULL;

    IF @@ROWCOUNT = 0
        THROW 51540, N'Заказ-наряд не найден или уже закрыт.', 1;
END;
GO


CREATE OR ALTER PROCEDURE dbo.[usp_СохранитьЗаказНаряд]
    @Номер nvarchar(30),
    @ИДАвтомобиля int,
    @ИДЗаказчика int,
    @ИДПлательщика int,
    @ИДПринявшего int,
    @КодСпособаОплаты tinyint,
    @ПробегПриПриёмке int,
    @ИД int = NULL,
    @ДатаОткрытия date = NULL,
    @ПричинаОбращения nvarchar(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF NULLIF(LTRIM(RTRIM(@Номер)), N'') IS NULL
        THROW 51520, N'Заполните номер заказ-наряда.', 1;

    IF @ИД IS NULL
    BEGIN
        INSERT INTO dbo.[ЗаказНаряд] (
            [Номер], [ИДАвтомобиля], [ИДЗаказчика], [ИДПлательщика],
            [ИДПринявшего], [КодСпособаОплаты], [ПробегПриПриёмке],
            [ДатаОткрытия], [ПричинаОбращения], [ИДСтавкиНДС], [СтавкаНДСКопия]
        )
        SELECT
            @Номер, @ИДАвтомобиля, @ИДЗаказчика, @ИДПлательщика,
            @ИДПринявшего, @КодСпособаОплаты, @ПробегПриПриёмке,
            COALESCE(@ДатаОткрытия, CONVERT(date, GETDATE())),
            @ПричинаОбращения, vat.[ИД], vat.[Ставка]
        FROM dbo.[СтавкаНДС] AS vat
        WHERE vat.[ИД] = 1;

        IF @@ROWCOUNT = 0
            THROW 51525, N'Не установлена ставка НДС. Проверьте заполнение справочника.', 1;

        SET @ИД = CONVERT(int, SCOPE_IDENTITY());
    END
    ELSE
    BEGIN
        UPDATE dbo.[ЗаказНаряд]
        SET [Номер] = @Номер,
            [ИДАвтомобиля] = @ИДАвтомобиля,
            [ИДЗаказчика] = @ИДЗаказчика,
            [ИДПлательщика] = @ИДПлательщика,
            [ИДПринявшего] = @ИДПринявшего,
            [КодСпособаОплаты] = @КодСпособаОплаты,
            [ПробегПриПриёмке] = @ПробегПриПриёмке,
            [ДатаОткрытия] = COALESCE(@ДатаОткрытия, [ДатаОткрытия]),
            [ПричинаОбращения] = @ПричинаОбращения
        WHERE [ИД] = @ИД AND [ДатаЗакрытия] IS NULL;

        IF @@ROWCOUNT = 0
            THROW 51524, N'Заказ-наряд не найден или уже закрыт.', 1;
    END;

    SELECT @ИД AS [ИДЗаказНаряда];
END;
GO


CREATE OR ALTER PROCEDURE dbo.[usp_СохранитьСтрокуРабот]
    @ИДЗаказНаряда int,
    @ИДСтроки int = NULL,
    @АртикулРаботы nvarchar(30) = NULL,
    @ИДМеханика int = NULL,
    @Нормочасы decimal(9,3) = NULL,
    @Скидка decimal(5,2) = NULL,
    @Удалить bit = 0
AS
BEGIN
    SET NOCOUNT ON;

    IF @Удалить = 1
        DELETE FROM dbo.[СтрокаРабот]
        WHERE [ИД] = @ИДСтроки AND [ИДЗаказНаряда] = @ИДЗаказНаряда;
    ELSE IF @ИДСтроки IS NULL
        INSERT INTO dbo.[СтрокаРабот] (
            [ИДЗаказНаряда], [АртикулРаботы], [ИДМеханика],
            [НаименованиеКопия], [ЦенаНормочасаКопия], [Нормочасы], [Скидка]
        )
        SELECT @ИДЗаказНаряда, w.[Артикул], @ИДМеханика,
               w.[Наименование], w.[ЦенаНормочаса], @Нормочасы, COALESCE(@Скидка, 0)
        FROM dbo.[Работа] AS w
        WHERE w.[Артикул] = @АртикулРаботы;
    ELSE
        UPDATE dbo.[СтрокаРабот]
        SET [ИДМеханика] = COALESCE(@ИДМеханика, [ИДМеханика]),
            [Нормочасы] = COALESCE(@Нормочасы, [Нормочасы]),
            [Скидка] = COALESCE(@Скидка, [Скидка])
        WHERE [ИД] = @ИДСтроки AND [ИДЗаказНаряда] = @ИДЗаказНаряда;

    IF @@ROWCOUNT = 0
        THROW 51526, N'Работа в каталоге или строка работ в заказе не найдена.', 1;
END;
GO



CREATE OR ALTER PROCEDURE dbo.[usp_СохранитьСтрокуЗапчастей]
    @ИДЗаказНаряда int,
    @ИДСтроки int = NULL,
    @АртикулЗапчасти nvarchar(30) = NULL,
    @КодИсточника tinyint = NULL,
    @Количество smallint = NULL,
    @Скидка decimal(5,2) = NULL,
    @Удалить bit = 0
AS
BEGIN
    SET NOCOUNT ON;

    IF @Удалить = 1
        DELETE FROM dbo.[СтрокаЗапчасти]
        WHERE [ИД] = @ИДСтроки AND [ИДЗаказНаряда] = @ИДЗаказНаряда;
    ELSE IF @ИДСтроки IS NULL
        INSERT INTO dbo.[СтрокаЗапчасти] (
            [ИДЗаказНаряда], [АртикулЗапчасти], [КодИсточника],
            [НаименованиеКопия], [ЕдиницаИзмерения], [ЦенаКопия],
            [Количество], [Скидка]
        )
        SELECT @ИДЗаказНаряда, p.[Артикул], s.[Код],
               p.[Наименование], u.[Наименование],
               CASE WHEN s.[Наименование] = N'Клиент' THEN 0 ELSE p.[Цена] END,
               @Количество, COALESCE(@Скидка, 0)
        FROM dbo.[Запчасть] AS p
        JOIN dbo.[ЕдиницаИзмерения] AS u ON u.[Код] = p.[КодЕдиницыИзмерения]
        JOIN dbo.[ТипИсточника] AS s ON s.[Код] = @КодИсточника
        WHERE p.[Артикул] = @АртикулЗапчасти;
    ELSE
        UPDATE dbo.[СтрокаЗапчасти]
        SET [Количество] = COALESCE(@Количество, [Количество]),
            [Скидка] = COALESCE(@Скидка, [Скидка])
        WHERE [ИД] = @ИДСтроки AND [ИДЗаказНаряда] = @ИДЗаказНаряда;

    IF @@ROWCOUNT = 0
        THROW 51527, N'Запчасть, источник или строка запчастей в заказе не найдены.', 1;
END;
GO












-- аналитические 
---------------------------------------------------------------------
CREATE OR ALTER PROCEDURE dbo.[usp_ВыручкаПоНеделям]
    @ДатаС date,
    @ДатаПо date
AS
BEGIN
    SET NOCOUNT ON;
    SET DATEFIRST 1;

    IF @ДатаС IS NULL OR @ДатаПо IS NULL OR @ДатаС > @ДатаПо
        THROW 51530, N'Укажите корректные границы периода.', 1;

    -- Дата оплаты означает, что оплачена вся сумма сметы с НДС.
    SELECT week_start.[НачалоНедели],
           COUNT_BIG(*) AS [ОплаченныхЗаказов],
           SUM(t.[СуммаКОплате]) AS [ВыручкаСНДС],
           CAST(AVG(t.[СуммаКОплате]) AS decimal(19,2)) AS [СреднийЧекСНДС]
    FROM dbo.[ЗаказНаряд] AS o
    JOIN dbo.[vw_ЗаказИтоги] AS t ON t.[ИДЗаказНаряда] = o.[ИД]
    CROSS APPLY (VALUES (
        DATEADD(DAY, 1 - DATEPART(WEEKDAY, o.[ДатаОплаты]), o.[ДатаОплаты])
    )) AS week_start([НачалоНедели])
    WHERE o.[ДатаОплаты] BETWEEN @ДатаС AND @ДатаПо
    GROUP BY week_start.[НачалоНедели]
    ORDER BY week_start.[НачалоНедели];
END;
GO

CREATE OR ALTER PROCEDURE dbo.[usp_РаботыИНормочасыМехаников]
    @ДатаС date,
    @ДатаПо date,
    @ИДМеханика int = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @ДатаС IS NULL OR @ДатаПо IS NULL OR @ДатаС > @ДатаПо
        THROW 51530, N'Укажите корректные границы периода.', 1;

    SELECT w.[ИДМеханика], m.[ФИО],
           COUNT_BIG(*) AS [СтрокРабот],
           COUNT(DISTINCT w.[ИДЗаказНаряда]) AS [ЗаказНарядов],
           SUM(w.[Нормочасы]) AS [Нормочасы]
    FROM dbo.[СтрокаРабот] AS w
    JOIN dbo.[Механик] AS m ON m.[ИД] = w.[ИДМеханика]
    JOIN dbo.[ЗаказНаряд] AS o ON o.[ИД] = w.[ИДЗаказНаряда]
    WHERE o.[ДатаЗакрытия] BETWEEN @ДатаС AND @ДатаПо
      AND (@ИДМеханика IS NULL OR w.[ИДМеханика] = @ИДМеханика)
    GROUP BY w.[ИДМеханика], m.[ФИО]
    ORDER BY [Нормочасы] DESC, m.[ФИО], w.[ИДМеханика];
END;
GO

CREATE OR ALTER PROCEDURE dbo.[usp_ЗапчастиНижеПорога]
    @ПорогОстатка smallint
AS
BEGIN
    SET NOCOUNT ON;

    IF @ПорогОстатка IS NULL OR @ПорогОстатка <= 0
        THROW 51531, N'Порог остатка должен быть больше нуля.', 1;

    SELECT z.[Артикул], z.[Наименование], e.[Наименование] AS [ЕдиницаИзмерения],
           z.[Остаток], @ПорогОстатка - z.[Остаток] AS [НеХватает]
    FROM dbo.[Запчасть] AS z
    LEFT JOIN dbo.[ЕдиницаИзмерения] AS e ON e.[Код] = z.[КодЕдиницыИзмерения]
    WHERE z.[Остаток] < @ПорогОстатка
    ORDER BY z.[Остаток], z.[Артикул];
END;
GO

CREATE OR ALTER PROCEDURE dbo.[usp_ЧастотаВизитов]
    @ДатаС date,
    @ДатаПо date,
    @ИДЗаказчика int = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @ДатаС IS NULL OR @ДатаПо IS NULL OR @ДатаС > @ДатаПо
        THROW 51530, N'Укажите корректные границы периода.', 1;

    ;WITH Visits AS (
        SELECT [ИДЗаказчика], COUNT_BIG(*) AS [Визитов]
        FROM dbo.[ЗаказНаряд]
        WHERE [ДатаОткрытия] BETWEEN @ДатаС AND @ДатаПо
          AND [ДатаЗакрытия] IS NOT NULL
          AND (@ИДЗаказчика IS NULL OR [ИДЗаказчика] = @ИДЗаказчика)
        GROUP BY [ИДЗаказчика]
    ),
    Counts AS (
        SELECT CASE WHEN [Визитов] >= 3 THEN 3 ELSE [Визитов] END AS [Группа],
               COUNT_BIG(*) AS [Клиентов]
        FROM Visits
        GROUP BY CASE WHEN [Визитов] >= 3 THEN 3 ELSE [Визитов] END
    )
    SELECT visit_groups.[Подпись] AS [ЧастотаВизитов],
           COALESCE(c.[Клиентов], 0) AS [Клиентов],
           CAST(COALESCE(
               100.0 * c.[Клиентов] / NULLIF(SUM(c.[Клиентов]) OVER (), 0), 0
           ) AS decimal(5,2)) AS [ДоляПроцентов]
    FROM (VALUES (1, N'1 визит'), (2, N'2 визита'), (3, N'3 и более')) AS visit_groups([Код], [Подпись])
    LEFT JOIN Counts AS c ON c.[Группа] = visit_groups.[Код]
    ORDER BY visit_groups.[Код];
END;
GO

CREATE OR ALTER PROCEDURE dbo.[usp_СтоимостьРаботНаНормочас]
    @ДатаС date,
    @ДатаПо date,
    @МинимумСтрок int = 1
AS
BEGIN
    SET NOCOUNT ON;

    IF @ДатаС IS NULL OR @ДатаПо IS NULL OR @ДатаС > @ДатаПо
        THROW 51530, N'Укажите корректные границы периода.', 1;
    IF @МинимумСтрок IS NULL OR @МинимумСтрок < 1
        THROW 51532, N'Минимальное число строк должно быть больше нуля.', 1;

    SELECT w.[АртикулРаботы], r.[Наименование] AS [Работа],
           COUNT_BIG(*) AS [СтрокРабот],
           SUM(w.[Нормочасы]) AS [Нормочасы],
           SUM(w.[СуммаБезНДС]) AS [СтоимостьРаботБезНДС],
           CAST(CAST(SUM(w.[СуммаБезНДС]) AS decimal(28,2))
                / NULLIF(CAST(SUM(w.[Нормочасы]) AS decimal(28,3)), 0)
                AS decimal(19,2)) AS [СтоимостьНаНормочас]
    FROM dbo.[vw_СтрокиРаботСтоимость] AS w
    JOIN dbo.[Работа] AS r ON r.[Артикул] = w.[АртикулРаботы]
    JOIN dbo.[ЗаказНаряд] AS o ON o.[ИД] = w.[ИДЗаказНаряда]
    WHERE o.[ДатаОплаты] BETWEEN @ДатаС AND @ДатаПо
      AND o.[ДатаЗакрытия] IS NOT NULL
    GROUP BY w.[АртикулРаботы], r.[Наименование]
    HAVING COUNT_BIG(*) >= @МинимумСтрок
    ORDER BY [СтоимостьНаНормочас] DESC, w.[АртикулРаботы];
END;
GO




-- индексы
-----------------------------------------------
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'dbo.СтрокаРабот')
      AND name = N'IX_СтрокаРабот_ЗаказНаряд'
)
    CREATE INDEX [IX_СтрокаРабот_ЗаказНаряд]
    ON dbo.[СтрокаРабот] ([ИДЗаказНаряда]);
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'dbo.ЗаказНаряд')
      AND name = N'IX_ЗаказНаряд_ДатаОплаты'
)
    CREATE INDEX [IX_ЗаказНаряд_ДатаОплаты]
    ON dbo.[ЗаказНаряд] ([ДатаОплаты])
    INCLUDE ([ДатаЗакрытия]);
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'dbo.ЗаказНаряд')
      AND name = N'IX_ЗаказНаряд_ДатаОткрытия'
)
    CREATE INDEX [IX_ЗаказНаряд_ДатаОткрытия]
    ON dbo.[ЗаказНаряд] ([ДатаОткрытия])
    INCLUDE ([ИДЗаказчика], [ДатаЗакрытия]);
GO

-- При обновлении существующей базы удаляем прежние процедуры работы с автомобилями.
IF DB_NAME() = N'AutoService' AND OBJECT_ID(N'dbo.vw_Автомобили', N'V') IS NOT NULL
BEGIN
    DROP PROCEDURE IF EXISTS dbo.[usp_ДобавитьАвтомобиль];
    DROP PROCEDURE IF EXISTS dbo.[usp_ИзменитьАвтомобиль];
END;
GO
