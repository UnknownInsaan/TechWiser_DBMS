USE techwiser;

-- PART 1 : STORED PROGRAMS

-- A1. CURSOR: GetBestVendorDeals 
DROP PROCEDURE IF EXISTS GetBestVendorDeals;
DELIMITER $$
CREATE PROCEDURE GetBestVendorDeals()
BEGIN
    DECLARE vDone INT DEFAULT 0;
    DECLARE vLaptopId INT;
    DECLARE vModel VARCHAR(100);
    DECLARE vMin DECIMAL(10,2);
    DECLARE vMax DECIMAL(10,2);
    DECLARE vVendor VARCHAR(100);
    DECLARE LaptopCur CURSOR FOR
        SELECT Laptop_ID, Model_Name FROM Laptop ORDER BY Laptop_ID;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET vDone = 1;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
        SELECT 'Error: report could not be created' AS Message;

    DROP TEMPORARY TABLE IF EXISTS TempBestDeals;
    CREATE TEMPORARY TABLE TempBestDeals (
        Model_Name VARCHAR(100), Cheapest_Vendor VARCHAR(100),
        Lowest_Price DECIMAL(10,2), Savings_Amount DECIMAL(10,2));

    OPEN LaptopCur;
    ReadLoop: LOOP
        FETCH LaptopCur INTO vLaptopId, vModel;
        IF vDone = 1 THEN
            LEAVE ReadLoop;
        END IF;

        SELECT MIN(Current_Price), MAX(Current_Price) INTO vMin, vMax
        FROM Vendor_Listing
        WHERE Laptop_ID = vLaptopId AND Stock_Status = 'InStock';

        IF vMin IS NULL THEN
            INSERT INTO TempBestDeals VALUES (vModel, 'No stock', 0, 0);
        ELSE
            SELECT Vendor_Name INTO vVendor
            FROM Vendor JOIN Vendor_Listing
                 ON Vendor.Vendor_ID = Vendor_Listing.Vendor_ID
            WHERE Laptop_ID = vLaptopId AND Stock_Status = 'InStock'
              AND Current_Price = vMin
            LIMIT 1;
            INSERT INTO TempBestDeals VALUES (vModel, vVendor, vMin, vMax - vMin);
        END IF;
    END LOOP;
    CLOSE LaptopCur;

    SELECT * FROM TempBestDeals;
    DROP TEMPORARY TABLE TempBestDeals;
END$$
DELIMITER ;

-- A2. CURSOR: GetCustomerOrderSummary
DROP PROCEDURE IF EXISTS GetCustomerOrderSummary;
DELIMITER $$
CREATE PROCEDURE GetCustomerOrderSummary()
BEGIN
    DECLARE vDone INT DEFAULT 0;
    DECLARE vCustId INT;
    DECLARE vName VARCHAR(100);
    DECLARE vOrders INT;
    DECLARE vSpend DECIMAL(12,2);
    DECLARE vPending INT;
    DECLARE vTier VARCHAR(10);
    DECLARE CustCur CURSOR FOR
        SELECT Customer_ID, CONCAT(First_Name, ' ', Last_Name)
        FROM Customer ORDER BY Customer_ID;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET vDone = 1;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
        SELECT 'Error: report could not be created' AS Message;

    DROP TEMPORARY TABLE IF EXISTS TempCustomerSummary;
    CREATE TEMPORARY TABLE TempCustomerSummary (
        Customer_Name VARCHAR(100), Total_Orders INT, Total_Spend DECIMAL(12,2),
        Pending_Orders INT, Customer_Tier VARCHAR(10));

    OPEN CustCur;
    ReadLoop: LOOP
        FETCH CustCur INTO vCustId, vName;
        IF vDone = 1 THEN
            LEAVE ReadLoop;
        END IF;

        SELECT COUNT(*) INTO vOrders FROM Orders WHERE Customer_ID = vCustId;
        SELECT COUNT(*) INTO vPending FROM Orders
        WHERE Customer_ID = vCustId AND Order_Status = 'Pending';
        SELECT IFNULL(SUM(Total_Amount), 0) INTO vSpend FROM Order_Total
        WHERE Order_ID IN (SELECT Order_ID FROM Orders
                           WHERE Customer_ID = vCustId
                             AND Order_Status <> 'Cancelled');

        IF vSpend >= 100000 THEN
            SET vTier = 'VIP';
        ELSEIF vOrders > 0 THEN
            SET vTier = 'Active';
        ELSE
            SET vTier = 'New';
        END IF;

        INSERT INTO TempCustomerSummary
        VALUES (vName, vOrders, vSpend, vPending, vTier);
    END LOOP;
    CLOSE CustCur;

    SELECT * FROM TempCustomerSummary;
    DROP TEMPORARY TABLE TempCustomerSummary;
END$$
DELIMITER ;

