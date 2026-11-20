use store;
-- 1
select name, unit_price, unit_price_after_discount
from products
where unit_price between 20000 and 100000 
and unit_price_after_discount is not null
order by unit_price asc, product_id asc;
-- 2
select name, unit_price
from products
where name like 'c%' and name like '%e%'
order by name asc;
-- 3
select first_name, last_name, province, date_of_birth
from customers
where province in ('Isfahan', 'Tehran') and date_of_birth >= '2000-01-01'
order by date_of_birth desc;
-- 4
select distinct province
from customers
where date_of_birth < '2000-01-01'
order by province asc;
-- 5
select first_name, last_name, province
from customers
where first_name like 'A__' and province not in ('Tehran', 'Tabriz')
order by first_name asc;
-- 6
