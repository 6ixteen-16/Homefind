-- Homefind: views and triggers (MySQL / Workbench). Select all (Ctrl+A) and run.
-- Safe to re-run: every object is dropped first.
USE homefinder_db;

-- =====================================================================
-- VIEWS
-- =====================================================================

-- 1. Public listing view: published properties with owner, price range and availability
DROP VIEW IF EXISTS v_published_properties;
CREATE VIEW v_published_properties AS
SELECT p.property_id, p.property_name, p.city, p.district, p.price, p.currency,
       p.is_featured, p.views,
       o.name AS owner_name,
       COUNT(u.unit_number)                                   AS total_units,
       SUM(u.availability_status = 'Available')               AS available_units,
       MIN(u.monthly_rent)                                    AS min_rent,
       MAX(u.monthly_rent)                                    AS max_rent
FROM property p
LEFT JOIN owner o ON o.owner_id = p.owner_id
LEFT JOIN unit  u ON u.property_id = p.property_id
WHERE p.property_status = 'Published'
GROUP BY p.property_id, p.property_name, p.city, p.district, p.price, p.currency,
         p.is_featured, p.views, o.name;

-- 2. Inquiry workload per property (for owners and admins)
DROP VIEW IF EXISTS v_inquiry_summary;
CREATE VIEW v_inquiry_summary AS
SELECT p.property_id, p.property_name,
       COUNT(i.inquiry_id)              AS total_inquiries,
       SUM(i.status = 'NEW')            AS new_inquiries,
       SUM(i.status = 'IN_PROGRESS')    AS in_progress,
       MAX(i.created_at)                AS last_inquiry_at
FROM property p
LEFT JOIN inquiry i ON i.property_id = p.property_id
GROUP BY p.property_id, p.property_name;

-- 3. Active tenancies with tenant and unit details
DROP VIEW IF EXISTS v_active_tenancies;
CREATE VIEW v_active_tenancies AS
SELECT ra.agreement_id, ra.start_date, ra.end_date, ra.agreed_rent,
       t.tenant_id, t.name AS tenant_name,
       p.property_id, p.property_name, ra.unit_number
FROM rental_agreement ra
JOIN tenant   t ON t.tenant_id   = ra.tenant_id
JOIN property p ON p.property_id = ra.property_id
WHERE ra.agreement_status = 'Active';

-- 4. Agent performance
DROP VIEW IF EXISTS v_agent_listing_summary;
CREATE VIEW v_agent_listing_summary AS
SELECT a.agent_id, a.name AS agent_name,
       COUNT(l.listing_id)                  AS total_listings,
       SUM(l.listing_status = 'Active')     AS active_listings,
       SUM(l.listing_status = 'Closed')     AS closed_listings
FROM agent a
LEFT JOIN listing l ON l.agent_id = a.agent_id
GROUP BY a.agent_id, a.name;

-- =====================================================================
-- TRIGGERS (business rules enforced inside the database)
-- =====================================================================
DELIMITER $$

-- Rule 1: rent can never be negative
DROP TRIGGER IF EXISTS trg_unit_rent_bi$$
CREATE TRIGGER trg_unit_rent_bi BEFORE INSERT ON unit FOR EACH ROW
BEGIN
    IF NEW.monthly_rent IS NOT NULL AND NEW.monthly_rent < 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Monthly rent cannot be negative';
    END IF;
END$$

DROP TRIGGER IF EXISTS trg_unit_rent_bu$$
CREATE TRIGGER trg_unit_rent_bu BEFORE UPDATE ON unit FOR EACH ROW
BEGIN
    IF NEW.monthly_rent IS NOT NULL AND NEW.monthly_rent < 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Monthly rent cannot be negative';
    END IF;
END$$

-- Rule 2: viewings cannot be booked in the past
DROP TRIGGER IF EXISTS trg_viewing_date_bi$$
CREATE TRIGGER trg_viewing_date_bi BEFORE INSERT ON viewing FOR EACH ROW
BEGIN
    IF NEW.viewing_date < CURDATE() THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Viewing date cannot be in the past';
    END IF;
END$$

-- Rule 3: agreement dates must be valid and the unit must be available
DROP TRIGGER IF EXISTS trg_agreement_bi$$
CREATE TRIGGER trg_agreement_bi BEFORE INSERT ON rental_agreement FOR EACH ROW
BEGIN
    DECLARE v_status VARCHAR(30);
    IF NEW.end_date IS NOT NULL AND NEW.end_date < NEW.start_date THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'End date cannot be before start date';
    END IF;
    IF NEW.agreed_rent < 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Agreed rent cannot be negative';
    END IF;
    IF NEW.agreement_status = 'Active' THEN
        SELECT availability_status INTO v_status FROM unit
        WHERE property_id = NEW.property_id AND unit_number = NEW.unit_number;
        IF v_status <> 'Available' THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Unit is not available for a new agreement';
        END IF;
    END IF;
END$$

-- Rule 4: keep unit status in sync with agreements (automatic update)
DROP TRIGGER IF EXISTS trg_agreement_ai$$
CREATE TRIGGER trg_agreement_ai AFTER INSERT ON rental_agreement FOR EACH ROW
BEGIN
    IF NEW.agreement_status = 'Active' THEN
        UPDATE unit SET availability_status = 'Occupied'
        WHERE property_id = NEW.property_id AND unit_number = NEW.unit_number;
    END IF;
END$$

DROP TRIGGER IF EXISTS trg_agreement_au$$
CREATE TRIGGER trg_agreement_au AFTER UPDATE ON rental_agreement FOR EACH ROW
BEGIN
    IF OLD.agreement_status = 'Active' AND NEW.agreement_status = 'Terminated' THEN
        UPDATE unit SET availability_status = 'Available'
        WHERE property_id = NEW.property_id AND unit_number = NEW.unit_number;
    END IF;
END$$

-- Rule 5: automatic audit trail for price / status changes on properties
DROP TRIGGER IF EXISTS trg_property_audit_au$$
CREATE TRIGGER trg_property_audit_au AFTER UPDATE ON property FOR EACH ROW
BEGIN
    IF NOT (OLD.price <=> NEW.price) OR NOT (OLD.property_status <=> NEW.property_status) THEN
        INSERT INTO audit_logs (log_id, user_id, action, table_name, record_id, old_value, new_value)
        VALUES (UUID(), NULL, 'DB_TRIGGER_UPDATE', 'property', OLD.property_id,
                CONCAT('price=', OLD.price, ', status=', OLD.property_status),
                CONCAT('price=', NEW.price, ', status=', NEW.property_status));
    END IF;
END$$

DELIMITER ;

-- =====================================================================
-- Quick checks
-- =====================================================================
SELECT * FROM v_published_properties LIMIT 5;
SELECT * FROM v_inquiry_summary LIMIT 5;
SHOW TRIGGERS;
