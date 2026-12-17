-- ОБДЗ, лабораторні №1 і №3. Варіант 41: БД «Снек-автомати» (IoT)
-- Студент: Копак Максим, ІР-22
-- Скрипт можна запускати повторно: таблиці спочатку видаляються (DROP TABLE IF EXISTS).

CREATE DATABASE IF NOT EXISTS snack_vending
    CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE snack_vending;

SET FOREIGN_KEY_CHECKS = 0;
DROP TABLE IF EXISTS coin_refill;
DROP TABLE IF EXISTS cash_collection;
DROP TABLE IF EXISTS sales_report_item;
DROP TABLE IF EXISTS sales_report;
DROP TABLE IF EXISTS loading_item;
DROP TABLE IF EXISTS loading;
DROP TABLE IF EXISTS menu_item;
DROP TABLE IF EXISTS vending_machine;
DROP TABLE IF EXISTS technician;
DROP TABLE IF EXISTS product;
DROP TABLE IF EXISTS category;
DROP TABLE IF EXISTS brand;
DROP TABLE IF EXISTS location;
SET FOREIGN_KEY_CHECKS = 1;

-- ---------- Довідники ----------

-- Адреса і GPS-координати місця встановлення автомата
CREATE TABLE location (
    location_id INT AUTO_INCREMENT PRIMARY KEY,
    city        VARCHAR(50)   NOT NULL,
    street      VARCHAR(80)   NOT NULL,
    building    VARCHAR(10)   NOT NULL,
    latitude    DECIMAL(9,6)  NOT NULL,
    longitude   DECIMAL(9,6)  NOT NULL
);

-- Торгові марки товарів
CREATE TABLE brand (
    brand_id INT AUTO_INCREMENT PRIMARY KEY,
    name     VARCHAR(50) NOT NULL UNIQUE,
    country  VARCHAR(50) NOT NULL
);

-- Категорії товарів
CREATE TABLE category (
    category_id INT AUTO_INCREMENT PRIMARY KEY,
    name        VARCHAR(50) NOT NULL UNIQUE
);

-- Товари (снеки)
CREATE TABLE product (
    product_id  INT AUTO_INCREMENT PRIMARY KEY,
    brand_id    INT          NOT NULL,
    category_id INT          NOT NULL,
    name        VARCHAR(80)  NOT NULL,
    weight_g    INT          NOT NULL,
    FOREIGN KEY (brand_id)    REFERENCES brand(brand_id),
    FOREIGN KEY (category_id) REFERENCES category(category_id)
);

-- Техніки, які завантажують автомати і забирають гроші
CREATE TABLE technician (
    technician_id INT AUTO_INCREMENT PRIMARY KEY,
    full_name     VARCHAR(80) NOT NULL,
    phone         VARCHAR(20) NOT NULL UNIQUE
);

-- ---------- Автомати та меню ----------

CREATE TABLE vending_machine (
    machine_id    INT AUTO_INCREMENT PRIMARY KEY,
    serial_number VARCHAR(20) NOT NULL UNIQUE,
    location_id   INT         NOT NULL,
    installed_on  DATE        NOT NULL,
    FOREIGN KEY (location_id) REFERENCES location(location_id)
);

-- Меню автомата: у кожній комірці (slot_no) лежить один товар за певною ціною.
-- current_qty - поточна кількість снеків у комірці.
CREATE TABLE menu_item (
    machine_id  INT           NOT NULL,
    slot_no     INT           NOT NULL,
    product_id  INT           NOT NULL,
    price       DECIMAL(6,2)  NOT NULL,
    capacity    INT           NOT NULL,
    current_qty INT           NOT NULL,
    PRIMARY KEY (machine_id, slot_no),
    FOREIGN KEY (machine_id) REFERENCES vending_machine(machine_id),
    FOREIGN KEY (product_id) REFERENCES product(product_id),
    CHECK (current_qty >= 0 AND current_qty <= capacity)
);

-- ---------- Завантаження товару ----------

-- Одне відвідування техніка: хто і коли завантажив автомат
CREATE TABLE loading (
    loading_id    INT AUTO_INCREMENT PRIMARY KEY,
    machine_id    INT      NOT NULL,
    technician_id INT      NOT NULL,
    loaded_at     DATETIME NOT NULL,
    FOREIGN KEY (machine_id)    REFERENCES vending_machine(machine_id),
    FOREIGN KEY (technician_id) REFERENCES technician(technician_id)
);

