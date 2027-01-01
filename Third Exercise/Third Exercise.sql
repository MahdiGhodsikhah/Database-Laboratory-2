use store
-- Mahdi Ghodsikhah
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
-- 4
select
    p.name,
    oi.quantity,
    oi.unit_price
from order_items oi
join products p
    on oi.product_id = p.product_id
where oi.order_id = 2;
-- 5
select
    p.name,
    p.unit_price as current_price,
    oi.unit_price as purchase_price
from order_items oi
join products p
    on oi.product_id = p.product_id;
-- 6
select
    o.order_id,
    c.first_name,
    c.last_name,
    p.name,
    oi.quantity
from orders o
join customers c
    on o.customer_id = c.customer_id
join order_items oi
    on o.order_id = oi.order_id
join products p
    on oi.product_id = p.product_id;
-- 7
select
    p.name,
    cm.body,
    c.first_name,
    c.last_name
from comments cm
join products p
    on cm.product_id = p.product_id
join customers c
    on cm.customer_id = c.customer_id
order by cm.product_id, cm.comment_id;
-- 8
select
    p.name,
    oi.unit_price as purchase_price
from order_items oi
join products p
    on oi.product_id = p.product_id;
-- 9
select
    p.name,
    cm.body
from products p
left join comments cm
    on p.product_id = cm.product_id;
-- 10
select
    p.product_id,
    p.name
from products p
left join comments cm
    on p.product_id = cm.product_id
where cm.comment_id is null;
-- 11
select
    c.customer_id,
    c.first_name,
    c.last_name,
    o.order_id,
    o.date_of_order
from customers c
left join orders o
    on c.customer_id = o.customer_id;
-- 12
select
    c.customer_id,
    c.first_name,
    c.last_name
from customers c
left join orders o
    on c.customer_id = o.customer_id
where o.order_id is null;
-- 13
select
    o.order_id,
    o.packaging_id,
    p.name
from orders o
left join packagings p
    on o.packaging_id = p.packaging_id;
-- 14
select
    c.customer_id,
    c.first_name,
    c.last_name,
    o.order_id,
    p.name as packaging_name
from customers c
left join orders o
    on c.customer_id = o.customer_id
left join packagings p
    on o.packaging_id = p.packaging_id;
-- 15
select
    c.customer_id,
    c.first_name,
    c.last_name,
    o.order_id,
    p.name as packaging_name
from customers c
left join orders o
    on c.customer_id = o.customer_id
left join packagings p
    on o.packaging_id = p.packaging_id;
-- با INNER JOIN روی packagings ردیف‌هایی که packaging_id آن‌ها NULL هست حذف میشه
-- 16
select
    p.product_id,
    p.name,
    cm.body
from comments cm
right join products p
    on cm.product_id = p.product_id;
-- 17
select
    order_id,
    first_name,
    last_name
from orders
join customers
using (customer_id);
-- اسم ستون ها توی هر دوتا جدول باید یکی باشه تا بشه از using استفاده کنیم
-- 18
select
    name,
    body,
    first_name,
    last_name
from comments
join products
using (product_id)
join customers
using (customer_id);
-- 19
select
    order_id,
    first_name,
    last_name
from orders
join customers
using (customer_id);
-- درستور natural join به صورت خودکار بر اساس هردوتا ستون customer_id و status اتصال رو انجام میده
-- 20
select
    p.product_id,
    p.name,
    cm.body,
    cm.customer_id
from products p
left join comments cm
    on p.product_id = cm.product_id
    and cm.customer_id = 2;
-- اگر توی on باشه تموم محصولاتی که نظر ندارن هم نشون داده میشه ولی اگر داخل where باشه فقط مشتری با شناسه 2 نشون داده میشه
