use abc_inc_store;
select * from customers;

-- task 1 
select
    c.customer_id,
    c.customer_name,
    count(distinct o.order_id) as total_orders,
    coalesce(sum(p.amount),0) as total_amount_spent
from customers c
left join orders o
    on c.customer_id = o.customer_id
left join payments p
    on o.order_id = p.order_id
    and p.payment_status = 'paid'
group by
    c.customer_id,
    c.customer_name;
    
    select
    c.customer_name,
    count(distinct o.order_id) as total_orders,
    (
        select count(*)
        from orders o2
        inner join payments p2
            on o2.order_id = p2.order_id
        where o2.customer_id = c.customer_id
        and p2.payment_status = 'unpaid'
    ) as unpaid_order_count
from customers c
inner join orders o
    on c.customer_id = o.customer_id
group by
    c.customer_id,
    c.customer_name
having count(distinct o.order_id) > 3
and (
    select count(*)
    from orders o2
    inner join payments p2
        on o2.order_id = p2.order_id
    where o2.customer_id = c.customer_id
    and p2.payment_status = 'unpaid'
) > 0;

-- task 2
select
    p.product_id,
    p.product_name,
    count(distinct o.customer_id) as distinct_customers,
    sum(oi.quantity) as total_units_sold,
    sum(oi.quantity * oi.unit_price) as total_revenue
from products p
inner join order_items oi
    on p.product_id = oi.product_id
inner join orders o
    on oi.order_id = o.order_id
group by
    p.product_id,
    p.product_name
order by total_revenue desc;

-- task 3

select
    o.order_id,
    o.order_date,
    p.payment_status,
    case
        when p.payment_status = 'paid'
        then datediff(p.payment_date, o.order_date)
        else null
    end as days_to_payment
from orders o
left join payments p
    on o.order_id = p.order_id;
    
    -- task 4
    with product_sales as (
    select
        c.category_name,
        p.product_id,
        p.product_name,
        sum(oi.quantity) as total_units_sold,
        row_number() over(
            partition by c.category_id
            order by sum(oi.quantity) desc
        ) as rn
    from categories c
    inner join products p
        on c.category_id = p.category_id
    inner join order_items oi
        on p.product_id = oi.product_id
    group by
        c.category_id,
        c.category_name,
        p.product_id,
        p.product_name
)

select
    category_name,
    product_id,
    product_name,
    total_units_sold
from product_sales
where rn <= 3
order by
    category_name,
    total_units_sold desc;
    
    -- task 5
    with customer_spending as (
    select
        c.customer_id,
        c.customer_name,
        coalesce(sum(p.amount), 0) as total_spent
    from customers c
    left join orders o
        on c.customer_id = o.customer_id
    left join payments p
        on o.order_id = p.order_id
        and p.payment_status = 'paid'
    group by c.customer_id, c.customer_name
)

select
    customer_id,
    customer_name,
    total_spent,
    case
        when total_spent > (select avg(total_spent) from customer_spending)
            then 'Above Average'
        when total_spent < (select avg(total_spent) from customer_spending)
            then 'Below Average'
        else 'Average'
    end as spending_category
from customer_spending;


-- task 6
with monthly_revenue as (
    select
        format(o.order_date, 'yyyy-MM') as order_month,
        sum(oi.quantity * oi.unit_price) as revenue
    from orders o
    inner join order_items oi
        on o.order_id = oi.order_id
    where o.order_date >= dateadd(month, -12, getdate())
    group by format(o.order_date, 'yyyy-MM')
)

select
    order_month,
    revenue,
    sum(revenue) over (
        order by order_month
    ) as running_total
from monthly_revenue
order by order_month;



-- task 7


with first_orders as (
    select
        c.customer_id,
        c.customer_name,
        c.registration_date,
        min(o.order_date) as first_order_date
    from customers c
    inner join orders o
        on c.customer_id = o.customer_id
    group by
        c.customer_id,
        c.customer_name,
        c.registration_date
)

select
    customer_name,
    registration_date,
    first_order_date,
    datediff(first_order_date, registration_date) as gap_days
