use store;
-- Mahdi Ghodsikhah
-- 1
select
    comment_id,
    body,
    date_of_creation
from comments
where parent is null;
-- 2
select
    c.comment_id,
    c.body,
    p.comment_id as parent_id,
    p.body as parent_body
from comments c
join comments p
    on c.parent = p.comment_id;
-- 3
select
    c.comment_id,
    c.body,
    p.body as parent_body
from comments c
left join comments p
    on c.parent = p.comment_id;
-- 4
select
    c.comment_id,
    c.body,
    cu.first_name,
    p.body as parent_body
from comments c
join comments p
    on c.parent = p.comment_id
join customers cu
    on c.customer_id = cu.customer_id
where p.comment_id = 1;
-- 5
select
    c.comment_id,
    reply_author.first_name as reply_first_name,
    reply_author.last_name as reply_last_name,
    parent_author.first_name as parent_first_name,
    parent_author.last_name as parent_last_name
from comments c
join comments p
    on c.parent = p.comment_id
join customers reply_author
    on c.customer_id = reply_author.customer_id
join customers parent_author
    on p.customer_id = parent_author.customer_id;
-- 6
select
    pr.name as product_name,
    c.body,
    cu.first_name,
    p.body as parent_body,
    parent_author.first_name as parent_author
from comments c
join products pr
    on c.product_id = pr.product_id
join customers cu
    on c.customer_id = cu.customer_id
left join comments p
    on c.parent = p.comment_id
left join customers parent_author
    on p.customer_id = parent_author.customer_id;
-- 7
select
    c.comment_id,
    c.body,
    reply_author.first_name as reply_author,
    parent_author.first_name as parent_author
from comments c
join comments p
    on c.parent = p.comment_id
join customers reply_author
    on c.customer_id = reply_author.customer_id
join customers parent_author
    on p.customer_id = parent_author.customer_id
where c.customer_id <> p.customer_id;
-- 8
select
    c.comment_id,
    c.body
from comments c
left join comments reply
    on c.comment_id = reply.parent
where reply.comment_id is null;
-- 9
-- customer_id هم در c و هم در p  هست پس USING  مشخص نمی‌کند منظور کدام هست. با ON c.customer_id = cu.customer_id حل میشه
select
    c.comment_id,
    c.body,
    p.body as parent_body,
    cu.first_name
from comments c
left join comments p
    on c.parent = p.comment_id
join customers cu
    on c.customer_id = cu.customer_id;
-- 10
select
    c.customer_id,
    c.first_name,
    p.product_id,
    p.name
from customers c
cross join products p;

select
    (select count(*) from customers) *
    (select count(*) from products) as total_combinations;
-- 11
select
    c.first_name,
    p.name,
    p.unit_price
from customers c
cross join products p
where c.province = 'Isfahan'
    and p.unit_price < 50000
order by c.customer_id, p.product_id;
-- 12
-- 30 ردیف قبل ازشرط
select
    c.customer_id,
    c.first_name,
    o.order_id
from customers c
cross join orders o;
-- 6 ردیف با cross join و where
select
    c.customer_id,
    c.first_name,
    o.order_id
from customers c
cross join orders o
where c.customer_id = o.customer_id;
-- 6 ردیف با inner join
select
    c.customer_id,
    c.first_name,
    o.order_id
from customers c
join orders o
    on c.customer_id = o.customer_id;
-- 13
-- هر مشتری با هر محصول ترکیب میشه و هر دو روش خروجی یکسان دارند.
select
    c.customer_id,
    c.first_name,
    p.product_id,
    p.name
from customers c
cross join products p
order by c.customer_id, p.product_id;

select
    c.customer_id,
    c.first_name,
    p.product_id,
    p.name
from customers c, products p
order by c.customer_id, p.product_id;
-- 14
-- شرط کمتر بودن شناسه باعث میشه هر جفت فقط یک بار نمایش داده بشه و هیچ محصولی با خودش جفت نمیشه
select
    p1.product_id as product1_id,
    p1.name as product1_name,
    p2.product_id as product2_id,
    p2.name as product2_name
from products p1
join products p2
    on p1.product_id < p2.product_id;
-- 15
select
    order_id,
    customer_id,
    packaging_id,
    'Done' as status
from orders
where packaging_id is not null;

select
    order_id,
    customer_id,
    packaging_id,
    'In progress' as status
from orders
where packaging_id is null;
-- 16
select
    order_id,
    customer_id,
    packaging_id,
    'Done' as status
from orders
where packaging_id is not null
union
select
    order_id,
    customer_id,
    packaging_id,
    'In progress' as status
from orders
where packaging_id is null
order by order_id asc;
-- 17
-- تعداد ردیف‌ها تغییر نمیکنه و هر دو ۶ هستن شرط‌های دو بخش متفاوت هستن و ستون status هم متفاوت هست  پس هیچ ردیف تکراری نداره
select
    order_id,
    customer_id,
    packaging_id,
    'Done' as status
from orders
where packaging_id is not null
union all
select
    order_id,
    customer_id,
    packaging_id,
    'In progress' as status
from orders
where packaging_id is null
order by order_id asc;
-- 18
select
    province as location_name
from customers
union
select
    name as location_name
from packagings
order by location_name;
-- 19
-- union all ۸ ردیف داره و union ۵ ردیف و Isfahan سه بار اومده دو بار از customers و یک بار از packagings و Tehran دوبار یک بار از هر جدول
select
    province as location_name
from customers
union all
select
    name as location_name
from packagings
order by location_name;
-- 20
select
    customer_id as entity_id,
    first_name as entity_name,
    'customer' as entity_type
from customers
union
select
    product_id as entity_id,
    name as entity_name,
    'product' as entity_type
from products
order by entity_type, entity_id;