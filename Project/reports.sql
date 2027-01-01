-- ============================================================================
-- Equipment Management System - Reports
-- ============================================================================
-- Base time T = 2026-12-02 04:00:00
-- Daily fine = 5000 Toman
-- Standard loan period = 4 days
-- ============================================================================

USE equipment_management;

-- ============================================================================
-- Report 1: List of equipment with faculty and category
-- Purpose: Show all equipment with their faculty and category information
-- ============================================================================
SELECT 
    e.equipment_id,
    e.equipment_code,
    e.equipment_name,
    e.model,
    e.status,
    e.purchase_date,
    f.faculty_name,
    f.location AS faculty_location,
    c.category_name,
    c.description AS category_description
FROM Equipment e
JOIN Faculties f ON e.faculty_id = f.faculty_id
JOIN Equipment_Categories c ON e.category_id = c.category_id
ORDER BY f.faculty_name, c.category_name, e.equipment_name;

-- ============================================================================
-- Report 2: All people with their loans (preserving people without loans)
-- Purpose: Show all people including those who never borrowed equipment
-- Using: LEFT JOIN to preserve people without loans
-- ============================================================================
SELECT 
    p.person_id,
    p.national_code,
    CONCAT(p.first_name, ' ', p.last_name) AS full_name,
    p.email,
    p.person_type,
    l.loan_id,
    l.loan_date,
    l.notes AS loan_notes,
    COUNT(DISTINCT li.loan_item_id) AS items_in_loan
FROM People p
LEFT JOIN Loans l ON p.person_id = l.person_id
LEFT JOIN Loan_Items li ON l.loan_id = li.loan_id
GROUP BY p.person_id, p.national_code, p.first_name, p.last_name, 
         p.email, p.person_type, l.loan_id, l.loan_date, l.notes
ORDER BY p.last_name, p.first_name, l.loan_date DESC;

-- ============================================================================
-- Report 3: People who have never borrowed any equipment
-- Purpose: Identify people without any loan history
-- Using: LEFT JOIN with NULL check or NOT EXISTS
-- ============================================================================
SELECT 
    p.person_id,
    p.national_code,
    CONCAT(p.first_name, ' ', p.last_name) AS full_name,
    p.email,
    p.phone,
    p.person_type,
    p.created_at AS registration_date
FROM People p
WHERE NOT EXISTS (
    SELECT 1 
    FROM Loans l 
    WHERE l.person_id = p.person_id
)
ORDER BY p.person_type, p.last_name, p.first_name;

-- ============================================================================
-- Report 4: Equipment that has never been borrowed
-- Purpose: Identify unused equipment
-- Using: LEFT JOIN with NULL check on loan items
-- ============================================================================
SELECT 
    e.equipment_id,
    e.equipment_code,
    e.equipment_name,
    e.model,
    e.status,
    f.faculty_name,
    c.category_name,
    e.purchase_date,
    DATEDIFF(CURRENT_DATE, e.purchase_date) AS days_since_purchase
FROM Equipment e
JOIN Faculties f ON e.faculty_id = f.faculty_id
JOIN Equipment_Categories c ON e.category_id = c.category_id
WHERE NOT EXISTS (
    SELECT 1 
    FROM Loan_Items li 
    WHERE li.equipment_id = e.equipment_id
)
ORDER BY e.purchase_date DESC, e.equipment_name;

-- ============================================================================
-- Report 5: Items currently in possession at time T (2026-12-02 04:00:00)
-- Purpose: Show all loan items that are checked out but not returned at T
-- ============================================================================
SELECT 
    li.loan_item_id,
    li.loan_id,
    l.person_id,
    CONCAT(p.first_name, ' ', p.last_name) AS borrower_name,
    p.person_type,
    e.equipment_id,
    e.equipment_code,
    e.equipment_name,
    li.checkout_time,
    li.due_time,
    DATEDIFF('2026-12-02 04:00:00', li.checkout_time) AS days_in_possession
FROM Loan_Items li
JOIN Loans l ON li.loan_id = l.loan_id
JOIN People p ON l.person_id = p.person_id
JOIN Equipment e ON li.equipment_id = e.equipment_id
WHERE li.return_time IS NULL
  AND li.checkout_time <= '2026-12-02 04:00:00'