-- Які позиції товару і скільки штук завантажили за одне відвідування
CREATE TABLE loading_item (
    loading_id INT NOT NULL,
    product_id INT NOT NULL,
    quantity   INT NOT NULL,
    PRIMARY KEY (loading_id, product_id),
    FOREIGN KEY (loading_id) REFERENCES loading(loading_id),
    FOREIGN KEY (product_id) REFERENCES product(product_id),
    CHECK (quantity > 0)
);

-- ---------- Продажі ----------

-- Денний звіт, який автомат надсилає раз на день після 19:00
CREATE TABLE sales_report (
    report_id   INT AUTO_INCREMENT PRIMARY KEY,
    machine_id  INT      NOT NULL,
    report_date DATE     NOT NULL,
    sent_at     DATETIME NOT NULL,
    UNIQUE (machine_id, report_date),
    FOREIGN KEY (machine_id) REFERENCES vending_machine(machine_id)
);

-- Скільки снеків кожного товару продано за день
CREATE TABLE sales_report_item (
    report_id  INT NOT NULL,
    product_id INT NOT NULL,
    qty_sold   INT NOT NULL,
    PRIMARY KEY (report_id, product_id),
    FOREIGN KEY (report_id)  REFERENCES sales_report(report_id),
    FOREIGN KEY (product_id) REFERENCES product(product_id),
    CHECK (qty_sold >= 0)
);

-- ---------- Гроші ----------

-- Забирання виручки з автомата
CREATE TABLE cash_collection (
    collection_id INT AUTO_INCREMENT PRIMARY KEY,
    machine_id    INT           NOT NULL,
    technician_id INT           NOT NULL,
    collected_at  DATETIME      NOT NULL,
    amount        DECIMAL(9,2)  NOT NULL,
    FOREIGN KEY (machine_id)    REFERENCES vending_machine(machine_id),
    FOREIGN KEY (technician_id) REFERENCES technician(technician_id)
);

-- Завантаження автомата монетами для видачі решти
CREATE TABLE coin_refill (
    refill_id     INT AUTO_INCREMENT PRIMARY KEY,
    machine_id    INT           NOT NULL,
    technician_id INT           NOT NULL,
    refilled_at   DATETIME      NOT NULL,
    coins_sum     DECIMAL(8,2)  NOT NULL,
    FOREIGN KEY (machine_id)    REFERENCES vending_machine(machine_id),
    FOREIGN KEY (technician_id) REFERENCES technician(technician_id)
);

-- ---------- Індекси (для частих пошуків) ----------
CREATE INDEX idx_location_city      ON location(city);
CREATE INDEX idx_product_name       ON product(name);
CREATE INDEX idx_loading_loaded_at  ON loading(loaded_at);
CREATE INDEX idx_report_date        ON sales_report(report_date);
CREATE INDEX idx_cash_collected_at  ON cash_collection(collected_at);

-- ---------- Дані ----------

INSERT INTO location (city, street, building, latitude, longitude) VALUES
('Львів', 'вул. Степана Бандери', '12',  49.835500, 24.014200),
('Львів', 'вул. Стрийська',        '45',  49.805400, 24.012800),
('Львів', 'пр. Свободи',           '8',   49.842000, 24.031500),
('Львів', 'вул. Городоцька',       '170', 49.832100, 23.955600),
('Львів', 'вул. Наукова',          '7',   49.835000, 24.003300),
('Київ',  'вул. Хрещатик',         '22',  50.447100, 30.522500),
('Київ',  'пр. Перемоги',          '37',  50.452900, 30.463400),
('Одеса', 'вул. Дерибасівська',    '14',  46.484600, 30.732600),
('Харків','вул. Сумська',          '60',  49.994600, 36.231000),
('Дніпро','пр. Яворницького',      '5',   48.464700, 35.046200);

INSERT INTO brand (name, country) VALUES
('Lay''s',     'США'),
('Pringles',   'США'),
('Snickers',   'США'),
('Mars',       'США'),
('Oreo',       'США'),
('Roshen',     'Україна'),
('Khrusteam',  'Україна'),
('Bounty',     'США'),
('Kitkat',     'Швейцарія'),
('Choco Pie',  'Південна Корея');

INSERT INTO category (name) VALUES
('Чіпси'),
('Шоколадні батончики'),
('Печиво'),
('Сухарики'),
('Цукерки'),
('Горішки'),
('Вафлі'),
('Жувальна гумка'),
('Мюслі-батончики'),
('Сухі снеки');

