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

## Email verification and monthly report email

New registrations are inactive until the six-digit code sent to the submitted email address is verified. Verification codes are stored as password hashes and expire after 10 minutes. Resending is limited to once per minute. Users created before this feature have no verification record and are treated as already verified, so existing development accounts are not locked out.

Password recovery uses separate public `POST /api/forgot-password/` and `POST /api/reset-password/` endpoints. The forgot-password response is generic for existing and unknown email addresses. Reset codes are hashed, expire after 10 minutes, are replaced when a new code is issued, and can be used only once. A successful reset invalidates existing DRF auth tokens; the user must log in again.

Copy `.env.example` to `.env` and set the SMTP variables. For Gmail, enable 2-Step Verification and create an App Password under Google Account security. Put that 16-character App Password in `EMAIL_HOST_PASSWORD`; do not use or commit your normal Gmail password. `.env` is ignored by git and SMTP credentials never go to Flutter or API responses.

The authenticated Reports tab exposes `GET/PATCH/PUT /api/report-email-schedule/`. The schedule uses Lithuania local time (`TIME_ZONE = Europe/Vilnius`), including daylight-saving changes. Day 31 is clamped to the last day of shorter months. A scheduled email always contains the previous completed calendar month's current report data. Existing report generation and report history remain unchanged.

The HTML email renderers can be previewed locally without SMTP from a Django shell. Replace the lookup with a development user/report, then open the generated files in a browser:

```python
from pathlib import Path
from api.emailing import report_email_html, verification_email_html
from api.models import MonthlyReport
from django.contrib.auth import get_user_model

user = get_user_model().objects.get(email="your-development-email@example.com")
report = MonthlyReport.objects.filter(user=user).latest("generated_at")
Path("monthly-report-preview.html").write_text(report_email_html(user, report), encoding="utf-8")
Path("verification-preview.html").write_text(verification_email_html(user, "123456"), encoding="utf-8")
```

Run the scheduler periodically, for example once per minute:

```text
python manage.py send_due_monthly_reports
```

On Windows, create a Task Scheduler task that runs the command from `be` with the project's virtual-environment Python. On Linux/macOS, a cron entry can run it every minute. The command records the target year/month after a successful send and locks each schedule, so repeated or concurrent runs do not duplicate a report. SMTP failures are logged and leave the schedule unsent for the next run.
