USE clothing_store;
SET NAMES utf8mb4;

-- 3.1. процедура сохранения статистики с текущей датой.
CREATE TABLE IF NOT EXISTS product_statistics (
    statistic_id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    calculated_at DATETIME NOT NULL,
    product_count INT NOT NULL,
    average_price DECIMAL(12,2),
    total_price DECIMAL(15,2),
    maximum_price DECIMAL(10,2),
    minimum_price DECIMAL(10,2)
) ENGINE=InnoDB;

DELIMITER //
CREATE PROCEDURE save_product_statistics()
BEGIN
    INSERT INTO product_statistics (
        calculated_at, product_count, average_price,
        total_price, maximum_price, minimum_price
    )
    SELECT NOW(), COUNT(*), AVG(price), SUM(price), MAX(price), MIN(price)
    FROM products;
END//
DELIMITER ;

CALL save_product_statistics();
SELECT * FROM product_statistics ORDER BY statistic_id DESC;


-- 3.2. Функция получает номер категории, считает её товарные позиции, записывает результат в локальную переменную и возвращает число
DELIMITER //
CREATE FUNCTION count_category_products(input_category_id INT)
RETURNS INT
NOT DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE result_count INT DEFAULT 0;
    SELECT COUNT(*) INTO result_count
    FROM products WHERE category_id = input_category_id;
    RETURN result_count;
END//

CREATE FUNCTION category_stock_value(input_category_id INT)
RETURNS DECIMAL(15,2)
NOT DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE result_value DECIMAL(15,2) DEFAULT 0;
    SELECT COALESCE(SUM(price * stock_quantity), 0) INTO result_value
    FROM products WHERE category_id = input_category_id;
    RETURN result_value;
END//
DELIMITER ;

SELECT category_name,
       count_category_products(category_id) AS product_count,
       category_stock_value(category_id) AS stock_value
FROM categories ORDER BY category_id;

-- 3.3. автоматический подсчёт товарных позиций триггерами.
CREATE TABLE IF NOT EXISTS product_counter (
    counter_id INT NOT NULL PRIMARY KEY,
    product_count INT NOT NULL
) ENGINE=InnoDB;

INSERT INTO product_counter (counter_id, product_count)
SELECT 1, COUNT(*) FROM products
ON DUPLICATE KEY UPDATE product_count = VALUES(product_count);

DELIMITER //
CREATE TRIGGER products_counter_after_insert
AFTER INSERT ON products FOR EACH ROW
BEGIN
    UPDATE product_counter SET product_count = product_count + 1
    WHERE counter_id = 1;
END//

CREATE TRIGGER products_counter_after_delete
AFTER DELETE ON products FOR EACH ROW
BEGIN
    UPDATE product_counter SET product_count = product_count - 1
    WHERE counter_id = 1;
END//
DELIMITER ;

-- проверку транзакции выполнять целиком за один запуск: 10 -> 11 -> 10.
START TRANSACTION;
SELECT * 
FROM product_counter;
INSERT INTO products
    (product_name, category_id, size, price, stock_quantity)
VALUES ('Тест триггера', 1, 'M', 1000.00, 1);
SET @trigger_product_id = LAST_INSERT_ID();
SELECT * 
FROM product_counter;
DELETE FROM products 
WHERE product_id = @trigger_product_id;
SELECT * 
FROM product_counter;
ROLLBACK;

-- 3.4. первый курсор: построчное создание резервного снимка.
CREATE TABLE IF NOT EXISTS products_backup (
    product_id INT NOT NULL PRIMARY KEY,
    product_name VARCHAR(150) NOT NULL,
    category_id INT NOT NULL,
    size VARCHAR(10),
    price DECIMAL(10,2) NOT NULL,
    stock_quantity INT NOT NULL
) ENGINE=InnoDB;

DELIMITER //
CREATE PROCEDURE backup_products_cursor()
BEGIN
    DECLARE finished INT DEFAULT 0; 
-- объявляем флаг закончились ли строки.
-- 0 — ещё читаем, 1 — строки закончились.

    DECLARE current_id INT;
    DECLARE current_name VARCHAR(150);
    DECLARE current_category INT;
    DECLARE current_size VARCHAR(10);
    DECLARE current_price DECIMAL(10,2);
    DECLARE current_quantity INT;
    DECLARE product_cursor CURSOR FOR -- выборка, которую будет читать курсор.
        SELECT product_id, product_name, category_id, size, price, stock_quantity
        FROM products
        ORDER BY product_id;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET finished = 1;

    DELETE FROM products_backup;
    OPEN product_cursor;
    copy_loop: LOOP
        FETCH product_cursor INTO current_id, current_name, current_category,
                                  current_size, current_price, current_quantity;
        IF finished = 1 THEN
            LEAVE copy_loop;
        END IF;
        INSERT INTO products_backup
            (product_id, product_name, category_id, size, price, stock_quantity)
        VALUES (current_id, current_name, current_category,
                current_size, current_price, current_quantity);
    END LOOP;
    CLOSE product_cursor;
