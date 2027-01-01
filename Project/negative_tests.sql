-- ============================================================================
-- Equipment Management System - Negative Tests
-- ============================================================================
-- Purpose: Validate that business rules and constraints are enforced
-- These tests should FAIL or be REJECTED by the database
-- Expected behavior is documented for each test
-- ============================================================================
-- IMPORTANT NOTES:
-- - All tests in this file are DESIGNED TO FAIL
-- - If a test succeeds (no error), there's a problem with constraints
-- - Some tests may show warnings before the actual error - this is normal
-- - Run this file AFTER schema.sql and seed.sql
-- - The database should remain consistent after all failed operations
-- ============================================================================

USE equipment_management;

-- ============================================================================
-- TEST 1: Payment Exceeding Fine Amount
-- Business Rule: Total payments cannot exceed fine amount
-- Expected: INSERT should fail with error from trigger
-- ============================================================================
SELECT '=== TEST 1: Payment Exceeding Fine Amount ===' AS test_name;

-- Get an existing fine (or skip if none exist)
SELECT COUNT(*) INTO @fine_count FROM Fines;

-- Only run this test if fines exist
SELECT 
    f.fine_id,
    f.fine_amount,
    COALESCE(SUM(p.payment_amount), 0) AS total_paid,
    f.fine_amount - COALESCE(SUM(p.payment_amount), 0) AS remaining
FROM Fines f
LEFT JOIN Payments p ON f.fine_id = p.fine_id
WHERE @fine_count > 0
GROUP BY f.fine_id, f.fine_amount
LIMIT 1;

-- Get the first fine_id for testing
SELECT fine_id INTO @test_fine_id FROM Fines LIMIT 1;

-- Try to pay more than fine amount (should FAIL)
INSERT INTO Payments (fine_id, payment_amount, payment_date, payment_method)
SELECT @test_fine_id, 999999.00, NOW(), 'Cash'
WHERE @fine_count > 0;

-- Expected Result: Error message "Total payments cannot exceed fine amount"
-- Status: SHOULD FAIL

SELECT CASE 
    WHEN @fine_count > 0 THEN 'TEST 1 Expected: INSERT REJECTED - Payment exceeds fine amount'
    ELSE 'TEST 1 SKIPPED - No fines exist in database'
END AS expected_result;

-- ============================================================================
-- TEST 2: Return Time Before Checkout Time
-- Business Rule: Return time cannot be before checkout time
-- Expected: UPDATE should fail with CHECK constraint violation
-- ============================================================================
SELECT '=== TEST 2: Return Time Before Checkout Time ===' AS test_name;

-- Get an actual loan item from the database
SELECT 
    loan_item_id, 
    checkout_time, 
    return_time 
INTO @test_loan_item, @test_checkout, @test_return
FROM Loan_Items 
WHERE return_time IS NOT NULL
LIMIT 1;

-- Try to set return time before checkout time (should FAIL)
UPDATE Loan_Items
SET return_time = DATE_SUB(checkout_time, INTERVAL 1 HOUR)
WHERE loan_item_id = @test_loan_item;

-- Expected Result: Error - CHECK constraint 'chk_loanitem_return_after_checkout' failed
-- Status: SHOULD FAIL

SELECT 'TEST 2 Expected: UPDATE REJECTED - Return time before checkout time' AS expected_result;

-- Restore original return time
UPDATE Loan_Items
SET return_time = @test_return
WHERE loan_item_id = @test_loan_item;

-- ============================================================================
-- TEST 3: Overlapping Confirmed Reservations
-- Business Rule: Two confirmed reservations for same equipment cannot overlap
-- Expected: INSERT/UPDATE should fail due to trigger
-- ============================================================================
SELECT '=== TEST 3: Overlapping Confirmed Reservations ===' AS test_name;

-- Create a test reservation (pending first, then confirm)
INSERT INTO Reservations (person_id, reservation_date, expected_start_time, expected_end_time, status)
VALUES (1, NOW(), '2026-12-10 09:00:00', '2026-12-12 17:00:00', 'pending');

SET @test_reservation_1 = LAST_INSERT_ID();

INSERT INTO Reservation_Items (reservation_id, equipment_id)
VALUES (@test_reservation_1, 50);  -- Using equipment that exists

-- Confirm the first reservation
UPDATE Reservations 
SET status = 'confirmed' 
WHERE reservation_id = @test_reservation_1;

