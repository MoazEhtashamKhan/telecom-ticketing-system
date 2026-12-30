USE telecomTicketing;
GO

CREATE OR ALTER PROCEDURE createTicket
	@title NVARCHAR(150),
	@description NVARCHAR(2000),
	@categoryId INT,
	@areaId INT,
	@createdByUserId INT
AS
BEGIN
	SET NOCOUNT ON;
	SET XACT_ABORT ON;

	DECLARE @priority VARCHAR(10);
	DECLARE @resolutionHours INT;
	DECLARE @createdAt DATETIME2(0) = SYSUTCDATETIME();

	SELECT @priority = complaintCategories.defaultPriority,
		@resolutionHours = slaRules.resolutionHours
	FROM complaintCategories
	INNER JOIN slaRules
		ON slaRules.priority = complaintCategories.defaultPriority
	WHERE complaintCategories.categoryId = @categoryId;

	IF @priority IS NULL
	BEGIN
		THROW 50001, 'Invalid categoryId, or no SLA rule exists for its default priority', 1;
	END;

	INSERT INTO tickets
		(title, description, categoryId, areaId, createdByUserId, priority, createdAt, dueAt)
	VALUES
		(@title, @description, @categoryId, @areaId, @createdByUserId, @priority, @createdAt, DATEADD(HOUR, @resolutionHours, @createdAt));

	SELECT ticketId, ticketNumber, priority, dueAt
	FROM tickets
	WHERE ticketId = SCOPE_IDENTITY();
END;
GO