ORDER BY li.checkout_time, borrower_name;

-- ============================================================================
-- Report 6: Unreturned items that are overdue at time T
-- Purpose: Show items not returned and past due date at T
-- ============================================================================
SELECT 
    li.loan_item_id,
    li.loan_id,
    l.person_id,
    CONCAT(p.first_name, ' ', p.last_name) AS borrower_name,
    p.email,
    p.phone,
    e.equipment_id,
    e.equipment_code,
    e.equipment_name,
    li.checkout_time,
    li.due_time,
    DATEDIFF('2026-12-02 04:00:00', li.due_time) AS days_overdue,
    CEILING(DATEDIFF('2026-12-02 04:00:00', li.due_time)) * 5000 AS estimated_fine
FROM Loan_Items li
JOIN Loans l ON li.loan_id = l.loan_id
JOIN People p ON l.person_id = p.person_id
JOIN Equipment e ON li.equipment_id = e.equipment_id
WHERE li.return_time IS NULL
  AND li.due_time < '2026-12-02 04:00:00'
ORDER BY days_overdue DESC, borrower_name;

-- ============================================================================
-- Report 7: Calculate fines for late-returned items based on actual delay
-- Purpose: Calculate fine amounts for items returned late
-- Note: Partial day counts as full day, using CEILING function
-- ============================================================================
SELECT 
    li.loan_item_id,
    li.loan_id,
    l.person_id,
    CONCAT(p.first_name, ' ', p.last_name) AS borrower_name,
    e.equipment_code,
    e.equipment_name,
    li.checkout_time,
    li.due_time,
    li.return_time,
    CEILING(TIMESTAMPDIFF(SECOND, li.due_time, li.return_time) / 86400) AS days_late,
    CEILING(TIMESTAMPDIFF(SECOND, li.due_time, li.return_time) / 86400) * 5000 AS calculated_fine,
    f.fine_amount AS recorded_fine,
    CASE 
        WHEN f.fine_id IS NULL THEN 'No Fine Recorded'
        WHEN ABS(f.fine_amount - (CEILING(TIMESTAMPDIFF(SECOND, li.due_time, li.return_time) / 86400) * 5000)) < 0.01 
        THEN 'Correct'
        ELSE 'Mismatch'
    END AS fine_validation
FROM Loan_Items li
JOIN Loans l ON li.loan_id = l.loan_id
JOIN People p ON l.person_id = p.person_id
JOIN Equipment e ON li.equipment_id = e.equipment_id
LEFT JOIN Fines f ON li.loan_item_id = f.loan_item_id
WHERE li.return_time IS NOT NULL
  AND li.return_time > li.due_time
ORDER BY days_late DESC, borrower_name;

-- ============================================================================
-- Report 8: Outstanding debt per person with installment payments considered
-- Purpose: Calculate remaining debt after partial payments
-- Note: Proper aggregation to avoid double-counting fine amounts
-- ============================================================================
SELECT 
    p.person_id,
    p.national_code,
    CONCAT(p.first_name, ' ', p.last_name) AS full_name,
    p.email,
    p.phone,
    COUNT(DISTINCT f.fine_id) AS total_fines,
    COALESCE(SUM(f.fine_amount), 0) AS total_fine_amount,
    COALESCE(SUM(payment_totals.total_paid), 0) AS total_paid,
    COALESCE(SUM(f.fine_amount), 0) - COALESCE(SUM(payment_totals.total_paid), 0) AS outstanding_debt
FROM People p
LEFT JOIN Fines f ON p.person_id = f.person_id
LEFT JOIN (
    SELECT 
        fine_id,
        SUM(payment_amount) AS total_paid
    FROM Payments
    GROUP BY fine_id
) payment_totals ON f.fine_id = payment_totals.fine_id
GROUP BY p.person_id, p.national_code, p.first_name, p.last_name, p.email, p.phone
HAVING outstanding_debt > 0
ORDER BY outstanding_debt DESC, full_name;

