# Microsoft Fabric — Retail Medallion Lakehouse

Mini proyecto nativo en **Microsoft Fabric** que implementa una arquitectura **Medallion (Bronze → Silver → Gold)** para ingestar, limpiar, auditar y modelar datos de Retail con un pipeline parametrizado, notebooks en **PySpark** y explotación mediante **SQL analytics endpoint**.

> **Nota:** El patrón de ingesta parametrizada (`ForEach` + `Copy data`) es equivalente al que se utiliza en Azure Data Factory, pero este proyecto está construido de forma nativa en Microsoft Fabric.

## Arquitectura

![Arquitectura Medallion en Microsoft Fabric](docs/architecture.png)

### Componentes del Workspace
| Capa | Elemento | Descripción |
| :--- | :--- | :--- |
| **Ingesta** | `pl_ingest_bronze` | Pipeline parametrizado (`ForEach` + `Copy data`) que lee los CSV desde GitHub y los deposita en Bronze. |
| **Bronze** | `lh_bronze` | Almacenamiento en crudo en `Files/raw/retail/` (`customer.csv`, `products.csv`, `orders.csv`). |
| **Silver** | `nb_bronze_to_silver` / `lh_silver` | Limpieza, tipado, deduplicación, validación de reglas de negocio y tabla de cuarentena (`dbo.quarantine_orders`). |
| **Gold** | `nb_silver_to_gold` / `lh_gold` | Modelado dimensional y agregación diaria (`dim_customers`, `dim_products`, `fact_orders_clean`, `agg_daily_sales`). |
| **Consumo** | SQL analytics endpoint (`lh_gold`) | Exposición de tablas analíticas bajo el esquema `dbo` para consultas T-SQL y BI. |

## Reglas de calidad en Silver (`nb_bronze_to_silver`)
* **`customers`**: Deduplicación por `customer_id`, normalización de `email` vacío a `NULL` y conversión de `signup_date` a fecha.
* **`products`**: Conversión de `unit_price` a `double`, deduplicación por `product_id` y flag `is_valid_price` (`unit_price > 0`).
* **`orders`**: Deduplicación por `order_id`, tipado de `order_date` y `quantity`, validación de integridad referencial contra `customers` (`has_valid_customer`) y flag `is_valid_order`.
* **`quarantine_orders`**: Aislamiento de pedidos inválidos (cantidades negativas/cero o clientes huérfanos) para auditoría.

## Modelo analítico en Gold (`nb_silver_to_gold`)
Las tablas de `lh_silver` se leen directamente desde el catálogo (`spark.table("lh_silver.dbo.*")`) y se persisten en `lh_gold`:
* **`dbo.dim_customers`**: Dimensión de clientes con imputación de email faltante (`unknown@missing.local`) y flag `has_email`.
* **`dbo.dim_products`**: Catálogo filtrado únicamente con precios válidos (`is_valid_price = true`).
* **`dbo.fact_orders_clean`**: Pedidos válidos enriquecidos con `unit_price` y cálculo de `line_total = round(quantity * unit_price, 2)`.
* **`dbo.agg_daily_sales`**: Agregación diaria con `orders_count`, `units_sold` y `gross_revenue`.

## Estructura del repositorio
```text
├── data/
│   ├── customer.csv
│   ├── products.csv
│   └── orders.csv
├── docs/
│   └── architecture.png
├── notebooks/
│   ├── nb_bronze_to_silver.ipynb
│   └── nb_silver_to_gold.ipynb
├── sql/
│   └── validate_gold.sql
└── README.md
