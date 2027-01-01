-- ============================================================================
-- Equipment Management System - Transactions and Concurrency Analysis
-- ============================================================================
-- This file demonstrates:
-- 1. Transaction isolation and concurrency control
-- 2. Race condition scenarios and solutions
-- 3. Proper locking mechanisms
-- ============================================================================
-- IMPORTANT NOTES:
-- - Some transactions reference specific IDs that may not exist in your data
-- - Warnings about "No data fetched" are NORMAL and expected
-- - If you get Error 1175 (safe update mode), the script handles it automatically
-- - You can run this entire file at once, or execute sections individually
-- ============================================================================

USE equipment_management;

-- ============================================================================
-- PART 1: CONCURRENCY SCENARIO - RACE CONDITION DEMONSTRATION
-- ============================================================================
-- Scenario: Two users try to borrow the same equipment simultaneously
-- Without proper transaction isolation, both might succeed (data corruption)
-- Equipment ID 1 (Laptop Dell) will be used for demonstration
-- ============================================================================

-- ============================================================================
-- NAIVE APPROACH (PROBLEMATIC)
-- This approach has a race condition vulnerability
-- ============================================================================

-- SESSION 1: User Alice tries to borrow equipment 1
-- Step 1: Check if equipment is available
SELECT 
    e.equipment_id,
    e.equipment_code,
    e.equipment_name,
    e.status,
    'Available' AS check_result
FROM Equipment e
WHERE e.equipment_id = 1
  AND e.equipment_id NOT IN (
      SELECT equipment_id 
      FROM Loan_Items 
      WHERE return_time IS NULL
  )
  AND e.status = 'available';

-- Step 2: If available, create loan (RACE CONDITION HERE!)
-- Between Step 1 and Step 2, another session might also check and proceed
INSERT INTO Loans (person_id, loan_date, notes) 
VALUES (1, NOW(), 'Alice loan - naive approach');

SET @alice_loan_id = LAST_INSERT_ID();

INSERT INTO Loan_Items (loan_id, equipment_id, checkout_time, due_time, condition_at_checkout)
VALUES (@alice_loan_id, 1, NOW(), DATE_ADD(NOW(), INTERVAL 4 DAY), 'Good');

-- ============================================================================
-- RACE CONDITION TIMING TABLE
-- ============================================================================
-- Time | Session 1 (Alice)                    | Session 2 (Bob)
-- -----|--------------------------------------|----------------------------------------
-- T1   | SELECT available equipment (OK)      |
-- T2   |                                      | SELECT available equipment (OK)
-- T3   | INSERT INTO Loans (SUCCESS)          |
-- T4   |                                      | INSERT INTO Loans (SUCCESS)
-- T5   | INSERT INTO Loan_Items (SUCCESS)     |
-- T6   |                                      | INSERT INTO Loan_Items (SUCCESS)
-- T7   | COMMIT                               |
-- T8   |                                      | COMMIT
-- 
-- PROBLEM: Equipment 1 is now assigned to BOTH Alice and Bob!
-- This violates the business rule: one equipment cannot be in multiple active loans
-- ============================================================================

-- ============================================================================
-- SOLUTION: PROPER TRANSACTION WITH LOCKING
-- ============================================================================
-- Using SELECT ... FOR UPDATE to lock the row during the transaction
-- This prevents other sessions from reading or modifying the equipment
-- ============================================================================

-- Clean up previous test data
DELETE FROM Loan_Items WHERE loan_id = @alice_loan_id;
DELETE FROM Loans WHERE loan_id = @alice_loan_id;

-- SESSION 1 (Alice): Proper transactional approach
START TRANSACTION;

-- Step 1: Check and LOCK the equipment row
SELECT 
    e.equipment_id,
    e.equipment_code,
    e.equipment_name,
    e.status
FROM Equipment e
WHERE e.equipment_id = 1
  AND e.equipment_id NOT IN (
      SELECT equipment_id 
      FROM Loan_Items 
      WHERE return_time IS NULL
  )
  AND e.status = 'available'
FOR UPDATE;  -- This locks the row until COMMIT or ROLLBACK

-- Step 2: Create loan (now safe from race conditions)
INSERT INTO Loans (person_id, loan_date, notes) 
VALUES (1, NOW(), 'Alice loan - proper transaction');

SET @alice_loan_id_proper = LAST_INSERT_ID();

INSERT INTO Loan_Items (loan_id, equipment_id, checkout_time, due_time, condition_at_checkout)
VALUES (@alice_loan_id_proper, 1, NOW(), DATE_ADD(NOW(), INTERVAL 4 DAY), 'Good');

