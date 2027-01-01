-- ============================================================================
-- Equipment Management System - Database Schema
-- ============================================================================
-- Project Parameters:
--   D = 42 (last two digits of student ID)
--   Standard loan period = 2 + (42 % 5) = 4 days
--   Daily fine = 5000 + 1000 × (42 % 6) = 5000 Toman
--   Base time T = 2026-12-02 04:00:00
-- ============================================================================

DROP DATABASE IF EXISTS equipment_management;
CREATE DATABASE equipment_management CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE equipment_management;

-- ============================================================================
-- Table: Faculties (دانشکده‌ها)
-- Description: University faculties that own equipment
-- ============================================================================
CREATE TABLE Faculties (
    faculty_id INT AUTO_INCREMENT PRIMARY KEY,
    faculty_name VARCHAR(100) NOT NULL UNIQUE,
    location VARCHAR(200),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    INDEX idx_faculty_name (faculty_name)
) ENGINE=InnoDB;

-- ============================================================================
-- Table: Equipment_Categories (دسته‌بندی تجهیزات)
-- Description: Categories for classifying equipment
-- ============================================================================
CREATE TABLE Equipment_Categories (
    category_id INT AUTO_INCREMENT PRIMARY KEY,
    category_name VARCHAR(100) NOT NULL UNIQUE,
    description TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    INDEX idx_category_name (category_name)
) ENGINE=InnoDB;

-- ============================================================================
-- Table: People (افراد - دانشجویان و کارکنان)
-- Description: Students and staff who can borrow equipment
-- ============================================================================
CREATE TABLE People (
    person_id INT AUTO_INCREMENT PRIMARY KEY,
    national_code VARCHAR(10) NOT NULL UNIQUE,
    first_name VARCHAR(50) NOT NULL,
    last_name VARCHAR(50) NOT NULL,
    email VARCHAR(100),
    phone VARCHAR(15),
    person_type ENUM('student', 'staff') NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    INDEX idx_national_code (national_code),
    INDEX idx_full_name (last_name, first_name),
    INDEX idx_person_type (person_type)
) ENGINE=InnoDB;