END//

-- 3.5. второй курсор: накопление стоимости складских остатков. вместо вставки накапливается сумма:
CREATE PROCEDURE calculate_stock_cursor()
BEGIN
    DECLARE finished INT DEFAULT 0;
    DECLARE current_price DECIMAL(10,2);
    DECLARE current_quantity INT;
    DECLARE total_value DECIMAL(15,2) DEFAULT 0;
    DECLARE stock_cursor CURSOR FOR SELECT price, stock_quantity FROM products;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET finished = 1;

    OPEN stock_cursor;
    stock_loop: LOOP
        FETCH stock_cursor INTO current_price, current_quantity;
        IF finished = 1 THEN
            LEAVE stock_loop;
        END IF;
        SET total_value = total_value + current_price * current_quantity;
    END LOOP;
    CLOSE stock_cursor;
    SELECT total_value AS stock_value;
END//
DELIMITER ;

CALL backup_products_cursor();
SELECT * 
FROM products_backup 
ORDER BY product_id;
CALL calculate_stock_cursor();

-- 4.1. загрузка отдельного учебного датасета: 24 строки.
CREATE TABLE IF NOT EXISTS sales_raw (
    raw_id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    sale_date_text VARCHAR(30),
    category_text VARCHAR(100),
    price_text VARCHAR(30),
    quantity_text VARCHAR(30)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;



LOAD DATA INFILE 'C:/xampp/tmp/clothing_sales.csv'
INTO TABLE sales_raw
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ';'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(sale_date_text, category_text, price_text, quantity_text);

SELECT COUNT(*) AS imported_rows FROM sales_raw;

-- 4.2. пропуски: превращаем пустые строки в NULL. Смысл — выбрать первое значение, которое не равно NULL.
UPDATE sales_raw SET
    sale_date_text = NULLIF(TRIM(sale_date_text), ''),
    category_text = NULLIF(TRIM(category_text), ''),
    price_text = NULLIF(TRIM(price_text), ''),
    quantity_text = NULLIF(TRIM(REPLACE(quantity_text, CHAR(13), '')), '');

SELECT SUM(ISNULL(sale_date_text)) AS missing_dates,
       SUM(ISNULL(category_text)) AS missing_categories,
       SUM(ISNULL(price_text)) AS missing_prices,
       SUM(ISNULL(quantity_text)) AS missing_quantities
FROM sales_raw;

SELECT raw_id, COALESCE(category_text, 'Не указана') AS category_name
FROM sales_raw ORDER BY raw_id;

-- 4.3. дубликаты: в данном наборе это специально повторённые строки.
SELECT sale_date_text, category_text, price_text, quantity_text,
       COUNT(*) AS duplicate_count
FROM sales_raw
GROUP BY sale_date_text, category_text, price_text, quantity_text
HAVING COUNT(*) > 1;

DELETE later_row FROM sales_raw AS later_row
JOIN sales_raw AS earlier_row
    ON later_row.sale_date_text <=> earlier_row.sale_date_text
   AND later_row.category_text <=> earlier_row.category_text
   AND later_row.price_text <=> earlier_row.price_text
   AND later_row.quantity_text <=> earlier_row.quantity_text
   AND later_row.raw_id > earlier_row.raw_id;

SELECT COUNT(*) AS rows_after_deduplication FROM sales_raw;
-- после удаления двух повторов: 22 строки.

-- 4.4. унификация написания категорий.
UPDATE sales_raw SET category_text = CASE
        WHEN LOWER(TRIM(category_text)) = 'футболки'
            THEN 'Футболки'
        WHEN LOWER(TRIM(category_text)) = 'джинсы'
            THEN 'Джинсы'
        WHEN LOWER(TRIM(category_text)) = 'куртки'
            THEN 'Куртки'
        ELSE category_text
    END;

-- 4.5. преобразование типов. неизвестные цены и количества остаются NULL.
CREATE TABLE IF NOT EXISTS sales_clean (
    sale_id INT NOT NULL PRIMARY KEY,
    sale_date DATE,
    category_name VARCHAR(100) NOT NULL,
    price DECIMAL(12,2),
    quantity INT,
    is_outlier TINYINT NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT INTO sales_clean (sale_id, sale_date, category_name, price, quantity)
SELECT raw_id,
       STR_TO_DATE(sale_date_text, '%d.%m.%Y'),
       COALESCE(category_text, 'Не указана'),
       CONVERT(REPLACE(price_text, ',', '.'), DECIMAL(12,2)),
       CONVERT(quantity_text, SIGNED)
FROM sales_raw;

SELECT * 
FROM sales_clean 
ORDER BY sale_id;

-- 4.6. выбросы: правило 1,5 межквартильного размаха.
SELECT MAX(q1), MAX(q3) INTO @q1, @q3
FROM (
    SELECT
        PERCENTILE_CONT(0.25)
            WITHIN GROUP (ORDER BY price) OVER () AS q1,
        PERCENTILE_CONT(0.75)
            WITHIN GROUP (ORDER BY price) OVER () AS q3
    FROM sales_clean
    WHERE price IS NOT NULL
-- цены, которых нет, пропускаем
) AS quartiles;
SET @iqr = @q3 - @q1;
SELECT @q1 AS q1, @q3 AS q3, @iqr AS iqr,
       @q1 - 1.5 * @iqr AS lower_bound,
       @q3 + 1.5 * @iqr AS upper_bound;

UPDATE sales_clean SET is_outlier = CASE
    WHEN price IS NULL THEN 0
    WHEN price < @q1 - 1.5 * @iqr OR price > @q3 + 1.5 * @iqr THEN 1
    ELSE 0
END;
SELECT * 
FROM sales_clean 
WHERE is_outlier = 1;

CREATE OR REPLACE VIEW sales_analysis AS
SELECT sale_id, sale_date, category_name, price, quantity
FROM sales_clean WHERE price IS NOT NULL AND is_outlier = 0;
-- цена известна и цена не отмечена как выброс.

-- 4.7. среднее, минимум, максимум, стандартное отклонение.
SELECT 
    COUNT(*) AS observation_count, 
    ROUND(AVG(price), 2) AS average_price,
    MIN(price) AS minimum_price, 
    MAX(price) AS maximum_price,
    ROUND(STDDEV_POP(price), 2) AS standard_deviation
FROM sales_analysis;

-- медиана и квартили (непрерывные процентили).
SELECT DISTINCT
    PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY price) OVER () AS first_quartile,
    PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY price) OVER () AS median_price,
    PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY price) OVER () AS third_quartile