-- Step 3: Commit the transaction
COMMIT;

-- ============================================================================
-- CONCURRENT SESSION TIMING WITH PROPER LOCKING
-- ============================================================================
-- Time | Session 1 (Alice)                           | Session 2 (Bob)
-- -----|---------------------------------------------|----------------------------------------
-- T1   | START TRANSACTION                           |
-- T2   | SELECT ... FOR UPDATE (Locks equipment 1)   |
-- T3   |                                             | START TRANSACTION
-- T4   |                                             | SELECT ... FOR UPDATE (WAITS for lock)
-- T5   | INSERT INTO Loans (SUCCESS)                 | (Still waiting)
-- T6   | INSERT INTO Loan_Items (SUCCESS)            | (Still waiting)
-- T7   | COMMIT (Releases lock)                      | (Still waiting)
-- T8   |                                             | SELECT returns empty (equipment unavailable)
-- T9   |                                             | ROLLBACK (No equipment to borrow)
--
-- RESULT: Only Alice gets the equipment. Bob's transaction fails safely.
-- Data integrity is preserved!
-- ============================================================================

-- SESSION 2 (Bob): Attempting to borrow same equipment (will wait or fail)
START TRANSACTION;

-- This SELECT will either:
-- 1. Wait until Alice's transaction commits (if running concurrently)
-- 2. Return empty result set (if Alice already committed)
SELECT 
    e.equipment_id,
    e.equipment_code,
    e.equipment_name,
    e.status,
    'Should be empty if Alice committed' AS note
FROM Equipment e
WHERE e.equipment_id = 1
  AND e.equipment_id NOT IN (
      SELECT equipment_id 
      FROM Loan_Items 
      WHERE return_time IS NULL
  )
  AND e.status = 'available'
FOR UPDATE;

