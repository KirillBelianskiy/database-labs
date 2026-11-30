-- 1.1. Составить рейтинг товаров внутри каждой категории по количеству единиц
-- в доставленных заказах. Товарам без продаж дать объём 0, при равных объёмах — одно место.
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
GROUP BY p.id
ORDER BY p.category, rank_in_categories, p.sku;

-- 1.2. Для каждого заказа найти предыдущий заказ того же покупателя
-- и вычислить интервал между ними. Для первого заказа вывести NULL.
-- При равном времени упорядочить заказы по идентификатору.
WITH order_sequence AS (
    SELECT o.customer_id,
           c.email,
           o.id AS order_id,
           o.created_at,
           LAG(o.id) OVER customer_orders AS prev_order_id,
           LAG(o.created_at) OVER customer_orders AS prev_order_created_at
    FROM orders o
             JOIN customers c ON c.id = o.customer_id
    WINDOW customer_orders AS (PARTITION BY o.customer_id ORDER BY o.created_at, o.id)
)
SELECT customer_id,
       email,
       order_id,
       created_at,
       prev_order_id,
       prev_order_created_at,
       created_at - prev_order_created_at AS time_interval_between_orders
FROM order_sequence
ORDER BY customer_id, created_at, order_id;

-- 1.3. Для каждого оплаченного заказа вывести его стоимость, общую стоимость
-- оплаченных заказов покупателя и процентную долю заказа в этой сумме.
WITH paid_orders AS (
    SELECT o.id AS order_id,
           o.customer_id,
           COALESCE(SUM(oi.quantity * oi.unit_price), 0) AS order_cost
    FROM orders o
             LEFT JOIN order_items oi ON o.id = oi.order_id
    WHERE o.status IN ('paid', 'shipped', 'delivered')
    GROUP BY o.id
),
customer_totals AS (
    SELECT order_id,
           customer_id,
           order_cost,
           SUM(order_cost) OVER (PARTITION BY customer_id) AS total_cost
    FROM paid_orders
)
SELECT t.order_id,
       t.customer_id,
       c.email,
       t.order_cost,
       t.total_cost,
       ROUND(100 * t.order_cost / NULLIF(t.total_cost, 0), 2) AS contribution_pct
FROM customer_totals t
         JOIN customers c ON c.id = t.customer_id
ORDER BY t.customer_id, t.order_id;
