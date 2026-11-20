select c.name as category, p.title, p.price, row_number() over (
    partition by p.category_id
    order by p.price desc) as row_number_by_price, rank() over (
    partition by p.category_id
    order by p.price desc) as rank_by_price, dense_rank() over (
    partition by p.category_id
    order by p.price desc) as dense_rank_by_price
from products as p
join categories as c on c.id = p.category_id
order by c.name, p.price desc;

with ranked_products as (
    select c.name as category, p.title, p.price, row_number() over (
        partition by p.category_id
        order by p.price desc) as price_position
    from products as p
    join categories as c on c.id = p.category_id
)
select category, title, price, price_position
from ranked_products
where price_position <= 3
order by category, price_position;

with daily_revenue as (
    select o.created_at::date as day, sum(oi.quantity * oi.unit_price) as day_revenue
    from orders as o
    join order_items as oi on oi.order_id = o.id
    group by o.created_at::date
)
select day, day_revenue, sum(day_revenue) over (order by day) as running_total
from daily_revenue
order by day;

with seller_category_revenue as (
    select p.category_id, p.seller_id, sum(oi.quantity * oi.unit_price) as seller_revenue
    from products as p
    join order_items as oi on oi.product_id = p.id
    group by p.category_id, p.seller_id
)
select c.name as category, s.store_name, scr.seller_revenue, sum(scr.seller_revenue) over (
    partition by scr.category_id) as category_revenue, round(
    100.0 * scr.seller_revenue / sum(scr.seller_revenue) over (partition by scr.category_id),
    2) as category_revenue_share_pct
from seller_category_revenue as scr
join categories as c on c.id = scr.category_id
join sellers as s on s.id = scr.seller_id
order by c.name, category_revenue_share_pct desc;

with daily_revenue as (
    select o.created_at::date as day, sum(oi.quantity * oi.unit_price) as day_revenue
    from orders as o
    join order_items as oi on oi.order_id = o.id
    group by o.created_at::date
), revenue_with_neighbors as (
    select day, day_revenue, lag(day_revenue) over (order by day) as previous_day_revenue, lead(day_revenue) over (order by day) as next_day_revenue
    from daily_revenue
)
select day, day_revenue, previous_day_revenue, day_revenue - previous_day_revenue as growth_from_previous_day, next_day_revenue
from revenue_with_neighbors
order by day;

select c.name as category, count(*) as products_count, round(avg(p.price), 2) as avg_price
from products as p
join categories as c on c.id = p.category_id
group by c.id, c.name
order by products_count desc, category;

select c.name as category, p.title, p.price,
count(*) over (partition by p.category_id) as products_count,round(avg(p.price) over (partition by p.category_id), 2) as avg_price
from products as p
join categories as c on c.id = p.category_id
order by c.name, p.price desc;