INSERT INTO product (brand_id, category_id, name, weight_g) VALUES
(1,  1,  'Lay''s Сметана та зелень',     90),
(1,  1,  'Lay''s Сир',                    90),
(2,  1,  'Pringles Original',            165),
(3,  2,  'Snickers',                      50),
(4,  2,  'Mars',                          51),
(8,  2,  'Bounty',                        57),
(5,  3,  'Oreo Classic',                  95),
(6,  3,  'Roshen Лукас',                  70),
(7,  4,  'Khrusteam Хліб з часником',      90),
(7,  4,  'Khrusteam Хліб з беконом',       90),
(9,  7,  'Kitkat 4 fingers',              41),
(10, 3,  'Choco Pie',                     28),
(6,  5,  'Roshen Асорті',                100),
(6,  7,  'Roshen Вафлі Шоколад',          72),
(1,  10, 'Lay''s Strong Паприка',         90);

INSERT INTO technician (full_name, phone) VALUES
('Коваленко Андрій Петрович',  '+380501112233'),
('Мельник Ірина Олегівна',     '+380672223344'),
('Шевченко Тарас Іванович',    '+380931234567'),
('Бондаренко Олена Юріївна',   '+380631239876'),
('Ткачук Василь Миколайович',  '+380504445566'),
('Кравець Наталія Романівна',  '+380977778899'),
('Гнатюк Ярослав Степанович',  '+380681112200'),
('Олійник Марія Тарасівна',    '+380509998877'),
('Лисенко Денис Анатолійович', '+380931110099'),
('Поліщук Софія Вікторівна',   '+380672220011');

INSERT INTO vending_machine (serial_number, location_id, installed_on) VALUES
('VM-0001', 1,  '2024-02-10'),
('VM-0002', 2,  '2024-03-15'),
('VM-0003', 3,  '2024-05-01'),
('VM-0004', 4,  '2024-06-20'),
('VM-0005', 5,  '2024-09-05'),
('VM-0006', 6,  '2025-01-12'),
('VM-0007', 7,  '2025-02-25'),
('VM-0008', 8,  '2025-04-18'),
('VM-0009', 9,  '2025-07-07'),
('VM-0010', 10, '2025-09-30');

-- Меню: по 3 комірки у кожному автоматі (machine_id, slot_no, product_id, price, capacity, current_qty)
INSERT INTO menu_item (machine_id, slot_no, product_id, price, capacity, current_qty) VALUES
(1, 1, 1,  42.00, 15, 9),
(1, 2, 4,  35.00, 20, 14),
(1, 3, 7,  38.00, 15, 6),
(2, 1, 2,  42.00, 15, 11),
(2, 2, 5,  35.00, 20, 3),
(2, 3, 9,  30.00, 15, 12),
(3, 1, 3,  75.00, 10, 7),
(3, 2, 6,  36.00, 20, 18),
(3, 3, 11, 33.00, 20, 10),
(4, 1, 8,  28.00, 20, 15),
(4, 2, 12, 22.00, 25, 20),
(4, 3, 14, 30.00, 20, 8),
(5, 1, 1,  42.00, 15, 4),
(5, 2, 10, 30.00, 15, 13),
(5, 3, 13, 55.00, 10, 5),
(6, 1, 3,  75.00, 10, 9),
(6, 2, 4,  35.00, 20, 17),
(6, 3, 12, 22.00, 25, 3),
(7, 1, 2,  42.00, 15, 12),
(7, 2, 7,  38.00, 15, 7),
(7, 3, 11, 33.00, 20, 16),
(8, 1, 5,  35.00, 20, 11),
(8, 2, 9,  30.00, 15, 2),
(8, 3, 14, 30.00, 20, 14),
(9, 1, 6,  36.00, 20, 19),
(9, 2, 8,  28.00, 20, 9),
(9, 3, 12, 22.00, 25, 21),
(10, 1, 1, 42.00, 15, 13),
(10, 2, 10,30.00, 15, 8),
(10, 3, 13,55.00, 10, 6);

INSERT INTO loading (machine_id, technician_id, loaded_at) VALUES
(1,  1,  '2026-10-12 09:15:00'),
(2,  2,  '2026-10-12 10:40:00'),
(3,  3,  '2026-10-13 08:55:00'),
(4,  4,  '2026-10-13 11:20:00'),
(5,  5,  '2026-10-14 09:05:00'),
(6,  6,  '2026-10-15 10:30:00'),
(7,  7,  '2026-10-16 12:10:00'),
(8,  8,  '2026-10-19 09:45:00'),
(9,  9,  '2026-10-20 10:00:00'),
(10, 10, '2026-10-21 11:35:00'),
(1,  1,  '2026-10-26 09:20:00'),
(5,  5,  '2026-10-27 09:10:00'),
(3,  1,  '2026-10-22 09:00:00'),
(6,  1,  '2026-10-23 09:00:00'),
(7,  1,  '2026-10-24 09:00:00');