-- Create second overlapping reservation (pending)
INSERT INTO Reservations (person_id, reservation_date, expected_start_time, expected_end_time, status)
VALUES (2, NOW(), '2026-12-11 10:00:00', '2026-12-13 16:00:00', 'pending');

SET @test_reservation_2 = LAST_INSERT_ID();

INSERT INTO Reservation_Items (reservation_id, equipment_id)
VALUES (@test_reservation_2, 50);  -- Same equipment

-- Try to confirm the second reservation with overlapping time (should FAIL)
UPDATE Reservations 
SET status = 'confirmed' 
WHERE reservation_id = @test_reservation_2;

-- Expected Result: Error - "Cannot confirm reservation: time overlap detected"
-- Status: SHOULD FAIL

SELECT 'TEST 3 Expected: UPDATE REJECTED - Overlapping reservations detected' AS expected_result;

-- Cleanup
DELETE FROM Reservation_Items WHERE reservation_id IN (@test_reservation_1, @test_reservation_2);
DELETE FROM Reservations WHERE reservation_id IN (@test_reservation_1, @test_reservation_2);

-- ============================================================================
-- TEST 4: Reply to Note from Different Loan
-- Business Rule: Reply note must belong to same loan as parent note
-- Expected: INSERT should fail with trigger error
-- ============================================================================
SELECT '=== TEST 4: Reply to Note from Different Loan ===' AS test_name;

-- Get two different loans
SELECT loan_id INTO @loan_a FROM Loans ORDER BY loan_id ASC LIMIT 1;
SELECT loan_id INTO @loan_b FROM Loans WHERE loan_id != @loan_a ORDER BY loan_id DESC LIMIT 1;

-- Create a note in loan A
INSERT INTO Notes (loan_id, parent_note_id, author_person_id, note_text, created_at)
VALUES (@loan_a, NULL, 1, 'Test note in loan A', NOW());

SET @note_in_loan_a = LAST_INSERT_ID();

-- Try to reply to loan A's note from loan B (should FAIL)
INSERT INTO Notes (loan_id, parent_note_id, author_person_id, note_text, created_at)
VALUES (@loan_b, @note_in_loan_a, 2, 'Reply from wrong loan', NOW());

-- Expected Result: Error - "Reply note must belong to same loan as parent note"
-- Status: SHOULD FAIL

SELECT 'TEST 4 Expected: INSERT REJECTED - Reply note in different loan than parent' AS expected_result;

-- Cleanup
DELETE FROM Notes WHERE note_id = @note_in_loan_a;

-- ============================================================================
-- TEST 5: Invalid Equipment Code Format
-- Business Rule: Equipment code must match format EQ-42-NNN
-- Expected: INSERT should fail with CHECK constraint or REGEXP validation
-- ============================================================================
SELECT '=== TEST 5: Invalid Equipment Code Format ===' AS test_name;

-- Try various invalid formats (should ALL FAIL)

-- Test 5a: Wrong prefix
INSERT INTO Equipment (equipment_code, equipment_name, model, category_id, faculty_id, status)
VALUES ('XX-42-001', 'Invalid Equipment 1', 'Model X', 1, 1, 'available');

SELECT 'TEST 5a Expected: INSERT REJECTED - Wrong prefix' AS expected_result;

-- Test 5b: Wrong D value
INSERT INTO Equipment (equipment_code, equipment_name, model, category_id, faculty_id, status)
VALUES ('EQ-99-001', 'Invalid Equipment 2', 'Model Y', 1, 1, 'available');

SELECT 'TEST 5b Expected: INSERT REJECTED - Wrong D value (should be 42)' AS expected_result;

-- Test 5c: Wrong number format (not 3 digits)
INSERT INTO Equipment (equipment_code, equipment_name, model, category_id, faculty_id, status)
VALUES ('EQ-42-12', 'Invalid Equipment 3', 'Model Z', 1, 1, 'available');

SELECT 'TEST 5c Expected: INSERT REJECTED - Number not 3 digits' AS expected_result;

-- Test 5d: Non-numeric suffix
INSERT INTO Equipment (equipment_code, equipment_name, model, category_id, faculty_id, status)
VALUES ('EQ-42-ABC', 'Invalid Equipment 4', 'Model W', 1, 1, 'available');

SELECT 'TEST 5d Expected: INSERT REJECTED - Non-numeric suffix' AS expected_result;

-- Expected Result: All INSERT statements should fail
-- Status: SHOULD FAIL