-- B3. PROCEDURE: PlaceNewOrder
DROP PROCEDURE IF EXISTS PlaceNewOrder;
DELIMITER $$
CREATE PROCEDURE PlaceNewOrder(
    IN inCustomerId INT, IN inLaptopId INT, IN inVendorId INT, IN inQuantity INT,
    OUT outOrderId INT, OUT outMsg VARCHAR(150))
BEGIN
    DECLARE vPrice DECIMAL(10,2);
    DECLARE EXIT HANDLER FOR 1452
    BEGIN
        ROLLBACK;
        SET outOrderId = NULL;
        SET outMsg = 'Error: Invalid Customer, Laptop or Vendor ID';
    END;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET outOrderId = NULL;
        SET outMsg = 'Error: Order failed (out of stock or wrong quantity)';
    END;

    START TRANSACTION;
    SELECT Current_Price INTO vPrice FROM Vendor_Listing
    WHERE Vendor_ID = inVendorId AND Laptop_ID = inLaptopId;

    INSERT INTO Orders (Customer_ID, Order_Date, Order_Status)
    VALUES (inCustomerId, NOW(), 'Pending');
    SET outOrderId = LAST_INSERT_ID();

    INSERT INTO Order_Item
        (Order_ID, Laptop_ID, Vendor_ID, Quantity, Purchased_Price)
    VALUES (outOrderId, inLaptopId, inVendorId, inQuantity, vPrice);
    COMMIT;
    SET outMsg = 'Success: Order placed';
END$$
DELIMITER ;

-- B4. PROCEDURE: AddLaptopReview
DROP PROCEDURE IF EXISTS AddLaptopReview;
DELIMITER $$
CREATE PROCEDURE AddLaptopReview(
    IN inCustomerId INT, IN inLaptopId INT, IN inRating TINYINT,
    IN inComment VARCHAR(1000), OUT outMsg VARCHAR(150))
BEGIN
    DECLARE EXIT HANDLER FOR 1062
        SET outMsg = 'Error: You have already reviewed this laptop';
    DECLARE EXIT HANDLER FOR 1452
        SET outMsg = 'Error: Invalid Customer or Laptop ID';
    DECLARE EXIT HANDLER FOR 3819
        SET outMsg = 'Error: Rating must be between 1 and 5';
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
        SET outMsg = 'Error: Review could not be saved';

    INSERT INTO Review (Customer_ID, Laptop_ID, Rating, Comment, Review_Date)
    VALUES (inCustomerId, inLaptopId, inRating, inComment, NOW());
    SET outMsg = 'Success: Review added';
END$$
DELIMITER ;

-- C5. FUNCTION: GetAverageRating
DROP FUNCTION IF EXISTS GetAverageRating;
DELIMITER $$
CREATE FUNCTION GetAverageRating(inLaptopId INT)
RETURNS DECIMAL(3,2)
READS SQL DATA
BEGIN
    DECLARE vCount INT;
    DECLARE vAvg DECIMAL(3,2);

    SELECT COUNT(*) INTO vCount FROM Laptop WHERE Laptop_ID = inLaptopId;
    IF vCount = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Invalid Laptop ID';
    END IF;

    SELECT IFNULL(AVG(Rating), 0) INTO vAvg FROM Review
    WHERE Laptop_ID = inLaptopId;
    RETURN vAvg;
END$$
DELIMITER ;

-- C6. FUNCTION: CalcSavingsPercent
DROP FUNCTION IF EXISTS CalcSavingsPercent;
DELIMITER $$
CREATE FUNCTION CalcSavingsPercent(inLaptopId INT)
RETURNS DECIMAL(5,2)
READS SQL DATA
BEGIN
    DECLARE vCount INT;
    DECLARE vStock INT;
    DECLARE vMin DECIMAL(10,2);
    DECLARE vMax DECIMAL(10,2);

    SELECT COUNT(*) INTO vCount FROM Laptop WHERE Laptop_ID = inLaptopId;
    IF vCount = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Invalid Laptop ID';
    END IF;

    SELECT COUNT(*), MIN(Current_Price), MAX(Current_Price) INTO vStock, vMin, vMax
    FROM Vendor_Listing WHERE Laptop_ID = inLaptopId AND Stock_Status = 'InStock';

    IF vStock < 2 OR vMax = 0 THEN
        RETURN 0.00;
    END IF;
    RETURN ROUND((vMax - vMin) / vMax * 100, 2);
END$$
DELIMITER ;

-- D7. TRIGGER: CheckStock_BeforeInsert
DROP TRIGGER IF EXISTS CheckStock_BeforeInsert;
DELIMITER $$
CREATE TRIGGER CheckStock_BeforeInsert
BEFORE INSERT ON Order_Item
FOR EACH ROW
BEGIN
    DECLARE vStatus VARCHAR(20);
    DECLARE vPrice DECIMAL(10,2);

    SELECT Stock_Status, Current_Price INTO vStatus, vPrice FROM Vendor_Listing
    WHERE Vendor_ID = NEW.Vendor_ID AND Laptop_ID = NEW.Laptop_ID;

    IF vStatus IS NULL OR vStatus <> 'InStock' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Order blocked: item is not in stock';
    END IF;
    IF NEW.Quantity <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Order blocked: quantity must be above 0';
    END IF;
    IF NEW.Purchased_Price IS NULL OR NEW.Purchased_Price <= 0 THEN
        SET NEW.Purchased_Price = vPrice;
    END IF;
