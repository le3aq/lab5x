-- phpMyAdmin SQL Dump
-- version 5.2.1
-- https://www.phpmyadmin.net/
--
-- Хост: 127.0.0.1
-- Время создания: Дек 12 2026 г., 05:12
-- Версия сервера: 10.4.32-MariaDB
-- Версия PHP: 8.0.30

SET SQL_MODE = "NO_AUTO_VALUE_ON_ZERO";
START TRANSACTION;
SET time_zone = "+00:00";


/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!40101 SET NAMES utf8mb4 */;

--
-- База данных: `clothing_store`
--

DELIMITER $$
--
-- Процедуры
--
CREATE DEFINER=`root`@`localhost` PROCEDURE `backup_products_cursor` ()   BEGIN
    DECLARE finished INT DEFAULT 0;

    DECLARE current_id INT;
    DECLARE current_name VARCHAR(150);
    DECLARE current_category INT;
    DECLARE current_size VARCHAR(10);
    DECLARE current_price DECIMAL(10,2);
    DECLARE current_quantity INT;

    DECLARE product_cursor CURSOR FOR
        SELECT
            product_id,
            product_name,
            category_id,
            size,
            price,
            stock_quantity
        FROM products
        ORDER BY product_id;

    DECLARE CONTINUE HANDLER FOR NOT FOUND
        SET finished = 1;

    DELETE FROM products_backup;

    OPEN product_cursor;

    copy_loop: LOOP
        FETCH product_cursor INTO
            current_id,
            current_name,
            current_category,
            current_size,
            current_price,
            current_quantity;

        IF finished = 1 THEN
            LEAVE copy_loop;
        END IF;

        INSERT INTO products_backup (
            product_id,
            product_name,
            category_id,
            size,
            price,
            stock_quantity
        )
        VALUES (
            current_id,
            current_name,
            current_category,
            current_size,
            current_price,
            current_quantity
        );
    END LOOP;

    CLOSE product_cursor;
END$$

CREATE DEFINER=`root`@`localhost` PROCEDURE `calculate_stock_cursor` ()   BEGIN
    DECLARE finished INT DEFAULT 0;
    DECLARE current_price DECIMAL(10,2);
    DECLARE current_quantity INT;
    DECLARE total_value DECIMAL(15,2) DEFAULT 0;

    DECLARE stock_cursor CURSOR FOR
        SELECT price, stock_quantity
        FROM products;

    DECLARE CONTINUE HANDLER FOR NOT FOUND
        SET finished = 1;

    OPEN stock_cursor;

    stock_loop: LOOP
        FETCH stock_cursor
        INTO current_price, current_quantity;

        IF finished = 1 THEN
            LEAVE stock_loop;
        END IF;

        SET total_value =
            total_value + current_price * current_quantity;
    END LOOP;

    CLOSE stock_cursor;

    SELECT total_value AS stock_value;
END$$

CREATE DEFINER=`root`@`localhost` PROCEDURE `save_product_statistics` ()   BEGIN
    INSERT INTO product_statistics (
calculated_at,
product_count,
average_price,
total_price,
maximum_price,
minimum_price
    )
    SELECT
        NOW(),
        COUNT(*),
        AVG(price),
        SUM(price),
        MAX(price),
        MIN(price)
    FROM products;
END$$

--
-- Функции
--
CREATE DEFINER=`root`@`localhost` FUNCTION `category_stock_value` (`input_category_id` INT) RETURNS DECIMAL(15,2) READS SQL DATA BEGIN
    DECLARE result_value DECIMAL(15,2) DEFAULT 0;

    SELECT COALESCE(SUM(price * stock_quantity), 0)
    INTO result_value
    FROM products
    WHERE category_id = input_category_id;

    RETURN result_value;
END$$

CREATE DEFINER=`root`@`localhost` FUNCTION `count_category_products` (`input_category_id` INT) RETURNS INT(11) READS SQL DATA BEGIN
    DECLARE result_count INT DEFAULT 0;

    SELECT COUNT(*)
    INTO result_count
    FROM products
    WHERE category_id = input_category_id;

    RETURN result_count;
END$$

DELIMITER ;

