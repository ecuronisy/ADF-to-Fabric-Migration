SELECT
    order_date,
    orders_count,
    units_sold,
    gross_revenue
FROM dbo.agg_daily_sales
ORDER BY order_date;
