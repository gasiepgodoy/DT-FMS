CREATE DATABASE mes_fms
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_0900_ai_ci;
USE mes_fms;

-- @block tabela Products
CREATE TABLE Products (
    product_type CHAR(1) NOT NULL,
    Station1Stop TINYINT(1) NULL DEFAULT 0,
    Station1Op varchar(50) NULL,
    Station2Stop TINYINT(1) NULL DEFAULT 0,
    Station2Op varchar(50) NULL,
    Station3Stop TINYINT(1) NULL DEFAULT 0,
    Station3Op varchar(50) NULL,
    Station4Stop TINYINT(1) NULL DEFAULT 0,
    Station4Op varchar(50) NULL,
    Station5Stop TINYINT(1) NULL DEFAULT 0,
    Station5Op varchar(50) NULL,
    Station6Stop TINYINT(1) NULL DEFAULT 0,
    Station6Op varchar(50) NULL,
    PRIMARY KEY (product_type)
)ENGINE=InnoDB;

-- @block insert products
INSERT INTO Products
    (product_type, Station1Stop, Station1Op, Station2Stop, Station2Op,
     Station3Stop, Station3Op, Station4Stop, Station4Op)
VALUES
    ('A', 1, 'Move Cart', 1, 'Drop Front Cover', 1, 'Drill Both Holes', 0, NULL),
    ('B', 1, 'Move Cart', 1, 'Drop Front Cover', 1, 'Drill Left Hole',  1, 'Camera Inspection'),
    ('C', 1, 'Move Cart', 1, 'Drop Front Cover', 1, 'Drill Right Hole', 0, NULL);

-- @block tabela orders
CREATE TABLE Orders (
    order_id INT NOT NULL,
    nb_product INT NOT NULL,
    product_type CHAR(1) NULL,
    status ENUM('WAITING','IN_PROGRESS','PAUSED','FINISHED') NULL,
    PRIMARY KEY (order_id),
    FOREIGN KEY (product_type) REFERENCES Products (product_type)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT
) ENGINE = InnoDB;

-- @block tabela Production
CREATE TABLE Production (
    productSN INT NOT NULL,
    order_id INT NULL,
    cart_id INT NULL,
    current_station ENUM('Station1','Station2','Station3','Station4','Station5','Station6') NULL,
    visited_stations VARCHAR(255) NULL,
    status ENUM('WAITING','IN_PROGRESS','PAUSED','FINISHED') NULL,
    PRIMARY KEY (productSN),
    FOREIGN KEY (order_id) REFERENCES Orders (order_id)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT
) ENGINE = InnoDB;

-- @block tabela Stations
CREATE TABLE Stations (
    station_id     TINYINT     NOT NULL,
    name           VARCHAR(30) NOT NULL,
    plc_number     SMALLINT    NULL,
    conveyor_stop  TINYINT     NOT NULL,
    PRIMARY KEY (station_id),
    UNIQUE (conveyor_stop)
) ENGINE = InnoDB;

-- @block cadastro das estações
INSERT INTO Stations (station_id, name, plc_number, conveyor_stop) VALUES
    (1, 'Testing',    70,   24),
    (2, 'Processing', 100,  25),
    (3, 'Vision',     NULL, 26),
    (4, 'Robot',      30,   27),
    (5, 'Storage',    40,   28),
    (6, 'Sorting',    60,   29);

-- @block Stations: estações auxiliares
ALTER TABLE Stations
    MODIFY conveyor_stop TINYINT NULL,
    ADD COLUMN serves_station TINYINT NULL,
    ADD FOREIGN KEY (serves_station) REFERENCES Stations (station_id);

INSERT INTO Stations (station_id, name, plc_number, conveyor_stop, serves_station) VALUES
    (7, 'Distribution', 80, NULL, 1),
    (8, 'Handling 2',   90, NULL, 2),
    (9, 'Handling 1',   50, NULL, 6);

-- @block tabela Operations
CREATE TABLE Operations (
    operation_id  INT         NOT NULL AUTO_INCREMENT,
    station_id    TINYINT     NOT NULL,
    name          VARCHAR(50) NOT NULL,
    opc_tag       VARCHAR(50) NULL,
    PRIMARY KEY (operation_id),
    UNIQUE (station_id, name),
    FOREIGN KEY (station_id) REFERENCES Stations (station_id)
        ON DELETE RESTRICT ON UPDATE RESTRICT
) ENGINE = InnoDB;

