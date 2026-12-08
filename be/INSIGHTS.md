# Insights API

Send the existing DRF token as `Authorization: Token <token>` for all Insights endpoints.

| Endpoint | Methods | Behavior |
| --- | --- | --- |
| `/api/spending-analysis/?date_from=YYYY-MM-DD&date_to=YYYY-MM-DD` | GET | Analyzes the inclusive range. Repeat `category` to filter both the selected and previous periods. |
| `/api/visualisations/` | GET, POST | Lists or creates saved charts for the signed-in user. |
| `/api/visualisations/<id>/` | GET, PUT, PATCH, DELETE | Reads, edits, or deletes one saved chart. |
| `/api/monthly-reports/` | GET, POST | Lists report history or generates a report using an integer `month` and `year`. |
| `/api/monthly-reports/<id>/` | GET, DELETE | Reads or deletes one saved report entry. Deleting a report preserves expenses. |

Saved charts accept `name`, `chart_type` (`donut`, `bar`, or `line`), `date_from`, `date_to`, and `categories`. An empty category list includes all expenses. The two built-in Dashboard charts follow the Insights end date. Saved charts keep their configured ranges.

Spending Analysis compares with the immediately preceding period of equal length. Reports compare full calendar months. Money is returned as decimal strings with two places. Daily totals in the API include days with expense records. Flutter fills gaps with zero, including all seven dates for the built-in Daily spending chart. A zero previous total produces a null percentage.

A report stores one history entry per user, year, and month. Generating it again returns the original ID and generation timestamp with totals recalculated from current Expense records. History and detail reads also use current expenses, so edits or deletions are reflected in existing reports. Apply the API migrations with `python manage.py migrate` before using saved reports.

## Email delivery

The repository has a console-mailer declaration. In the installed Django environment, the effective backend uses local SMTP and no local SMTP listener was available. Report email is separate from generation and history. Real delivery needs a working Django email backend and a configured sender before an email action can be enabled.
