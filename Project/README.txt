================================================================================
Equipment Management System - README
================================================================================

Project: University Equipment Reservation, Loan, Repair, and Fine Management System
Author: Mahdi Ghodsikhah
Student ID: 405644159

================================================================================
PROJECT PARAMETERS
================================================================================

D (Last two digits of student ID): 42
Standard Loan Period: 2 + (42 % 5) = 4 days
Daily Fine Rate: 5000 + 1000 × (42 % 6) = 5000 Toman
Base Time (T): 2026-12-02 04:00:00 (2026-12-01 10:00:00 + 42 hours)

================================================================================
FILE STRUCTURE
================================================================================

1. schema.sql          - Database schema with tables, constraints, triggers
2. seed.sql            - Sample data (65 equipment, 35 people, 110 loans, etc.)
3. reports.sql         - 25 required reports and queries
4. transactions.sql    - Transaction demonstrations and concurrency analysis
5. negative_tests.sql  - 15 negative tests for constraint validation
6. ERD_Diagram.png     - Entity-Relationship Diagram
7. README.txt          - This file (execution instructions)
8. expected_results/   - Directory containing CSV output files

================================================================================
EXECUTION ORDER
================================================================================

STEP 1: Create Database and Schema
-----------------------------------
Execute in MySQL Workbench or command line:

    mysql -u root -p < schema.sql

This will:
- Drop existing equipment_management database if it exists
- Create new database with UTF-8 encoding
- Create all 12 tables with constraints
- Create 5 triggers for business rules
- Create 2 views for common queries
- Create all indexes for performance

Expected Result: 
- Database 'equipment_management' created
- 12 tables created successfully
- All constraints and triggers in place

STEP 2: Load Sample Data
-------------------------
Execute in MySQL Workbench or command line:

    mysql -u root -p < seed.sql

This will populate:
- 5 Faculties
- 8 Equipment Categories
- 35 People (25 students, 10 staff)
- 65 Equipment items (with valid codes EQ-42-NNN)
- 85 Reservations (various statuses)
- 110 Loans
- 220 Loan Items (some active, some returned, some overdue)
- 17 Repair Periods
- 45 Notes and Replies
- 22 Fines
- 28 Payments

Expected Result:
- All data inserted successfully
- No foreign key errors
- No constraint violations

STEP 3: Run Reports (Optional - for verification)
--------------------------------------------------
Execute individual reports from reports.sql or run all:

    mysql -u root -p equipment_management < reports.sql > output.txt

This file contains 25 reports:
1. Equipment list with faculty and category
2. All people with their loans
3. People who never borrowed equipment
4. Equipment never borrowed
5. Items currently in possession at T
6. Overdue unreturned items at T
7. Fine calculations for late returns
8. Outstanding debt per person
9. Monthly loan statistics
10. Top 3 equipment per faculty
11. Total usage duration per equipment
12. Available equipment at T
13. Equipment available for entire [T, T+24h) period
14. Overlapping confirmed reservations
15. Loans overlapping with repairs
16. Overlapping loans for same equipment
17. All notes with parent information
18. Replies with different authors
19. Notes without replies
20. CROSS JOIN - People and available equipment
21. UNION - Combined reservations and loans
22. UNION ALL - Same as 21 with duplicate check
23. REGEXP - Equipment code validation
24. NATURAL JOIN problems demonstration
25. NATURAL JOIN vs explicit JOIN comparison

Expected Result:
- All queries execute successfully
- Results match expected data patterns

STEP 4: Review Transaction Examples (Optional)
-----------------------------------------------
Execute sections from transactions.sql interactively:

    mysql -u root -p equipment_management

Then copy-paste sections from transactions.sql

This demonstrates:
- Race condition scenarios and solutions
- Proper use of SELECT ... FOR UPDATE
- Transaction isolation levels
- Complex multi-step transactions
- Savepoints and partial rollback
- Deadlock prevention strategies
- Performance analysis with EXPLAIN

Expected Result:
- Understanding of concurrency control
- Proper locking mechanisms demonstrated

STEP 5: Run Negative Tests (Optional - for validation)
-------------------------------------------------------
Execute negative tests to verify constraints:

    mysql -u root -p equipment_management < negative_tests.sql 2> errors.txt

This file contains 15 tests that SHOULD FAIL:
- Payment exceeding fine amount
- Return time before checkout time
- Overlapping confirmed reservations
- Reply to note from different loan
- Invalid equipment code formats
- Duplicate equipment/national codes
- Negative fine/payment amounts
- Zero or negative days late
- End time before start time
- Multiple fines for same loan item
- Duplicate equipment in reservation
- Due time before checkout time
- Repair end before start time

Expected Result:
- All INSERT/UPDATE statements should be REJECTED
- Error messages displayed for each failed operation
- Database remains consistent

================================================================================
EXPORTING QUERY RESULTS TO CSV
================================================================================

To export any report to CSV format:

