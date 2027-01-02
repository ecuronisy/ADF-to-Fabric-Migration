# Microsoft Fabric — Retail Medallion Lakehouse

Native **Microsoft Fabric** project implementing a **Medallion Architecture (Bronze → Silver → Gold)** to ingest, cleanse, validate, and model retail data using a parameterized pipeline, **PySpark** notebooks, and a **SQL analytics endpoint**.

> **Note:** While the parameterized ingestion pattern (`ForEach` + `Copy data`) mirrors standard Azure Data Factory workflows, this project was built natively inside Microsoft Fabric.

---

## Architecture

![Microsoft Fabric Medallion Lakehouse Architecture](docs/architecture.png)

### Workspace Components
| Layer | Item | Description |
| :--- | :--- | :--- |
| **Ingestion** | `pl_ingest_bronze` | Parameterized pipeline (`ForEach` + `Copy data`) reading raw CSVs from GitHub and landing them into Bronze. |
| **Bronze** | `lh_bronze` | Raw landing zone at `Files/raw/retail/` (`customer.csv`, `products.csv`, `orders.csv`). |
| **Silver** | `nb_bronze_to_silver` / `lh_silver` | Cleansing, type casting, deduplication, data quality flags, and quarantine table (`dbo.quarantine_orders`). |
| **Gold** | `nb_silver_to_gold` / `lh_gold` | Dimensional modeling and daily sales aggregation (`dim_customers`, `dim_products`, `fact_orders_clean`, `agg_daily_sales`). |
| **Consumption** | SQL analytics endpoint (`lh_gold`) | Exposes Delta tables under the `dbo` schema for T-SQL querying and BI reporting. |

---

### Workspace Overview
![Fabric Workspace Overview](docs/workspace-overview.png)

## Data Quality Rules (Silver Layer — `nb_bronze_to_silver`)
* **`dbo.customers`**: Deduplicates by `customer_id`, normalizes empty `email` strings to `NULL`, and casts `signup_date` to `DATE`.
* **`dbo.products`**: Casts `unit_price` to `DOUBLE`, deduplicates by `product_id`, and flags invalid prices with `is_valid_price` (`unit_price > 0`).
* **`dbo.orders`**: Deduplicates by `order_id`, casts `order_date` (`DATE`) and `quantity` (`INT`), checks referential integrity against `customers` (`has_valid_customer`), and sets `is_valid_order`.
* **`dbo.quarantine_orders`**: Isolates invalid orders (non-positive quantity or orphaned `customer_id`) for auditing without blocking downstream analytics.

---

## Analytical Model (Gold Layer — `nb_silver_to_gold`)
Silver tables are read directly from the lakehouse catalog (`spark.table("lh_silver.dbo.*")`) and written as Delta tables into `lh_gold`:
* **`dbo.dim_customers`**: Customer dimension imputing missing emails as `unknown@missing.local` with a boolean `has_email` flag.
* **`dbo.dim_products`**: Product catalog filtered to valid prices only (`is_valid_price = true`).
* **`dbo.fact_orders_clean`**: Valid orders enriched with `unit_price` and calculated `line_total = round(quantity * unit_price, 2)`.
* **`dbo.agg_daily_sales`**: Daily sales summary with `orders_count`, `units_sold`, and `gross_revenue`.

---

## Repository Structure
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
├── pipelines/
│   └── pl_ingest_bronze.json
├── sql/
│   └── validate_gold.sql
└── README.md
```

---

## How to Reproduce
**Prerequisite:** An active Microsoft Fabric workspace (with a Fabric trial or paid capacity enabled).

1. **Create a Microsoft Fabric Workspace** and provision three Lakehouses: `lh_bronze`, `lh_silver`, and `lh_gold`.
2. **Ingest Raw Data (Bronze):**
   * Create the pipeline `pl_ingest_bronze` using a `ForEach` activity wrapping a `Copy data` activity pointing to the CSV files in `data/`.
   * Land the files into `lh_bronze` under `Files/raw/retail/`.
3. **Run Silver Transformations:**
   * Import `notebooks/nb_bronze_to_silver.ipynb` into the workspace.
   * Attach `lh_silver` as the default Lakehouse and `lh_bronze` as an additional data item.
   * Execute the notebook to create `dbo.customers`, `dbo.products`, `dbo.orders`, and `dbo.quarantine_orders`.
4. **Run Gold Modeling:**
   * Import `notebooks/nb_silver_to_gold.ipynb` into the workspace.
   * Attach `lh_gold` as the default Lakehouse and `lh_silver` as an additional data item.
   * Execute the notebook to populate `dim_customers`, `dim_products`, `fact_orders_clean`, and `agg_daily_sales`.
5. **Validate via SQL Analytics Endpoint:**
   * Open the **SQL analytics endpoint** of `lh_gold` and run `sql/validate_gold.sql`:
   ```sql
   SELECT
       order_date,
       orders_count,
       units_sold,
       gross_revenue
   FROM dbo.agg_daily_sales
   ORDER BY order_date;
   ```

---

## Backup Note
This project was originally developed and validated in a Microsoft Fabric free trial workspace. All notebooks, SQL validation scripts, source CSVs, pipeline definitions, and architecture documentation are preserved in this repository so the solution remains fully reproducible after the trial expires.