FROM sales_analysis;


-- нутри WITH считаем, сколько раз встречается каждая цена. GROUP BY price собирает одинаковые цены вместе.
WITH price_frequency AS (
    SELECT price, COUNT(*) AS frequency FROM sales_analysis GROUP BY price
)
SELECT price, frequency FROM price_frequency
WHERE frequency = (SELECT MAX(frequency) FROM price_frequency)
ORDER BY price;

-- 4.8. ранжирование: одинаковым ценам соответствует одинаковый ранг. DENSE_RANK — присваивает места.
SELECT sale_id, category_name, price,
       DENSE_RANK() OVER (ORDER BY price DESC) AS price_rank
FROM sales_analysis ORDER BY price_rank, sale_id;

-- 4.9. четыре примерно равные по числу строк группы.
SELECT sale_id, price,
       NTILE(4) OVER (ORDER BY price, sale_id) AS price_group
FROM sales_analysis ORDER BY price, sale_id;

-- 4.10. предыдущая цена наблюдения в той же категории.
WITH previous_prices AS (
    SELECT sale_id, sale_date, category_name, price,
           LAG(price) OVER (
               PARTITION BY category_name ORDER BY sale_date, sale_id
           ) AS previous_price
    FROM sales_analysis
)
SELECT sale_date, category_name, price, previous_price,
       price - previous_price AS price_difference
FROM previous_prices ORDER BY category_name, sale_date, sale_id;

-- возьми две предыдущие строки и текущую
-- 4.11. скользящее среднее по текущему и двум предыдущим наблюдениям.
-- это три строки а не обязательно три календарных дня.

SELECT sale_date, category_name, price,
       ROUND(AVG(price) OVER (
           PARTITION BY category_name
           ORDER BY sale_date, sale_id
           ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
       ), 2) AS moving_average
FROM sales_analysis ORDER BY category_name, sale_date, sale_id;
