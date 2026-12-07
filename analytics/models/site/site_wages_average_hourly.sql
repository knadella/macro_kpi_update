{{ config(location=site_file('wages_average_hourly')) }}

-- Pay cube, one measure: place x industry x type of work x gender x age group x month.
-- Unadjusted, employees only, current dollars.
{{ site_wage_measure('average_hourly_wage', 2) }}