-- ============================================================================
-- Report 9: Number of loans and loan items per month
-- Purpose: Show loan activity trends by month
-- ============================================================================
SELECT 
    DATE_FORMAT(l.loan_date, '%Y-%m') AS loan_month,
    YEAR(l.loan_date) AS year,
    MONTH(l.loan_date) AS month,
    MONTHNAME(l.loan_date) AS month_name,
    COUNT(DISTINCT l.loan_id) AS number_of_loans,
    COUNT(li.loan_item_id) AS number_of_items_loaned
FROM Loans l
LEFT JOIN Loan_Items li ON l.loan_id = li.loan_id
GROUP BY DATE_FORMAT(l.loan_date, '%Y-%m'), YEAR(l.loan_date), 
         MONTH(l.loan_date), MONTHNAME(l.loan_date)
ORDER BY year DESC, month DESC;

-- ============================================================================
-- Report 10: Top 3 most requested equipment per faculty
-- Purpose: Identify popular equipment in each faculty based on loan frequency
-- Note: Handling tied ranks - all items with same rank shown
-- ============================================================================
SELECT 
    faculty_name,
    equipment_code,
    equipment_name,
    loan_count,
    equipment_rank
FROM (
    SELECT 
        f.faculty_name,
        e.equipment_code,
        e.equipment_name,
        COUNT(li.loan_item_id) AS loan_count,
        DENSE_RANK() OVER (PARTITION BY f.faculty_id ORDER BY COUNT(li.loan_item_id) DESC) AS equipment_rank
    FROM Equipment e
    JOIN Faculties f ON e.faculty_id = f.faculty_id
    LEFT JOIN Loan_Items li ON e.equipment_id = li.equipment_id
    GROUP BY f.faculty_id, f.faculty_name, e.equipment_id, e.equipment_code, e.equipment_name
) ranked_equipment
WHERE equipment_rank <= 3
ORDER BY faculty_name, equipment_rank, loan_count DESC, equipment_name;

-- ============================================================================
-- Report 11: Total usage duration per equipment up to time T
-- Purpose: Calculate how long each equipment has been used in total
-- Note: For unreturned items, calculate up to T
-- ============================================================================
SELECT 
    e.equipment_id,
    e.equipment_code,
    e.equipment_name,
    f.faculty_name,
    c.category_name,
    COUNT(li.loan_item_id) AS times_borrowed,
    SUM(
        CASE 
            WHEN li.return_time IS NOT NULL THEN 
                TIMESTAMPDIFF(HOUR, li.checkout_time, li.return_time)
            WHEN li.checkout_time <= '2026-12-02 04:00:00' THEN 
                TIMESTAMPDIFF(HOUR, li.checkout_time, '2026-12-02 04:00:00')
            ELSE 0
        END
    ) AS total_hours_used,
    ROUND(SUM(
        CASE 
            WHEN li.return_time IS NOT NULL THEN 
                TIMESTAMPDIFF(HOUR, li.checkout_time, li.return_time)
            WHEN li.checkout_time <= '2026-12-02 04:00:00' THEN 
                TIMESTAMPDIFF(HOUR, li.checkout_time, '2026-12-02 04:00:00')
            ELSE 0
        END
    ) / 24.0, 2) AS total_days_used
FROM Equipment e
JOIN Faculties f ON e.faculty_id = f.faculty_id
JOIN Equipment_Categories c ON e.category_id = c.category_id
LEFT JOIN Loan_Items li ON e.equipment_id = li.equipment_id
GROUP BY e.equipment_id, e.equipment_code, e.equipment_name, 
         f.faculty_name, c.category_name
ORDER BY total_hours_used DESC, times_borrowed DESC;

-- ============================================================================
-- Report 12: Equipment available for checkout at time T
-- Purpose: Show equipment that can be checked out at T
-- Conditions: Not in active loan, not under repair, not in confirmed reservation
-- ============================================================================
SELECT 
    e.equipment_id,
    e.equipment_code,
    e.equipment_name,
    e.model,
    e.status,
    f.faculty_name,
    c.category_name,
    CASE 
        WHEN active_loans.loan_item_id IS NOT NULL THEN 'In Active Loan'
        WHEN active_repairs.repair_id IS NOT NULL THEN 'Under Repair'
        WHEN active_reservations.reservation_item_id IS NOT NULL THEN 'Reserved'
        ELSE 'Available'
    END AS availability_status
