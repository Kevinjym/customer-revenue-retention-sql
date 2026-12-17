
# Data Quality Report

## 1. Scope and Dataset Overview

This report documents the results of `sql/01_data_quality.sql` for the Customer Revenue & Retention Analytics project.

The audit examines the imported records in `public.raw_transactions`, including missing values, unusual quantities and prices, repeated rows, invoice consistency, and preliminary transaction classifications.

All findings are based on PostgreSQL query outputs. No source records were deleted or modified during these checks.

| Attribute | Result |
|---|---:|
| Total records | 541,909 |
| Distinct invoice numbers | 25,900 |
| Distinct non-null customer IDs | 4,372 |
| Distinct product codes | 4,070 |
| Earliest transaction timestamp | 2010-12-01 08:26:00 |
| Latest transaction timestamp | 2011-12-09 12:50:00 |

Each row represents a transaction line rather than a complete order. The raw invoice count includes cancellations and other transactions and should not be interpreted as the number of eligible purchase orders.

**Source:** Chen, D. (2015). *Online Retail*. UCI Machine Learning Repository.

https://doi.org/10.24432/C5BW33

## 2. Missing Values and Blank Text

| Check | Rows |
|---|---:|
| NULL invoice number | 0 |
| NULL product code | 0 |
| NULL description | 0 |
| NULL customer ID | 135,080 |
| NULL transaction timestamp | 0 |
| NULL quantity | 0 |
| NULL unit price | 0 |
| NULL or blank invoice number | 0 |
| NULL or blank product code | 0 |
| NULL or blank country | 0 |
| Empty-string description | 1,454 |
| Empty description after trimming ordinary spaces | 1,454 |
| NULL or blank description | 1,454 |

The overlapping checks above should not be added together.

### Product descriptions

The description field contains no SQL `NULL` values. However, 1,454 records contain an empty string (`''`).

The count remains 1,454 after applying `TRIM`, indicating that there are no additional descriptions consisting only of ordinary spaces. These checks do not establish the absence of other whitespace characters.

This distinction matters because checking only `description IS NULL` would miss all 1,454 empty descriptions.

### Customer identifiers

Customer IDs are missing in 135,080 records.

These records cannot be reliably assigned to individual customers. Subsequent customer-level analysis should therefore exclude unidentified customers, while overall sales eligibility should be assessed separately.

## 3. Quantity, Price, and Cancellation Checks

| Check | Rows |
|---|---:|
| Negative quantity | 10,624 |
| Zero quantity | 0 |
| Cancellation-flagged records | 9,288 |
| Cancellation-flagged records with negative quantity | 9,288 |
| Negative quantity without a cancellation flag | 1,336 |
| Zero unit price | 2,515 |
| Negative unit price | 2 |
| Non-positive unit price | 2,517 |

These categories overlap. For example, a record may have both a negative quantity and a zero price.

### Cancellation records

All 9,288 cancellation-flagged records have negative quantities.

The negative-quantity records reconcile as follows:

```text
9,288 cancellation-flagged records
+ 1,336 records without a cancellation flag
= 10,624 negative-quantity records
```

Cancellation records should be treated separately from ordinary purchase activity. Excluding them from positive sales does not produce a net-revenue measure.

### Negative quantities without a cancellation flag

The audit identified 1,336 such records across 1,336 distinct invoice numbers.

| Check within this population | Result |
|---|---:|
| Records | 1,336 |
| Distinct invoice numbers | 1,336 |
| Records without a customer ID | 1,336 |
| Records with blank descriptions | 862 |
| Records with zero unit price | 1,336 |
| Records with positive unit price | 0 |

The most frequent nonblank descriptions include:

| Description | Rows |
|---|---:|
| `check` | 120 |
| `damages` | 45 |
| `damaged` | 42 |
| `?` | 41 |
| `sold as set on dotcom` | 20 |
| `Damaged` | 14 |
| `thrown away` | 9 |
| `Unsaleable, destroyed.` | 9 |

Descriptions are shown as stored; case variants such as `damaged` and `Damaged` were not merged.

Some labels suggest stock checks, damage, disposal, or other operational adjustments. However, the business purpose of every record cannot be established from the available fields.

