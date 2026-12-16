DROP DATABASE IF EXISTS techwiser;
CREATE DATABASE techwiser;
USE techwiser;

-- 1. Customer
CREATE TABLE Customer (
    Customer_ID       INT AUTO_INCREMENT PRIMARY KEY,
    First_Name        VARCHAR(50)  NOT NULL,
    Last_Name         VARCHAR(50)  NOT NULL,
    Email             VARCHAR(100) NOT NULL UNIQUE,
    Registration_Date DATE         NOT NULL DEFAULT (CURRENT_DATE),
    Ship_Street       VARCHAR(150) NOT NULL,
    Ship_City         VARCHAR(60)  NOT NULL,
    Ship_State        VARCHAR(60)  NOT NULL,
    Ship_ZIP          VARCHAR(10)  NOT NULL
);

-- 2. Customer_Phone (1NF Decomposition of Multivalued Phone)
CREATE TABLE Customer_Phone (
    Customer_ID INT         NOT NULL,
    Phone       VARCHAR(15) NOT NULL,
    PRIMARY KEY (Customer_ID, Phone),
    CONSTRAINT fk_phone_customer FOREIGN KEY (Customer_ID)
        REFERENCES Customer(Customer_ID) ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT chk_phone_digits CHECK (Phone REGEXP '^[0-9]{7,15}$')
);

-- 3. Vendor
CREATE TABLE Vendor (
    Vendor_ID       INT AUTO_INCREMENT PRIMARY KEY,
    Vendor_Name     VARCHAR(100) NOT NULL UNIQUE,
    Website_URL     VARCHAR(255) NOT NULL,
    API_Endpoint    VARCHAR(255),
    Support_Contact VARCHAR(100)
);

-- 4. Laptop
CREATE TABLE Laptop (
    Laptop_ID      INT AUTO_INCREMENT PRIMARY KEY,
    Brand_Name     VARCHAR(50)   NOT NULL,
    Model_Name     VARCHAR(100)  NOT NULL,
    Release_Year   YEAR          NOT NULL,
    Base_Weight_kg DECIMAL(4,2)  NOT NULL,
    Form_Factor    VARCHAR(30)   NOT NULL,
    CONSTRAINT uq_laptop_brand_model UNIQUE (Brand_Name, Model_Name),
    CONSTRAINT chk_laptop_year CHECK (Release_Year BETWEEN 2000 AND 2100),
    CONSTRAINT chk_laptop_weight CHECK (Base_Weight_kg > 0)
);

-- 5. Specification (Weak Entity owned by Laptop)
CREATE TABLE Specification (
    Laptop_ID        INT          NOT NULL,
    Config_Seq       INT          NOT NULL,
    Processor_Family VARCHAR(60)  NOT NULL,
    RAM_GB           SMALLINT     NOT NULL,
    Storage_GB       INT          NOT NULL,
    Display_Size     DECIMAL(3,1) NOT NULL,
    GPU_Model        VARCHAR(80)  NOT NULL,
    Battery_Whr      DECIMAL(5,1) NOT NULL,
    PRIMARY KEY (Laptop_ID, Config_Seq),
    CONSTRAINT fk_spec_laptop FOREIGN KEY (Laptop_ID)
        REFERENCES Laptop(Laptop_ID) ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT chk_spec_seq     CHECK (Config_Seq > 0),
    CONSTRAINT chk_spec_ram     CHECK (RAM_GB > 0),
    CONSTRAINT chk_spec_storage CHECK (Storage_GB > 0),
    CONSTRAINT chk_spec_display CHECK (Display_Size > 0),
    CONSTRAINT chk_spec_battery CHECK (Battery_Whr > 0)
);

-- 6. Vendor_Listing (M:N Lists Relationship)
CREATE TABLE Vendor_Listing (
    Vendor_ID     INT           NOT NULL,
    Laptop_ID     INT           NOT NULL,
    Current_Price DECIMAL(10,2) NOT NULL,
    Stock_Status  VARCHAR(15)   NOT NULL DEFAULT 'InStock',
    Product_URL   VARCHAR(500)  NOT NULL,
    PRIMARY KEY (Vendor_ID, Laptop_ID),
    CONSTRAINT fk_vl_vendor FOREIGN KEY (Vendor_ID)
        REFERENCES Vendor(Vendor_ID) ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_vl_laptop FOREIGN KEY (Laptop_ID)
        REFERENCES Laptop(Laptop_ID) ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT chk_vl_price  CHECK (Current_Price > 0),
    CONSTRAINT chk_vl_status CHECK (Stock_Status IN ('InStock', 'OutOfStock', 'Discontinued'))
);