-- ============================================================================
-- TEST 6: Duplicate Equipment Code
-- Business Rule: Equipment code must be unique
-- Expected: INSERT should fail with UNIQUE constraint violation
-- ============================================================================
SELECT '=== TEST 6: Duplicate Equipment Code ===' AS test_name;

-- Get an existing equipment code
SELECT equipment_code INTO @existing_code FROM Equipment LIMIT 1;

-- Try to insert equipment with duplicate code (should FAIL)
INSERT INTO Equipment (equipment_code, equipment_name, model, category_id, faculty_id, status, purchase_date)
VALUES (@existing_code, 'Duplicate Equipment', 'Test Model', 1, 1, 'available', '2026-01-01');

-- Expected Result: Error - Duplicate entry for key 'equipment_code'
-- Status: SHOULD FAIL

SELECT 'TEST 6 Expected: INSERT REJECTED - Duplicate equipment code' AS expected_result;

-- ============================================================================
-- TEST 7: Duplicate National Code
-- Business Rule: National code must be unique per person
-- Expected: INSERT should fail with UNIQUE constraint violation
-- ============================================================================
SELECT '=== TEST 7: Duplicate National Code ===' AS test_name;

-- Get an existing national code
SELECT national_code INTO @existing_national_code FROM People LIMIT 1;

-- Try to insert person with duplicate national code (should FAIL)
INSERT INTO People (national_code, first_name, last_name, email, phone, person_type)
VALUES (@existing_national_code, 'Test', 'Person', 'test@test.com', '09999999999', 'student');

-- Expected Result: Error - Duplicate entry for key 'national_code'
-- Status: SHOULD FAIL

SELECT 'TEST 7 Expected: INSERT REJECTED - Duplicate national code' AS expected_result;

-- ============================================================================
-- TEST 8: Negative Fine Amount
-- Business Rule: Fine amount must be non-negative
-- Expected: INSERT should fail with CHECK constraint violation
-- ============================================================================
SELECT '=== TEST 8: Negative Fine Amount ===' AS test_name;

-- Try to create fine with negative amount (should FAIL)
INSERT INTO Fines (loan_item_id, person_id, fine_amount, fine_date, days_late, status)
VALUES (1, 1, -5000.00, '2026-01-01', 1, 'pending');

-- Expected Result: Error - CHECK constraint 'chk_fine_amount_positive' failed
-- Status: SHOULD FAIL

SELECT 'TEST 8 Expected: INSERT REJECTED - Negative fine amount' AS expected_result;

-- ============================================================================
-- TEST 9: Zero or Negative Days Late
-- Business Rule: Days late must be positive for a fine to exist
-- Expected: INSERT should fail with CHECK constraint violation
-- ============================================================================
SELECT '=== TEST 9: Zero or Negative Days Late ===' AS test_name;

-- Try to create fine with zero days late (should FAIL)
INSERT INTO Fines (loan_item_id, person_id, fine_amount, fine_date, days_late, status)
VALUES (2, 1, 5000.00, '2026-01-01', 0, 'pending');

-- Expected Result: Error - CHECK constraint 'chk_days_late_positive' failed
-- Status: SHOULD FAIL

SELECT 'TEST 9a Expected: INSERT REJECTED - Zero days late' AS expected_result;

-- Try to create fine with negative days late (should FAIL)
INSERT INTO Fines (loan_item_id, person_id, fine_amount, fine_date, days_late, status)
VALUES (3, 1, 5000.00, '2026-01-01', -1, 'pending');

-- Expected Result: Error - CHECK constraint 'chk_days_late_positive' failed
-- Status: SHOULD FAIL

SELECT 'TEST 9b Expected: INSERT REJECTED - Negative days late' AS expected_result;

-- ============================================================================
-- TEST 10: Reservation End Time Before Start Time
-- Business Rule: End time must be after start time
-- Expected: INSERT should fail with CHECK constraint violation
-- ============================================================================
SELECT '=== TEST 10: Reservation End Time Before Start Time ===' AS test_name;

-- Try to create reservation with end before start (should FAIL)
INSERT INTO Reservations (person_id, reservation_date, expected_start_time, expected_end_time, status)
VALUES (1, NOW(), '2026-12-20 17:00:00', '2026-12-20 09:00:00', 'pending');

-- Expected Result: Error - CHECK constraint 'chk_reservation_time_order' failed
-- Status: SHOULD FAIL

SELECT 'TEST 10 Expected: INSERT REJECTED - End time before start time' AS expected_result;