FROM Equipment e
JOIN Faculties f ON e.faculty_id = f.faculty_id
JOIN Equipment_Categories c ON e.category_id = c.category_id
LEFT JOIN (
    SELECT equipment_id, loan_item_id
    FROM Loan_Items
    WHERE return_time IS NULL
      AND checkout_time <= '2026-12-02 04:00:00'
) active_loans ON e.equipment_id = active_loans.equipment_id
LEFT JOIN (
    SELECT equipment_id, repair_id
    FROM Repair_Periods
    WHERE start_time <= '2026-12-02 04:00:00'
      AND (end_time IS NULL OR end_time > '2026-12-02 04:00:00')
) active_repairs ON e.equipment_id = active_repairs.equipment_id
LEFT JOIN (
    SELECT ri.equipment_id, ri.reservation_item_id
    FROM Reservation_Items ri
    JOIN Reservations r ON ri.reservation_id = r.reservation_id
    WHERE r.status = 'confirmed'
      AND r.expected_start_time <= '2026-12-02 04:00:00'
      AND r.expected_end_time > '2026-12-02 04:00:00'
) active_reservations ON e.equipment_id = active_reservations.equipment_id
WHERE active_loans.loan_item_id IS NULL
  AND active_repairs.repair_id IS NULL
  AND active_reservations.reservation_item_id IS NULL
  AND e.status NOT IN ('retired')
ORDER BY f.faculty_name, c.category_name, e.equipment_name;

-- ============================================================================
-- Report 13: Equipment available for entire period [T, T+24h)
-- Purpose: Show equipment reservable for full 24-hour period
-- Interval: [2026-12-02 04:00:00, 2026-12-03 04:00:00)
-- ============================================================================
SELECT 
    e.equipment_id,
    e.equipment_code,
    e.equipment_name,
    f.faculty_name,
    c.category_name
FROM Equipment e
JOIN Faculties f ON e.faculty_id = f.faculty_id
JOIN Equipment_Categories c ON e.category_id = c.category_id
WHERE e.status NOT IN ('retired')
  -- No active loans in the period
  AND NOT EXISTS (
      SELECT 1 FROM Loan_Items li
      WHERE li.equipment_id = e.equipment_id
        AND li.checkout_time < '2026-12-03 04:00:00'
        AND (li.return_time IS NULL OR li.return_time > '2026-12-02 04:00:00')
  )
  -- No repairs in the period
  AND NOT EXISTS (
      SELECT 1 FROM Repair_Periods rp
      WHERE rp.equipment_id = e.equipment_id
        AND rp.start_time < '2026-12-03 04:00:00'
        AND (rp.end_time IS NULL OR rp.end_time > '2026-12-02 04:00:00')
  )
  -- No confirmed reservations in the period
  AND NOT EXISTS (
      SELECT 1 FROM Reservation_Items ri
      JOIN Reservations r ON ri.reservation_id = r.reservation_id
      WHERE ri.equipment_id = e.equipment_id
        AND r.status = 'confirmed'
        AND r.expected_start_time < '2026-12-03 04:00:00'
        AND r.expected_end_time > '2026-12-02 04:00:00'
  )
ORDER BY f.faculty_name, c.category_name, e.equipment_name;

-- ============================================================================
-- Report 14: Overlapping confirmed reservations for same equipment
-- Purpose: Detect reservation conflicts (should be prevented by triggers)
-- Note: Each pair shown only once using r1.reservation_id < r2.reservation_id
-- ============================================================================
SELECT 
    ri1.equipment_id,
    e.equipment_code,
    e.equipment_name,
    r1.reservation_id AS reservation_1_id,
    r1.person_id AS person_1_id,
    CONCAT(p1.first_name, ' ', p1.last_name) AS person_1_name,
    r1.expected_start_time AS res1_start,
    r1.expected_end_time AS res1_end,
    r2.reservation_id AS reservation_2_id,
    r2.person_id AS person_2_id,
    CONCAT(p2.first_name, ' ', p2.last_name) AS person_2_name,
    r2.expected_start_time AS res2_start,
    r2.expected_end_time AS res2_end,
    'OVERLAP DETECTED' AS conflict_type