-- 7. Comparison
CREATE TABLE Comparison (
    Comparison_ID    INT AUTO_INCREMENT PRIMARY KEY,
    Customer_ID      INT          NOT NULL,
    Comparison_Title VARCHAR(100) NOT NULL,
    Date_Created     DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Last_Modified    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT fk_comparison_customer FOREIGN KEY (Customer_ID)
        REFERENCES Customer(Customer_ID) ON UPDATE CASCADE ON DELETE CASCADE
);

-- 8. Comparison_Laptop (M:N Includes Relationship)
CREATE TABLE Comparison_Laptop (
    Comparison_ID INT              NOT NULL,
    Laptop_ID     INT              NOT NULL,
    Display_Order TINYINT UNSIGNED NOT NULL,
    PRIMARY KEY (Comparison_ID, Laptop_ID),
    CONSTRAINT uq_cl_position UNIQUE (Comparison_ID, Display_Order),
    CONSTRAINT fk_cl_comparison FOREIGN KEY (Comparison_ID)
        REFERENCES Comparison(Comparison_ID) ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_cl_laptop FOREIGN KEY (Laptop_ID)
        REFERENCES Laptop(Laptop_ID) ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT chk_cl_order CHECK (Display_Order >= 1)
);

-- 9. Orders
CREATE TABLE Orders (
    Order_ID     INT AUTO_INCREMENT PRIMARY KEY,
    Customer_ID  INT         NOT NULL,
    Order_Date   DATETIME    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Order_Status VARCHAR(12) NOT NULL DEFAULT 'Pending',
    CONSTRAINT fk_orders_customer FOREIGN KEY (Customer_ID)
        REFERENCES Customer(Customer_ID) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_order_status CHECK (Order_Status IN ('Pending', 'Paid', 'Processing', 'Shipped', 'Cancelled'))
);

-- 10. Order_Item (M:N Contains Relationship)
CREATE TABLE Order_Item (
    Order_ID        INT           NOT NULL,
    Laptop_ID       INT           NOT NULL,
    Vendor_ID       INT           NOT NULL,
    Quantity        INT UNSIGNED  NOT NULL DEFAULT 1,
    Purchased_Price DECIMAL(10,2) NOT NULL,
    PRIMARY KEY (Order_ID, Laptop_ID),
    CONSTRAINT fk_oi_order FOREIGN KEY (Order_ID)
        REFERENCES Orders(Order_ID) ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_oi_laptop FOREIGN KEY (Laptop_ID)
        REFERENCES Laptop(Laptop_ID) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_oi_listing FOREIGN KEY (Vendor_ID, Laptop_ID)
        REFERENCES Vendor_Listing(Vendor_ID, Laptop_ID) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_oi_qty   CHECK (Quantity > 0),
    CONSTRAINT chk_oi_price CHECK (Purchased_Price > 0)
);

-- 11. Payment
CREATE TABLE Payment (
    Payment_ID            INT AUTO_INCREMENT PRIMARY KEY,
    Order_ID              INT           NOT NULL,
    Payment_Date          DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Amount_Paid           DECIMAL(10,2) NOT NULL,
    Payment_Method        VARCHAR(20)   NOT NULL,
    Transaction_Reference VARCHAR(50)   UNIQUE,
    Payment_Status        VARCHAR(12)   NOT NULL DEFAULT 'Pending',
    CONSTRAINT fk_payment_order FOREIGN KEY (Order_ID)
        REFERENCES Orders(Order_ID) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_payment_amount CHECK (Amount_Paid > 0),
    CONSTRAINT chk_payment_method CHECK (Payment_Method IN ('UPI', 'Credit Card', 'Debit Card', 'Net Banking', 'Cash on Delivery')),
    CONSTRAINT chk_payment_status CHECK (Payment_Status IN ('Pending', 'Successful', 'Failed', 'Refunded'))
);

