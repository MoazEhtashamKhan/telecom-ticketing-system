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

CREATE OR ALTER PROCEDURE assignTicket
	@ticketId INT,
	@agentUserId INT,
	@assignedByUserId INT
AS
BEGIN
	SET NOCOUNT ON;
	SET XACT_ABORT ON;

	DECLARE @now DATETIME2(0) = SYSUTCDATETIME();
	DECLARE @status VARCHAR(20);
	DECLARE @ticketDepartmentId INT;
	DECLARE @agentDepartmentId INT;

	-- The ticket's category decides which department handles it.
	SELECT @status = tickets.status,
		@ticketDepartmentId = complaintCategories.departmentId
	FROM tickets
	INNER JOIN complaintCategories
		ON complaintCategories.categoryId = tickets.categoryId
	WHERE tickets.ticketId = @ticketId;

	IF @status IS NULL
		THROW 50002, 'Ticket does not exist', 1;

	IF @status IN ('resolved', 'closed')
		THROW 50003, 'Cannot assign a resolved or closed ticket', 1;

	SELECT @agentDepartmentId = departmentId
	FROM users
	WHERE userId = @agentUserId
		AND role = 'agent';

	IF @agentDepartmentId IS NULL
		THROW 50004, 'User is not an agent', 1;

	IF @agentDepartmentId <> @ticketDepartmentId
		THROW 50005, 'Agent does not belong to the ticket''s department', 1;

	IF EXISTS (
		SELECT 1
		FROM ticketAssignments
		WHERE ticketId = @ticketId
			AND agentUserId = @agentUserId
			AND unassignedAt IS NULL
	)
		THROW 50006, 'This ticket is already assigned to this agent', 1;

	-- Close the current assignment, add the new one and update the status together.
	BEGIN TRANSACTION;

	UPDATE ticketAssignments
	SET unassignedAt = @now
	WHERE ticketId = @ticketId AND unassignedAt IS NULL;

	INSERT INTO ticketAssignments (ticketId, agentUserId, assignedByUserId, assignedAt)
	VALUES (@ticketId, @agentUserId, @assignedByUserId, @now);

	UPDATE tickets
	SET status = 'assigned'
	WHERE ticketId = @ticketId;

	COMMIT TRANSACTION;
END;
GO