-- @block cadastro das operações
INSERT INTO Operations (station_id, name, opc_tag) VALUES
    (7, 'Single',             'C_85_Single'),
    (7, 'Continuous',         'C_85_Continuous'),
    (7, 'Counted',            'C_85_Counted'),
    (1, 'Identified',         'C_75_Identified80'),
    (1, 'Requested',          'C_75_Requested80'),
    (2, 'Test Only',          'C_105_Test'),
    (2, 'Test + Drill',       'C_105_TestDrill'),
    (2, 'Rotation',           'C_105_Rotation'),
    (3, 'Camera Inspection',  NULL),
    (4, 'Routine 1',          'C_30_Robot1'),
    (4, 'Routine 2',          'C_30_Robot2'),
    (5, 'Store',              'C_45_StorePart'),
    (5, 'Retrieve',           'C_45_RetrievePart'),
    (6, 'RBS Output',         'C_65_RBS_Output'),
    (6, 'RSB Output',         'C_65_RSB_Output'),
    (6, 'BRS Output',         'C_65_BRS_Output'),
    (6, 'BSR Output',         'C_65_BSR_Output'),
    (6, 'SRB Output',         'C_65_SRB_Output'),
    (6, 'SBR Output',         'C_65_SBR_Output');

-- @block Products: remove as operações em texto
ALTER TABLE Products
    DROP COLUMN Station1Op, DROP COLUMN Station2Op, DROP COLUMN Station3Op,
    DROP COLUMN Station4Op, DROP COLUMN Station5Op, DROP COLUMN Station6Op;

-- @block Products: operações por id, cor e modo da Distribution
ALTER TABLE Products
    ADD COLUMN part_color ENUM('RED','BLACK','SILVER') NULL AFTER product_type,
    ADD COLUMN DistributionOp INT NULL AFTER part_color,
    ADD COLUMN Station1Op INT NULL AFTER Station1Stop,
    ADD COLUMN Station2Op INT NULL AFTER Station2Stop,
    ADD COLUMN Station3Op INT NULL AFTER Station3Stop,
    ADD COLUMN Station4Op INT NULL AFTER Station4Stop,
    ADD COLUMN Station5Op INT NULL AFTER Station5Stop,
    ADD COLUMN Station6Op INT NULL AFTER Station6Stop,
    ADD FOREIGN KEY (DistributionOp) REFERENCES Operations (operation_id),
    ADD FOREIGN KEY (Station1Op) REFERENCES Operations (operation_id),
    ADD FOREIGN KEY (Station2Op) REFERENCES Operations (operation_id),
    ADD FOREIGN KEY (Station3Op) REFERENCES Operations (operation_id),
    ADD FOREIGN KEY (Station4Op) REFERENCES Operations (operation_id),
    ADD FOREIGN KEY (Station5Op) REFERENCES Operations (operation_id),
    ADD FOREIGN KEY (Station6Op) REFERENCES Operations (operation_id);

-- @block receitas A, B, C (Config Setups 1, 2, 3)
UPDATE Products SET
    part_color = NULL,  DistributionOp = 1,
    Station1Stop = 1, Station1Op = 4,
    Station2Stop = 1, Station2Op = 6,
    Station3Stop = 0, Station3Op = NULL,
    Station4Stop = 1, Station4Op = 10,
    Station5Stop = 1, Station5Op = 12,
    Station6Stop = 1, Station6Op = 14
WHERE product_type = 'A';

UPDATE Products SET
    part_color = 'RED', DistributionOp = 1,
    Station1Stop = 1, Station1Op = 5,
    Station2Stop = 1, Station2Op = 7,
    Station3Stop = 0, Station3Op = NULL,
    Station4Stop = 1, Station4Op = 11,
    Station5Stop = 1, Station5Op = 13,
    Station6Stop = 1, Station6Op = 14
WHERE product_type = 'B';

UPDATE Products SET
    part_color = 'BLACK', DistributionOp = 1,
    Station1Stop = 1, Station1Op = 5,
    Station2Stop = 1, Station2Op = 8,
    Station3Stop = 0, Station3Op = NULL,
    Station4Stop = 1, Station4Op = 11,
    Station5Stop = 1, Station5Op = 13,
    Station6Stop = 1, Station6Op = 14
WHERE product_type = 'C';

-- @block tabela Carts
CREATE TABLE Carts (
    cart_id          INT       NOT NULL,
    current_station  TINYINT   NULL,
    status           ENUM('FREE','BUSY','MAINTENANCE') NOT NULL DEFAULT 'FREE',
    updated_at       DATETIME  NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (cart_id),
    FOREIGN KEY (current_station) REFERENCES Stations (station_id)
) ENGINE = InnoDB;

