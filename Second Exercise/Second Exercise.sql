-- Mahdi Ghodsikhah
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
select product_id, name, (unit_price - unit_price_after_discount) / 1000 as discount_thousands
from products
where unit_price is not null
and unit_price_after_discount is not null
and (unit_price - unit_price_after_discount) > 2000
order by (unit_price - unit_price_after_discount) desc, product_id asc
limit 3;
-- 7
select product_id, name, unit_price_after_discount
from products
where unit_price is not null
and unit_price_after_discount is not null
order by unit_price_after_discount asc, product_id asc
limit 2, 3;
-- 8
select product_id, name, unit_price, unit_price_after_discount
from products
where name like '% %'
and (unit_price is null or unit_price_after_discount is null or unit_price_after_discount > unit_price)
order by product_id asc;
-- 9
select first_name, last_name, province, date_of_birth
from customers
where (province in ('Isfahan', 'Tehran') and date_of_birth < '2000-01-01') 
or (province not in ('Isfahan', 'Tehran') and  date_of_birth between '1990-01-01' and '1999-12-31')
order by province asc, date_of_birth asc;
-- 10
select product_id, name, unit_price - unit_price_after_discount as price_difference
from products
where unit_price is null
OR unit_price_after_discount is null
OR unit_price_after_discount > unit_price
order by product_id asc;
-- 11
select name
from products
where regexp_like(name, '^[A-Za-z]+ [A-Za-z]+$', 'c');
-- 12
select first_name
from customers
where regexp_like(first_name, '^[A-Z][a-z]{2,3}$', 'c');
-- 13
select address
from customers
where regexp_like(address, '^[A-Za-z]+[0-9]$', 'c');
-- 14
select phone
from customers
where regexp_like(phone, '^09(10|13)[0-9]{7}$', 'c');
-- 15
select name
from products
where regexp_like(name, '\\b(wood|Price)\\b', 'c');
-- 16
select phone
from customers
where regexp_like(phone, '^09([0-9]{2})\\1\\1\\1$', 'c');
-- 17
select name
from products
where regexp_like(name, '^(?=.*r)(?=.*e)[A-Za-z ]{8,}$', 'c');
-- 18
select first_name
from customers
where regexp_like(first_name, '^(?!.*[aeiou]{2})[A-Z][a-z]{4,}$', 'c');
-- 19
select name
from products
where regexp_like(name, '^(?:[A-Z][a-z]+(?: [A-Z][a-z]+){1,2}|i[A-Z][a-z]+ [0-9]{2})$', 'c');
-- 20
select first_name
from customers
where regexp_like(first_name, '^(?!.*([A-Za-z])\\1)([A-Za-z])[A-Za-z]{1,4}\\2$', 'i');