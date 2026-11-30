-- 2.1. Создать представление с одной строкой на заказ, указав покупателя,
-- дату создания, текущий статус и стоимость. Показать, как изменение статуса
-- в таблице заказов отражается в представлении.
CREATE OR REPLACE VIEW order_info AS
SELECT o.id AS order_id,
       o.created_at,
       o.status,
       COALESCE(SUM(oi.quantity * oi.unit_price), 0) AS order_cost,
       o.customer_id,
       c.first_name,
       c.last_name,
       c.email
FROM orders o
         LEFT JOIN order_items oi ON o.id = oi.order_id
         JOIN customers c ON o.customer_id = c.id
GROUP BY o.id, c.id;

-- Демонстрация актуальности. Статус меняется с created на paid, стоимость сохраняется.
BEGIN;

SELECT order_id, status, order_cost, email, last_name
FROM order_info
WHERE email = 'dmitry@example.com'
  AND created_at = TIMESTAMP '2026-09-28 12:00:00';

UPDATE orders
SET status = 'paid'
WHERE customer_id = (SELECT id FROM customers WHERE email = 'dmitry@example.com')
  AND created_at = TIMESTAMP '2026-09-28 12:00:00'
  AND status = 'created';

SELECT order_id, status, order_cost, email, last_name
FROM order_info
WHERE email = 'dmitry@example.com'
  AND created_at = TIMESTAMP '2026-09-28 12:00:00';

ROLLBACK;

-- 2.2. Создать представление на основе рейтинга из задания 1.1.
-- Отдельным запросом вывести всех лидеров выбранных категорий.
CREATE OR REPLACE VIEW product_sales_ranking AS
SELECT p.id,
       p.sku,
       p.name,
       p.category,
       COALESCE(SUM(oi.quantity) FILTER (WHERE o.status = 'delivered'), 0) AS number_sold,
       DENSE_RANK() OVER (
           PARTITION BY p.category
           ORDER BY COALESCE(SUM(oi.quantity) FILTER (WHERE o.status = 'delivered'), 0) DESC
       ) AS rank_in_categories
FROM products p
         LEFT JOIN order_items oi ON p.id = oi.product_id
         LEFT JOIN orders o ON oi.order_id = o.id
GROUP BY p.id;

-- Фильтр сохраняет всех лидеров каждой выбранной категории.
SELECT category, sku, name, number_sold, rank_in_categories
FROM product_sales_ranking
WHERE category IN ('smartphones', 'lenses')
  AND rank_in_categories = 1
ORDER BY category, sku;

-- 2.3. Создать обновляемое представление товаров с положительным остатком.
-- Показать, что цену можно изменить, а WITH CHECK OPTION запрещает обнулить остаток.
CREATE OR REPLACE VIEW available_products AS
SELECT id, sku, name, price, stock_quantity
FROM products
WHERE stock_quantity > 0
WITH CHECK OPTION;

BEGIN;

SELECT sku, price, stock_quantity
FROM available_products
WHERE sku IN ('JBL-TUNE-520BT', 'DELL-MS3320W')
ORDER BY sku;

UPDATE available_products
SET price = 4090.00
WHERE sku = 'JBL-TUNE-520BT';

SELECT sku, price
FROM products
WHERE sku = 'JBL-TUNE-520BT';

-- Перехватываем только ожидаемое нарушение WITH CHECK OPTION.
DO $$
BEGIN
    UPDATE available_products
    SET stock_quantity = 0
    WHERE sku = 'JBL-TUNE-520BT';

    RAISE EXCEPTION 'Ожидалось отклонение изменения остатка через available_products';
EXCEPTION
    WHEN with_check_option_violation THEN
        RAISE NOTICE 'WITH CHECK OPTION отклонил обнуление остатка (SQLSTATE %)', SQLSTATE;
END;
$$;

SELECT sku, stock_quantity
FROM products
WHERE sku = 'JBL-TUNE-520BT';

ROLLBACK;
