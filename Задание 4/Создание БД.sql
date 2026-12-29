USE [master];
GO

IF DB_ID(N'AutoService') IS NULL
    CREATE DATABASE [AutoService] COLLATE Cyrillic_General_CI_AS;
GO

USE [AutoService];
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

IF DB_NAME() <> N'AutoService'
    THROW 51000, N'Выбрана неверная база данных.', 1;

IF EXISTS (SELECT 1 FROM sys.tables WHERE is_ms_shipped = 0)
    THROW 51001, N'Для создания схемы нужна база без пользовательских таблиц.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    CREATE TABLE dbo.[СтавкаНДС] (
        [ИД] tinyint NOT NULL,
        [Ставка] decimal(5,2) NOT NULL,
        CONSTRAINT [PK_СтавкаНДС] PRIMARY KEY ([ИД]),
        CONSTRAINT [CK_СтавкаНДС_ИД] CHECK ([ИД] = 1),
        CONSTRAINT [CK_СтавкаНДС_Ставка] CHECK ([Ставка] BETWEEN 0 AND 100)
    );

    CREATE TABLE dbo.[Марка] (
        [Код] int IDENTITY(1,1) NOT NULL,
        [Наименование] nvarchar(20) NOT NULL,
        CONSTRAINT [PK_Марка] PRIMARY KEY ([Код]),
        CONSTRAINT [UQ_Марка_Наименование] UNIQUE ([Наименование])
    );

    CREATE TABLE dbo.[Модель] (
        [Код] int IDENTITY(1,1) NOT NULL,
        [КодМарки] int NOT NULL,
        [Наименование] nvarchar(50) NOT NULL,
        CONSTRAINT [PK_Модель] PRIMARY KEY ([Код]),
        CONSTRAINT [FK_Модель_Марка] FOREIGN KEY ([КодМарки]) REFERENCES dbo.[Марка] ([Код]),
        CONSTRAINT [UQ_Модель_Марка_Наименование] UNIQUE ([КодМарки], [Наименование])
    );

    CREATE TABLE dbo.[ТипКузова] (
        [Код] tinyint IDENTITY(1,1) NOT NULL,
        [Наименование] nvarchar(20) NOT NULL,
        CONSTRAINT [PK_ТипКузова] PRIMARY KEY ([Код]),
        CONSTRAINT [UQ_ТипКузова_Наименование] UNIQUE ([Наименование])
    );

    CREATE TABLE dbo.[ЕдиницаИзмерения] (
        [Код] tinyint IDENTITY(1,1) NOT NULL,
        [Наименование] nvarchar(20) NOT NULL,
        [Сокращение] nvarchar(5) NOT NULL,
        CONSTRAINT [PK_ЕдиницаИзмерения] PRIMARY KEY ([Код]),
        CONSTRAINT [UQ_ЕдиницаИзмерения_Наименование] UNIQUE ([Наименование]),
        CONSTRAINT [UQ_ЕдиницаИзмерения_Сокращение] UNIQUE ([Сокращение])
    );

    CREATE TABLE dbo.[СпособОплаты] (
        [Код] tinyint IDENTITY(1,1) NOT NULL,
        [Наименование] nvarchar(20) NOT NULL,
        CONSTRAINT [PK_СпособОплаты] PRIMARY KEY ([Код]),
        CONSTRAINT [UQ_СпособОплаты_Наименование] UNIQUE ([Наименование])
    );

    CREATE TABLE dbo.[ТипИсточника] (
        [Код] tinyint NOT NULL,
        [Наименование] nvarchar(10) NOT NULL,
        CONSTRAINT [PK_ТипИсточника] PRIMARY KEY ([Код]),
        CONSTRAINT [UQ_ТипИсточника_Наименование] UNIQUE ([Наименование]),
        CONSTRAINT [CK_ТипИсточника_Код] CHECK ([Код] IN (1, 2))
    );

    CREATE TABLE dbo.[Работа] (
        [Артикул] nvarchar(30) NOT NULL,
        [Наименование] nvarchar(100) NOT NULL,
        [ЦенаНормочаса] decimal(9,2) NOT NULL,
        CONSTRAINT [PK_Работа] PRIMARY KEY ([Артикул]),
        CONSTRAINT [CK_Работа_ЦенаНормочаса] CHECK ([ЦенаНормочаса] >= 0)
    );

    CREATE TABLE dbo.[Запчасть] (
        [Артикул] nvarchar(30) NOT NULL,
        [КодЕдиницыИзмерения] tinyint NOT NULL,
        [Наименование] nvarchar(100) NOT NULL,
        [Цена] decimal(9,2) NOT NULL,
        [Остаток] smallint NOT NULL,
        CONSTRAINT [PK_Запчасть] PRIMARY KEY ([Артикул]),
        CONSTRAINT [FK_Запчасть_ЕдиницаИзмерения] FOREIGN KEY ([КодЕдиницыИзмерения]) REFERENCES dbo.[ЕдиницаИзмерения] ([Код]),
        CONSTRAINT [CK_Запчасть_Цена] CHECK ([Цена] >= 0),
        CONSTRAINT [CK_Запчасть_Остаток] CHECK ([Остаток] >= 0)
    );

    CREATE TABLE dbo.[Контрагент] (
        [ИД] int IDENTITY(1,1) NOT NULL,
        [Наименование] nvarchar(100) NOT NULL,
        [КПП] varchar(9) NULL,
        [Телефон] nvarchar(11) NULL,
        [Адрес] nvarchar(250) NULL,
        CONSTRAINT [PK_Контрагент] PRIMARY KEY ([ИД]),
        CONSTRAINT [CK_Контрагент_Наименование] CHECK (LEN(LTRIM([Наименование])) > 0),
        CONSTRAINT [CK_Контрагент_Телефон] CHECK ([Телефон] IS NULL OR (LEN([Телефон]) = 11 AND [Телефон] COLLATE Latin1_General_100_BIN2 LIKE N'7[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]'))
    );

    CREATE TABLE dbo.[Автомобиль] (
        [ИД] int IDENTITY(1,1) NOT NULL,
        [ИДВладельца] int NOT NULL,
        [КодМодели] int NOT NULL,
        [КодТипаКузова] tinyint NOT NULL,
        [VIN] varchar(17) NOT NULL,
        [Госномер] nvarchar(16) NOT NULL,
        [ГодВыпуска] smallint NULL,
        [Цвет] nvarchar(20) NULL,
        [НомерДвигателя] nvarchar(40) NULL,
        [НомерКузова] nvarchar(40) NULL,
        [НомерТехпаспорта] nvarchar(40) NULL,
        CONSTRAINT [PK_Автомобиль] PRIMARY KEY ([ИД]),
        CONSTRAINT [UQ_Автомобиль_VIN] UNIQUE ([VIN]),
        CONSTRAINT [FK_Автомобиль_Владелец] FOREIGN KEY ([ИДВладельца]) REFERENCES dbo.[Контрагент] ([ИД]),
        CONSTRAINT [FK_Автомобиль_Модель] FOREIGN KEY ([КодМодели]) REFERENCES dbo.[Модель] ([Код]),
        CONSTRAINT [FK_Автомобиль_ТипКузова] FOREIGN KEY ([КодТипаКузова]) REFERENCES dbo.[ТипКузова] ([Код]),
        CONSTRAINT [CK_Автомобиль_ГодВыпуска] CHECK ([ГодВыпуска] >= 1950 AND [ГодВыпуска] <= YEAR(GETDATE())),
        CONSTRAINT [CK_Автомобиль_Госномер] CHECK ((DATALENGTH([Госномер]) = 16 AND [Госномер] COLLATE Latin1_General_100_BIN2 LIKE N'[АВЕКМНОРСТУХ][0-9][0-9][0-9][АВЕКМНОРСТУХ][АВЕКМНОРСТУХ][0-9][0-9]') OR (DATALENGTH([Госномер]) = 18 AND [Госномер] COLLATE Latin1_General_100_BIN2 LIKE N'[АВЕКМНОРСТУХ][0-9][0-9][0-9][АВЕКМНОРСТУХ][АВЕКМНОРСТУХ][0-9][0-9][0-9]')),
        CONSTRAINT [CK_Автомобиль_VIN] CHECK (LEN([VIN]) = 17 AND [VIN] COLLATE Latin1_General_100_BIN2 NOT LIKE '%[^A-HJ-NPR-Z0-9]%')
    );

    CREATE TABLE dbo.[Механик] (
        [ИД] int IDENTITY(1,1) NOT NULL,
        [ФИО] nvarchar(100) NOT NULL,
        [Телефон] nvarchar(11) NOT NULL,
        CONSTRAINT [PK_Механик] PRIMARY KEY ([ИД]),
        CONSTRAINT [CK_Механик_ФИО] CHECK (LEN(LTRIM([ФИО])) > 0),
        CONSTRAINT [CK_Механик_Телефон] CHECK ((LEN([Телефон]) = 11 AND [Телефон] COLLATE Latin1_General_100_BIN2 LIKE N'7[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]'))
    );

    CREATE TABLE dbo.[ЗаказНаряд] (
        [ИД] int IDENTITY(1,1) NOT NULL,
        [Номер] nvarchar(30) NOT NULL,
        [ИДАвтомобиля] int NOT NULL,
        [ИДЗаказчика] int NOT NULL,
        [ИДПлательщика] int NOT NULL,
        [ИДПринявшего] int NOT NULL,
        [КодСпособаОплаты] tinyint NOT NULL,
        [ДатаОткрытия] date NOT NULL CONSTRAINT [DF_ЗаказНаряд_ДатаОткрытия] DEFAULT (CONVERT(date, SYSDATETIME())),
        [ДатаЗакрытия] date NULL,
        [ПричинаОбращения] nvarchar(500) NULL,
        [ИДСтавкиНДС] tinyint NOT NULL,
        [СтавкаНДСКопия] decimal(5,2) NOT NULL,
        [ДатаОплаты] date NULL,
        [ПробегПриПриёмке] int NOT NULL,
        CONSTRAINT [PK_ЗаказНаряд] PRIMARY KEY ([ИД]),
        CONSTRAINT [UQ_ЗаказНаряд_Номер] UNIQUE ([Номер]),
        CONSTRAINT [FK_ЗаказНаряд_Автомобиль] FOREIGN KEY ([ИДАвтомобиля]) REFERENCES dbo.[Автомобиль] ([ИД]),
        CONSTRAINT [FK_ЗаказНаряд_Заказчик] FOREIGN KEY ([ИДЗаказчика]) REFERENCES dbo.[Контрагент] ([ИД]),
        CONSTRAINT [FK_ЗаказНаряд_Плательщик] FOREIGN KEY ([ИДПлательщика]) REFERENCES dbo.[Контрагент] ([ИД]),
        CONSTRAINT [FK_ЗаказНаряд_Принял] FOREIGN KEY ([ИДПринявшего]) REFERENCES dbo.[Механик] ([ИД]),
        CONSTRAINT [FK_ЗаказНаряд_СпособОплаты] FOREIGN KEY ([КодСпособаОплаты]) REFERENCES dbo.[СпособОплаты] ([Код]),
        CONSTRAINT [FK_ЗаказНаряд_СтавкаНДС] FOREIGN KEY ([ИДСтавкиНДС]) REFERENCES dbo.[СтавкаНДС] ([ИД]),
        CONSTRAINT [CK_ЗаказНаряд_СтавкаНДСКопия] CHECK ([СтавкаНДСКопия] BETWEEN 0 AND 100),
        CONSTRAINT [CK_ЗаказНаряд_ДатаЗакрытия] CHECK ([ДатаЗакрытия] IS NULL OR ([ДатаОплаты] IS NOT NULL AND [ДатаЗакрытия] >= [ДатаОплаты])),
        CONSTRAINT [CK_ЗаказНаряд_Оплата] CHECK ([ДатаОплаты] >= [ДатаОткрытия]),
        CONSTRAINT [CK_ЗаказНаряд_Пробег] CHECK ([ПробегПриПриёмке] >= 0)
    );

    CREATE TABLE dbo.[СтрокаРабот] (
        [ИД] int IDENTITY(1,1) NOT NULL,
        [ИДЗаказНаряда] int NOT NULL,
        [АртикулРаботы] nvarchar(30) NOT NULL,
        [ИДМеханика] int NOT NULL,
        [НаименованиеКопия] nvarchar(100) NOT NULL,
        [ЦенаНормочасаКопия] decimal(9,2) NOT NULL,
        [Нормочасы] decimal(9,3) NOT NULL,
        [Скидка] decimal(5,2) NOT NULL CONSTRAINT [DF_СтрокаРабот_Скидка] DEFAULT (0),
        CONSTRAINT [PK_СтрокаРабот] PRIMARY KEY ([ИД]),
        CONSTRAINT [FK_СтрокаРабот_ЗаказНаряд] FOREIGN KEY ([ИДЗаказНаряда]) REFERENCES dbo.[ЗаказНаряд] ([ИД]),
        CONSTRAINT [FK_СтрокаРабот_Работа] FOREIGN KEY ([АртикулРаботы]) REFERENCES dbo.[Работа] ([Артикул]),
        CONSTRAINT [FK_СтрокаРабот_Механик] FOREIGN KEY ([ИДМеханика]) REFERENCES dbo.[Механик] ([ИД]),
        CONSTRAINT [CK_СтрокаРабот_Цена] CHECK ([ЦенаНормочасаКопия] >= 0),
        CONSTRAINT [CK_СтрокаРабот_Нормочасы] CHECK ([Нормочасы] > 0),
        CONSTRAINT [CK_СтрокаРабот_Скидка] CHECK ([Скидка] BETWEEN 0 AND 100)
    );

    CREATE TABLE dbo.[СтрокаЗапчасти] (
        [ИД] int IDENTITY(1,1) NOT NULL,
        [ИДЗаказНаряда] int NOT NULL,
        [АртикулЗапчасти] nvarchar(30) NOT NULL,
        [КодИсточника] tinyint NOT NULL,
        [НаименованиеКопия] nvarchar(100) NOT NULL,
        [ЕдиницаИзмерения] nvarchar(20) NOT NULL,
        [ЦенаКопия] decimal(9,2) NOT NULL,
        [Количество] smallint NOT NULL,
        [Скидка] decimal(5,2) NOT NULL CONSTRAINT [DF_СтрокаЗапчасти_Скидка] DEFAULT (0),
        CONSTRAINT [PK_СтрокаЗапчасти] PRIMARY KEY ([ИД]),
        CONSTRAINT [FK_СтрокаЗапчасти_ЗаказНаряд] FOREIGN KEY ([ИДЗаказНаряда]) REFERENCES dbo.[ЗаказНаряд] ([ИД]),
        CONSTRAINT [FK_СтрокаЗапчасти_Запчасть] FOREIGN KEY ([АртикулЗапчасти]) REFERENCES dbo.[Запчасть] ([Артикул]),
        CONSTRAINT [FK_СтрокаЗапчасти_Источник] FOREIGN KEY ([КодИсточника]) REFERENCES dbo.[ТипИсточника] ([Код]),
        CONSTRAINT [CK_СтрокаЗапчасти_Цена] CHECK ([ЦенаКопия] >= 0),
        CONSTRAINT [CK_СтрокаЗапчасти_ЦенаЗапчастиКлиента] CHECK ([КодИсточника] <> 2 OR [ЦенаКопия] = 0),
        CONSTRAINT [CK_СтрокаЗапчасти_Количество] CHECK ([Количество] > 0),
        CONSTRAINT [CK_СтрокаЗапчасти_Скидка] CHECK ([Скидка] BETWEEN 0 AND 100),
        CONSTRAINT [UQ_СтрокаЗапчасти_Заказ_Артикул_Источник] UNIQUE ([ИДЗаказНаряда], [АртикулЗапчасти], [КодИсточника])
    );

    COMMIT TRANSACTION;
    PRINT N'Создано 15 таблиц автосервиса.';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;
    PRINT N'Ошибка! Таблицы не созданы';
    THROW;
END CATCH;
GO