END$$
DELIMITER ;

-- D8. TRIGGER: SyncOrder_AfterPayment
DROP TRIGGER IF EXISTS SyncOrder_AfterPayment;
DELIMITER $$
CREATE TRIGGER SyncOrder_AfterPayment
AFTER UPDATE ON Payment
FOR EACH ROW
BEGIN
    IF OLD.Payment_Status = 'Successful'
       AND NEW.Payment_Status IN ('Pending', 'Failed') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'A Successful payment cannot be reverted';
    END IF;
    IF NEW.Payment_Status = 'Successful' AND OLD.Payment_Status <> 'Successful' THEN
        UPDATE Orders SET Order_Status = 'Paid' WHERE Order_ID = NEW.Order_ID;
    END IF;
    IF NEW.Payment_Status = 'Refunded' AND OLD.Payment_Status <> 'Refunded' THEN
        UPDATE Orders SET Order_Status = 'Cancelled' WHERE Order_ID = NEW.Order_ID;
    END IF;
END$$
DELIMITER ;



-- PART 2 : EXECUTION (run in this order)
-- Lines starting with "-- >>" raise an error on purpose.
-- Remove the "-- >> " prefix and run them one at a time.


-- 1. Cursor: best vendor deals
CALL GetBestVendorDeals();

-- 2. Cursor: customer order summary
CALL GetCustomerOrderSummary();

-- 3. Procedure: place order
-- Valid order
CALL PlaceNewOrder(3, 3, 2, 1, @orderId, @msg);
SELECT @orderId AS Order_ID, @msg AS Message;
-- Error: Vendor 2 / Laptop 2 is OutOfStock
CALL PlaceNewOrder(1, 2, 2, 1, @orderId, @msg);
SELECT @orderId AS Order_ID, @msg AS Message;
-- Error: Customer 99 does not exist
CALL PlaceNewOrder(99, 3, 1, 1, @orderId, @msg);
SELECT @orderId AS Order_ID, @msg AS Message;

-- 4. Procedure: add review
-- Valid review
CALL AddLaptopReview(3, 2, 4, 'Great laptop', @msg);
SELECT @msg AS Message;
-- Error 1062: duplicate review
CALL AddLaptopReview(1, 3, 5, 'Again', @msg);
SELECT @msg AS Message;
-- Error 1452: customer does not exist
CALL AddLaptopReview(99, 3, 4, 'Unknown user', @msg);
SELECT @msg AS Message;
-- Error 3819: rating out of range
CALL AddLaptopReview(2, 3, 9, 'Too high', @msg);
SELECT @msg AS Message;

-- 5 and 6. Functions used inside SELECT
SELECT Laptop_ID, Model_Name,
       GetAverageRating(Laptop_ID) AS Avg_Rating,
       CalcSavingsPercent(Laptop_ID) AS Savings_Percent
FROM Laptop;
-- Error: laptop 99 does not exist
-- >> SELECT GetAverageRating(99);
-- >> SELECT CalcSavingsPercent(99);

-- 7. Trigger: BEFORE INSERT on Order_Item
-- Valid: price 0 is replaced by 78990.00
INSERT INTO Order_Item
    (Order_ID, Laptop_ID, Vendor_ID, Quantity, Purchased_Price)
VALUES (2, 3, 1, 1, 0);
SELECT * FROM Order_Item WHERE Order_ID = 2;
-- Error: OutOfStock item
-- >> INSERT INTO Order_Item
-- >>     (Order_ID, Laptop_ID, Vendor_ID, Quantity, Purchased_Price)
-- >> VALUES (2, 2, 2, 1, 161990);
-- Error: quantity 0
-- >> INSERT INTO Order_Item
-- >>     (Order_ID, Laptop_ID, Vendor_ID, Quantity, Purchased_Price)
-- >> VALUES (2, 2, 1, 0, 159990);

-- 8. Trigger: AFTER UPDATE on Payment
-- Before: order 2 is Pending
SELECT Order_ID, Order_Status FROM Orders WHERE Order_ID = 2;
-- Valid: Pending -> Successful
UPDATE Payment SET Payment_Status = 'Successful' WHERE Payment_ID = 2;
-- After: order 2 is Paid
SELECT Order_ID, Order_Status FROM Orders WHERE Order_ID = 2;
-- Error: Successful -> Pending is blocked
 UPDATE Payment SET Payment_Status = 'Pending' WHERE Payment_ID = 2;