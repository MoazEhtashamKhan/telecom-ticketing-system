USE telecomTicketing;
GO

CREATE OR ALTER TRIGGER logTicketChanges
ON tickets
AFTER UPDATE
AS
BEGIN
	SET NOCOUNT ON;

	DECLARE @changedByUserId INT = CAST(SESSION_CONTEXT(N'userId') AS INT);

	INSERT INTO ticketHistory (ticketId, changedByUserId, fieldName, oldValue, newValue)
	SELECT inserted.ticketId, @changedByUserId, 'status', deleted.status, inserted.status
	FROM inserted
	INNER JOIN deleted
		ON deleted.ticketId = inserted.ticketId
	WHERE inserted.status <> deleted.status;

	INSERT INTO ticketHistory (ticketId, changedByUserId, fieldName, oldValue, newValue)
	SELECT inserted.ticketId, @changedByUserId, 'priority', deleted.priority, inserted.priority
	FROM inserted
	INNER JOIN deleted
		ON deleted.ticketId = inserted.ticketId
	WHERE inserted.priority <> deleted.priority;
END;
GO
