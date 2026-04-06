with source as (
    select * from {{ source('hevo', 'RAW_PAYMENTS') }}
),

renamed as (
    select
        id                  as payment_id,
        order_id,
        payment_method,
        amount / 100.0      as amount
    from source
)

select * from renamed