INSERT INTO Carts (cart_id) VALUES (1), (2), (3);

ALTER TABLE Production
    ADD FOREIGN KEY (cart_id) REFERENCES Carts (cart_id);

-- @block tabela Station_Status
CREATE TABLE Station_Status (
    station_id   TINYINT    NOT NULL,
    available    TINYINT(1) NOT NULL DEFAULT 0,
    initialized  TINYINT(1) NOT NULL DEFAULT 0,
    auto_mode    TINYINT(1) NOT NULL DEFAULT 0,
    updated_at   DATETIME   NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (station_id),
    FOREIGN KEY (station_id) REFERENCES Stations (station_id)
) ENGINE = InnoDB;

INSERT INTO Station_Status (station_id)
SELECT station_id FROM Stations;

-- @block tabela Production_Events
CREATE TABLE Production_Events (
    event_id      BIGINT   NOT NULL AUTO_INCREMENT,
    productSN     INT      NOT NULL,
    station_id    TINYINT  NOT NULL,
    operation_id  INT      NULL,
    cart_id       INT      NULL,
    arrived_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    left_at       DATETIME NULL,
    result        ENUM('OK','WRONG_PART','TEST_FAIL','ERROR') NULL,
    PRIMARY KEY (event_id),
    INDEX (productSN),
    FOREIGN KEY (productSN)    REFERENCES Production (productSN),
    FOREIGN KEY (station_id)   REFERENCES Stations (station_id),
    FOREIGN KEY (operation_id) REFERENCES Operations (operation_id),
    FOREIGN KEY (cart_id)      REFERENCES Carts (cart_id)
) ENGINE = InnoDB;

-- @block tabela Inventory
CREATE TABLE Inventory (
    inventory_id  INT      NOT NULL AUTO_INCREMENT,
    station_id    TINYINT  NOT NULL,
    item          ENUM('PART','COVER') NOT NULL,
    part_color    ENUM('RED','BLACK','SILVER','NONE') NOT NULL DEFAULT 'NONE',
    quantity      INT      NOT NULL DEFAULT 0,
    updated_at    DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (inventory_id),
    UNIQUE (station_id, item, part_color),
    CHECK (quantity >= 0),
    FOREIGN KEY (station_id) REFERENCES Stations (station_id)
) ENGINE = InnoDB;

INSERT INTO Inventory (station_id, item, part_color) VALUES
    (7, 'PART',  'NONE'),
    (4, 'COVER', 'NONE'),
    (5, 'PART',  'RED'),
    (5, 'PART',  'BLACK'),
    (5, 'PART',  'SILVER');

-- @block Orders: prioridade, datas e estados novos
ALTER TABLE Orders
    ADD COLUMN priority    TINYINT  NOT NULL DEFAULT 0 AFTER product_type,
    ADD COLUMN created_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    ADD COLUMN started_at  DATETIME NULL,
    ADD COLUMN finished_at DATETIME NULL,
    MODIFY status ENUM('WAITING','IN_PROGRESS','PAUSED','FINISHED','REJECTED','ERROR')
        NOT NULL DEFAULT 'WAITING',
    ADD INDEX (status, priority, created_at);

-- @block onde existe Orders
SELECT TABLE_SCHEMA, TABLE_NAME
FROM information_schema.TABLES
WHERE TABLE_NAME = 'orders';

SELECT TABLE_SCHEMA, COLUMN_NAME
FROM information_schema.COLUMNS
WHERE TABLE_NAME = 'orders';

--@block
ALTER TABLE production DROP FOREIGN KEY production_ibfk_1;
ALTER TABLE Orders MODIFY order_id INT NOT NULL AUTO_INCREMENT;
ALTER TABLE production ADD CONSTRAINT production_ibfk_1
  FOREIGN KEY (order_id) REFERENCES Orders(order_id);

--@block correção
ALTER TABLE Production MODIFY current_station
  ENUM('Station1','Station2','Station3','Station4','Station5','Station6','OUT') NULL;

--@block
ALTER TABLE Tag_History
    ADD COLUMN cart_id INT NULL AFTER value,
    ADD FOREIGN KEY (cart_id) REFERENCES Carts (cart_id);

--@block
CREATE USER 'nodered'@'%' IDENTIFIED BY '12345678';
GRANT ALL PRIVILEGES ON mes_fms.* TO 'nodered'@'%';
FLUSH PRIVILEGES;