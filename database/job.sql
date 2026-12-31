-- Runs escalateOverdueTickets every 5 minutes. Run this file once.
-- SQL Server Agent must be running, so this does not work on Express.

USE msdb;
GO

EXEC sp_add_job
	@job_name = N'escalateOverdueTickets';

EXEC sp_add_jobstep
	@job_name = N'escalateOverdueTickets',
	@step_name = N'Escalate overdue tickets',
	@subsystem = N'TSQL',
	@database_name = N'telecomTicketing',
	@command = N'EXEC escalateOverdueTickets;';

-- freq_type 4 = daily, freq_subday_type 4 = minutes
EXEC sp_add_jobschedule
	@job_name = N'escalateOverdueTickets',
	@name = N'Every 5 minutes',
	@freq_type = 4,
	@freq_interval = 1,
	@freq_subday_type = 4,
	@freq_subday_interval = 5;

EXEC sp_add_jobserver
	@job_name = N'escalateOverdueTickets';
GO