-- 12. Review
CREATE TABLE Review (
    Review_ID   INT AUTO_INCREMENT PRIMARY KEY,
    Customer_ID INT           NOT NULL,
    Laptop_ID   INT           NOT NULL,
    Rating      TINYINT       NOT NULL,
    Comment     VARCHAR(1000),
    Review_Date DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_review_once UNIQUE (Customer_ID, Laptop_ID),
    CONSTRAINT fk_review_customer FOREIGN KEY (Customer_ID)
        REFERENCES Customer(Customer_ID) ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_review_laptop FOREIGN KEY (Laptop_ID)
        REFERENCES Laptop(Laptop_ID) ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT chk_review_rating CHECK (Rating BETWEEN 1 AND 5)
);

-- Derived Attribute View: Order_Total (Matches Phase 2 exactly)
CREATE VIEW Order_Total AS
SELECT o.Order_ID,
       SUM(oi.Quantity * oi.Purchased_Price) AS Total_Amount
FROM Orders o
JOIN Order_Item oi ON oi.Order_ID = o.Order_ID
GROUP BY o.Order_ID;

SHOW TABLES;

-- 1. Insert Randomized Customers
INSERT INTO Customer (First_Name, Last_Name, Email, Registration_Date, Ship_Street, Ship_City, Ship_State, Ship_ZIP) VALUES
('Aarav', 'Sharma', 'aarav.sharma@example.com', '2026-08-01', '10 Park Street', 'Delhi', 'Delhi', '110001'),
('Priya', 'Patel', 'priya.patel@example.com', '2026-08-05', '22 MG Road', 'Mumbai', 'Maharashtra', '400001'),
('Rahul', 'Verma', 'rahul.verma@example.com', '2026-08-10', '45 Residency Road', 'Bangalore', 'Karnataka', '560025');

-- 2. Insert Randomized Customer Phones
INSERT INTO Customer_Phone (Customer_ID, Phone) VALUES
(1, '9811122233'),
(1, '9822233344'),
(2, '9833344455'),
(3, '9844455566');

-- 3. Insert Vendors
INSERT INTO Vendor (Vendor_Name, Website_URL, API_Endpoint, Support_Contact) VALUES
('Amazon India', 'https://www.amazon.in', 'https://mockapi.io/api/v1/Amazon_Products', 'cs-reply@amazon.in'),
('Flipkart', 'https://www.flipkart.com', 'https://mockapi.io/api/v1/Flipkart_Products', 'cs@flipkart.com');

-- 4. Insert Laptops
INSERT INTO Laptop (Brand_Name, Model_Name, Release_Year, Base_Weight_kg, Form_Factor) VALUES
('Apple', 'MacBook Air M3', 2024, 1.24, 'Ultrabook'),
('ASUS', 'ROG Zephyrus G14', 2025, 1.50, 'Gaming'),
('Lenovo', 'LOQ 15 Gen 9', 2025, 2.38, 'Gaming');

-- 5. Insert Specifications
INSERT INTO Specification (Laptop_ID, Config_Seq, Processor_Family, RAM_GB, Storage_GB, Display_Size, GPU_Model, Battery_Whr) VALUES
(1, 1, 'Apple M3 8-Core', 16, 512, 13.6, 'Integrated 10-Core GPU', 52.6),
(2, 1, 'AMD Ryzen 9 8945HS', 16, 1024, 14.0, 'NVIDIA RTX 4060 8GB', 73.0),
(3, 1, 'Intel Core i5-13450HX', 16, 512, 15.6, 'NVIDIA RTX 4050 6GB', 60.0),
(3, 2, 'Intel Core i7-13650HX', 24, 1024, 15.6, 'NVIDIA RTX 4060 8GB', 60.0);

-- 6. Insert Vendor Listings
INSERT INTO Vendor_Listing (Vendor_ID, Laptop_ID, Current_Price, Stock_Status, Product_URL) VALUES
(1, 1, 114900.00, 'InStock', 'https://www.amazon.in/dp/macbook-air-m3'),
(2, 1, 112990.00, 'InStock', 'https://www.flipkart.com/apple-macbook-air-m3'),
(1, 2, 159990.00, 'InStock', 'https://www.amazon.in/dp/asus-zephyrus-g14'),
(2, 2, 161990.00, 'OutOfStock', 'https://www.flipkart.com/asus-zephyrus-g14'),
(1, 3, 78990.00,  'InStock', 'https://www.amazon.in/dp/lenovo-loq-15'),
(2, 3, 76490.00,  'InStock', 'https://www.flipkart.com/lenovo-loq-15');