FROM Reservation_Items ri1
JOIN Reservations r1 ON ri1.reservation_id = r1.reservation_id
JOIN People p1 ON r1.person_id = p1.person_id
JOIN Equipment e ON ri1.equipment_id = e.equipment_id
JOIN Reservation_Items ri2 ON ri1.equipment_id = ri2.equipment_id 
    AND ri1.reservation_item_id < ri2.reservation_item_id
JOIN Reservations r2 ON ri2.reservation_id = r2.reservation_id
JOIN People p2 ON r2.person_id = p2.person_id
WHERE r1.status = 'confirmed'
  AND r2.status = 'confirmed'
  AND r1.expected_start_time < r2.expected_end_time
  AND r1.expected_end_time > r2.expected_start_time
ORDER BY ri1.equipment_id, r1.expected_start_time;

-- ============================================================================
-- Report 15: Loans overlapping with repair periods for same equipment
-- Purpose: Detect conflicts between loans and repairs
-- ============================================================================
SELECT 
    li.loan_item_id,
    li.loan_id,
    e.equipment_id,
    e.equipment_code,
    e.equipment_name,
    CONCAT(p.first_name, ' ', p.last_name) AS borrower_name,
    li.checkout_time AS loan_start,
    COALESCE(li.return_time, '2026-12-02 04:00:00') AS loan_end_or_T,
    rp.repair_id,
    rp.start_time AS repair_start,
    COALESCE(rp.end_time, '2026-12-02 04:00:00') AS repair_end_or_T,
    'CONFLICT: Loan overlaps with repair' AS issue
FROM Loan_Items li
JOIN Loans l ON li.loan_id = l.loan_id
JOIN People p ON l.person_id = p.person_id
JOIN Equipment e ON li.equipment_id = e.equipment_id
JOIN Repair_Periods rp ON li.equipment_id = rp.equipment_id
WHERE li.checkout_time < COALESCE(rp.end_time, '2026-12-02 04:00:00')
  AND COALESCE(li.return_time, '2026-12-02 04:00:00') > rp.start_time
ORDER BY e.equipment_id, li.checkout_time;

-- ============================================================================
-- Report 16: Overlapping loans for same equipment
-- Purpose: Detect when same equipment was loaned to multiple people simultaneously
-- Note: Considering unreturned items as still active (using T for open return_time)
-- ============================================================================
SELECT 
    li1.equipment_id,
    e.equipment_code,
    e.equipment_name,
    li1.loan_item_id AS loan_item_1_id,
    li1.loan_id AS loan_1_id,
    CONCAT(p1.first_name, ' ', p1.last_name) AS borrower_1,
    li1.checkout_time AS loan1_start,
    COALESCE(li1.return_time, '2026-12-02 04:00:00') AS loan1_end_or_T,
    li2.loan_item_id AS loan_item_2_id,
    li2.loan_id AS loan_2_id,
    CONCAT(p2.first_name, ' ', p2.last_name) AS borrower_2,
    li2.checkout_time AS loan2_start,
    COALESCE(li2.return_time, '2026-12-02 04:00:00') AS loan2_end_or_T,
    'OVERLAP: Multiple active loans' AS conflict_type
FROM Loan_Items li1
JOIN Loans l1 ON li1.loan_id = l1.loan_id
JOIN People p1 ON l1.person_id = p1.person_id
JOIN Equipment e ON li1.equipment_id = e.equipment_id
JOIN Loan_Items li2 ON li1.equipment_id = li2.equipment_id 
    AND li1.loan_item_id < li2.loan_item_id
JOIN Loans l2 ON li2.loan_id = l2.loan_id
JOIN People p2 ON l2.person_id = p2.person_id
WHERE li1.checkout_time < COALESCE(li2.return_time, '2026-12-02 04:00:00')
  AND COALESCE(li1.return_time, '2026-12-02 04:00:00') > li2.checkout_time
ORDER BY li1.equipment_id, li1.checkout_time;

