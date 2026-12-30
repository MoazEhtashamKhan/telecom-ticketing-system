-- Telecom Complaint and Ticketing System: tables
-- Moaz Khan, 24i-0568
-- Run once in SSMS on localhost (SQL Server 2025), then run seed.sql.
-- All times are stored in UTC.

USE telecomTicketing;
GO

SET XACT_ABORT ON;
BEGIN TRANSACTION;

-- Lookup tables: these have no foreign keys to later tables, so they come first.

CREATE TABLE departments (
    departmentId INT IDENTITY(1,1) PRIMARY KEY,
    departmentName VARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE areas (
    areaId INT IDENTITY(1,1) PRIMARY KEY,
    areaName VARCHAR(100) NOT NULL,
    cityName VARCHAR(50) NOT NULL,
    CONSTRAINT uniqueAreaInCity UNIQUE (cityName, areaName)
);

-- One row per priority. The priority decides how long the team has to resolve a ticket.
CREATE TABLE slaRules (
    priority VARCHAR(10) PRIMARY KEY,
    resolutionHours INT NOT NULL,
    CONSTRAINT checkPriority CHECK (priority IN ('low', 'medium', 'high', 'critical')),
    CONSTRAINT checkResolutionHours CHECK (resolutionHours > 0)
);

-- The category decides the department (routing) and the starting priority.
CREATE TABLE complaintCategories (
    categoryId INT IDENTITY(1,1) PRIMARY KEY,
    categoryName VARCHAR(50) NOT NULL UNIQUE,
    departmentId INT NOT NULL REFERENCES departments(departmentId),
    defaultPriority VARCHAR(10) NOT NULL REFERENCES slaRules(priority)
);

CREATE TABLE networkNodes (
    networkNodeId INT IDENTITY(1,1) PRIMARY KEY,
    nodeName VARCHAR(50) NOT NULL UNIQUE,
    areaId INT NOT NULL REFERENCES areas(areaId),
    -- Lets tickets reference the node and its area together.
    CONSTRAINT uniqueNodeWithArea UNIQUE (networkNodeId, areaId)
);

-- Customers, agents and admins share one table. Only agents belong to a department.
CREATE TABLE users (
    userId INT IDENTITY(1,1) PRIMARY KEY,
    fullName NVARCHAR(100) NOT NULL,
    email VARCHAR(255) NOT NULL UNIQUE,
    passwordHash VARCHAR(255) NOT NULL,
    role VARCHAR(10) NOT NULL DEFAULT 'customer',
    departmentId INT NULL REFERENCES departments(departmentId),
    createdAt DATETIME2(0) NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT checkUserRole CHECK (role IN ('customer', 'agent', 'admin')),
    CONSTRAINT checkAgentDepartment CHECK (
        (role = 'agent' AND departmentId IS NOT NULL)
        OR (role <> 'agent' AND departmentId IS NULL)
    )
);

CREATE TABLE tickets (
    ticketId INT IDENTITY(1,1) PRIMARY KEY,
    -- Built from ticketId, so it is always unique: TKT-100001, TKT-100002, ...
    ticketNumber AS ('TKT-' + CAST(100000 + ticketId AS VARCHAR(10))) PERSISTED,
    title NVARCHAR(150) NOT NULL,
    description NVARCHAR(2000) NOT NULL,
    categoryId INT NOT NULL REFERENCES complaintCategories(categoryId),
    priority VARCHAR(10) NOT NULL REFERENCES slaRules(priority),
    status VARCHAR(20) NOT NULL DEFAULT 'open',
    areaId INT NOT NULL REFERENCES areas(areaId),
    networkNodeId INT NULL,
    createdByUserId INT NOT NULL REFERENCES users(userId),
    createdAt DATETIME2(0) NOT NULL DEFAULT SYSUTCDATETIME(),
    dueAt DATETIME2(0) NOT NULL,
    resolvedAt DATETIME2(0) NULL,
    isSlaBreached BIT NOT NULL DEFAULT 0,
    -- Reserved for automatic categorization later.
    predictedCategoryId INT NULL REFERENCES complaintCategories(categoryId),
    predictionConfidence DECIMAL(5,4) NULL,
    CONSTRAINT uniqueTicketNumber UNIQUE (ticketNumber),
    -- The node is optional, but if it is set it must be in the ticket's area.
    CONSTRAINT ticketNodeInArea FOREIGN KEY (networkNodeId, areaId)
        REFERENCES networkNodes(networkNodeId, areaId),
    CONSTRAINT checkTicketStatus CHECK (status IN ('open', 'assigned', 'inProgress', 'resolved', 'closed')),
    CONSTRAINT checkDueAt CHECK (dueAt > createdAt),
    CONSTRAINT checkResolvedAt CHECK (
        (status IN ('resolved', 'closed') AND resolvedAt IS NOT NULL)
        OR (status NOT IN ('resolved', 'closed') AND resolvedAt IS NULL)
    ),
    CONSTRAINT checkPredictionConfidence CHECK (predictionConfidence BETWEEN 0 AND 1)
);

-- One row each time a ticket is given to an agent. The current agent has unassignedAt = NULL.
CREATE TABLE ticketAssignments (
    assignmentId INT IDENTITY(1,1) PRIMARY KEY,
    ticketId INT NOT NULL REFERENCES tickets(ticketId),
    agentUserId INT NOT NULL REFERENCES users(userId),
    assignedByUserId INT NULL REFERENCES users(userId),
    assignedAt DATETIME2(0) NOT NULL DEFAULT SYSUTCDATETIME(),
    unassignedAt DATETIME2(0) NULL,
    CONSTRAINT checkUnassignedAt CHECK (unassignedAt >= assignedAt)
);

-- Written by people.
CREATE TABLE ticketComments (
    commentId INT IDENTITY(1,1) PRIMARY KEY,
    ticketId INT NOT NULL REFERENCES tickets(ticketId),
    userId INT NOT NULL REFERENCES users(userId),
    commentText NVARCHAR(1000) NOT NULL,
    createdAt DATETIME2(0) NOT NULL DEFAULT SYSUTCDATETIME()
);

-- Written by the audit trigger. changedByUserId is NULL when the system made the change.
CREATE TABLE ticketHistory (
    historyId INT IDENTITY(1,1) PRIMARY KEY,
    ticketId INT NOT NULL REFERENCES tickets(ticketId),
    changedByUserId INT NULL REFERENCES users(userId),
    fieldName VARCHAR(50) NOT NULL,
    oldValue VARCHAR(50) NULL,
    newValue VARCHAR(50) NULL,
    changedAt DATETIME2(0) NOT NULL DEFAULT SYSUTCDATETIME()
);

-- A ticket can have only one current agent.
CREATE UNIQUE INDEX oneCurrentAgentPerTicket ON ticketAssignments(ticketId) WHERE unassignedAt IS NULL;

-- Used by the overdue check and by outage detection.
CREATE INDEX ticketsByStatusAndDueAt ON tickets(status, dueAt);
CREATE INDEX ticketsByAreaAndCreatedAt ON tickets(areaId, createdAt);

COMMIT TRANSACTION;
GO
