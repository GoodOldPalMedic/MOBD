begin;
    insert into orders (user_id, status, total_amount) 
    values (1, 'created', 0) 
    returning id;
    
    insert into order_items (order_id, product_id, quantity, unit_price)
    values (1501, 10, 2, 500.00);
    
    update stock set quantity = quantity - 2 where id = 10;
commit;



begin;
    insert into orders (user_id, status, total_amount) 
    values (1, 'created', 0) 
    returning id;
    
    insert into order_items (order_id, product_id, quantity, unit_price)
    values (1502, 10, 2, 500.00);
rollback;

select * from orders where id = 1502; -- проверка




create or replace function place_order(p_user bigint, p_product bigint, p_qty int)
returns bigint as $$
declare
    v_order_id bigint;
    v_price    numeric(12,2);
    v_stock    integer;

begin
    select price into v_price from products where id = p_product;
    
    select quantity into v_stock from stock where id = p_product for update;
    
    if v_stock is null or v_stock < p_qty then
        raise exception 'недостаточно товара на складе (id=%, остаток=%)', p_product, v_stock;
    end if;
    
    insert into orders (user_id, status, total_amount) 
    values (p_user, 'created', 0) 
    returning id into v_order_id;
    
    insert into order_items (order_id, product_id, quantity, unit_price)
    values (v_order_id, p_product, p_qty, v_price);
    
    update stock 
    set quantity = quantity - p_qty, update_at = now()
    where id = p_product;
    
    update orders 
    set total_amount = v_price * p_qty 
    where id = v_order_id;
    
    return v_order_id;
end;
$$ language plpgsql;






create or replace function get_seller_revenue(p_seller_id bigint, p_start_date timestamp, p_end_date timestamp)
returns numeric as $$
declare
    v_revenue numeric(12,2);
begin
    select coalesce(sum(oi.quantity * oi.unit_price), 0)
    into v_revenue
    from order_items oi
    join products p on p.id = oi.product_id
    join orders o on o.id = oi.order_id
    where p.seller_id = p_seller_id
      and o.created_at between p_start_date and p_end_date
      and o.status in ('paid', 'shipped', 'delivered');
      
    return v_revenue;
end;
$$ language plpgsql;





create table if not exists product_price_log (
    id bigint generated always as identity primary key,
    product_id bigint not null,
    old_price numeric(12,2),
    new_price numeric(12,2),
    changed_at timestamptz not null default now()
);

create or replace function log_price_change()
returns trigger as $$
begin
    if old.price <> new.price then
        insert into product_price_log (product_id, old_price, new_price)
        values (old.id, old.price, new.price);
    end if;
    return new;
end;
$$ language plpgsql;

create trigger trg_log_price_change
after update of price on products
for each row execute function log_price_change();






alter table products add column if not exists rating numeric(3,2) default 0;

create or replace function refresh_product_rating()
returns trigger as $$
begin
    update products
    set rating = (select avg(score) from reviews where product_id = new.product_id)
    where id = new.product_id;
    return new;
end;
$$ language plpgsql;

create trigger trg_refresh_rating
after insert on reviews
for each row execute function refresh_product_rating();


--вызовы функций

select place_order(1, 10, 2)

select get_seller_revenue(6, '2000-01-01', '2030-01-01')