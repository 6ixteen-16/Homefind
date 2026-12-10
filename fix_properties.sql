-- Homefind: fix "Internal Server Error" on /api/get_properties  (MySQL version, for Workbench)
-- Safe to run more than once. Select ALL (Ctrl+A) and run with the lightning bolt.
USE homefinder_db;

DROP PROCEDURE IF EXISTS add_col;
DELIMITER $$
CREATE PROCEDURE add_col(IN t VARCHAR(64), IN c VARCHAR(64), IN def TEXT)
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.COLUMNS
                   WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = t AND COLUMN_NAME = c) THEN
        SET @s = CONCAT('ALTER TABLE `', t, '` ADD COLUMN `', c, '` ', def);
        PREPARE st FROM @s;
        EXECUTE st;
        DEALLOCATE PREPARE st;
    END IF;
END$$
DELIMITER ;

CALL add_col('property', 'description',     'TEXT NULL');
CALL add_col('property', 'street',          'VARCHAR(255) NULL');
CALL add_col('property', 'district',        'VARCHAR(255) NULL');
CALL add_col('property', 'city',            'VARCHAR(255) NULL');
CALL add_col('property', 'country',         'VARCHAR(255) NULL');
CALL add_col('property', 'location',        'VARCHAR(255) NULL');
CALL add_col('property', 'latitude',        'DECIMAL(9,6) NULL');
CALL add_col('property', 'longitude',       'DECIMAL(9,6) NULL');
CALL add_col('property', 'property_status', "VARCHAR(50) NOT NULL DEFAULT 'Draft'");
CALL add_col('property', 'price',           'DECIMAL(15,2) NOT NULL DEFAULT 0.00');
CALL add_col('property', 'currency',        "CHAR(3) NOT NULL DEFAULT 'USD'");
CALL add_col('property', 'is_featured',     'TINYINT(1) NOT NULL DEFAULT 0');
CALL add_col('property', 'views',           'INT NOT NULL DEFAULT 0');
CALL add_col('property', 'created_at',      'DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP');

CALL add_col('unit', 'floor',               'VARCHAR(50) NULL');
CALL add_col('unit', 'bedrooms',            'INT NULL');
CALL add_col('unit', 'bathrooms',           'INT NULL');
CALL add_col('unit', 'square_footage',      'DECIMAL(12,2) NULL');
CALL add_col('unit', 'monthly_rent',        'DECIMAL(15,2) NULL');
CALL add_col('unit', 'availability_status', "ENUM('Available','Occupied','Under Maintenance') NOT NULL DEFAULT 'Available'");

CALL add_col('property_media', 'url',         "VARCHAR(500) NOT NULL DEFAULT ''");
CALL add_col('property_media', 'is_featured', 'TINYINT(1) NOT NULL DEFAULT 0');

DROP PROCEDURE add_col;

CREATE TABLE IF NOT EXISTS amenity (
    amenity_id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE,
    icon VARCHAR(100) NULL
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS property_amenity (
    property_id VARCHAR(50) NOT NULL,
    amenity_id INT NOT NULL,
    PRIMARY KEY (property_id, amenity_id),
    FOREIGN KEY (property_id) REFERENCES property(property_id) ON DELETE CASCADE ON UPDATE CASCADE,
    FOREIGN KEY (amenity_id) REFERENCES amenity(amenity_id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- Check: should return rows or an empty set, not an error.
SELECT p.property_id, p.property_name, p.is_featured, p.views, u.monthly_rent, m.url
FROM property p
LEFT JOIN unit u ON u.property_id = p.property_id
LEFT JOIN property_media m ON m.property_id = p.property_id
WHERE p.property_status = 'Published' LIMIT 5;