-- ============================================================================
-- Report 17: All notes with parent note text and author
-- Purpose: Show note hierarchy with original note preserved
-- Using: LEFT JOIN to preserve notes without parents
-- ============================================================================
SELECT 
    n.note_id,
    n.loan_id,
    CONCAT(author.first_name, ' ', author.last_name) AS note_author,
    author.person_type AS author_type,
    n.note_text,
    n.created_at AS note_date,
    n.parent_note_id,
    parent.note_text AS parent_note_text,
    CONCAT(parent_author.first_name, ' ', parent_author.last_name) AS parent_author_name,
    CASE 
        WHEN n.parent_note_id IS NULL THEN 'Original Note'
        ELSE 'Reply'
    END AS note_type
FROM Notes n
JOIN People author ON n.author_person_id = author.person_id
LEFT JOIN Notes parent ON n.parent_note_id = parent.note_id
LEFT JOIN People parent_author ON parent.author_person_id = parent_author.person_id
ORDER BY n.loan_id, COALESCE(n.parent_note_id, n.note_id), n.created_at;

-- ============================================================================
-- Report 18: Replies with different author than parent note
-- Purpose: Find notes where reply author differs from original author
-- ============================================================================
SELECT 
    reply.note_id AS reply_note_id,
    reply.loan_id,
    CONCAT(reply_author.first_name, ' ', reply_author.last_name) AS reply_author,
    reply_author.person_type AS reply_author_type,
    reply.note_text AS reply_text,
    reply.created_at AS reply_date,
    original.note_id AS original_note_id,
    CONCAT(original_author.first_name, ' ', original_author.last_name) AS original_author,
    original_author.person_type AS original_author_type,
    original.note_text AS original_text,
    original.created_at AS original_date
FROM Notes reply
JOIN Notes original ON reply.parent_note_id = original.note_id
JOIN People reply_author ON reply.author_person_id = reply_author.person_id
JOIN People original_author ON original.author_person_id = original_author.person_id
WHERE reply.author_person_id != original.author_person_id
ORDER BY reply.loan_id, original.created_at, reply.created_at;

-- ============================================================================
-- Report 19: Notes without any replies
-- Purpose: Find original notes that haven't received responses
-- ============================================================================
SELECT 
    n.note_id,
    n.loan_id,
    l.person_id AS loan_borrower_id,
    CONCAT(borrower.first_name, ' ', borrower.last_name) AS borrower_name,
    CONCAT(author.first_name, ' ', author.last_name) AS note_author,
    author.person_type AS author_type,
    n.note_text,
    n.created_at AS note_date,
    DATEDIFF('2026-12-02 04:00:00', n.created_at) AS days_since_note
FROM Notes n
JOIN People author ON n.author_person_id = author.person_id
JOIN Loans l ON n.loan_id = l.loan_id
JOIN People borrower ON l.person_id = borrower.person_id
WHERE n.parent_note_id IS NULL
  AND NOT EXISTS (
      SELECT 1 
      FROM Notes reply 
      WHERE reply.parent_note_id = n.note_id
  )
ORDER BY n.created_at DESC;

-- ============================================================================
-- Report 20: Cross product of people and available equipment at T
-- Purpose: Show all combinations where person hasn't borrowed that equipment
-- Using: CROSS JOIN as requested
-- ============================================================================
SELECT 
    p.person_id,
    CONCAT(p.first_name, ' ', p.last_name) AS person_name,
    p.person_type,
    e.equipment_id,
    e.equipment_code,
    e.equipment_name,
    f.faculty_name,
    c.category_name
FROM People p
CROSS JOIN Equipment e
JOIN Faculties f ON e.faculty_id = f.faculty_id
JOIN Equipment_Categories c ON e.category_id = c.category_id
WHERE NOT EXISTS (
    -- Person has never borrowed this equipment
    SELECT 1 
    FROM Loan_Items li
    JOIN Loans l ON li.loan_id = l.loan_id
    WHERE l.person_id = p.person_id
      AND li.equipment_id = e.equipment_id
)
AND e.equipment_id NOT IN (
    -- Equipment not currently loaned
    SELECT equipment_id 
    FROM Loan_Items 
    WHERE return_time IS NULL
      AND checkout_time <= '2026-12-02 04:00:00'
)
AND e.equipment_id NOT IN (
    -- Equipment not under repair
    SELECT equipment_id 
    FROM Repair_Periods 
    WHERE start_time <= '2026-12-02 04:00:00'
      AND (end_time IS NULL OR end_time > '2026-12-02 04:00:00')
)
AND e.status = 'available'
ORDER BY p.last_name, p.first_name, f.faculty_name, e.equipment_name
LIMIT 100;  -- Limiting results for readability as CROSS JOIN can produce many rows