INSERT INTO loading_item (loading_id, product_id, quantity) VALUES
(1,  1,  10), (1,  4,  15), (1,  7,  10),
(2,  2,  10), (2,  5,  12), (2,  9,  10),
(3,  3,  8),  (3,  6,  15), (3,  11, 14),
(4,  8,  15), (4,  12, 20), (4,  14, 12),
(5,  1,  12), (5,  10, 10), (5,  13, 8),
(6,  3,  8),  (6,  4,  18),
(7,  2,  10), (7,  7,  10), (7,  11, 15),
(8,  5,  14), (8,  9,  12),
(9,  6,  16), (9,  8,  15), (9,  12, 20),
(10, 1,  10), (10, 10, 12), (10, 13, 8),
(11, 4,  10), (11, 7,  8),
(12, 1,  9),  (12, 13, 6),
(13, 3,  6),  (13, 11, 5),
(14, 3,  5),  (14, 4,  7),
(15, 2,  6),  (15, 7,  4);

INSERT INTO sales_report (machine_id, report_date, sent_at) VALUES
(1,  '2026-10-26', '2026-10-26 19:05:12'),
(2,  '2026-10-26', '2026-10-26 19:10:44'),
(3,  '2026-10-26', '2026-10-26 19:02:31'),
(4,  '2026-10-26', '2026-10-26 19:15:03'),
(5,  '2026-10-26', '2026-10-26 19:20:50'),
(6,  '2026-10-26', '2026-10-26 19:07:19'),
(7,  '2026-10-26', '2026-10-26 19:12:45'),
(8,  '2026-10-26', '2026-10-26 19:30:00'),
(9,  '2026-10-26', '2026-10-26 19:01:27'),
(10, '2026-10-26', '2026-10-26 19:18:36'),
(1,  '2026-10-27', '2026-10-27 19:04:10'),
(2,  '2026-10-27', '2026-10-27 19:09:02');

INSERT INTO sales_report_item (report_id, product_id, qty_sold) VALUES
(1,  1,  5), (1,  4,  8),  (1,  7,  3),
(2,  2,  4), (2,  5,  7),  (2,  9,  6),
(3,  3,  2), (3,  6,  9),  (3,  11, 5),
(4,  8,  6), (4,  12, 11), (4,  14, 4),
(5,  1,  7), (5,  10, 3),  (5,  13, 2),
(6,  3,  3), (6,  4,  6),
(7,  2,  5), (7,  7,  4),  (7,  11, 8),
(8,  5,  6), (8,  9,  9),
(9,  6,  10),(9,  8,  7),  (9,  12, 12),
(10, 1,  4), (10, 10, 5),  (10, 13, 3),
(11, 1,  6), (11, 4,  9),
(12, 2,  3), (12, 5,  5);

INSERT INTO cash_collection (machine_id, technician_id, collected_at, amount) VALUES
(1,  1,  '2026-10-12 09:30:00', 1840.00),
(2,  2,  '2026-10-12 10:55:00', 1215.50),
(3,  3,  '2026-10-13 09:10:00', 2310.00),
(4,  4,  '2026-10-13 11:35:00',  985.00),
(5,  5,  '2026-10-14 09:20:00', 1470.00),
(6,  6,  '2026-10-15 10:45:00', 2650.50),
(7,  7,  '2026-10-16 12:25:00', 1720.00),
(8,  8,  '2026-10-19 10:00:00', 1130.00),
(9,  9,  '2026-10-20 10:15:00', 1960.00),
(10, 10, '2026-10-21 11:50:00',  870.50),
(1,  1,  '2026-10-26 09:35:00', 1420.00),
(5,  5,  '2026-10-27 09:25:00', 1295.00);

INSERT INTO coin_refill (machine_id, technician_id, refilled_at, coins_sum) VALUES
(1,  1,  '2026-10-12 09:35:00', 300.00),
(2,  2,  '2026-10-12 11:00:00', 250.00),
(3,  3,  '2026-10-13 09:15:00', 400.00),
(4,  4,  '2026-10-13 11:40:00', 200.00),
(5,  5,  '2026-10-14 09:25:00', 300.00),
(6,  6,  '2026-10-15 10:50:00', 500.00),
(7,  7,  '2026-10-16 12:30:00', 250.00),
(8,  8,  '2026-10-19 10:05:00', 300.00),
(9,  9,  '2026-10-20 10:20:00', 350.00),
(10, 10, '2026-10-21 11:55:00', 200.00),
(1,  1,  '2026-10-26 09:40:00', 300.00),
(5,  5,  '2026-10-27 09:30:00', 250.00);