-- ============================================================================
-- TEST 11: Multiple Fines for Same Loan Item
-- Business Rule: One fine per loan item (UNIQUE constraint)
-- Expected: INSERT should fail with UNIQUE constraint violation
-- ============================================================================
SELECT '=== TEST 11: Multiple Fines for Same Loan Item ===' AS test_name;

-- Check if any fines exist, if not create one for testing
SET @test_fine_exists = (SELECT COUNT(*) FROM Fines);

-- Get or create a fined loan item
SELECT COALESCE(
    (SELECT loan_item_id FROM Fines LIMIT 1),
    (SELECT loan_item_id FROM Loan_Items WHERE return_time IS NOT NULL LIMIT 1)
) INTO @fined_item;

SELECT COALESCE(
    (SELECT person_id FROM Fines LIMIT 1),
    (SELECT l.person_id FROM Loans l JOIN Loan_Items li ON l.loan_id = li.loan_id WHERE li.loan_item_id = @fined_item LIMIT 1)
) INTO @fined_person;

-- If no fine exists for this item, create one
INSERT IGNORE INTO Fines (loan_item_id, person_id, fine_amount, fine_date, days_late, status)
SELECT @fined_item, @fined_person, 5000.00, NOW(), 1, 'pending'
WHERE NOT EXISTS (SELECT 1 FROM Fines WHERE loan_item_id = @fined_item);

-- Now try to create another fine for same loan item (should FAIL)
INSERT INTO Fines (loan_item_id, person_id, fine_amount, fine_date, days_late, status)
VALUES (@fined_item, @fined_person, 10000.00, NOW(), 2, 'pending');

-- Expected Result: Error - Duplicate entry for key 'loan_item_id' (UNIQUE constraint)
-- Status: SHOULD FAIL

SELECT 'TEST 11 Expected: INSERT REJECTED - Multiple fines for same loan item' AS expected_result;

-- ============================================================================
-- TEST 12: Same Equipment in Same Reservation Twice
-- Business Rule: Same equipment cannot be in same reservation twice
-- Expected: INSERT should fail with UNIQUE constraint violation
-- ============================================================================
SELECT '=== TEST 12: Duplicate Equipment in Same Reservation ===' AS test_name;

-- Create test reservation
INSERT INTO Reservations (person_id, reservation_date, expected_start_time, expected_end_time, status)
VALUES (1, NOW(), '2026-12-15 09:00:00', '2026-12-17 17:00:00', 'pending');

SET @test_reservation_dup = LAST_INSERT_ID();

-- Add equipment once
INSERT INTO Reservation_Items (reservation_id, equipment_id)
VALUES (@test_reservation_dup, 55);

-- Try to add same equipment again (should FAIL)
INSERT INTO Reservation_Items (reservation_id, equipment_id)
VALUES (@test_reservation_dup, 55);

-- Expected Result: Error - Duplicate entry for key 'uk_reservation_equipment'
-- Status: SHOULD FAIL

SELECT 'TEST 12 Expected: INSERT REJECTED - Duplicate equipment in reservation' AS expected_result;

-- Cleanup
DELETE FROM Reservation_Items WHERE reservation_id = @test_reservation_dup;
DELETE FROM Reservations WHERE reservation_id = @test_reservation_dup;

-- ============================================================================
-- TEST 13: Negative Payment Amount
-- Business Rule: Payment amount must be positive
-- Expected: INSERT should fail with CHECK constraint violation
-- ============================================================================
SELECT '=== TEST 13: Negative Payment Amount ===' AS test_name;

-- Try to create payment with negative amount (should FAIL)
INSERT INTO Payments (fine_id, payment_amount, payment_date, payment_method)
VALUES (1, -1000.00, NOW(), 'Cash');

-- Expected Result: Error - CHECK constraint 'chk_payment_amount_positive' failed
-- Status: SHOULD FAIL

SELECT 'TEST 13 Expected: INSERT REJECTED - Negative payment amount' AS expected_result;

-- ============================================================================
-- TEST 14: Due Time Before Checkout Time
-- Business Rule: Due time must be after checkout time
-- Expected: INSERT should fail with CHECK constraint violation
-- ============================================================================
SELECT '=== TEST 14: Due Time Before Checkout Time ===' AS test_name;

-- Create a test loan
INSERT INTO Loans (person_id, loan_date, notes)
VALUES (1, NOW(), 'Test loan for negative test');

SET @test_loan_negative = LAST_INSERT_ID();

-- Try to create loan item with due time before checkout (should FAIL)
INSERT INTO Loan_Items (loan_id, equipment_id, checkout_time, due_time, condition_at_checkout)
VALUES (@test_loan_negative, 60, '2026-12-10 10:00:00', '2026-12-10 09:00:00', 'Good');