-- ============================================================================
-- Report 21: Combined reservations and loans with UNION
-- Purpose: Unified view of reservations and loans with type indicator
-- Using: UNION to combine different record types
-- ============================================================================
SELECT 
    'RESERVATION' AS record_type,
    r.reservation_id AS record_id,
    r.person_id,
    CONCAT(p.first_name, ' ', p.last_name) AS person_name,
    r.reservation_date AS record_date,
    r.expected_start_time AS start_time,
    r.expected_end_time AS end_time,
    r.status,
    COUNT(DISTINCT ri.equipment_id) AS equipment_count,
    r.notes
FROM Reservations r
JOIN People p ON r.person_id = p.person_id
LEFT JOIN Reservation_Items ri ON r.reservation_id = ri.reservation_id
GROUP BY r.reservation_id, r.person_id, p.first_name, p.last_name,
         r.reservation_date, r.expected_start_time, r.expected_end_time, 
         r.status, r.notes

UNION

SELECT 
    'LOAN' AS record_type,
    l.loan_id AS record_id,
    l.person_id,
    CONCAT(p.first_name, ' ', p.last_name) AS person_name,
    l.loan_date AS record_date,
    MIN(li.checkout_time) AS start_time,
    MAX(COALESCE(li.return_time, li.due_time)) AS end_time,
    CASE 
        WHEN COUNT(CASE WHEN li.return_time IS NULL THEN 1 END) > 0 THEN 'active'
        ELSE 'completed'
    END AS status,
    COUNT(DISTINCT li.equipment_id) AS equipment_count,
    l.notes
FROM Loans l
JOIN People p ON l.person_id = p.person_id
LEFT JOIN Loan_Items li ON l.loan_id = li.loan_id
GROUP BY l.loan_id, l.person_id, p.first_name, p.last_name,
         l.loan_date, l.notes

ORDER BY record_date DESC, record_type, record_id;

-- ============================================================================
-- Report 22: Same as Report 21 but with UNION ALL
-- Purpose: Show if there are duplicate rows between reservations and loans
-- Analysis: UNION removes duplicates, UNION ALL keeps them
-- Expected: Row counts should be same as Report 21 (no duplicates expected)
-- ============================================================================
SELECT 
    'RESERVATION' AS record_type,
    r.reservation_id AS record_id,
    r.person_id,
    CONCAT(p.first_name, ' ', p.last_name) AS person_name,
    r.reservation_date AS record_date,
    r.expected_start_time AS start_time,
    r.expected_end_time AS end_time,
    r.status,
    COUNT(DISTINCT ri.equipment_id) AS equipment_count,
    r.notes
FROM Reservations r
JOIN People p ON r.person_id = p.person_id
LEFT JOIN Reservation_Items ri ON r.reservation_id = ri.reservation_id
GROUP BY r.reservation_id, r.person_id, p.first_name, p.last_name,
         r.reservation_date, r.expected_start_time, r.expected_end_time, 
         r.status, r.notes

UNION ALL

SELECT 
    'LOAN' AS record_type,
    l.loan_id AS record_id,
    l.person_id,
    CONCAT(p.first_name, ' ', p.last_name) AS person_name,
    l.loan_date AS record_date,
    MIN(li.checkout_time) AS start_time,
    MAX(COALESCE(li.return_time, li.due_time)) AS end_time,
    CASE 
        WHEN COUNT(CASE WHEN li.return_time IS NULL THEN 1 END) > 0 THEN 'active'
        ELSE 'completed'
    END AS status,
    COUNT(DISTINCT li.equipment_id) AS equipment_count,
    l.notes
FROM Loans l
JOIN People p ON l.person_id = p.person_id
LEFT JOIN Loan_Items li ON l.loan_id = li.loan_id
GROUP BY l.loan_id, l.person_id, p.first_name, p.last_name,
         l.loan_date, l.notes

ORDER BY record_date DESC, record_type, record_id;

-- Note: Compare row count of Report 21 vs Report 22
-- If equal: No duplicate rows between reservations and loans (expected)
-- If different: Unexpected duplicates exist (should not happen with proper design)

