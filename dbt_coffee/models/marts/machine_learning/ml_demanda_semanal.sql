with semanas as (
    select
        date_trunc('week', fecha)::date as semana_inicio   
    from {{ ref('dim_fecha') }}
    group by 1
    having count(*) = 7 --Nota 1 

),

productos as (

    select product_id                                
    from {{ ref('dim_producto') }}

),

sucursales as (

    select branch_id                                      
    from {{ ref('dim_sucursal') }}

),

ventas_semanales as ( --Nota 2

    select
        date_trunc('week', order_date)::date as semana_inicio,  
        product_id,                                             
        branch_id,                                             
        sum(quantity) as unidades                              
    from {{ ref('fct_ventas') }}
    group by 1, 2, 3

),

malla as ( -- 104 semanas x 12 productos x 2 sucursales = 2,496 filas.
    
    select
        s.semana_inicio,
        p.product_id,
        b.branch_id
    from semanas s
    cross join productos p --Nota 3
    cross join sucursales b

)


select
    m.semana_inicio,
    m.product_id,
    m.branch_id,
    coalesce(v.unidades, 0) as unidades   --evitar valores nulos
from malla m
left join ventas_semanales v
    on  v.semana_inicio = m.semana_inicio
    and v.product_id   = m.product_id
    and v.branch_id   = m.branch_id

--Nota: esta mmalla es necesaria para que el modelo de ML no tenga huecos en la serie temporal, y pueda aprender de los valores=0.
--Nota 1: Dado el dataset, la primera y última semana solo tienen 1 día, así que con el having count(*) = 7 se descartan, esto 
        --asegura que solo se incluyan semanas completas (7 días) en el resultado.
--Nota 2: La razón de porqué se crean los cte's de dimensiones es para que el modelo de ML pueda aprender de todos los productos y sucursales, 
        --incluso si no tienen ventas en alguna semana, que es lo que se registra en fct_ventas.Por ejemplo si se acaba de agragar un producto nuevo
        --y aun no se ha vendido, hacer un join directo con la tabla de ventas haría que el modelo no pueda aprenderlo.
--Nota 3: El cross join es para generar todas las combinaciones posibles de semana, producto y sucursal, para que el modelo de ML pueda aprender de 
        --todos los productos y sucursales, incluso si no tienen ventas en alguna semana (combina cada fila de una tabla con cada fila de otra, generando un producto cartesiano)