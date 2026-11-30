-- 3. Создать материализованное представление по доставленным заказам с позициями.
-- За каждый месяц создания заказов вывести их количество, число проданных единиц,
-- выручку и средний чек.
CREATE MATERIALIZED VIEW IF NOT EXISTS monthly_sales AS
WITH delivered_orders AS (
    SELECT o.id,
           DATE_TRUNC('month', o.created_at)::date AS month_start,
           SUM(oi.quantity) AS units_sold,
           SUM(oi.quantity * oi.unit_price) AS order_cost
    FROM orders o
             JOIN order_items oi ON o.id = oi.order_id
    WHERE o.status = 'delivered'
    GROUP BY o.id
)
SELECT month_start,
       COUNT(*) AS order_count,
       SUM(units_sold) AS units_sold,
       SUM(order_cost) AS revenue,
       ROUND(AVG(order_cost), 2) AS avg_order_total
FROM delivered_orders
GROUP BY month_start
WITH NO DATA;

-- 4. Определить периодичность ручного обновления и допустимую задержку отчёта.
-- Обосновать их с учётом влияния устаревших данных на анализ продаж и закупки.
REFRESH MATERIALIZED VIEW monthly_sales;

SELECT month_start, order_count, units_sold, revenue, avg_order_total
FROM monthly_sales
ORDER BY month_start;
