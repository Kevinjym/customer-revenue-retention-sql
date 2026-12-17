# Customer Revenue & Retention Analytics

**PostgreSQL · SQL · Python (data preparation)**

An independent portfolio project analyzing sales performance and customer purchasing behaviour for a UK-based online retailer. The project uses 541,909 transaction lines from the UCI Online Retail dataset, covering 1 December 2010 to 9 December 2011.

The analysis audits the source data, builds reusable PostgreSQL views, and uses the validated sales model to study monthly trends, repeat purchasing, cohort retention, and sales concentration.

## Key Results

| Metric                           |          Result |
| -------------------------------- | --------------: |
| Source transaction lines audited |         541,909 |
| Eligible purchase invoices       |          19,773 |
| Gross merchandise sales          | £10,271,433.06 |
| Average merchandise order value  |        £519.47 |
| Identified purchasing customers  |           4,334 |
| Observed repeat purchase rate    |          65.27% |

- **November sales growth came from higher order volume.** In November 2011, gross merchandise sales rose **31.72%** from October. Orders increased **37.21%**, while average order value fell from **£551.96 to £529.90**.
- **Repeat purchasers accounted for most sales linked to a customer ID.** Of 4,334 identified customers, 2,829 placed at least two eligible orders. These customers contributed **92.82%** of identified-customer sales, including their first orders.
- **Next-month purchase retention varied across cohorts.** Among the January–October 2011 cohorts, **14.82% to 23.53%** of customers made an eligible purchase in the calendar month after their first observed purchase.
- **Sales were concentrated among top customers and in the UK.** The top 434 customers accounted for **61.34%** of sales linked to a customer ID. The United Kingdom accounted for **85.16%** of all eligible merchandise sales by recorded country.
- **Order counts added context to product rankings.** The top 20 product codes contributed **13.52%** of gross merchandise sales. The highest-selling code appeared across **1,988 orders**, while the second-highest was recorded on **one order**.

## How to Run the Project

1. Download `Online Retail.xlsx` from the [UCI Online Retail dataset page](https://archive.ics.uci.edu/dataset/352/online+retail) and place it in `data/raw/`.
2. Install `pandas` and `openpyxl`, then run `python3 scripts/load_data.py` from the project root. The script prepares `data/processed/online_retail.csv`.
3. Create a PostgreSQL database named `retail_analytics` and run [`schema/create_tables.sql`](schema/create_tables.sql). Import the prepared CSV into `public.raw_transactions` using DBeaver. The imported table should contain **541,909 rows**.
4. Run the SQL files below in order in the `retail_analytics` database.

| File                                                                        | What it does                                                                                                                                       |
| --------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------- |
| [`01_data_quality.sql`](sql/01_data_quality.sql)                           | Audits missing values, repeated rows, invoice consistency, cancellations, and unusual transaction codes.                                           |
| [`02_sales_model.sql`](sql/02_sales_model.sql)                             | Creates the sales candidate, eligible merchandise line, and order views. Reconciles order counts and sales totals across the line and order views. |
| [`03_revenue_customer_analysis.sql`](sql/03_revenue_customer_analysis.sql) | Calculates monthly performance, repeat purchase metrics, customer sales concentration, and sales by recorded country.                              |
| [`04_retention_analysis.sql`](sql/04_retention_analysis.sql)               | Groups customers by first observed purchase month and measures purchase activity by month since that first purchase.                               |
| [`05_product_analysis.sql`](sql/05_product_analysis.sql)                   | Ranks product codes by sales and calculates the shares contributed by the top 10 and top 20 codes.                                                 |

## Metric Definitions and Limitations

- **Gross merchandise sales** sum quantity × unit price for eligible merchandise lines. The model excludes designated non-merchandise charges and measures sales before deducting cancellations. Identical source rows are retained.
- **Eligible purchase orders** are invoices with at least one eligible merchandise line. **Average order value** divides gross merchandise sales by that invoice count.
- **Repeat purchase rate** is the share of identified customers who placed at least two eligible orders during the observation period. Orders without a customer ID are included in overall sales and AOV. Customer-level analysis uses identified customers.
- **Cohort retention** measures the share of an original cohort who made an eligible purchase in a given month. Cohorts start at the first purchase observed in the dataset, which may differ from the customer's first-ever purchase. December 2011 is partial and is excluded from full-month growth comparisons and monthly cohort retention.

## Results and Validation

- [Data quality report](results/data_quality_report.md)
- [Sales model validation](results/sales_model_report.md)
- [Business findings](results/insights.md)

## Data Source

Chen, D. (2015). *Online Retail* [Dataset]. UCI Machine Learning Repository. [Dataset DOI](https://doi.org/10.24432/C5BW33). The dataset is licensed under CC BY 4.0.