-- --------------------------------------------------------

--
-- Структура таблицы `categories`
--

CREATE TABLE `categories` (
  `category_id` int(11) NOT NULL,
  `category_name` varchar(100) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Дамп данных таблицы `categories`
--

INSERT INTO `categories` (`category_id`, `category_name`) VALUES
(1, 'Футболки'),
(2, 'Джинсы'),
(3, 'Куртки');

-- --------------------------------------------------------

--
-- Структура таблицы `customers`
--

CREATE TABLE `customers` (
  `customer_id` int(11) NOT NULL,
  `full_name` varchar(150) NOT NULL,
  `phone` varchar(20) DEFAULT NULL,
  `email` varchar(100) DEFAULT NULL,
  `address` varchar(200) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Дамп данных таблицы `customers`
--

INSERT INTO `customers` (`customer_id`, `full_name`, `phone`, `email`, `address`) VALUES
(1, 'Анна Иванова', '89001112233', 'anna@mail.ru', 'Москва'),
(2, 'Мария Петрова', '89004445566', 'maria@mail.ru', 'Казань'),
(3, 'Иван Сидоров', '89007778899', 'ivan@mail.ru', 'Тула');

-- --------------------------------------------------------

--
-- Структура таблицы `orders`
--

CREATE TABLE `orders` (
  `order_id` int(11) NOT NULL,
  `customer_id` int(11) NOT NULL,
  `order_date` date NOT NULL,
  `status` varchar(30) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Дамп данных таблицы `orders`
--

INSERT INTO `orders` (`order_id`, `customer_id`, `order_date`, `status`) VALUES
(1, 1, '2026-10-01', 'completed'),
(2, 2, '2026-10-03', 'completed'),
(3, 3, '2026-10-05', 'new');

-- --------------------------------------------------------

--
-- Структура таблицы `order_items`
--

CREATE TABLE `order_items` (
  `order_item_id` int(11) NOT NULL,
  `order_id` int(11) NOT NULL,
  `product_id` int(11) NOT NULL,
  `quantity` int(11) NOT NULL,
  `unit_price` decimal(10,2) NOT NULL
) ;

--
-- Дамп данных таблицы `order_items`
--

INSERT INTO `order_items` (`order_item_id`, `order_id`, `product_id`, `quantity`, `unit_price`) VALUES
(1, 1, 1, 2, 1500.00),
(2, 1, 2, 1, 3500.00),
(3, 2, 3, 1, 7000.00),
(4, 3, 4, 2, 1800.00);

-- --------------------------------------------------------

--
-- Структура таблицы `products`
--

CREATE TABLE `products` (
  `product_id` int(11) NOT NULL,
  `product_name` varchar(150) NOT NULL,
  `category_id` int(11) NOT NULL,
  `size` varchar(10) DEFAULT NULL,
  `price` decimal(10,2) NOT NULL,
  `stock_quantity` int(11) NOT NULL
) ;

--
-- Дамп данных таблицы `products`
--

INSERT INTO `products` (`product_id`, `product_name`, `category_id`, `size`, `price`, `stock_quantity`) VALUES
(1, 'Белая футболка', 1, 'M', 1750.00, 20),
(2, 'Синие джинсы', 2, 'L', 3500.00, 15),
(3, 'Чёрная куртка', 3, 'M', 7000.00, 8),
(4, 'Чёрная футболка', 1, 'S', 1800.00, 12);

--
-- Триггеры `products`
--
DELIMITER $$
CREATE TRIGGER `products_counter_after_delete` AFTER DELETE ON `products` FOR EACH ROW BEGIN
    UPDATE product_counter
    SET product_count = product_count - 1
    WHERE counter_id = 1;
END
$$
DELIMITER ;
DELIMITER $$
CREATE TRIGGER `products_counter_after_insert` AFTER INSERT ON `products` FOR EACH ROW BEGIN
    UPDATE product_counter
    SET product_count = product_count + 1
    WHERE counter_id = 1;
END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Структура таблицы `products_backup`
--

CREATE TABLE `products_backup` (
  `product_id` int(11) NOT NULL,
  `product_name` varchar(150) NOT NULL,
  `category_id` int(11) NOT NULL,
  `size` varchar(10) DEFAULT NULL,
  `price` decimal(10,2) NOT NULL,
  `stock_quantity` int(11) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Дамп данных таблицы `products_backup`
--

INSERT INTO `products_backup` (`product_id`, `product_name`, `category_id`, `size`, `price`, `stock_quantity`) VALUES
(1, 'Белая футболка', 1, 'M', 1750.00, 20),
(2, 'Синие джинсы', 2, 'L', 3500.00, 15),
(3, 'Чёрная куртка', 3, 'M', 7000.00, 8),
(4, 'Чёрная футболка', 1, 'S', 1800.00, 12);

-- --------------------------------------------------------

--
-- Структура таблицы `product_counter`
--

CREATE TABLE `product_counter` (
  `counter_id` int(11) NOT NULL,
  `product_count` int(11) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Дамп данных таблицы `product_counter`
--

INSERT INTO `product_counter` (`counter_id`, `product_count`) VALUES
(1, 4);

-- --------------------------------------------------------

--
-- Структура таблицы `product_statistics`
--

CREATE TABLE `product_statistics` (
  `statistic_id` int(11) NOT NULL,
  `calculated_at` datetime NOT NULL,
  `product_count` int(11) NOT NULL,
  `average_price` decimal(12,2) DEFAULT NULL,
  `total_price` decimal(15,2) DEFAULT NULL,
  `maximum_price` decimal(10,2) DEFAULT NULL,
  `minimum_price` decimal(10,2) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Дамп данных таблицы `product_statistics`
--

INSERT INTO `product_statistics` (`statistic_id`, `calculated_at`, `product_count`, `average_price`, `total_price`, `maximum_price`, `minimum_price`) VALUES
(1, '2026-12-12 07:39:19', 4, 3512.50, 14050.00, 7000.00, 1750.00);

-- --------------------------------------------------------

--
-- Дублирующая структура для представления `sales_analysis`
-- (См. Ниже фактическое представление)
--
CREATE TABLE `sales_analysis` (
`sale_id` int(11)
,`sale_date` date
,`category_name` varchar(100)
,`price` decimal(12,2)
,`quantity` int(11)
);

-- --------------------------------------------------------

--
-- Структура таблицы `sales_clean`
--

CREATE TABLE `sales_clean` (
  `sale_id` int(11) NOT NULL,
  `sale_date` date DEFAULT NULL,
  `category_name` varchar(100) NOT NULL,
  `price` decimal(12,2) DEFAULT NULL,
  `quantity` int(11) DEFAULT NULL,
  `is_outlier` tinyint(4) NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Дамп данных таблицы `sales_clean`
--

INSERT INTO `sales_clean` (`sale_id`, `sale_date`, `category_name`, `price`, `quantity`, `is_outlier`) VALUES
(1, '2026-11-01', 'Футболки', 1700.00, 2, 0),
(2, '2026-11-02', 'Джинсы', 3500.00, 1, 0),
(3, '2026-11-03', 'Куртки', 7000.00, 1, 0),
(4, '2026-11-04', 'Футболки', 1800.00, 3, 0),
(5, '2026-11-05', 'Джинсы', 4000.00, 2, 0),
(6, '2026-11-06', 'Куртки', 6500.00, 1, 0),
(7, '2026-11-07', 'Футболки', NULL, 2, 0),
(8, '2026-11-08', 'Джинсы', 3700.00, NULL, 0),
(9, '2026-11-09', 'Не указана', 7200.00, 1, 0),
(10, '2026-11-10', 'Футболки', 1600.00, 4, 0),
(11, '2026-11-11', 'Джинсы', 3900.00, 2, 0),
(12, '2026-11-12', 'Куртки', 6800.00, 1, 0),
(13, '2026-11-13', 'Футболки', 1750.00, 3, 0),
(14, '2026-11-14', 'Джинсы', 3600.00, 2, 0),
(15, '2026-11-15', 'Куртки', 7500.00, 1, 0),
(16, '2026-11-16', 'Футболки', 1900.00, 2, 0),
(17, '2026-11-17', 'Джинсы', 4200.00, 1, 0),
(18, '2026-11-18', 'Куртки', 6900.00, 2, 0),
(19, '2026-11-19', 'Футболки', 1650.00, 3, 0),
(20, '2026-11-20', 'Джинсы', 3800.00, 2, 0),
(21, '2026-11-21', 'Куртки', 999999.00, 1, 1),
(22, '2026-11-22', 'Футболки', 1850.00, 2, 0);

-- --------------------------------------------------------

--
-- Структура таблицы `sales_raw`
--

CREATE TABLE `sales_raw` (
  `raw_id` int(11) NOT NULL,
  `sale_date_text` varchar(30) DEFAULT NULL,
  `category_text` varchar(100) DEFAULT NULL,
  `price_text` varchar(30) DEFAULT NULL,
  `quantity_text` varchar(30) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Дамп данных таблицы `sales_raw`
--

INSERT INTO `sales_raw` (`raw_id`, `sale_date_text`, `category_text`, `price_text`, `quantity_text`) VALUES
(1, '01.11.2026', 'Футболки', '1700,00', '2'),
(2, '02.11.2026', 'Джинсы', '3500,00', '1'),
(3, '03.11.2026', 'Куртки', '7000,00', '1'),
(4, '04.11.2026', 'Футболки', '1800,00', '3'),
(5, '05.11.2026', 'Джинсы', '4000,00', '2'),
(6, '06.11.2026', 'Куртки', '6500,00', '1'),
(7, '07.11.2026', 'Футболки', NULL, '2'),
(8, '08.11.2026', 'Джинсы', '3700,00', NULL),
(9, '09.11.2026', NULL, '7200,00', '1'),
(10, '10.11.2026', 'Футболки', '1600,00', '4'),
(11, '11.11.2026', 'Джинсы', '3900,00', '2'),
(12, '12.11.2026', 'Куртки', '6800,00', '1'),
(13, '13.11.2026', 'Футболки', '1750,00', '3'),
(14, '14.11.2026', 'Джинсы', '3600,00', '2'),
(15, '15.11.2026', 'Куртки', '7500,00', '1'),
(16, '16.11.2026', 'Футболки', '1900,00', '2'),
(17, '17.11.2026', 'Джинсы', '4200,00', '1'),
(18, '18.11.2026', 'Куртки', '6900,00', '2'),
(19, '19.11.2026', 'Футболки', '1650,00', '3'),
(20, '20.11.2026', 'Джинсы', '3800,00', '2'),
(21, '21.11.2026', 'Куртки', '999999,00', '1'),
(22, '22.11.2026', 'Футболки', '1850,00', '2');

-- --------------------------------------------------------

--
-- Дублирующая структура для представления `v_completed_sales`
-- (См. Ниже фактическое представление)
--
CREATE TABLE `v_completed_sales` (
`product_id` int(11)
,`product_name` varchar(150)
,`sold_units` decimal(32,0)
,`revenue` decimal(42,2)
);

-- --------------------------------------------------------

--
-- Структура для представления `sales_analysis`
--
DROP TABLE IF EXISTS `sales_analysis`;

CREATE ALGORITHM=UNDEFINED DEFINER=`root`@`localhost` SQL SECURITY DEFINER VIEW `sales_analysis`  AS SELECT `sales_clean`.`sale_id` AS `sale_id`, `sales_clean`.`sale_date` AS `sale_date`, `sales_clean`.`category_name` AS `category_name`, `sales_clean`.`price` AS `price`, `sales_clean`.`quantity` AS `quantity` FROM `sales_clean` WHERE `sales_clean`.`price` is not null AND `sales_clean`.`is_outlier` = 0 ;

-- --------------------------------------------------------

--
-- Структура для представления `v_completed_sales`
--
DROP TABLE IF EXISTS `v_completed_sales`;

CREATE ALGORITHM=UNDEFINED DEFINER=`root`@`localhost` SQL SECURITY DEFINER VIEW `v_completed_sales`  AS SELECT `p`.`product_id` AS `product_id`, `p`.`product_name` AS `product_name`, sum(`oi`.`quantity`) AS `sold_units`, sum(`oi`.`quantity` * `oi`.`unit_price`) AS `revenue` FROM ((`products` `p` join `order_items` `oi` on(`oi`.`product_id` = `p`.`product_id`)) join `orders` `o` on(`o`.`order_id` = `oi`.`order_id`)) WHERE `o`.`status` = 'completed' GROUP BY `p`.`product_id`, `p`.`product_name` ;

--
-- Индексы сохранённых таблиц
--

--
-- Индексы таблицы `categories`
--
ALTER TABLE `categories`
  ADD PRIMARY KEY (`category_id`);

--
-- Индексы таблицы `customers`
--
ALTER TABLE `customers`
  ADD PRIMARY KEY (`customer_id`);

--
-- Индексы таблицы `orders`
--
ALTER TABLE `orders`
  ADD PRIMARY KEY (`order_id`),
  ADD KEY `fk_orders_customer` (`customer_id`),
  ADD KEY `idx_orders_order_date` (`order_date`);

--
-- Индексы таблицы `order_items`
--
ALTER TABLE `order_items`
  ADD PRIMARY KEY (`order_item_id`),
  ADD UNIQUE KEY `uq_order_product` (`order_id`,`product_id`),
  ADD KEY `fk_items_product` (`product_id`);

--
-- Индексы таблицы `products`
--
ALTER TABLE `products`
  ADD PRIMARY KEY (`product_id`),
  ADD KEY `fk_products_category` (`category_id`);

--
-- Индексы таблицы `products_backup`
--
ALTER TABLE `products_backup`
  ADD PRIMARY KEY (`product_id`);

--
-- Индексы таблицы `product_counter`
--
ALTER TABLE `product_counter`
  ADD PRIMARY KEY (`counter_id`);

--
-- Индексы таблицы `product_statistics`
--
ALTER TABLE `product_statistics`
  ADD PRIMARY KEY (`statistic_id`);

--
-- Индексы таблицы `sales_clean`
--
ALTER TABLE `sales_clean`
  ADD PRIMARY KEY (`sale_id`);

--
-- Индексы таблицы `sales_raw`
--
ALTER TABLE `sales_raw`
  ADD PRIMARY KEY (`raw_id`);

--
-- AUTO_INCREMENT для сохранённых таблиц
--

--
-- AUTO_INCREMENT для таблицы `categories`
--
ALTER TABLE `categories`
  MODIFY `category_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=100;

--
-- AUTO_INCREMENT для таблицы `customers`
--
ALTER TABLE `customers`
  MODIFY `customer_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=4;

--
-- AUTO_INCREMENT для таблицы `orders`
--
ALTER TABLE `orders`
  MODIFY `order_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=4;

--
-- AUTO_INCREMENT для таблицы `order_items`
--
ALTER TABLE `order_items`
  MODIFY `order_item_id` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT для таблицы `products`
--
ALTER TABLE `products`
  MODIFY `product_id` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT для таблицы `product_statistics`
--
ALTER TABLE `product_statistics`
  MODIFY `statistic_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=2;

--
-- AUTO_INCREMENT для таблицы `sales_raw`
--
ALTER TABLE `sales_raw`
  MODIFY `raw_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=32;

--
-- Ограничения внешнего ключа сохраненных таблиц
--

--
-- Ограничения внешнего ключа таблицы `orders`
--
ALTER TABLE `orders`
  ADD CONSTRAINT `fk_orders_customer` FOREIGN KEY (`customer_id`) REFERENCES `customers` (`customer_id`);

--
-- Ограничения внешнего ключа таблицы `order_items`
--
ALTER TABLE `order_items`
  ADD CONSTRAINT `fk_items_order` FOREIGN KEY (`order_id`) REFERENCES `orders` (`order_id`),
  ADD CONSTRAINT `fk_items_product` FOREIGN KEY (`product_id`) REFERENCES `products` (`product_id`);

--
-- Ограничения внешнего ключа таблицы `products`
--
ALTER TABLE `products`
  ADD CONSTRAINT `fk_products_category` FOREIGN KEY (`category_id`) REFERENCES `categories` (`category_id`);
COMMIT;

/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