from first_orders
where datediff(first_order_date, registration_date) <= 7;


-- task 8

with recursive category_hierarchy as (

    -- anchor member
    select
        category_id,
        category_name,
        parent_category_id,
        cast(category_name as char(500)) as full_path
    from categories
    where parent_category_id is null

    union all

    -- recursive member
    select
        c.category_id,
        c.category_name,
        c.parent_category_id,
        concat(ch.full_path, ' > ', c.category_name)
    from categories c
    inner join category_hierarchy ch
        on c.parent_category_id = ch.category_id
)

select
    category_id,
    category_name,
    full_path
from category_hierarchy
order by full_path;

-- task 9


create view vw_customer_order_summary as
select
    c.customer_id,
    c.customer_name,
    count(distinct o.order_id) as total_orders,
    coalesce(sum(
        case
            when p.payment_status = 'paid'
            then p.amount
            else 0
        end
    ),0) as total_amount_spent,
    max(o.order_date) as most_recent_order_date
from customers c
left join orders o
    on c.customer_id = o.customer_id
left join payments p
    on o.order_id = p.order_id
group by
    c.customer_id,
    c.customer_name;
 select *
from vw_customer_order_summary
order by total_amount_spent desc
limit 10;



-- task 10
delimiter //

create function fn_customer_lifetime_value(p_customer_id int)
returns decimal(10,2)
deterministic
begin
    declare total decimal(10,2);

    select coalesce(sum(p.amount), 0)
    into total
    from orders o
    inner join payments p
        on o.order_id = p.order_id
    where o.customer_id = p_customer_id
      and p.payment_status = 'paid';

    return total;
end//

delimiter ;

select fn_customer_lifetime_value(1);

-- task 11
delimiter //

create function fn_order_discount(p_order_id int)
returns decimal(10,2)
deterministic
begin
    declare total decimal(10,2);
    declare discounted_total decimal(10,2);

    select sum(quantity * unit_price)
    into total
    from order_items
    where order_id = p_order_id;

    if total > 10000 then
        set discounted_total = total * 0.90;
    elseif total > 5000 then
        set discounted_total = total * 0.95;
    else
        set discounted_total = total;
    end if;

    return discounted_total;
end//

delimiter ;


select fn_order_discount(1);

-- task 13

delimiter //

create function fn_orders_by_date_range(
    p_start_date date,
    p_end_date date
)
returns table
begin
    return
    select
        o.order_id,
        c.customer_name,
        sum(oi.quantity) as total_items,
        sum(oi.quantity * oi.unit_price) as order_total
    from orders o
    inner join customers c
        on o.customer_id = c.customer_id
    inner join order_items oi
        on o.order_id = oi.order_id
    where o.order_date between p_start_date and p_end_date
    group by
        o.order_id,
        c.customer_name;
end//
delimiter ;

select *
from fn_orders_by_date_range('2025-01-01', '2025-01-31');


-- task 14

delimiter //

create procedure sp_place_order(
    in p_customer_id int,
    in p_product_ids text,
    in p_quantities text
)
begin
    declare v_order_id int;
    declare v_done int default 0;

    declare v_product_id int;
    declare v_quantity int;
    declare v_price decimal(10,2);

    declare cur cursor for
        select * from temp_items;

    declare continue handler for sqlexception
    begin
        rollback;
        select 'Transaction failed. Rolled back.' as message;
    end;

    start transaction;

    -- 1. create order
    insert into orders(customer_id, order_date)
    values (p_customer_id, now());

    set v_order_id = last_insert_id();

    -- temp table simulation (you can replace with JSON parsing)
    create temporary table temp_items(
        product_id int,
        quantity int
    );
    
     
    
    
  

    
    -- loop items
    open cur;

    read_loop: loop
        fetch cur into v_product_id, v_quantity;

        if v_done = 1 then
            leave read_loop;
        end if;

        -- get price
        select price into v_price
        from products
        where product_id = v_product_id;

        -- insert order item
        insert into order_items(order_id, product_id, quantity, unit_price)
        values (v_order_id, v_product_id, v_quantity, v_price);

        -- update stock
        update products
        set stock_quantity = stock_quantity - v_quantity
        where product_id = v_product_id;

    end loop;

    close cur;

    -- 4. payment record
    insert into payments(order_id, payment_date, amount, payment_status)
    values (v_order_id, null,
        (select sum(quantity * unit_price)
         from order_items
         where order_id = v_order_id),
        'pending'
    );

    commit;

    select 'Order placed successfully' as message;

