{# Iceberg / Lake Compute (disabled)
{{ config(
    materialized='table',
    catalog_name='horizon_catalog',
    alias='ORDERS',
    grants={} if target.name == 'duckdb' else {'select': ['ACCOUNTADMIN']},
    persist_docs={'relation': false, 'columns': false} if target.name == 'duckdb' else {'relation': true, 'columns': true}
) }}
#}

with

orders as (

    select * from {{ ref('stg_orders') }}

),

order_items as (

    select * from {{ ref('order_items') }}

),

order_items_summary as (

    select
        order_id,

        cast(sum(supply_cost) as numeric(16, 2)) as order_cost,
        cast(sum(product_price) as numeric(16, 2)) as order_items_subtotal,
        cast(count(order_item_id) as integer) as count_order_items,
        cast(sum(
            case
                when is_food_item then 1
                else 0
            end
        ) as integer) as count_food_items,
        cast(sum(
            case
                when is_drink_item then 1
                else 0
            end
        ) as integer) as count_drink_items

    from order_items

    group by 1

),

compute_booleans as (

    select
        orders.*,

        order_items_summary.order_cost,
        order_items_summary.order_items_subtotal,
        order_items_summary.count_food_items,
        order_items_summary.count_drink_items,
        order_items_summary.count_order_items,
        order_items_summary.count_food_items > 0 as is_food_order,
        order_items_summary.count_drink_items > 0 as is_drink_order

    from orders

    left join
        order_items_summary
        on orders.order_id = order_items_summary.order_id

),

customer_order_count as (

    select
        *,

        cast(row_number() over (
            partition by customer_id
            order by ordered_at asc
        ) as integer) as customer_order_number

    from compute_booleans

)

select * from customer_order_count
