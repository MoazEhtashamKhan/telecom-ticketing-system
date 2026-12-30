-- Starting data. Run once, after schema.sql.
-- The SLA hours and node names are made up for this project.
-- Users are added later through Flask, because passwords must be hashed first.

USE telecomTicketing;
GO

SET XACT_ABORT ON;
BEGIN TRANSACTION;

INSERT INTO departments (departmentName) VALUES
    ('Network Operations'),
    ('Billing'),
    ('Internet Support'),
    ('Customer Care');

INSERT INTO slaRules (priority, resolutionHours) VALUES
    ('critical', 4),
    ('high', 12),
    ('medium', 24),
    ('low', 72);

INSERT INTO areas (areaName, cityName) VALUES
    ('F-10', 'Islamabad'),
    ('G-11', 'Islamabad'),
    ('Saddar', 'Rawalpindi'),
    ('Gulberg', 'Lahore'),
    ('Clifton', 'Karachi');

-- Look up ids by name, so this works whatever numbers were generated.
INSERT INTO complaintCategories (categoryName, departmentId, defaultPriority)
SELECT category.categoryName, departments.departmentId, category.defaultPriority
FROM (VALUES
    ('No signal', 'Network Operations', 'high'),
    ('Dropped calls', 'Network Operations', 'medium'),
    ('Internet down', 'Internet Support', 'high'),
    ('Slow internet', 'Internet Support', 'medium'),
    ('Wrong bill', 'Billing', 'medium'),
    ('Balance deducted', 'Billing', 'medium'),
    ('General question', 'Customer Care', 'low')
) AS category (categoryName, departmentName, defaultPriority)
JOIN departments ON departments.departmentName = category.departmentName;

INSERT INTO networkNodes (nodeName, areaId)
SELECT node.nodeName, areas.areaId
FROM (VALUES
    ('ISB-F10-01', 'Islamabad', 'F-10'),
    ('ISB-F10-02', 'Islamabad', 'F-10'),
    ('ISB-G11-01', 'Islamabad', 'G-11'),
    ('RWP-SDR-01', 'Rawalpindi', 'Saddar'),
    ('LHE-GLB-01', 'Lahore', 'Gulberg'),
    ('KHI-CLF-01', 'Karachi', 'Clifton')
) AS node (nodeName, cityName, areaName)
JOIN areas ON areas.cityName = node.cityName AND areas.areaName = node.areaName;

COMMIT TRANSACTION;
GO

-- Check: you should see 7 rows, each category with its department and deadline.
SELECT complaintCategories.categoryName, departments.departmentName, slaRules.priority, slaRules.resolutionHours
FROM complaintCategories
JOIN departments ON departments.departmentId = complaintCategories.departmentId
JOIN slaRules ON slaRules.priority = complaintCategories.defaultPriority
ORDER BY departments.departmentName;