end//

delimiter ;

  call sp_place_order(
    1,
    '1,2,3',
    '2,1,5'
);








-- task 16





delimiter //

create procedure sp_monthly_sales_report(
    in p_year int,
    in p_month int,
    out p_total_orders int,
    out p_total_revenue decimal(10,2)
)
begin

    -- total orders
    select count(distinct order_id)
    into p_total_orders
    from orders
    where year(order_date) = p_year
      and month(order_date) = p_month;

    -- total revenue
    select coalesce(sum(oi.quantity * oi.unit_price),0)
    into p_total_revenue
    from orders o
    join order_items oi on o.order_id = oi.order_id
    where year(o.order_date) = p_year
      and month(o.order_date) = p_month;

    -- TOP 5 PRODUCTS
    select
        p.product_id,
        p.product_name,
        sum(oi.quantity) as units_sold
    from orders o
    join order_items oi on o.order_id = oi.order_id
    join products p on p.product_id = oi.product_id
    where year(o.order_date) = p_year
      and month(o.order_date) = p_month
    group by p.product_id, p.product_name
    order by units_sold desc
    limit 5;

    -- TOP 3 CUSTOMERS
    select
        c.customer_id,
        c.customer_name,
        sum(oi.quantity * oi.unit_price) as total_spent
    from orders o
    join customers c on c.customer_id = o.customer_id
    join order_items oi on oi.order_id = o.order_id
    where year(o.order_date) = p_year
      and month(o.order_date) = p_month
    group by c.customer_id, c.customer_name
    order by total_spent desc
    limit 3;

end//

delimiter ;



call sp_monthly_sales_report(
    2025,
    1,
    @total_orders,
    @total_revenue
);

-- task 17

delimiter //

create procedure sp_restock_alerts()
begin
    declare v_product_id int;
    declare v_name varchar(100);
    declare v_stock int;
    declare done int default 0;

    declare cur cursor for
        select product_id, product_name, stock_quantity
        from products
        where stock_quantity < 10;

    declare continue handler for not found set done = 1;

    open cur;

    read_loop: loop
        fetch cur into v_product_id, v_name, v_stock;

        if done then
            leave read_loop;
        end if;

        insert into RestockAlerts(
            product_id,
            product_name,
            current_stock,
            alert_time
        )
        values (v_product_id, v_name, v_stock, now());

    end loop;

    close cur;
end//

delimiter ;



call sp_restock_alerts();

select *
from RestockAlerts;


-- task 18

delimiter //

create procedure sp_monthly_audit()
begin
    declare v_year int;
    declare v_month int;
    declare done int default 0;

    declare v_orders int;
    declare v_revenue decimal(10,2);

    declare cur cursor for
        select year(date_sub(now(), interval n month)) as y,
               month(date_sub(now(), interval n month)) as m
        from (
            select 0 n union all select 1 union all select 2 union all select 3
            union all select 4 union all select 5 union all select 6 union all select 7
            union all select 8 union all select 9 union all select 10 union all select 11
        ) x;

    declare continue handler for not found set done = 1;

    open cur;

    loop_months: loop
        fetch cur into v_year, v_month;

        if done then
            leave loop_months;
        end if;

        call sp_monthly_sales_report(v_year, v_month, v_orders, v_revenue);

        insert into MonthlySalesAudit(year, month, total_orders, total_revenue)
        values (v_year, v_month, v_orders, v_revenue);

    end loop;

    close cur;
end//

delimiter ;




select *
from MonthlySalesAudit
order by total_revenue desc
limit 1;