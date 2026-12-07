# Canadian Macroeconomic KPI Data Pipeline

A data pipeline project for ingesting and processing macroeconomic key performance indicators (KPIs) for Canada.

## Overview

This project provides data pipelines to collect, transform, and store macroeconomic indicators for Canada from various data sources. The pipelines are designed to be modular, scalable, and maintainable.

## Project Structure

```
macro_kpi_update/
├── pipelines/          # Data pipeline scripts
│   └── inflation_pipeline.py  # Inflation data ingestion pipeline
├── data/               # Raw and processed data (gitignored)
│   └── processed/      # Processed data files
├── config/             # Configuration files
│   └── data_sources.yaml  # Data source configurations
├── src/                # Source code and utilities
│   ├── data_fetcher.py    # Data fetching utilities
│   └── data_processor.py  # Data processing utilities
├── tests/              # Unit and integration tests
├── logs/               # Pipeline execution logs
├── requirements.txt    # Python dependencies
└── README.md          # This file
```

## Features

- Automated data ingestion from multiple sources
- Data validation and quality checks
- Transformations and aggregations
- Storage and archival capabilities
- Monitoring and logging

## Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd macro_kpi_update
```

2. Create a virtual environment:
```bash
python -m venv venv
source venv/bin/activate  # On Windows: venv\Scripts\activate
```

3. Install dependencies:
```bash
pip install -r requirements.txt
```


## Data Sources

### Inflation Data

The inflation pipeline supports multiple data sources:

- **Statistics Canada (StatCan)** - Official Canadian government data (default)
- **Bank of Canada** - Central bank economic indicators
- **FRED (Federal Reserve Economic Data)** - International economic data including Canadian CPI

## Usage

### Running the Inflation Pipeline

To ingest inflation data, run:

```bash
python pipelines/inflation_pipeline.py --source statcan
```

Available sources:
- `statcan` - Statistics Canada (default)

The pipeline will:
1. Fetch inflation data from the specified source
2. Process and standardize the data
3. Calculate year-over-year inflation rates
4. Save data in both Parquet and CSV formats to `data/processed/` and `data_outputs`

### Example

```bash
# Use Statistics Canada (default)
python pipelines/inflation_pipeline.py

```



## Macro Dashboard

`dashboard/index.html` is a static D3 dashboard covering inflation, jobs, wages
and productivity, with a click-through inflation deep dive (`#inflation`).

- **Series:** `config/dashboard_series.yaml` lists every StatCan vector used.
  Adding a metric is one line there plus its handling in the export.
- **Data:** `python pipelines/dashboard_export.py` pulls all series in one bulk
  API call and writes `dashboard/data.json`. The weekly workflow runs it and
  commits the result.
- **Preview locally:** `python3 -m http.server 8790 --directory dashboard`, then
  open http://localhost:8790.

## Analytics warehouse (dbt + DuckDB)

`analytics/` is a dbt project that models whole StatCan tables into a local
DuckDB file. It runs alongside the dashboard pipeline above and does not feed
the live dashboard yet.

```
StatCan API ──> pipelines/ingest_statcan_tables.py ──> data/raw/statcan/<table>/current.parquet
                                                              │
                                              dbt (analytics/) │  staging -> intermediate -> marts
                                                              v
                                               data/warehouse/macro.duckdb
```

- **Tables:** `config/statcan_tables.yaml` lists the tables to land. The first
  theme is employment: six Labour Force Survey tables.
- **Raw layer:** one Parquet file per table, all text, re-downloaded only when
  StatCan publishes a new release. The superseded file moves to `archive/`.
- **Models:** `staging` types and renames each table, `marts` holds
  `dim_geography`, `dim_month`, `dim_industry` and six `fct_*_monthly` tables.
  Column conventions are in `analytics/models/marts/employment/_employment__models.yml`.

Setup (Python 3.10+, separate from the dashboard's environment):

```bash
python3.12 -m venv analytics/.venv
analytics/.venv/bin/pip install -r analytics/requirements.txt
```

Refresh and build, run from `analytics/` so the relative paths resolve:

```bash
analytics/.venv/bin/python pipelines/ingest_statcan_tables.py
cd analytics && .venv/bin/dbt build
```

Explore the result with `duckdb data/warehouse/macro.duckdb` (tables are in the
`marts` schema), or `duckdb -ui` for a notebook view.

### Employment page

`dashboard/employment.html` is an explorer rather than a fixed set of charts.
DuckDB runs in the reader's browser (DuckDB-WASM) over Parquet files that dbt
writes, and D3 draws the result, so any combination of place, industry, age,
gender and month is one click away.

- **Sentence:** every underlined word is a choice (measure, place, group,
  comparison period). Tiles at the top jump to a measure.
- **Timeline:** drag across it to move through months, drag the strip below
  it to zoom, or press Play. Everything else on the page follows that month.
- **Breakdowns:** hover a row to preview its history on the timeline, click it
  to drill in, use + to keep it on the chart for comparison.
- **Worth a look:** suggested next clicks, recomputed for every view.
- **Show the SQL:** the queries behind the current view and how long they took.

How it is wired:

- **Data:** `analytics/models/site/` holds one dbt model per file the page
  loads, materialized straight to `dashboard/data/*.parquet`. Each cube keeps
  StatCan's own totals as members, so the page picks one member per dimension
  and never re-averages a rate or a wage. The pay cube (2.2 million rows) is
  split into one file per measure and loaded only when a reader asks for it.
- **Refresh:** ingest, then build. There is no separate export step.

```bash
analytics/.venv/bin/python pipelines/ingest_statcan_tables.py
(cd analytics && .venv/bin/dbt build)
```

- **Preview:** `python3 -m http.server 8790 --directory dashboard`, then open
  http://localhost:8790/employment.html.
- **Adding a measure:** add its columns to a model in `models/site/` (or a new
  cube there), then one entry in `CUBES` or `MEASURES` at the top of the page's
  script.
- **Colours:** series, gain/loss and status colours are a validated palette
  with separate light and dark steps. If you change one, re-check it for
  colour-blind separation and contrast against the page's surfaces.
- **Weight:** the first visit downloads the DuckDB engine (about 34 MB before
  compression, cached afterwards) plus 1.5 MB of data; choosing a pay measure
  adds about 4 MB.
- **Not wired up yet:** the weekly workflow does not run the ingestion or dbt,
  the Parquet files are not committed, and the public site does not publish
  this page.
