/* Выберите базу автосервиса в SSMS и укажите выделенную локальную или доменную учётную запись Windows. */
SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @WindowsAccount sysname = N'ИМЯ_ПК\sto_web';
DECLARE @Statement nvarchar(400);

IF @WindowsAccount = N'ИМЯ_ПК\sto_web' OR CHARINDEX(N'\', @WindowsAccount) = 0
    THROW 51700, N'Укажите существующую служебную учётную запись Windows.', 1;

IF OBJECT_ID(N'dbo.usp_СохранитьЗаказНаряд', N'P') IS NULL OR EXISTS (
    SELECT 1
    FROM (VALUES
        (N'test_sto_director', N'sto_director'),
        (N'test_sto_master', N'sto_master'),
        (N'test_sto_warehouse', N'sto_warehouse')
    ) AS expected(UserName, RoleName)
    LEFT JOIN sys.database_principals AS u ON u.name = expected.UserName
    LEFT JOIN sys.database_principals AS r ON r.name = expected.RoleName
    LEFT JOIN sys.database_role_members AS m ON m.member_principal_id = u.principal_id
                                                AND m.role_principal_id = r.principal_id
    WHERE m.role_principal_id IS NULL OR u.type <> 'S' OR u.authentication_type <> 0
)
    THROW 51701, N'Выберите базу автосервиса с актуальными заданиями 5 и 6.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    IF SUSER_ID(@WindowsAccount) IS NULL
    BEGIN
        SET @Statement = N'CREATE LOGIN ' + QUOTENAME(@WindowsAccount) + N' FROM WINDOWS;';
        EXEC sys.sp_executesql @Statement;
    END;

    IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = @WindowsAccount AND type = 'U' AND is_disabled = 0)
       OR COALESCE(IS_SRVROLEMEMBER(N'sysadmin', @WindowsAccount), 1) <> 0
       OR EXISTS (SELECT 1 FROM sys.server_role_members WHERE member_principal_id = SUSER_ID(@WindowsAccount))
        THROW 51702, N'Используйте выделенную учётную запись Windows без серверных ролей.', 1;

    IF DATABASE_PRINCIPAL_ID(N'sto_web_service') IS NULL
    BEGIN
        SET @Statement = N'CREATE USER [sto_web_service] FOR LOGIN ' + QUOTENAME(@WindowsAccount) + N';';
        EXEC sys.sp_executesql @Statement;
    END;

    IF NOT EXISTS (SELECT 1 FROM sys.database_principals
                   WHERE name = N'sto_web_service' AND type = 'U' AND sid = SUSER_SID(@WindowsAccount))
       OR EXISTS (SELECT 1 FROM sys.database_role_members WHERE member_principal_id = DATABASE_PRINCIPAL_ID(N'sto_web_service'))
        THROW 51703, N'Проверьте соответствие служебного пользователя учётной записи Windows и его членство в ролях.', 1;

    GRANT CONNECT TO [sto_web_service];
    GRANT IMPERSONATE ON USER::[test_sto_director] TO [sto_web_service];
    GRANT IMPERSONATE ON USER::[test_sto_master] TO [sto_web_service];
    GRANT IMPERSONATE ON USER::[test_sto_warehouse] TO [sto_web_service];

    COMMIT TRANSACTION;
    SELECT @WindowsAccount AS УчётнаяЗаписьWindows, N'sto_web_service' AS ПользовательБД;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