-- 7. Insert Comparisons
INSERT INTO Comparison (Customer_ID, Comparison_Title) VALUES
(1, 'Developer Laptops 2026'),
(2, 'Ultrabook vs Gaming Comparison');

-- 8. Insert Comparison Laptops
INSERT INTO Comparison_Laptop (Comparison_ID, Laptop_ID, Display_Order) VALUES
(1, 2, 1),
(1, 3, 2),
(2, 1, 1),
(2, 2, 2);

-- 9. Insert Orders
INSERT INTO Orders (Customer_ID, Order_Status) VALUES
(1, 'Paid'),
(2, 'Pending');

-- 10. Insert Order Items
INSERT INTO Order_Item (Order_ID, Laptop_ID, Vendor_ID, Quantity, Purchased_Price) VALUES
(1, 3, 2, 1, 76490.00),
(2, 1, 2, 1, 112990.00);

-- 11. Insert Payments
INSERT INTO Payment (Order_ID, Amount_Paid, Payment_Method, Transaction_Reference, Payment_Status) VALUES
(1, 76490.00,  'UPI',         'UPI20261113998811', 'Successful'),
(2, 112990.00, 'Credit Card', 'CC20261113776655',  'Pending');

-- 12. Insert Reviews
INSERT INTO Review (Customer_ID, Laptop_ID, Rating, Comment) VALUES
(1, 3, 5, 'Great build quality and handles heavy workloads efficiently!'),
(2, 1, 4, 'Excellent battery life, highly portable for daily use.');

SHOW FULL TABLES
IN techwiser;

SELECT 
    c.Comparison_Title,
    cl.Display_Order AS Slot,
    CONCAT(l.Brand_Name, ' ', l.Model_Name) AS Laptop,
    s.Processor_Family,
    s.RAM_GB,
    s.GPU_Model,
    v.Vendor_Name,
    vl.Current_Price,
    vl.Stock_Status
FROM Comparison c
JOIN Comparison_Laptop cl ON c.Comparison_ID = cl.Comparison_ID
JOIN Laptop l             ON cl.Laptop_ID = l.Laptop_ID
JOIN Specification s      ON l.Laptop_ID = s.Laptop_ID AND s.Config_Seq = 1
JOIN Vendor_Listing vl    ON l.Laptop_ID = vl.Laptop_ID
JOIN Vendor v             ON vl.Vendor_ID = v.Vendor_ID
WHERE c.Comparison_ID = 1
ORDER BY cl.Display_Order, vl.Current_Price ASC;


SELECT 
    o.Order_ID,
    CONCAT(cu.First_Name, ' ', cu.Last_Name) AS Customer_Name,
    CONCAT(l.Brand_Name, ' ', l.Model_Name) AS Purchased_Laptop,
    v.Vendor_Name AS Fulfilled_By,
    oi.Quantity,
    oi.Purchased_Price,
    ot.Total_Amount AS Derived_Order_Total,
    p.Payment_Method,
    p.Payment_Status
FROM Orders o
JOIN Customer cu    ON o.Customer_ID = cu.Customer_ID
JOIN Order_Item oi  ON o.Order_ID = oi.Order_ID
JOIN Laptop l       ON oi.Laptop_ID = l.Laptop_ID
JOIN Vendor v       ON oi.Vendor_ID = v.Vendor_ID
JOIN Order_Total ot ON o.Order_ID = ot.Order_ID
LEFT JOIN Payment p ON o.Order_ID = p.Order_ID;

-- Test 1: Foreign Key Constraint Violation (Non-existent Customer_ID = 999)
INSERT INTO Orders (Customer_ID, Order_Status) VALUES (999, 'Pending');

-- Test 2: BCNF Candidate Key / UNIQUE Constraint Violation (Customer 1 reviewing Laptop 3 twice)
INSERT INTO Review (Customer_ID, Laptop_ID, Rating, Comment) VALUES (1, 3, 2, 'Duplicate review test');

-- Test 3: CHECK Constraint Violation (Rating = 9 is outside 1..5)
INSERT INTO Review (Customer_ID, Laptop_ID, Rating, Comment) VALUES (3, 1, 9, 'Invalid rating');