These records should not be treated as ordinary positive-value customer purchases. They remain unchanged in the raw table.

### Negative-price records

The two negative-price records are:

| Invoice | Product code | Description | Quantity | Unit price (GBP) | Customer ID | Timestamp |
|---|---|---|---:|---:|---|---|
| A563186 | B | Adjust bad debt | 1 | -11,062.06 | NULL | 2011-08-12 14:51:00 |
| A563187 | B | Adjust bad debt | 1 | -11,062.06 | NULL | 2011-08-12 14:52:00 |

Their code and description support interpreting these specific records as bad-debt adjustments rather than merchandise purchases.

The general transaction classification uses `Negative price review`, because a negative price alone does not establish a record’s business purpose.

### Zero-price records

There are 2,515 zero-price records. Of these, 1,336 also have negative quantities and no cancellation flag.

Zero-price records require separate treatment from positive-value purchases. Their presence does not, by itself, establish that they are erroneous.

## 4. Initial Transaction Classification

The initial classification assigns each record to the first matching condition in the SQL `CASE` expression.

| Transaction type | Rows |
|---|---:|
| Sale candidate | 530,104 |
| Cancellation | 9,288 |
| Negative quantity review | 1,336 |
| Zero price review | 1,179 |
| Negative price review | 2 |
| **Total** | **541,909** |

The categories reconcile to the full source-row count. No records fall into `Other review` in the supplied output.

The `Zero price review` category contains 1,179 records rather than 2,515 because 1,336 zero-price records are classified earlier as `Negative quantity review`:

```text
1,336 + 1,179 = 2,515 zero-price records
```

These mutually exclusive categories serve a different purpose from the overlapping exception checks in Section 3.

## 5. Identical Source Rows

Identical rows were identified by grouping on all eight source fields:

- Invoice number
- Product code
- Description
- Quantity
- Transaction timestamp
- Unit price
- Customer ID
- Country

| Check | Result |
|---|---:|
| Groups containing identical rows | 4,879 |
| Records within those groups | 10,147 |
| Extra copies beyond one record per group | 5,268 |
| Extra copies as a share of all source records | Approximately 0.97% |

The counts reconcile as follows:

```text
10,147 records − 4,879 groups = 5,268 extra copies
```

The inspected examples include product sales, manual entries, and cancellations. The highest-count group returned by the inspection contains 20 identical records.

The dataset has no unique source line-item identifier. Therefore, identical records cannot be conclusively classified as errors rather than repeated transaction lines.

No duplicate records have been removed. The impact of removing extra copies on sales values has not been calculated in this audit. The 0.97% row share is not a measure of sales impact.

## 6. Invoice-Level Consistency

| Check | Invoices |
|---|---:|
| Linked to multiple non-null customer IDs | 0 |
| Containing both missing and non-missing customer IDs | 0 |
| Containing multiple transaction timestamps | 43 |
| Spanning multiple calendar dates among affected invoices | 0 |
| Having an earliest-to-latest timestamp gap of one minute | 43 |

The maximum timestamp gap is `00:01:00`.

The detailed inspection returns up to 20 examples. The summary query checks all affected invoices and confirms that every one of the 43 timestamp differences is confined to a single calendar date.

These results support using one customer ID, or a missing customer ID, per invoice. For subsequent order-level analysis, the earliest applicable transaction timestamp can be used consistently as the order timestamp.

Original timestamps remain unchanged in the raw table.

## 7. Customer Coverage in Sales Candidates

The sales-candidate query includes records with:

- An invoice number that does not have the cancellation prefix.
- Quantity greater than zero.
- Unit price greater than zero.

| Metric | Result |
|---|---:|
| Candidate records | 530,104 |
| Distinct candidate invoice numbers | 19,960 |
| Distinct identified candidate customers | 4,338 |
| Candidate value (GBP) | 10,666,684.544 |
| Candidate records without customer IDs | 132,220 |
| Candidate value without customer IDs (GBP) | 1,755,276.640 |

Approximately 16.46% of the candidate value is associated with records without customer IDs.

These figures describe an intermediate population. They include special charges and adjustments that have not yet been separated into a final merchandise-sales definition.

