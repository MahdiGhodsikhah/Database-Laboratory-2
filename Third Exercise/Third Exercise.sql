use store
-- 1
-- کلید خارجی customer_id توی جدول orders هست
-- کلید خارجی order_id توی جدول order_items هست
-- 2
select
    o.order_id,
    o.date_of_order,
    c.first_name,
    c.last_name
from orders o
join customers c
    on o.customer_id = c.customer_id;
-- 3
select
    oi.order_id,
    oi.product_id,
    p.name,
    oi.quantity
from order_items oi
join products p
    on oi.product_id = p.product_id;