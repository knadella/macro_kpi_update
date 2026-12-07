{{ config(location=site_file('wages_employees')) }}

-- Pay cube, one measure: place x industry x type of work x gender x age group x month.
-- Unadjusted, employees only, thousands of persons.
{{ site_wage_measure('employees', 1) }}