-- ============================================================================
-- Table: Equipment (تجهیزات فیزیکی)
-- Description: Physical equipment items
-- Business Rule: Equipment code format must be EQ-42-NNN
-- ============================================================================
CREATE TABLE Equipment (
    equipment_id INT AUTO_INCREMENT PRIMARY KEY,
    equipment_code VARCHAR(20) NOT NULL UNIQUE,
    equipment_name VARCHAR(100) NOT NULL,
    model VARCHAR(100),
    category_id INT NOT NULL,
    faculty_id INT NOT NULL,
    status ENUM('available', 'in_use', 'under_repair', 'retired') NOT NULL DEFAULT 'available',
    purchase_date DATE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT fk_equipment_category 
        FOREIGN KEY (category_id) REFERENCES Equipment_Categories(category_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    
    CONSTRAINT fk_equipment_faculty 
        FOREIGN KEY (faculty_id) REFERENCES Faculties(faculty_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    
    -- Business Rule: Equipment code validation (EQ-42-NNN format)
    CONSTRAINT chk_equipment_code_format 
        CHECK (equipment_code REGEXP '^EQ-42-[0-9]{3}$'),
    
    INDEX idx_equipment_code (equipment_code),
    INDEX idx_equipment_name (equipment_name),
    INDEX idx_category_id (category_id),
    INDEX idx_faculty_id (faculty_id),
    INDEX idx_status (status)
) ENGINE=InnoDB;

-- ============================================================================
-- Table: Reservations (رزروها)
-- Description: Equipment reservations made by people
-- ============================================================================
CREATE TABLE Reservations (
    reservation_id INT AUTO_INCREMENT PRIMARY KEY,
    person_id INT NOT NULL,
    reservation_date DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    expected_start_time DATETIME NOT NULL,
    expected_end_time DATETIME NOT NULL,
    status ENUM('pending', 'confirmed', 'cancelled', 'completed') NOT NULL DEFAULT 'pending',
    notes TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT fk_reservation_person 
        FOREIGN KEY (person_id) REFERENCES People(person_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    
    -- Business Rule: End time must be after start time
    CONSTRAINT chk_reservation_time_order 
        CHECK (expected_end_time > expected_start_time),
    
    INDEX idx_person_id (person_id),
    INDEX idx_reservation_date (reservation_date),
    INDEX idx_time_range (expected_start_time, expected_end_time),
    INDEX idx_status (status)
) ENGINE=InnoDB;

-- ============================================================================
-- Table: Reservation_Items (اقلام رزرو)
-- Description: Individual equipment items in a reservation
-- ============================================================================
CREATE TABLE Reservation_Items (
    reservation_item_id INT AUTO_INCREMENT PRIMARY KEY,
    reservation_id INT NOT NULL,
    equipment_id INT NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT fk_resitem_reservation 
        FOREIGN KEY (reservation_id) REFERENCES Reservations(reservation_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    
    CONSTRAINT fk_resitem_equipment 
        FOREIGN KEY (equipment_id) REFERENCES Equipment(equipment_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    
    -- Business Rule: Same equipment cannot be in same reservation twice
    UNIQUE KEY uk_reservation_equipment (reservation_id, equipment_id),
    
    INDEX idx_reservation_id (reservation_id),
    INDEX idx_equipment_id (equipment_id)
) ENGINE=InnoDB;

-- ============================================================================
-- Table: Loans (امانت‌ها)
-- Description: Equipment loans (actual checkouts)
-- ============================================================================
CREATE TABLE Loans (
    loan_id INT AUTO_INCREMENT PRIMARY KEY,
    person_id INT NOT NULL,
    loan_date DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    notes TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT fk_loan_person 
        FOREIGN KEY (person_id) REFERENCES People(person_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    
    INDEX idx_loan_person_id (person_id),
    INDEX idx_loan_date (loan_date)
) ENGINE=InnoDB;

-- ============================================================================
-- Table: Loan_Items (اقلام امانت)
-- Description: Individual equipment items in a loan
-- Business Rule: Each item has independent due date and return time
-- ============================================================================
CREATE TABLE Loan_Items (
    loan_item_id INT AUTO_INCREMENT PRIMARY KEY,
    loan_id INT NOT NULL,
    equipment_id INT NOT NULL,
    checkout_time DATETIME NOT NULL,
    due_time DATETIME NOT NULL,
    return_time DATETIME NULL,
    condition_at_checkout TEXT,
    condition_at_return TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT fk_loanitem_loan 
        FOREIGN KEY (loan_id) REFERENCES Loans(loan_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    
    CONSTRAINT fk_loanitem_equipment 
        FOREIGN KEY (equipment_id) REFERENCES Equipment(equipment_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    
    -- Business Rule: Due time must be after checkout time
    CONSTRAINT chk_loanitem_due_after_checkout 
        CHECK (due_time > checkout_time),
    
    -- Business Rule: Return time cannot be before checkout time
    CONSTRAINT chk_loanitem_return_after_checkout 
        CHECK (return_time IS NULL OR return_time >= checkout_time),
    
    INDEX idx_loan_id (loan_id),
    INDEX idx_equipment_id (equipment_id),
    INDEX idx_checkout_time (checkout_time),
    INDEX idx_due_time (due_time),
    INDEX idx_return_time (return_time),
    INDEX idx_active_loans (equipment_id, return_time)
) ENGINE=InnoDB;

-- ============================================================================
-- Table: Repair_Periods (دوره‌های تعمیر)
-- Description: Periods when equipment is under repair
-- Business Rule: Equipment under repair is not available for loan
-- ============================================================================
CREATE TABLE Repair_Periods (
    repair_id INT AUTO_INCREMENT PRIMARY KEY,
    equipment_id INT NOT NULL,
    start_time DATETIME NOT NULL,
    end_time DATETIME NULL,
    description TEXT,
    cost DECIMAL(10,2),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT fk_repair_equipment 
        FOREIGN KEY (equipment_id) REFERENCES Equipment(equipment_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    
    -- Business Rule: End time must be after start time (if set)
    CONSTRAINT chk_repair_time_order 
        CHECK (end_time IS NULL OR end_time > start_time),
    
    INDEX idx_equipment_id (equipment_id),
    INDEX idx_time_range (equipment_id, start_time, end_time),
    INDEX idx_active_repairs (equipment_id, end_time)
) ENGINE=InnoDB;

-- ============================================================================
-- Table: Notes (یادداشت‌ها)
-- Description: Notes and replies on loans
-- Business Rule: Reply must belong to same loan as parent note
-- ============================================================================
CREATE TABLE Notes (
    note_id INT AUTO_INCREMENT PRIMARY KEY,
    loan_id INT NOT NULL,
    parent_note_id INT NULL,
    author_person_id INT NOT NULL,
    note_text TEXT NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT fk_note_loan 
        FOREIGN KEY (loan_id) REFERENCES Loans(loan_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    
    CONSTRAINT fk_note_parent 
        FOREIGN KEY (parent_note_id) REFERENCES Notes(note_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    
    CONSTRAINT fk_note_author 
        FOREIGN KEY (author_person_id) REFERENCES People(person_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    
    INDEX idx_loan_id (loan_id),
    INDEX idx_parent_note_id (parent_note_id),
    INDEX idx_author_person_id (author_person_id),
    INDEX idx_created_at (created_at)
) ENGINE=InnoDB;

-- ============================================================================
-- Table: Fines (جریمه‌ها)
-- Description: Fines for late returns
-- Business Rule: Final fine is recorded after return
-- ============================================================================
CREATE TABLE Fines (
    fine_id INT AUTO_INCREMENT PRIMARY KEY,
    loan_item_id INT NOT NULL,
    person_id INT NOT NULL,
    fine_amount DECIMAL(10,2) NOT NULL,
    fine_date DATE NOT NULL,
    days_late INT NOT NULL,
    status ENUM('pending', 'paid', 'partially_paid') NOT NULL DEFAULT 'pending',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT fk_fine_loanitem 
        FOREIGN KEY (loan_item_id) REFERENCES Loan_Items(loan_item_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    
    CONSTRAINT fk_fine_person 
        FOREIGN KEY (person_id) REFERENCES People(person_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    
    -- Business Rule: Fine amount must be non-negative
    CONSTRAINT chk_fine_amount_positive 
        CHECK (fine_amount >= 0),
    
    -- Business Rule: Days late must be positive
    CONSTRAINT chk_days_late_positive 
        CHECK (days_late > 0),
    
    -- Business Rule: One fine per loan item
    UNIQUE KEY uk_fine_loanitem (loan_item_id),
    
    INDEX idx_loan_item_id (loan_item_id),
    INDEX idx_person_id (person_id),
    INDEX idx_fine_date (fine_date),
    INDEX idx_status (status)
) ENGINE=InnoDB;

-- ============================================================================
-- Table: Payments (پرداخت‌ها)
-- Description: Partial or full payments towards fines
-- Business Rule: Total payments cannot exceed fine amount
-- ============================================================================
CREATE TABLE Payments (
    payment_id INT AUTO_INCREMENT PRIMARY KEY,
    fine_id INT NOT NULL,
    payment_amount DECIMAL(10,2) NOT NULL,
    payment_date DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    payment_method VARCHAR(50),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT fk_payment_fine 
        FOREIGN KEY (fine_id) REFERENCES Fines(fine_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    
    -- Business Rule: Payment amount must be positive
    CONSTRAINT chk_payment_amount_positive 
        CHECK (payment_amount > 0),
    
    INDEX idx_fine_id (fine_id),
    INDEX idx_payment_date (payment_date)
) ENGINE=InnoDB;

-- ============================================================================
-- TRIGGERS for Business Rules
-- ============================================================================

-- Trigger: Prevent overlapping confirmed reservations for same equipment
DELIMITER //

CREATE TRIGGER trg_check_reservation_overlap_before_insert
BEFORE INSERT ON Reservation_Items
FOR EACH ROW
BEGIN
    DECLARE overlap_count INT;
    DECLARE res_start DATETIME;
    DECLARE res_end DATETIME;
    DECLARE res_status VARCHAR(20);
    
    -- Get reservation details
    SELECT expected_start_time, expected_end_time, status
    INTO res_start, res_end, res_status
    FROM Reservations
    WHERE reservation_id = NEW.reservation_id;
    
    -- Only check for confirmed reservations
    IF res_status = 'confirmed' THEN
        -- Check for overlapping confirmed reservations
        -- Using [start, end) interval logic
        SELECT COUNT(*) INTO overlap_count
        FROM Reservation_Items ri
        JOIN Reservations r ON ri.reservation_id = r.reservation_id
        WHERE ri.equipment_id = NEW.equipment_id
          AND r.status = 'confirmed'
          AND r.reservation_id != NEW.reservation_id
          AND res_start < r.expected_end_time
          AND res_end > r.expected_start_time;
        
        IF overlap_count > 0 THEN
            SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Cannot create reservation: Equipment already reserved for overlapping time period';
        END IF;
    END IF;
END//

CREATE TRIGGER trg_check_reservation_overlap_before_update
BEFORE UPDATE ON Reservations
FOR EACH ROW
BEGIN
    DECLARE overlap_count INT;
    
    -- Only check when status changes to confirmed or time changes
    IF NEW.status = 'confirmed' AND (
       OLD.status != 'confirmed' OR 
       OLD.expected_start_time != NEW.expected_start_time OR 
       OLD.expected_end_time != NEW.expected_end_time
    ) THEN
        -- Check for overlapping confirmed reservations
        SELECT COUNT(*) INTO overlap_count
        FROM Reservation_Items ri
        JOIN Reservations r ON ri.reservation_id = r.reservation_id
        JOIN Reservation_Items ri2 ON ri2.equipment_id = ri.equipment_id
        WHERE ri2.reservation_id = NEW.reservation_id
          AND r.status = 'confirmed'
          AND r.reservation_id != NEW.reservation_id
          AND NEW.expected_start_time < r.expected_end_time
          AND NEW.expected_end_time > r.expected_start_time;
        
        IF overlap_count > 0 THEN
            SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Cannot confirm reservation: Equipment already reserved for overlapping time period';
        END IF;
    END IF;
END//

-- Trigger: Ensure reply notes belong to same loan as parent
CREATE TRIGGER trg_check_note_loan_consistency
BEFORE INSERT ON Notes
FOR EACH ROW
BEGIN
    DECLARE parent_loan_id INT;
    
    IF NEW.parent_note_id IS NOT NULL THEN
        SELECT loan_id INTO parent_loan_id
        FROM Notes
        WHERE note_id = NEW.parent_note_id;
        
        IF parent_loan_id != NEW.loan_id THEN
            SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Reply note must belong to same loan as parent note';
        END IF;
    END IF;
END//

-- Trigger: Validate total payments do not exceed fine amount
CREATE TRIGGER trg_check_payment_total_before_insert
BEFORE INSERT ON Payments
FOR EACH ROW
BEGIN
    DECLARE fine_amt DECIMAL(10,2);
    DECLARE total_paid DECIMAL(10,2);
    
    -- Get fine amount
    SELECT fine_amount INTO fine_amt
    FROM Fines
    WHERE fine_id = NEW.fine_id;
    
    -- Calculate total payments including new one
    SELECT COALESCE(SUM(payment_amount), 0) INTO total_paid
    FROM Payments
    WHERE fine_id = NEW.fine_id;
    
    IF (total_paid + NEW.payment_amount) > fine_amt THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Total payments cannot exceed fine amount';
    END IF;
END//

-- Trigger: Update fine status after payment
CREATE TRIGGER trg_update_fine_status_after_payment
AFTER INSERT ON Payments
FOR EACH ROW
BEGIN
    DECLARE fine_amt DECIMAL(10,2);
    DECLARE total_paid DECIMAL(10,2);
    
    -- Get fine amount
    SELECT fine_amount INTO fine_amt
    FROM Fines
    WHERE fine_id = NEW.fine_id;
    
    -- Calculate total payments
    SELECT SUM(payment_amount) INTO total_paid
    FROM Payments
    WHERE fine_id = NEW.fine_id;
    
    -- Update fine status
    IF total_paid >= fine_amt THEN
        UPDATE Fines SET status = 'paid' WHERE fine_id = NEW.fine_id;
    ELSE
        UPDATE Fines SET status = 'partially_paid' WHERE fine_id = NEW.fine_id;
    END IF;
END//

DELIMITER ;

-- ============================================================================
-- VIEWS for Common Queries
-- ============================================================================

-- View: Available equipment at any given time
CREATE VIEW v_equipment_full_info AS
SELECT 
    e.equipment_id,
    e.equipment_code,
    e.equipment_name,
    e.model,
    e.status,
    e.purchase_date,
    c.category_id,
    c.category_name,
    f.faculty_id,
    f.faculty_name,
    f.location AS faculty_location
FROM Equipment e
JOIN Equipment_Categories c ON e.category_id = c.category_id
JOIN Faculties f ON e.faculty_id = f.faculty_id;

-- View: Active loans (unreturned items)
CREATE VIEW v_active_loan_items AS
SELECT 
    li.loan_item_id,
    li.loan_id,
    li.equipment_id,
    li.checkout_time,
    li.due_time,
    l.person_id,
    p.first_name,
    p.last_name,
    e.equipment_code,
    e.equipment_name,
    DATEDIFF(CURRENT_TIMESTAMP, li.due_time) AS days_overdue
FROM Loan_Items li
JOIN Loans l ON li.loan_id = l.loan_id
JOIN People p ON l.person_id = p.person_id
JOIN Equipment e ON li.equipment_id = e.equipment_id
WHERE li.return_time IS NULL;

-- ============================================================================
-- End of Schema
-- ============================================================================