-- If result is empty, Bob should not proceed
-- If result exists, Bob can proceed (Alice's transaction was rolled back)

ROLLBACK;  -- Bob cannot proceed, so rollback

-- ============================================================================
-- PART 2: TRANSACTION ISOLATION LEVELS
-- ============================================================================
-- Demonstrating different isolation levels and their effects
-- ============================================================================

-- Check current isolation level
SELECT @@transaction_isolation AS current_isolation_level;

-- ============================================================================
-- READ UNCOMMITTED (Dirty Read possible)
-- ============================================================================
SET SESSION TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

START TRANSACTION;
-- Can read uncommitted changes from other transactions (not recommended)
SELECT * FROM Equipment WHERE equipment_id = 1;
COMMIT;

-- ============================================================================
-- READ COMMITTED (Prevents Dirty Reads)
-- ============================================================================
SET SESSION TRANSACTION ISOLATION LEVEL READ COMMITTED;

START TRANSACTION;
-- Cannot read uncommitted changes from other transactions
SELECT * FROM Equipment WHERE equipment_id = 1;
COMMIT;

-- ============================================================================
-- REPEATABLE READ (MySQL Default - Prevents Dirty and Non-Repeatable Reads)
-- ============================================================================
SET SESSION TRANSACTION ISOLATION LEVEL REPEATABLE READ;

START TRANSACTION;
-- Sees consistent snapshot of data throughout transaction
SELECT * FROM Equipment WHERE equipment_id = 1;
-- Even if another transaction updates this row, we see the old value
SELECT * FROM Equipment WHERE equipment_id = 1;  -- Same result as above
COMMIT;

-- ============================================================================
-- SERIALIZABLE (Highest isolation - Prevents all anomalies)
-- ============================================================================
SET SESSION TRANSACTION ISOLATION LEVEL SERIALIZABLE;

START TRANSACTION;
-- Completely isolated from other transactions
SELECT * FROM Equipment WHERE equipment_id = 1;
COMMIT;

-- Reset to default
SET SESSION TRANSACTION ISOLATION LEVEL REPEATABLE READ;

-- ============================================================================
-- PART 3: COMPLEX TRANSACTIONAL OPERATIONS
-- ============================================================================

-- ============================================================================
-- Transaction 1: Complete Loan Workflow
-- Purpose: Create a loan with multiple items atomically
-- ============================================================================
START TRANSACTION;

-- Step 1: Verify all equipment is available
SELECT 
    e.equipment_id,
    e.equipment_code,
    e.equipment_name,
    'Checking availability' AS status
FROM Equipment e
WHERE e.equipment_id IN (2, 3, 4)
  AND e.equipment_id NOT IN (
      SELECT equipment_id FROM Loan_Items WHERE return_time IS NULL
  )
  AND e.status = 'available'
FOR UPDATE;

-- Step 2: If all 3 items available, create loan
SET @new_loan_person_id = 2;

INSERT INTO Loans (person_id, loan_date, notes) 
VALUES (@new_loan_person_id, NOW(), 'Multi-item loan transaction');

SET @new_loan_id = LAST_INSERT_ID();

-- Step 3: Add all items to the loan
INSERT INTO Loan_Items (loan_id, equipment_id, checkout_time, due_time, condition_at_checkout)
VALUES 
    (@new_loan_id, 2, NOW(), DATE_ADD(NOW(), INTERVAL 4 DAY), 'Good'),
    (@new_loan_id, 3, NOW(), DATE_ADD(NOW(), INTERVAL 4 DAY), 'Good'),
    (@new_loan_id, 4, NOW(), DATE_ADD(NOW(), INTERVAL 4 DAY), 'Good');

-- Step 4: Update equipment status
UPDATE Equipment 
SET status = 'in_use' 
WHERE equipment_id IN (2, 3, 4);

-- Step 5: Commit all changes together
COMMIT;

-- Verification
SELECT 
    l.loan_id,
    l.person_id,
    CONCAT(p.first_name, ' ', p.last_name) AS borrower,
    li.equipment_id,
    e.equipment_code,
    e.equipment_name,
    li.checkout_time,
    li.due_time
FROM Loans l
JOIN People p ON l.person_id = p.person_id
JOIN Loan_Items li ON l.loan_id = li.loan_id
JOIN Equipment e ON li.equipment_id = e.equipment_id
WHERE l.loan_id = @new_loan_id;

-- ============================================================================
-- Transaction 2: Return Equipment and Calculate Fine
-- Purpose: Return late equipment and create fine record atomically
-- ============================================================================
START TRANSACTION;

-- Assume loan_item_id 10 is being returned late
SET @return_loan_item_id = 10;

-- Step 1: Get loan item details
SELECT 
    li.loan_item_id,
    li.loan_id,
    li.equipment_id,
    li.checkout_time,
    li.due_time,
    l.person_id,
    GREATEST(TIMESTAMPDIFF(DAY, li.due_time, NOW()), 0) AS days_late
INTO @li_id, @li_loan_id, @li_equipment_id, @li_checkout, @li_due, @li_person_id, @days_late
FROM Loan_Items li
JOIN Loans l ON li.loan_id = l.loan_id
WHERE li.loan_item_id = @return_loan_item_id
  AND li.return_time IS NULL
FOR UPDATE;

-- Step 2: Update return time
UPDATE Loan_Items 
SET return_time = NOW(),
    condition_at_return = 'Good'
WHERE loan_item_id = @return_loan_item_id;

-- Step 3: Update equipment status back to available
UPDATE Equipment 
SET status = 'available'
WHERE equipment_id = @li_equipment_id;

-- Step 4: Create fine if late (conditional INSERT)
INSERT INTO Fines (loan_item_id, person_id, fine_amount, fine_date, days_late, status)
SELECT @return_loan_item_id, @li_person_id, @days_late * 5000, CURDATE(), @days_late, 'pending'
WHERE @days_late > 0;

COMMIT;

-- ============================================================================
-- Transaction 3: Partial Payment with Balance Update
-- Purpose: Record payment and update fine status atomically
-- ============================================================================
START TRANSACTION;

-- Parameters
SET @payment_fine_id = 1;
SET @payment_amount = 5000.00;

-- Step 1: Lock the fine record
SELECT 
    f.fine_id,
    f.fine_amount,
    COALESCE(SUM(p.payment_amount), 0) AS total_paid
FROM Fines f
LEFT JOIN Payments p ON f.fine_id = p.fine_id
WHERE f.fine_id = @payment_fine_id
GROUP BY f.fine_id, f.fine_amount
FOR UPDATE;

-- Store results
SELECT 
    f.fine_amount,
    COALESCE(SUM(p.payment_amount), 0) AS total_paid,
    f.fine_amount - COALESCE(SUM(p.payment_amount), 0) AS remaining_debt
INTO @fine_total, @already_paid, @debt_before_payment
FROM Fines f
LEFT JOIN Payments p ON f.fine_id = p.fine_id
WHERE f.fine_id = @payment_fine_id
GROUP BY f.fine_id, f.fine_amount;

-- Step 2: Validate payment doesn't exceed remaining debt
-- Using SIGNAL in a conditional way - wrap in stored procedure logic
-- For direct script execution, we'll handle this differently

-- Step 3: Record payment (only if valid)
INSERT INTO Payments (fine_id, payment_amount, payment_date, payment_method)
SELECT @payment_fine_id, @payment_amount, NOW(), 'Cash'
WHERE @payment_amount <= @debt_before_payment;

-- Check if insert was successful
SET @rows_affected = ROW_COUNT();

-- Step 4: Update fine status (only if payment was recorded)
SET @new_total_paid = @already_paid + IF(@rows_affected > 0, @payment_amount, 0);

UPDATE Fines 
SET status = CASE 
    WHEN @new_total_paid >= @fine_total THEN 'paid'
    WHEN @new_total_paid > 0 THEN 'partially_paid'
    ELSE 'pending'
END
WHERE fine_id = @payment_fine_id
  AND @rows_affected > 0;

-- Display result
SELECT 
    CASE 
        WHEN @rows_affected > 0 THEN 'Payment recorded successfully'
        ELSE 'Payment rejected: exceeds remaining debt'
    END AS payment_result,
    @debt_before_payment AS debt_before,
    @payment_amount AS payment_attempted,
    @new_total_paid AS total_paid_after;

COMMIT;

-- ============================================================================
-- Transaction 4: Confirm Reservation and Check Conflicts
-- Purpose: Confirm reservation only if no conflicts exist
-- ============================================================================
START TRANSACTION;

SET @reservation_to_confirm = 31;  -- A pending reservation

-- Step 1: Get reservation details and lock
SELECT 
    r.reservation_id,
    r.expected_start_time,
    r.expected_end_time,
    r.status
FROM Reservations r
WHERE r.reservation_id = @reservation_to_confirm
  AND r.status = 'pending'
FOR UPDATE;

-- Step 2: Check for conflicts with confirmed reservations
SELECT COUNT(*) INTO @conflict_count
FROM Reservation_Items ri1
JOIN Reservations r1 ON ri1.reservation_id = r1.reservation_id
JOIN Reservation_Items ri2 ON ri1.equipment_id = ri2.equipment_id
JOIN Reservations r2 ON ri2.reservation_id = r2.reservation_id
WHERE ri1.reservation_id = @reservation_to_confirm
  AND r2.status = 'confirmed'
  AND r2.reservation_id != @reservation_to_confirm
  AND r1.expected_start_time < r2.expected_end_time
  AND r1.expected_end_time > r2.expected_start_time;

-- Step 3: Check for conflicts with active loans
SELECT COUNT(*) INTO @loan_conflict_count
FROM Reservation_Items ri
JOIN Reservations r ON ri.reservation_id = r.reservation_id
JOIN Loan_Items li ON ri.equipment_id = li.equipment_id
WHERE ri.reservation_id = @reservation_to_confirm
  AND li.return_time IS NULL
  AND li.checkout_time < r.expected_end_time
  AND COALESCE(li.due_time, DATE_ADD(li.checkout_time, INTERVAL 7 DAY)) > r.expected_start_time;

-- Step 4: If no conflicts, confirm reservation
-- Using conditional UPDATE instead of IF statement
UPDATE Reservations 
SET status = 'confirmed'
WHERE reservation_id = @reservation_to_confirm
  AND @conflict_count = 0 
  AND @loan_conflict_count = 0;

-- Check result
SET @update_success = ROW_COUNT();

SELECT 
    CASE 
        WHEN @update_success > 0 THEN 'Reservation confirmed successfully'
        ELSE 'Reservation conflicts detected, cannot confirm'
    END AS result,
    @conflict_count AS reservation_conflicts,
    @loan_conflict_count AS loan_conflicts;

-- Commit or rollback based on result
COMMIT;

-- ============================================================================
-- Transaction 5: Bulk Equipment Status Update
-- Purpose: Update status of multiple equipment atomically
-- ============================================================================

-- Temporarily disable safe update mode for bulk operations
SET SQL_SAFE_UPDATES = 0;

START TRANSACTION;

-- Mark all unreturned loan items' equipment as 'in_use'
UPDATE Equipment e
JOIN Loan_Items li ON e.equipment_id = li.equipment_id
SET e.status = 'in_use'
WHERE li.return_time IS NULL
  AND e.status != 'in_use';

-- Mark all equipment in active repairs as 'under_repair'
UPDATE Equipment e
JOIN Repair_Periods rp ON e.equipment_id = rp.equipment_id
SET e.status = 'under_repair'
WHERE rp.end_time IS NULL
  AND e.status != 'under_repair';

-- Mark available equipment that's not in use or under repair
UPDATE Equipment e
SET e.status = 'available'
WHERE e.equipment_id NOT IN (
    SELECT equipment_id FROM Loan_Items WHERE return_time IS NULL
)
AND e.equipment_id NOT IN (
    SELECT equipment_id FROM Repair_Periods WHERE end_time IS NULL
)
AND e.status NOT IN ('available', 'retired');

COMMIT;

-- Re-enable safe update mode
SET SQL_SAFE_UPDATES = 1;

-- ============================================================================
-- PART 4: SAVEPOINTS FOR PARTIAL ROLLBACK
-- ============================================================================
START TRANSACTION;

-- Create a loan
INSERT INTO Loans (person_id, loan_date, notes) 
VALUES (3, NOW(), 'Testing savepoints');
SET @savepoint_loan_id = LAST_INSERT_ID();

SAVEPOINT after_loan_creation;

-- Add first item
INSERT INTO Loan_Items (loan_id, equipment_id, checkout_time, due_time, condition_at_checkout)
VALUES (@savepoint_loan_id, 5, NOW(), DATE_ADD(NOW(), INTERVAL 4 DAY), 'Good');

SAVEPOINT after_first_item;

-- Try to add second item (might fail if equipment unavailable)
-- If this fails, we can rollback to after_first_item
INSERT INTO Loan_Items (loan_id, equipment_id, checkout_time, due_time, condition_at_checkout)
VALUES (@savepoint_loan_id, 6, NOW(), DATE_ADD(NOW(), INTERVAL 4 DAY), 'Good');

-- If we want to undo just the second item:
-- ROLLBACK TO SAVEPOINT after_first_item;

-- Or commit everything
COMMIT;

-- ============================================================================
-- PART 5: DEADLOCK DEMONSTRATION AND PREVENTION
-- ============================================================================
-- Deadlock occurs when two transactions wait for each other's locks
-- ============================================================================

-- SESSION 1: Deadlock scenario
-- START TRANSACTION;
-- UPDATE Equipment SET status = 'available' WHERE equipment_id = 1;
-- -- (waiting for user action)
-- UPDATE Equipment SET status = 'available' WHERE equipment_id = 2;
-- COMMIT;

-- SESSION 2: Deadlock scenario (run simultaneously with Session 1)
-- START TRANSACTION;
-- UPDATE Equipment SET status = 'available' WHERE equipment_id = 2;
-- -- (waiting for user action)
-- UPDATE Equipment SET status = 'available' WHERE equipment_id = 1;  -- DEADLOCK HERE!
-- COMMIT;

-- Prevention: Always access resources in the same order
-- Both sessions should lock equipment_id 1 first, then equipment_id 2

-- ============================================================================
-- PART 6: TRANSACTION PERFORMANCE ANALYSIS
-- ============================================================================

-- Enable profiling
SET profiling = 1;

-- Transaction with poor performance (without proper indexing)
START TRANSACTION;
SELECT * FROM Loan_Items li
JOIN Loans l ON li.loan_id = l.loan_id
WHERE l.loan_date > '2026-01-01'
  AND li.return_time IS NULL;
COMMIT;

-- View profiling results
SHOW PROFILES;

-- Analyze query performance
EXPLAIN SELECT * FROM Loan_Items li
JOIN Loans l ON li.loan_id = l.loan_id
WHERE l.loan_date > '2026-01-01'
  AND li.return_time IS NULL;

-- ============================================================================
-- SUMMARY OF CONCURRENCY CONTROL BEST PRACTICES
-- ============================================================================
/*
1. ALWAYS use transactions for multi-step operations
2. Use SELECT ... FOR UPDATE when you need to read-then-modify
3. Keep transactions as SHORT as possible
4. Access resources in CONSISTENT ORDER to avoid deadlocks
5. Use appropriate ISOLATION LEVEL for your use case
6. Handle DEADLOCK exceptions in application code (retry logic)
7. Use SAVEPOINTS for complex transactions with partial rollback needs
8. Monitor LOCK WAIT timeouts and adjust if needed
9. Avoid LONG-RUNNING transactions that hold locks
10. Use OPTIMISTIC locking (version numbers) when appropriate
*/

-- ============================================================================
-- End of Transactions File
-- ============================================================================
