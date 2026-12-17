
# Sales Model Validation

This report documents the sales model and validation results from `sql/02_sales_model.sql`. The model uses three PostgreSQL views to turn raw transaction lines into one row per eligible purchase invoice.

| View                   | Purpose                                                                                                                                      |
| ---------------------- | -------------------------------------------------------------------------------------------------------------------------------------------- |
| `v_sales_candidates` | Selects non-cancellation lines with positive quantity and unit price, calculates line value, and classifies merchandise and special charges. |
| `v_sales_lines`      | Keeps merchandise lines with a nonblank invoice number and a valid transaction timestamp.                                                    |
| `v_sales_orders`     | Groups merchandise lines by invoice number and sums their value. The earliest eligible line timestamp is used as the order timestamp.        |

## Validation Results

| Check                          | Result                                                                                                                                                                                                       |
| ------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Sales candidate classification | All eight categories totalled **530,104 lines** and **£10,666,684.544**, matching the candidate totals from the data quality audit. The merchandise category contained **527,761 lines**. |
| Line-to-order reconciliation   | The merchandise line view contained **19,773 distinct invoices**, matching the **19,773 rows** in the order view. The sales difference was **£0**.                                        |
| Order key and timestamp        | **0 merchandise candidate lines** were excluded for a blank or missing invoice number or a missing timestamp.                                                                                          |

## Baseline Sales Metrics

| Metric                                  |          Result |
| --------------------------------------- | --------------: |
| Eligible purchase orders                |          19,773 |
| Identified purchasing customers         |           4,334 |
| Gross merchandise sales                 | £10,271,433.06 |
| Average merchandise order value         |        £519.47 |
| Sales from orders with a customer ID    |  £8,761,066.65 |
| Sales from orders without a customer ID |  £1,510,366.41 |
| Share of orders without a customer ID   |           6.93% |

Gross merchandise sales exclude designated special charges and are measured before deducting cancellations. Orders without a customer ID accounted for **14.70% of gross merchandise sales**. They are included in overall sales and average order value. Customer-level metrics such as repeat purchase and retention use orders with a customer ID.