Candidate value is calculated as `SUM(quantity × unit_price)`. It is not final merchandise revenue, net revenue, or profit.

## 8. Special Product Codes and Preliminary Charge Types

### Product-code pattern inspection

The audit inspects product codes outside the pattern:

```text
^[0-9]{5}[A-Z]?$
```

The first five groups supplied from the output are:

| Product code | Description | Rows | Value (GBP) |
|---|---|---:|---:|
| DOT | DOTCOM POSTAGE | 706 | 206,248.77 |
| M | Manual | 321 | 78,110.27 |
| POST | POSTAGE | 1,126 | 78,101.88 |
| 15056BL | EDWARDIAN PARASOL BLACK | 321 | 15,828.84 |
| AMAZONFEE | AMAZON FEE | 2 | 13,761.09 |

This is an excerpt, not the complete output.

The inspection identifies both special charges and product-like records. For example, `15056BL` has two suffix letters and a merchandise description.

A code failing the pattern is not sufficient evidence that the record is invalid or should be excluded. The pattern is an investigation aid, not a final product filter.

### Preliminary charge classification

The charge-type query classifies sales candidates using trimmed, uppercase product codes.

| Codes | Preliminary classification |
|---|---|
| `DOT`, `POST`, `C2` | Shipping |
| `AMAZONFEE` | Platform fee |
| `B` | Accounting adjustment |
| `M` | Manual review |
| Remaining codes | Other sale candidates |

The results are:

| Charge type | Rows | Value (GBP) |
|---|---:|---:|
| Other sale candidates | 527,806 | 10,272,346.924 |
| Shipping | 1,973 | 291,401.650 |
| Manual review | 322 | 78,112.820 |
| Platform fee | 2 | 13,761.090 |
| Accounting adjustment | 1 | 11,062.060 |
| **Total** | **530,104** | **10,666,684.544** |

Both row counts and values reconcile to the sales-candidate population.

The positive accounting-adjustment record in this table is separate from the two negative-price records identified earlier. Only positive-quantity, positive-price records enter this classification.

`Other sale candidates` is a residual category, not a verified merchandise category. It may contain additional special codes that require separate treatment when defining the final sales model.

## 9. Audit Conclusions and Handling Recommendations

The Part 1 audit establishes the following:

- The raw table contains 541,909 records, and the initial transaction categories account for all of them.
- Invoice numbers, product codes, dates, quantities, and prices pass the reported missing-value checks.
- Customer identifiers are missing in 135,080 records.
- Description completeness requires an empty-string check: a NULL-only check would miss 1,454 records.
- Negative quantities include both cancellation-flagged records and zero-price records with operational descriptions.
- Two negative-price records have descriptions indicating bad-debt adjustments.
- Identical rows exist, but their status as errors is unconfirmed.
- No invoice has conflicting identified customers or mixed customer-ID availability.
- Timestamp differences affect 43 invoices, with no cross-date differences.
- Positive sales candidates include non-merchandise charges, so they should not be reported directly as final merchandise sales.

For the next modelling stage:

1. Preserve the raw table and document all analytical filters separately.
2. Separate cancellations, non-positive-value records, and special charges from ordinary purchase activity.
3. Define customer-level eligibility separately from overall sales eligibility.
4. Retain identical records in the baseline unless a justified alternative is documented.
5. Use a consistent invoice timestamp rule.
6. Reconcile filtered and aggregated outputs before interpreting business KPIs.

## 10. Limitations and Follow-Up Work

The audit identifies exceptions and supports modelling decisions; it does not independently verify the business accuracy of every transaction.

The observation period ends on 9 December 2011, so the final month is incomplete. Customer purchase histories are limited to this observation window.

The following checks remain outside the completed Part 1 work:

- Measuring how removal of identical extra copies would change sales metrics.
- Establishing whether product-code case variants should be merged.
- Resolving description differences for the same product code.
- Assessing the effect of unusually large or small transaction values.
- Defining and validating final merchandise eligibility and downstream business metrics.

Part 1 is complete for the stated audit scope. This report does not claim completion of sales modelling, retention analysis, or dashboard validation.