-- Expected Result: Error - CHECK constraint 'chk_loanitem_due_after_checkout' failed
-- Status: SHOULD FAIL

SELECT 'TEST 14 Expected: INSERT REJECTED - Due time before checkout time' AS expected_result;

-- Cleanup
DELETE FROM Loans WHERE loan_id = @test_loan_negative;

-- ============================================================================
-- TEST 15: Repair End Time Before Start Time
-- Business Rule: Repair end time must be after start time
-- Expected: INSERT should fail with CHECK constraint violation
-- ============================================================================
SELECT '=== TEST 15: Repair End Time Before Start Time ===' AS test_name;

-- Try to create repair period with end before start (should FAIL)
INSERT INTO Repair_Periods (equipment_id, start_time, end_time, description, cost)
VALUES (60, '2026-12-15 10:00:00', '2026-12-15 09:00:00', 'Invalid repair', 5000.00);

-- Expected Result: Error - CHECK constraint 'chk_repair_time_order' failed
-- Status: SHOULD FAIL

SELECT 'TEST 15 Expected: INSERT REJECTED - Repair end time before start time' AS expected_result;

-- ============================================================================
-- SUMMARY OF NEGATIVE TESTS
-- ============================================================================
SELECT '
=============================================================================
NEGATIVE TESTS SUMMARY
=============================================================================

All the above tests are EXPECTED TO FAIL. This demonstrates that:

1. ✓ Payment constraints prevent overpayment
2. ✓ Time ordering constraints are enforced (checkout < return, start < end)
3. ✓ Reservation overlap prevention works
4. ✓ Note hierarchy integrity is maintained
5. ✓ Equipment code format validation works
6. ✓ Unique constraints prevent duplicates (codes, national codes, fines)
7. ✓ Positive value constraints work (amounts, days late)
8. ✓ One-to-one constraints work (one fine per loan item)
9. ✓ Referential integrity is maintained

If any test SUCCEEDS (inserts invalid data), there is a problem with 
the constraint implementation that needs to be fixed.

Expected Behavior:
- All INSERT/UPDATE statements should be REJECTED
- Appropriate error messages should be displayed
- Database should remain in consistent state after each failed operation

=============================================================================
' AS summary;

-- ============================================================================
-- VERIFICATION: Check that database is still in consistent state
-- ============================================================================
SELECT 'Verification: Checking database consistency after negative tests' AS verification;

-- Check for any invalid equipment codes
SELECT 
    equipment_code,
    CASE 
        WHEN equipment_code REGEXP '^EQ-42-[0-9]{3}$' THEN 'Valid'
        ELSE 'INVALID - Should not exist!'
    END AS code_validation
FROM Equipment
WHERE equipment_code NOT REGEXP '^EQ-42-[0-9]{3}$';

-- Should return 0 rows (no invalid codes)

-- Check for any negative fine amounts
SELECT 
    fine_id,
    fine_amount,
    'INVALID - Should not exist!' AS error
FROM Fines
WHERE fine_amount < 0;

-- Should return 0 rows

-- Check for any negative payment amounts
SELECT 
    payment_id,
    payment_amount,
    'INVALID - Should not exist!' AS error
FROM Payments
WHERE payment_amount <= 0;

-- Should return 0 rows

-- Check for overpayments
SELECT 
    f.fine_id,
    f.fine_amount,
    COALESCE(SUM(p.payment_amount), 0) AS total_paid,
    CASE 
        WHEN COALESCE(SUM(p.payment_amount), 0) > f.fine_amount 
        THEN 'OVERPAID - Should not happen!'
        ELSE 'OK'
    END AS payment_status
FROM Fines f
LEFT JOIN Payments p ON f.fine_id = p.fine_id
GROUP BY f.fine_id, f.fine_amount
HAVING total_paid > f.fine_amount;

-- Should return 0 rows

-- Check for return times before checkout times
SELECT 
    loan_item_id,
    checkout_time,
    return_time,
    'INVALID - Return before checkout!' AS error
FROM Loan_Items
WHERE return_time IS NOT NULL
  AND return_time < checkout_time;

-- Should return 0 rows

SELECT '
=============================================================================
If all verification queries return 0 rows, the negative tests worked correctly.
The database constraints are properly enforcing all business rules.
=============================================================================
' AS final_message;

-- ============================================================================
-- End of Negative Tests
-- ============================================================================
