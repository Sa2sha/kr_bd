USE [AutoService];
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;



IF EXISTS (
    SELECT 1
    FROM sys.database_principals
    WHERE name IN (N'sto_director', N'sto_master', N'sto_warehouse') AND (type <> 'R' OR is_fixed_role = 1))
    THROW 51601, N'Одно из имён ролей уже используется другим субъектом базы.', 1;

IF EXISTS (
    SELECT 1
    FROM sys.database_principals
    WHERE name IN (N'test_sto_director', N'test_sto_master', N'test_sto_warehouse') AND (type <> 'S' OR authentication_type <> 0))
    THROW 51602, N'Одно из имён тестовых пользователей уже занято пользователем другого типа.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    -- Роли
    IF DATABASE_PRINCIPAL_ID(N'sto_director') IS NULL CREATE ROLE [sto_director] AUTHORIZATION [dbo];
    IF DATABASE_PRINCIPAL_ID(N'sto_master') IS NULL CREATE ROLE [sto_master] AUTHORIZATION [dbo];
    IF DATABASE_PRINCIPAL_ID(N'sto_warehouse') IS NULL CREATE ROLE [sto_warehouse] AUTHORIZATION [dbo];


    -- Директор меняет действующую ставку без добавления и удаления записей.
    GRANT SELECT, UPDATE ON dbo.[vw_СтавкаНДС] TO [sto_director];

    -- Остальные справочники директора
    GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.[vw_ЕдиницыИзмерения] TO [sto_director];
    GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.[vw_Механики] TO [sto_director];
    GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.[vw_Работы] TO [sto_director];
    GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.[vw_СпособыОплаты] TO [sto_director];
    GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.[vw_ИсточникиЗапчастей] TO [sto_director];
    GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.[vw_ТипыКузова] TO [sto_director];
    GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.[vw_Марки] TO [sto_director];
    GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.[vw_Модели] TO [sto_director];
    GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.[vw_Контрагенты] TO [sto_director];
    GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.[vw_Запчасти] TO [sto_director];

    -- Автомобили доступны директору и мастеру без права удаления.
    GRANT SELECT, INSERT, UPDATE ON dbo.[vw_Автомобили] TO [sto_director], [sto_master];

    -- Справочники, которые может изменять мастер
    GRANT SELECT, INSERT, UPDATE ON dbo.[vw_Марки] TO [sto_master];
    GRANT SELECT, INSERT, UPDATE ON dbo.[vw_Модели] TO [sto_master];
    GRANT SELECT, INSERT, UPDATE ON dbo.[vw_Контрагенты] TO [sto_master];

    -- кладовщик представление на редоктирование
    GRANT SELECT, INSERT, UPDATE ON dbo.[vw_Запчасти] TO [sto_warehouse];

    -- просмотр
    GRANT SELECT ON dbo.[vw_ЕдиницыИзмерения] TO [sto_master], [sto_warehouse];
    GRANT SELECT ON dbo.[vw_Механики] TO [sto_master];
    GRANT SELECT ON dbo.[vw_Работы] TO [sto_master];
    GRANT SELECT ON dbo.[vw_СпособыОплаты] TO [sto_master];
    GRANT SELECT ON dbo.[vw_ИсточникиЗапчастей] TO [sto_master], [sto_warehouse];
    GRANT SELECT ON dbo.[vw_ТипыКузова] TO [sto_master];
    GRANT SELECT ON dbo.[vw_Запчасти] TO [sto_master];

    -- просмотр
    GRANT SELECT ON dbo.[vw_ПросмотрМодели] TO [sto_director], [sto_master];
    GRANT SELECT ON dbo.[vw_ПросмотрАвтомобили] TO [sto_director], [sto_master];
    GRANT SELECT ON dbo.[vw_ПросмотрЗапчасти] TO [sto_director], [sto_master], [sto_warehouse];
    GRANT SELECT ON dbo.[vw_СтрокиРаботСтоимость] TO [sto_director], [sto_master];
    GRANT SELECT ON dbo.[vw_СтрокиЗапчастейСтоимость] TO [sto_director], [sto_master];
    GRANT SELECT ON dbo.[vw_ЗаказИтоги] TO [sto_director], [sto_master];
    GRANT SELECT ON dbo.[vw_ЗаказНаряды] TO [sto_director], [sto_master];

    -- процедуры работы
    GRANT EXECUTE ON OBJECT::dbo.usp_ДобавитьЗапчастиНаСклад TO [sto_director], [sto_warehouse];
    GRANT EXECUTE ON OBJECT::dbo.usp_СохранитьЗаказНаряд TO [sto_director], [sto_master];
    GRANT EXECUTE ON OBJECT::dbo.usp_СохранитьСтрокуРабот TO [sto_director], [sto_master];
    GRANT EXECUTE ON OBJECT::dbo.usp_СохранитьСтрокуЗапчастей TO [sto_director], [sto_master];
    GRANT EXECUTE ON OBJECT::dbo.usp_ОплатитьЗаказНаряд TO [sto_director], [sto_master];
    
    -- процедуры аналитики
    GRANT EXECUTE ON OBJECT::dbo.usp_ВыручкаПоНеделям TO [sto_director];
    GRANT EXECUTE ON OBJECT::dbo.usp_РаботыИНормочасыМехаников TO [sto_director];
    GRANT EXECUTE ON OBJECT::dbo.usp_ЗапчастиНижеПорога TO [sto_director], [sto_warehouse];
    GRANT EXECUTE ON OBJECT::dbo.usp_ЧастотаВизитов TO [sto_director];
    GRANT EXECUTE ON OBJECT::dbo.usp_СтоимостьРаботНаНормочас TO [sto_director];


    -- пользователи 
    IF DATABASE_PRINCIPAL_ID(N'test_sto_director') IS NULL CREATE USER [test_sto_director] WITHOUT LOGIN WITH DEFAULT_SCHEMA = [dbo];
    IF DATABASE_PRINCIPAL_ID(N'test_sto_master') IS NULL CREATE USER [test_sto_master] WITHOUT LOGIN WITH DEFAULT_SCHEMA = [dbo];
    IF DATABASE_PRINCIPAL_ID(N'test_sto_warehouse') IS NULL CREATE USER [test_sto_warehouse] WITHOUT LOGIN WITH DEFAULT_SCHEMA = [dbo];

    GRANT CONNECT TO [test_sto_director], [test_sto_master], [test_sto_warehouse];

    IF NOT EXISTS (
        SELECT 1 FROM sys.database_role_members
        WHERE role_principal_id = DATABASE_PRINCIPAL_ID(N'sto_director') AND member_principal_id = DATABASE_PRINCIPAL_ID(N'test_sto_director'))
        ALTER ROLE [sto_director] ADD MEMBER [test_sto_director];

    IF NOT EXISTS (
        SELECT 1 FROM sys.database_role_members
        WHERE role_principal_id = DATABASE_PRINCIPAL_ID(N'sto_master') AND member_principal_id = DATABASE_PRINCIPAL_ID(N'test_sto_master')) 
        ALTER ROLE [sto_master] ADD MEMBER [test_sto_master];

    IF NOT EXISTS (
        SELECT 1 FROM sys.database_role_members
        WHERE role_principal_id = DATABASE_PRINCIPAL_ID(N'sto_warehouse') AND member_principal_id = DATABASE_PRINCIPAL_ID(N'test_sto_warehouse'))
        ALTER ROLE [sto_warehouse] ADD MEMBER [test_sto_warehouse];


    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;

-- результат
SELECT r.name AS Роль, u.name AS ТестовыйПользователь,
       COUNT(p.major_id) AS РазрешеноПроцедур
FROM sys.database_principals r
JOIN sys.database_role_members m ON m.role_principal_id = r.principal_id
JOIN sys.database_principals u ON u.principal_id = m.member_principal_id
LEFT JOIN sys.database_permissions p
    ON p.grantee_principal_id = r.principal_id AND p.class = 1 AND p.minor_id = 0
    AND p.permission_name = N'EXECUTE' AND p.state IN ('G', 'W')
    AND OBJECTPROPERTY(p.major_id, 'IsProcedure') = 1
WHERE r.name IN (N'sto_director', N'sto_master', N'sto_warehouse')
  AND u.name = CONCAT(N'test_', r.name)
GROUP BY r.name, u.name
ORDER BY r.name;