Method 1: Using MySQL Workbench
--------------------------------
1. Open reports.sql in Workbench
2. Select the query you want to export
3. Execute the query
4. Click "Export" button in result grid
5. Choose "Export to CSV"
6. Save to expected_results/ directory

Method 2: Using Command Line
-----------------------------
mysql -u root -p equipment_management -e "SELECT * FROM ..." \
    --batch --raw > expected_results/report_01.csv

Method 3: Using INTO OUTFILE
-----------------------------
SELECT * FROM Equipment
INTO OUTFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/equipment.csv'
FIELDS TERMINATED BY ',' 
ENCLOSED BY '"'
LINES TERMINATED BY '\n';

Note: Check MySQL secure_file_priv setting:
    SHOW VARIABLES LIKE 'secure_file_priv';

================================================================================
VERIFICATION CHECKLIST
================================================================================

After completing all steps, verify:

[ ] Database schema created with no errors
[ ] All sample data loaded successfully
[ ] All 25 reports execute without errors
[ ] Report results are logical and consistent
[ ] Negative tests all fail as expected
[ ] No invalid data exists in database
[ ] Triggers prevent constraint violations
[ ] Transaction examples demonstrate proper locking
[ ] CSV exports completed for required reports
[ ] Documentation explains all design decisions

================================================================================
TROUBLESHOOTING
================================================================================

Problem: "Access denied for user"
Solution: Check MySQL username and password
         mysql -u your_username -p

Problem: "Database already exists"
Solution: This is normal - schema.sql drops and recreates it

Problem: "Table doesn't exist"
Solution: Ensure schema.sql was executed before seed.sql

Problem: "Duplicate entry" errors in seed.sql
Solution: Drop and recreate database, then re-run schema.sql

Problem: "Foreign key constraint fails"
Solution: Ensure tables are created in correct order (schema.sql handles this)

Problem: "CHECK constraint failed"
Solution: This is expected for negative_tests.sql

Problem: "Cannot create file" for CSV export
Solution: Check secure_file_priv setting and file permissions

Problem: Trigger doesn't fire
Solution: Verify MySQL version 8.0+, check trigger creation in schema.sql

Problem: Warning 1329 "No data - zero rows fetched" in transactions.sql
Solution: This is NORMAL and EXPECTED. Some transactions reference sample IDs
         that may not exist or may have already been processed. These are
         demonstration examples, not production code.

Problem: Error 1175 "Safe update mode" in transactions.sql
Solution: The script automatically handles this by temporarily disabling
         SQL_SAFE_UPDATES. If you still get this error, you can manually
         disable it in: Edit > Preferences > SQL Editor > uncheck
         "Safe Updates" then reconnect.

Problem: "Incorrect datetime value: '2026-02-29'" in seed.sql
Solution: Already fixed - 2026 is not a leap year, so Feb has only 28 days.
         The file now uses 2026-02-28 instead.

================================================================================
MYSQL WORKBENCH QUICK START
================================================================================

1. Open MySQL Workbench
2. Connect to your MySQL server
3. Click "File" > "Open SQL Script"
4. Navigate to schema.sql and open it
5. Click "Execute" button (lightning bolt icon)
6. Repeat for seed.sql
7. Open reports.sql and execute individual queries or all at once
8. Export results using Export button in results grid

================================================================================
COMMAND LINE QUICK START
================================================================================

# Windows PowerShell
cd "d:\University\Bachelor's Degree\Database-Laboratory-2\Project"
mysql -u root -p < schema.sql
mysql -u root -p < seed.sql
mysql -u root -p equipment_management < reports.sql > output.txt

# Verify data loaded
mysql -u root -p equipment_management -e "SELECT COUNT(*) FROM Equipment;"
mysql -u root -p equipment_management -e "SELECT COUNT(*) FROM Loans;"

================================================================================
PROJECT STRUCTURE SUMMARY
================================================================================

Database: equipment_management
Encoding: UTF-8 (utf8mb4_unicode_ci)
Engine: InnoDB (supports transactions and foreign keys)

Tables (12):
- Faculties
- Equipment_Categories
- People
- Equipment
- Reservations
- Reservation_Items
- Loans
- Loan_Items
- Repair_Periods
- Notes
- Fines
- Payments

Constraints:
- Primary Keys: 12 tables
- Foreign Keys: 15 relationships
- Unique Constraints: 5 (equipment_code, national_code, etc.)
- Check Constraints: 10+ (time ordering, positive amounts, etc.)

Triggers: 5
- Reservation overlap prevention
- Note loan consistency
- Payment limit enforcement
- Fine status updates

Views: 2
- v_equipment_full_info
- v_active_loan_items

Indexes: 30+ for query optimization

================================================================================
CONTACT AND SUPPORT
================================================================================

For questions about this project:
- Review the report.pdf documentation
- Check inline comments in SQL files
- Verify execution order in this README

================================================================================
END OF README
================================================================================