-- ============================================================================
-- Report 23: Equipment code validation using REGEXP
-- Purpose: Validate equipment codes match format EQ-42-NNN
-- Expected format: EQ-42-NNN where NNN is 001-999
-- ============================================================================
SELECT 
    e.equipment_id,
    e.equipment_code,
    e.equipment_name,
    f.faculty_name,
    c.category_name,
    CASE 
        WHEN e.equipment_code REGEXP '^EQ-42-[0-9]{3}$' THEN 'Valid'
        ELSE 'Invalid'
    END AS code_validation,
    CASE 
        WHEN e.equipment_code REGEXP '^EQ-42-[0-9]{3}$' THEN
            CASE 
                WHEN CAST(SUBSTRING(e.equipment_code, 7, 3) AS UNSIGNED) BETWEEN 1 AND 999 THEN 'Valid Range'
                ELSE 'Out of Range'
            END
        ELSE 'Invalid Format'
    END AS range_validation
FROM Equipment e
JOIN Faculties f ON e.faculty_id = f.faculty_id
JOIN Equipment_Categories c ON e.category_id = c.category_id
ORDER BY code_validation DESC, e.equipment_code;

-- ============================================================================
-- Report 24: NATURAL JOIN demonstration showing unintended results
-- Purpose: Show how NATURAL JOIN can produce incorrect results with common column names
-- Scenario: Both Equipment and Equipment_Categories might have 'description' or 'created_at'
-- ============================================================================

-- Method 1: Using NATURAL JOIN (potentially problematic)
-- This will join on ALL common columns, not just the foreign key
SELECT 'NATURAL JOIN Results' AS join_method, e.*, c.*
FROM Equipment e
NATURAL JOIN Equipment_Categories c
LIMIT 10;

-- Method 2: Using explicit JOIN (correct and recommended)
-- This explicitly specifies the join condition
SELECT 'EXPLICIT JOIN Results' AS join_method,
    e.equipment_id,
    e.equipment_code,
    e.equipment_name,
    e.model,
    e.category_id,
    e.created_at AS equipment_created_at,
    c.category_id AS cat_category_id,
    c.category_name,
    c.description,
    c.created_at AS category_created_at
FROM Equipment e
JOIN Equipment_Categories c ON e.category_id = c.category_id
LIMIT 10;

-- Analysis: 
-- NATURAL JOIN matches on ALL common columns (category_id, created_at)
-- If equipment and category have different created_at values, no match occurs
-- EXPLICIT JOIN only matches on specified column (category_id), which is correct
-- Always use explicit JOIN conditions for clarity and correctness

-- ============================================================================
-- Report 25: Example showing NATURAL JOIN producing unexpected empty results
-- Purpose: Demonstrate a case where NATURAL JOIN fails due to common non-key columns
-- ============================================================================

-- Scenario: Join Equipment with Faculties
-- Both tables have 'created_at' column which causes NATURAL JOIN to fail

-- Using NATURAL JOIN (will produce fewer or no results if created_at differs)
SELECT 'Using NATURAL JOIN' AS method, COUNT(*) AS result_count
FROM Equipment e
NATURAL JOIN Faculties f;

-- Using explicit JOIN (correct results)
SELECT 'Using EXPLICIT JOIN' AS method, COUNT(*) AS result_count
FROM Equipment e
JOIN Faculties f ON e.faculty_id = f.faculty_id;

-- Detailed comparison showing the problem:
SELECT 
    'NATURAL JOIN Problem Example' AS description,
    e.equipment_code,
    e.equipment_name,
    e.created_at AS equipment_created,
    f.faculty_name,
    f.created_at AS faculty_created,
    'If these created_at values differ, NATURAL JOIN excludes this row' AS explanation
FROM Equipment e
JOIN Faculties f ON e.faculty_id = f.faculty_id
WHERE e.created_at != f.created_at
LIMIT 5;

-- Conclusion for Reports 24 and 25:
-- NATURAL JOIN is dangerous when tables share non-key columns
-- Always use explicit JOIN conditions with ON clause
-- This provides clarity, correctness, and maintainability

-- ============================================================================
-- End of Reports
-- ============================================================================
