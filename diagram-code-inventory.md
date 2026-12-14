# Budget Tracker class inventory

Source snapshot `Kateryna/Challenges-be` at `7488068`, read from the current working tree.

Use the database model and relationship tables for the ER diagram. Use the Flutter boundaries and Django API controllers for the robustness diagram. The detailed class indexes include attributes of supporting classes, generated migration classes, and tests for traceability. The diagrams were unavailable during this inventory, so exact diagram parity remains unverified.

## ER inventory

Django model metadata provides stored field names, nullable fields, choices, defaults, and relation settings. The model descriptions use Python attribute names. A foreign key appears in the database with the column name shown in the relationship table. Blank permits an empty form value. Nullable permits SQL NULL. A read-only check of the configured local PostgreSQL database confirmed that the table and column names match all 15 application models.

### Application entities

#### api.Challenge

Table `api_challenge`.

- `id` · `BigAutoField` · PK · blank allowed
- `organiser` · `ForeignKey` · target `auth.User`
- `title` · `CharField` · max_length=`150`
- `description` · `TextField` · blank allowed · default `''`
- `challenge_type` · `CharField` · max_length=`20` · choices `Budget_Cap`, `Zero_Spend`
- `start_date` · `DateField`
- `end_date` · `DateField`
- `created_date` · `DateField` · blank allowed · set on creation
- `max_budget` · `IntegerField` · nullable · blank allowed
- `max_strikes` · `IntegerField` · default `2`
- `is_active` · `BooleanField` · default `True`

#### api.ChallengeCategory

Table `api_challengecategory`.

- `id` · `BigAutoField` · PK · blank allowed
- `challenge` · `ForeignKey` · target `api.Challenge`
- `category` · `ForeignKey` · target `api.Category`

Constraints `<UniqueConstraint: fields=('challenge', 'category') name='unique_challenge_category'>`.

#### api.ChallengeParticipant

Table `api_challengeparticipant`.

- `id` · `BigAutoField` · PK · blank allowed
- `challenge` · `ForeignKey` · target `api.Challenge`
- `user` · `ForeignKey` · target `auth.User`
- `status` · `CharField` · max_length=`20` · default `ChallengeParticipant.Status.ACTIVE` · choices `Active`, `Failed`, `Completed`
- `strike_count` · `IntegerField` · default `0`
- `current_spent` · `FloatField` · default `0.0`
- `joined_date` · `DateField` · blank allowed · set on creation

Constraints `<UniqueConstraint: fields=('challenge', 'user') name='unique_challenge_participant'>`.

#### api.EmailVerification

Table `api_emailverification`.

- `id` · `BigAutoField` · PK · blank allowed
- `user` · `OneToOneField` · target `auth.User`
- `code_hash` · `CharField` · max_length=`128`
- `expires_at` · `DateTimeField`
- `last_sent_at` · `DateTimeField`
- `verified_at` · `DateTimeField` · nullable · blank allowed

#### api.PasswordResetCode

Table `api_passwordresetcode`.

- `id` · `BigAutoField` · PK · blank allowed
- `user` · `OneToOneField` · target `auth.User`
- `code_hash` · `CharField` · max_length=`128`
- `created_at` · `DateTimeField` · blank allowed · set on creation
- `expires_at` · `DateTimeField`
- `last_sent_at` · `DateTimeField`
- `used_at` · `DateTimeField` · nullable · blank allowed

#### api.MonthlyReportEmailSchedule

Table `api_monthlyreportemailschedule`.

- `id` · `BigAutoField` · PK · blank allowed
- `user` · `OneToOneField` · target `auth.User`
- `enabled` · `BooleanField` · default `False`
- `day_of_month` · `PositiveSmallIntegerField` · default `1`
- `send_time` · `TimeField` · default `'09:00:00'`
- `timezone` · `CharField` · max_length=`64` · default `'Europe/Vilnius'`
- `last_sent_at` · `DateTimeField` · nullable · blank allowed
- `last_sent_year` · `PositiveSmallIntegerField` · nullable · blank allowed
- `last_sent_month` · `PositiveSmallIntegerField` · nullable · blank allowed
- `updated_at` · `DateTimeField` · blank allowed · updated on save

Constraints `<CheckConstraint: condition=(AND: ('day_of_month__gte', 1), ('day_of_month__lte', 31)) name='monthly_schedule_day_between_1_and_31'>`.

#### api.Expense

Table `api_expense`.

- `id` · `BigAutoField` · PK · blank allowed
- `user` · `ForeignKey` · target `auth.User`
- `merchant` · `CharField` · max_length=`255`
- `amount` · `DecimalField` · max_digits=`12` · decimal_places=`2`
- `currency` · `CharField` · max_length=`3` · default `'EUR'`
- `date` · `DateField`
- `category` · `CharField` · blank allowed · max_length=`100` · default `''`
- `recurring` · `BooleanField` · default `False`
- `source` · `CharField` · max_length=`20` · default `Expense.Source.MANUAL` · choices `manual`, `receipt`, `recurring`
- `created_at` · `DateTimeField` · blank allowed · set on creation
- `updated_at` · `DateTimeField` · blank allowed · updated on save

#### api.ExpenseItem

Table `api_expenseitem`.

- `id` · `BigAutoField` · PK · blank allowed
- `expense` · `ForeignKey` · target `api.Expense`
- `product_name` · `CharField` · max_length=`255`
- `quantity` · `DecimalField` · max_digits=`12` · decimal_places=`3` · default `1`
- `unit_price` · `DecimalField` · nullable · blank allowed · max_digits=`12` · decimal_places=`4`
- `total_price` · `DecimalField` · nullable · blank allowed · max_digits=`12` · decimal_places=`2`
- `category` · `CharField` · blank allowed · max_length=`100` · default `''`
- `detail` · `CharField` · blank allowed · max_length=`255` · default `''`
- `is_summary` · `BooleanField` · default `False`
- `created_at` · `DateTimeField` · blank allowed · set on creation

#### api.Receipt

Table `api_receipt`.

- `id` · `BigAutoField` · PK · blank allowed
- `user` · `ForeignKey` · target `auth.User`
- `expense` · `OneToOneField` · nullable · blank allowed · target `api.Expense`
- `image` · `FileField` · max_length=`100`
- `ocr_text` · `TextField` · blank allowed · default `''`
- `extracted_data` · `JSONField` · blank allowed · default `dict()`
- `status` · `CharField` · max_length=`20` · default `Receipt.Status.UPLOADED` · choices `uploaded`, `processed`, `failed`, `saved`
- `processing_error` · `CharField` · blank allowed · max_length=`500` · default `''`
- `created_at` · `DateTimeField` · blank allowed · set on creation
- `updated_at` · `DateTimeField` · blank allowed · updated on save

#### api.RecurringExpense

Table `api_recurringexpense`.

- `id` · `BigAutoField` · PK · blank allowed
- `user` · `ForeignKey` · target `auth.User`
- `name` · `CharField` · max_length=`255`
- `amount` · `DecimalField` · max_digits=`12` · decimal_places=`2`
- `currency` · `CharField` · max_length=`3` · default `'EUR'`
- `category` · `CharField` · blank allowed · max_length=`100` · default `''`
- `start_date` · `DateField`
- `frequency` · `CharField` · max_length=`20` · choices `weekly`, `monthly`, `yearly`
- `next_due_date` · `DateField`
- `is_active` · `BooleanField` · default `True`
- `created_at` · `DateTimeField` · blank allowed · set on creation
- `updated_at` · `DateTimeField` · blank allowed · updated on save

#### api.RecurringExpenseOccurrence

Table `api_recurringexpenseoccurrence`.

- `id` · `BigAutoField` · PK · blank allowed
- `recurring_expense` · `ForeignKey` · target `api.RecurringExpense`
- `expense` · `OneToOneField` · target `api.Expense`
- `due_date` · `DateField`
- `created_at` · `DateTimeField` · blank allowed · set on creation

Constraints `<UniqueConstraint: fields=('recurring_expense', 'due_date') name='unique_recurring_expense_occurrence'>`.

#### api.Category

Table `api_category`.

- `id` · `BigAutoField` · PK · blank allowed
- `user` · `ForeignKey` · target `auth.User`
- `name` · `CharField` · max_length=`100`
- `icon` · `CharField` · max_length=`40`
- `isDefault` · `BooleanField` · default `False`
- `createdAt` · `DateTimeField` · blank allowed · set on creation

Constraints `<UniqueConstraint: expressions=(Lower(F(name)), F(user)) name='unique_category_name_per_user'>`, `<UniqueConstraint: fields=('user',) name='one_default_category_per_user' condition=(AND: ('isDefault', True))>`.

#### api.Visualisation

Table `api_visualisation`.

- `id` · `BigAutoField` · PK · blank allowed
- `user` · `ForeignKey` · target `auth.User`
- `name` · `CharField` · max_length=`100`
- `chart_type` · `CharField` · max_length=`20` · default `'donut'` · choices `donut`, `bar`, `line`
- `date_from` · `DateField`
- `date_to` · `DateField`
- `categories` · `JSONField` · blank allowed · default `list()`
- `created_at` · `DateTimeField` · blank allowed · set on creation
- `updated_at` · `DateTimeField` · blank allowed · updated on save

#### api.SpendingAnalysis

Table `api_spendinganalysis`.

- `id` · `BigAutoField` · PK · blank allowed
- `user` · `ForeignKey` · target `auth.User`
- `period_start` · `DateField`
- `period_end` · `DateField`
- `total_spending` · `DecimalField` · max_digits=`12` · decimal_places=`2` · default `0`
- `average_spending` · `DecimalField` · max_digits=`12` · decimal_places=`2` · default `0`
- `min_spending` · `DecimalField` · max_digits=`12` · decimal_places=`2` · default `0`
- `max_spending` · `DecimalField` · max_digits=`12` · decimal_places=`2` · default `0`
- `top_category` · `CharField` · blank allowed · max_length=`100` · default `''`
- `spending_trend` · `CharField` · blank allowed · max_length=`50` · default `''`
- `created_at` · `DateTimeField` · blank allowed · set on creation

#### api.MonthlyReport

Table `api_monthlyreport`.

- `id` · `BigAutoField` · PK · blank allowed
- `user` · `ForeignKey` · target `auth.User`
- `month` · `PositiveSmallIntegerField`
- `year` · `PositiveSmallIntegerField`
- `recommendation_summary` · `TextField` · blank allowed · default `''`
- `generated_at` · `DateTimeField` · blank allowed · set on creation
- `email_sent` · `BooleanField` · default `False`
- `sent_at` · `DateTimeField` · nullable · blank allowed

Constraints `<UniqueConstraint: fields=('user', 'year', 'month') name='unique_monthly_report_per_user'>`.

### Authentication entities used by the app

#### auth.User

Table `auth_user`.

- `id` · `AutoField` · PK · blank allowed
- `password` · `CharField` · max_length=`128`
- `last_login` · `DateTimeField` · nullable · blank allowed
- `is_superuser` · `BooleanField` · default `False`
- `username` · `CharField` · unique · max_length=`150`
- `first_name` · `CharField` · blank allowed · max_length=`150`
- `last_name` · `CharField` · blank allowed · max_length=`150`
- `email` · `CharField` · blank allowed · max_length=`254`
- `is_staff` · `BooleanField` · default `False`
- `is_active` · `BooleanField` · default `True`
- `date_joined` · `DateTimeField` · default `now()`
- `groups` · `ManyToManyField` · blank allowed · target `auth.Group`
- `user_permissions` · `ManyToManyField` · blank allowed · target `auth.Permission`

#### auth.Group

Table `auth_group`.

- `id` · `AutoField` · PK · blank allowed
- `name` · `CharField` · unique · max_length=`150`
- `permissions` · `ManyToManyField` · blank allowed · target `auth.Permission`

#### auth.Permission

Table `auth_permission`.

- `id` · `AutoField` · PK · blank allowed
- `name` · `CharField` · max_length=`255`
- `content_type` · `ForeignKey` · target `contenttypes.ContentType`
- `codename` · `CharField` · max_length=`100`

Unique together `(('content_type', 'codename'),)`.

#### contenttypes.ContentType

Table `django_content_type`.

- `id` · `AutoField` · PK · blank allowed
- `app_label` · `CharField` · max_length=`100`
- `model` · `CharField` · max_length=`100`

Unique together `(('app_label', 'model'),)`.

#### authtoken.Token

Table `authtoken_token`.

- `key` · `CharField` · PK · max_length=`40`
- `user` · `OneToOneField` · target `auth.User`
- `created` · `DateTimeField` · blank allowed · set on creation

### Relationships and multiplicities

Read each row from source to target. **Targets per source** is the number of related target records a source record may reference. **Sources per target** describes the reverse direction.

| Source field | Target | Targets per source | Sources per target | Column or join table | On target deletion | Reverse accessor |
|---|---|---|---|---|---|---|
| `api.Challenge.organiser` | `auth.User` | 1 | 0..* | `organiser_id` | CASCADE | `organised_challenges` |
| `api.ChallengeCategory.challenge` | `api.Challenge` | 1 | 0..* | `challenge_id` | CASCADE | `challenge_categories` |
| `api.ChallengeCategory.category` | `api.Category` | 1 | 0..* | `category_id` | CASCADE | `challenge_links` |
| `api.ChallengeParticipant.challenge` | `api.Challenge` | 1 | 0..* | `challenge_id` | CASCADE | `participants` |
| `api.ChallengeParticipant.user` | `auth.User` | 1 | 0..* | `user_id` | CASCADE | `challenge_participations` |
| `api.EmailVerification.user` | `auth.User` | 1 | 0..1 | `user_id` | CASCADE | `email_verification` |
| `api.PasswordResetCode.user` | `auth.User` | 1 | 0..1 | `user_id` | CASCADE | `password_reset_code` |
| `api.MonthlyReportEmailSchedule.user` | `auth.User` | 1 | 0..1 | `user_id` | CASCADE | `monthly_report_email_schedule` |
| `api.Expense.user` | `auth.User` | 1 | 0..* | `user_id` | CASCADE | `expenses` |
| `api.ExpenseItem.expense` | `api.Expense` | 1 | 0..* | `expense_id` | CASCADE | `items` |
| `api.Receipt.user` | `auth.User` | 1 | 0..* | `user_id` | CASCADE | `receipts` |
| `api.Receipt.expense` | `api.Expense` | 0..1 | 0..1 | `expense_id` | CASCADE | `receipt` |
| `api.RecurringExpense.user` | `auth.User` | 1 | 0..* | `user_id` | CASCADE | `recurring_expenses` |
| `api.RecurringExpenseOccurrence.recurring_expense` | `api.RecurringExpense` | 1 | 0..* | `recurring_expense_id` | CASCADE | `occurrences` |
| `api.RecurringExpenseOccurrence.expense` | `api.Expense` | 1 | 0..1 | `expense_id` | CASCADE | `recurring_occurrence` |
| `api.Category.user` | `auth.User` | 1 | 0..* | `user_id` | CASCADE | `categories` |
| `api.Visualisation.user` | `auth.User` | 1 | 0..* | `user_id` | CASCADE | `visualisations` |
| `api.SpendingAnalysis.user` | `auth.User` | 1 | 0..* | `user_id` | CASCADE | `spending_analyses` |
| `api.MonthlyReport.user` | `auth.User` | 1 | 0..* | `user_id` | CASCADE | `monthly_reports` |
| `auth.User.groups` | `auth.Group` | 0..* | 0..* | join table `auth_user_groups` | see join table | `user_set` |
| `auth.User.user_permissions` | `auth.Permission` | 0..* | 0..* | join table `auth_user_user_permissions` | see join table | `user_set` |
| `auth.Group.permissions` | `auth.Permission` | 0..* | 0..* | join table `auth_group_permissions` | see join table | `group_set` |
| `auth.Permission.content_type` | `contenttypes.ContentType` | 1 | 0..* | `content_type_id` | CASCADE | `permission_set` |
| `authtoken.Token.user` | `auth.User` | 1 | 0..1 | `user_id` | CASCADE | `auth_token` |

### Diagram details to check

- `ChallengeCategory` links challenges and categories and uniquely constrains the pair. `ChallengeParticipant` links challenges and users, uniquely constrains the pair, and stores participation state. These are explicit entities.
- `Expense.category`, `RecurringExpense.category`, and `ExpenseItem.category` store category names as strings. All three are non-nullable and permit an empty string. The link to `Category` is by name in application code.
- A `Receipt` may exist as a draft without an expense. When linked, the expense has at most one receipt.
- `RecurringExpenseOccurrence` links a schedule to one expense, with at most one occurrence per expense. A schedule cannot have two occurrences with the same due date.
- Visualisation and analysis configuration or results stored as JSON are document attributes.
- Django admin and sessions also install internal `admin.LogEntry` and `sessions.Session` tables. They are framework infrastructure outside the app ER inventory.

## Robustness inventory

Flutter pages and user-facing widgets are boundaries. Flutter services and stores coordinate client requests and state. Django request handlers are API controllers. A Flutter `State<T>` class implements widget behavior for its associated boundary. The class indexes list supporting serializers, permissions, DTOs, exceptions, and framework helpers.

### Django API controllers and endpoints

| Controller | Route | Handler |
|---|---|---|
| `CategoryController` | `/api/categories/` | POST → create |
| `CategoryController` | `/api/categories/<pk>/` | GET → retrieve · PATCH → partial_update · DELETE → destroy |
| `ChallengeJoinView` | `/api/challenges/<int:pk>/join/` | POST |
| `ChallengeViewSet` | `/api/challenges/` | GET → list · POST → create |
| `ChallengeViewSet` | `/api/challenges/<pk>/` | GET → retrieve · PATCH → partial_update · DELETE → destroy |
| `ChallengeViewSet` | `/api/challenges/<pk>/leaderboard/` | GET → leaderboard |
| `ChallengeViewSet` | `/api/challenges/<pk>/participants/` | GET → participants |
| `ChallengeViewSet` | `/api/challenges/<pk>/participants/<identifier>/` | DELETE → remove_participant · POST → remove_participant |
| `ChallengeWithdrawView` | `/api/challenges/<int:pk>/withdraw/` | DELETE |
| `CurrentUserView` | `/api/me/` | GET |
| `ExpenseCategoryController` | `/api/categories/summary/` | GET |
| `ExpenseViewSet` | `/api/expenses/` | GET → list · POST → create |
| `ExpenseViewSet` | `/api/expenses/<pk>/` | GET → retrieve · PUT → update · PATCH → partial_update · DELETE → destroy |
| `ForgotPasswordView` | `/api/forgot-password/` | POST |
| `LoginView` | `/api/login/` | POST |
| `LogoutView` | `/api/logout/` | POST |
| `MonthlyReportViewSet` | `/api/monthly-reports/` | GET → list · POST → create |
| `MonthlyReportViewSet` | `/api/monthly-reports/<pk>/` | GET → retrieve · DELETE → destroy |
| `ReceiptDraftView` | `/api/receipts/<int:receipt_id>/` | POST, DELETE |
| `ReceiptSaveView` | `/api/receipts/<int:receipt_id>/save/` | POST |
| `ReceiptUploadView` | `/api/receipts/upload/` | POST |
| `RecurringExpenseViewSet` | `/api/recurring-expenses/` | GET → list · POST → create |
| `RecurringExpenseViewSet` | `/api/recurring-expenses/<pk>/` | GET → retrieve · PUT → update · PATCH → partial_update · DELETE → destroy |
| `RegistrationView` | `/api/register/` | POST |
| `ReportEmailScheduleView` | `/api/report-email-schedule/` | GET, PUT, PATCH |
| `ResendVerificationView` | `/api/resend-verification/` | POST |
| `ResetPasswordView` | `/api/reset-password/` | POST |
| `SpendingAnalysisView` | `/api/spending-analysis/` | GET |
| `VerifyEmailView` | `/api/verify-email/` | POST |
| `VisualisationViewSet` | `/api/visualisations/` | GET → list · POST → create |
| `VisualisationViewSet` | `/api/visualisations/<pk>/` | GET → retrieve · PUT → update · PATCH → partial_update · DELETE → destroy |

The project root also has a function-based health response, `config.urls.home` at `GET /`. Django Admin at `/admin/` and the DRF API root are provided by their frameworks.

### Flutter boundaries

- **app** · `BudgetTrackerApp`
- **auth** · `EmailVerificationPage`, `LoginPage`, `_BrandMark`, `ForgotPasswordPage`, `ResetPasswordPage`, `RegistrationPage`
- **categories** · `CategoryIconTile`, `CategoryIndex`, `_StatCard`, `_CategoryRow`, `EditCategoryPage`, `CategoryForm`, `_IconChoice`, `_CategoryDialog`
- **challenges** · `ChallengeDetailsPage`, `ChallengesPage`, `CreateChallengePage`, `EditChallengePage`, `LeaderboardPage`, `ParticipantsPage`
- **core** · `AppBottomNav`, `AppButton`, `AppTextField`, `UserProfileAvatar`
- **expense_input** · `CreateExpensePage`, `EditExpensePage`, `EditRecurringExpensePage`, `ExpenseDetailsPage`, `DeleteExpenseDialog`, `_Card`, `_InfoRow`, `_ItemRow`, `ExpenseForm`, `_ItemInputCard`, `ExpenseListPage`, `RecurringFrequencyField`, `_CategoryPickerSheet`, `_SuggestedBadge`, `_RadioDot`, `SaveTextButton`, `BubbleInputTheme`, `AppPickerField`, `FieldLabel`, `CategoryPill`, `AddItemButton`, `AmountInput`, `EditableItemTile`, `RecurringToggleCard`, `ReceiptCropPage`, `ReviewReceiptPage`, `ScanReceiptPage`
- **insights** · `InsightsPage`, `_MonthlyReportEmailSettings`, `_ReportDetailsPage`, `VisualisationDetailsPage`, `VisualisationFormPage`, `_AnalysisData`, `_Loading`, `_ApiError`, `_ApiResult`, `InsightChart`

### Flutter service and store classes

- `AuthService` · `personal_budget_tracking_app/lib/core/services/auth_service.dart` · line 8
- `CategoryStore` · `personal_budget_tracking_app/lib/features/categories/category_store.dart` · line 63
- `CategoryService` · `personal_budget_tracking_app/lib/features/categories/data/category_service.dart` · line 31
- `ChallengeStore` · `personal_budget_tracking_app/lib/features/challenges/challenge_store.dart` · line 331
- `ChallengeService` · `personal_budget_tracking_app/lib/features/challenges/data/challenge_service.dart` · line 21
- `ExpenseService` · `personal_budget_tracking_app/lib/features/expense_input/data/expense_service.dart` · line 15
- `ReceiptService` · `personal_budget_tracking_app/lib/features/expense_input/data/receipt_service.dart` · line 9
- `RecurringExpenseService` · `personal_budget_tracking_app/lib/features/expense_input/data/recurring_expense_service.dart` · line 8
- `SpendingAnalysisService` · `personal_budget_tracking_app/lib/features/insights/data/spending_analysis_service.dart` · line 150

### Function-based application control and services

Django also implements workflows as module-level functions. These are relevant to the robustness sequence even though the implementation has no separate controller class for each function.

- `be/api/categorisation/links.py` · `_default_text_q`, `expenses_in`, `assign`, `assign_if_uncategorised`, `assign_schedule_if_uncategorised`, `rename`, `move_to_default`, `category_of`
- `be/api/categorisation/llm_client.py` · `build_messages`, `parse_answer`, `get_llm`
- `be/api/categorisation/service.py` · `get_default_category`, `create_starter_categories`
- `be/api/categorisation/signals.py` · `create_default_category`, `categorise_new_expense`
- `be/api/categorisation/views.py` · `_parse_month`, `_with_totals`
- `be/api/challenges/challenge_service.py` · `_tracked_names_for_participant`, `_matching_amount_for_expense`, `calculate_score`, `evaluate_expense_for_challenges`
- `be/api/challenges/challenge_views.py` · `_in_organiser_group`
- `be/api/emailing.py` · `is_email_verified`, `verification_email_body`, `verification_email_html`, `password_reset_email_body`, `password_reset_email_html`, `_new_six_digit_code`, `issue_verification_code`, `issue_password_reset_code`, `verify_code`, `previous_month`, `_report_analysis`, `_report_context`, `_report_email_body_from_analysis`, `report_email_body`, `report_email_html`, `send_monthly_report_email`, `due_schedule_for_now`
- `be/api/insights.py` · `calculate_spending`
- `be/api/management/commands/runserver.py` · `find_adb`, `restore_forwarding`
- `be/api/receipt_views.py` · `validate_receipt_image`, `process_receipt_draft`, `saved_receipt_response`
- `be/api/receipts/service.py` · `_normalise_amount`, `_normalise_quantity`, `_parse_date`, `_receipt_item`, `run_ocr`, `_provider_error_reason`, `extract_receipt_data`, `process_receipt`
- `be/api/receipts/signals.py` · `remove_receipt_image`
- `be/api/recurring.py` · `next_occurrence`, `generate_due_expenses`
- `be/api/views.py` · `_user_is_organiser`

## Detailed class index

The index lists fields declared in source, including private fields, observable instance attributes, properties, and inheritance. Inferred Dart fields show their initializer when present. Source references are dependencies or usages. The ER tables above supply actual persistence relationships and multiplicities.

### Flutter application (135 declarations)

#### personal_budget_tracking_app/lib/app/app.dart

**`class BudgetTrackerApp extends StatefulWidget`** · line 7

- `static const Color primaryGreen`

Class references in source `_BudgetTrackerAppState`.

**`class _BudgetTrackerAppState extends State<BudgetTrackerApp>`** · line 16

- `final AuthService _authService`
- `late Future<Map<String, dynamic>?> _sessionFuture`

Class references in source `AuthService`, `BudgetTrackerApp`, `ExpenseListPage`, `LoginPage`.

#### personal_budget_tracking_app/lib/core/services/auth_service.dart

**`class AuthService`** · line 8

- `static const String baseUrl`
- `static const FlutterSecureStorage _storage`
- `static const String _tokenKey`
- `static const String _userKey`

Class references in source `AuthException`, `PasswordResetException`, `RegistrationException`.

**`class AuthException implements Exception`** · line 421

- `final String message`

**`class RegistrationException implements Exception`** · line 431

- `final Map<String, dynamic> errors`
- `get String message`

**`class PasswordResetException implements Exception`** · line 454

- `final Map<String, dynamic> errors`
- `get String message`

#### personal_budget_tracking_app/lib/core/widgets/app_bottom_nav.dart

**`enum AppTab`** · line 10

Values `expenses`, `categories`, `insights`, `challenges`.

No declared fields or accessors.

**`class AppBottomNav extends StatelessWidget`** · line 13

- `final AppTab current`
- `final VoidCallback? onScan`
- `static const _activeBackground = Color(0xFFDDF2EA)`

Class references in source `AppTab`, `CategoryIndex`, `ChallengesPage`, `ExpenseColors`, `ExpenseListPage`, `InsightsPage`, `ScanReceiptPage`.

#### personal_budget_tracking_app/lib/core/widgets/app_button.dart

**`class AppButton extends StatelessWidget`** · line 3

- `final String label`
- `final VoidCallback? onPressed`
- `final IconData? icon`
- `final bool isOutlined`
- `final bool isLoading`

#### personal_budget_tracking_app/lib/core/widgets/app_text_field.dart

**`class AppTextField extends StatelessWidget`** · line 3

- `final String label`
- `final String? hint`
- `final TextEditingController? controller`
- `final TextInputType? keyboardType`
- `final bool obscureText`
- `final bool readOnly`
- `final IconData? prefixIcon`
- `final Widget? suffixIcon`
- `final int maxLines`
- `final String? errorText`
- `final String? Function(String?)? validator`
- `final ValueChanged<String>? onChanged`
- `final TextInputAction? textInputAction`
- `final Iterable<String>? autofillHints`

#### personal_budget_tracking_app/lib/core/widgets/user_profile_avatar.dart

**`class UserProfileAvatar extends StatefulWidget`** · line 6

- `final double radius`

Class references in source `_UserProfileAvatarState`.

**`class _UserProfileAvatarState extends State<UserProfileAvatar>`** · line 15

- `static const _authService = AuthService()`
- `late final _profile = _authService.getCurrentUserProfile()`

Class references in source `AuthService`, `LoginPage`, `UserProfileAvatar`.

#### personal_budget_tracking_app/lib/features/auth/presentation/pages/email_verification_page.dart

**`class EmailVerificationPage extends StatefulWidget`** · line 10

- `final String email`

Class references in source `_EmailVerificationPageState`.

**`class _EmailVerificationPageState extends State<EmailVerificationPage>`** · line 19

- `final _formKey = GlobalKey<FormState>()`
- `final _codeController = TextEditingController()`
- `final _authService = const AuthService()`
- `Timer? _timer`
- `int _cooldown`
- `bool _isLoading`
- `bool _isResending`
- `String? _message`

Class references in source `AppButton`, `AppTextField`, `AuthService`, `EmailVerificationPage`, `LoginPage`.

#### personal_budget_tracking_app/lib/features/auth/presentation/pages/login_page.dart

**`class LoginPage extends StatefulWidget`** · line 10

- `static Map<String, dynamic>? currentUser`
- `static get String? currentUsername`
- `static get String? currentEmail`
- `static get int? currentUserId`
- `static get bool isOrganiser`

Class references in source `_LoginPageState`.

**`class _LoginPageState extends State<LoginPage>`** · line 36

- `final _formKey = GlobalKey<FormState>()`
- `final _emailController = TextEditingController()`
- `final _passwordController = TextEditingController()`
- `final _authService = AuthService()`
- `bool _isLoading`
- `bool _obscurePassword`

Class references in source `AppButton`, `AppTextField`, `AuthService`, `ExpenseListPage`, `ForgotPasswordPage`, `LoginPage`, `RegistrationPage`, `_BrandMark`.

**`class _BrandMark extends StatelessWidget`** · line 260

No declared fields or accessors.

#### personal_budget_tracking_app/lib/features/auth/presentation/pages/password_reset_page.dart

**`class ForgotPasswordPage extends StatefulWidget`** · line 11

No declared fields or accessors.

Class references in source `_ForgotPasswordPageState`.

**`class _ForgotPasswordPageState extends State<ForgotPasswordPage>`** · line 18

- `final _formKey = GlobalKey<FormState>()`
- `final _emailController = TextEditingController()`
- `final _authService = AuthService()`
- `bool _isLoading`
- `String? _message`
- `String? _error`

Class references in source `AppButton`, `AppTextField`, `AuthService`, `ForgotPasswordPage`, `PasswordResetException`, `ResetPasswordPage`.

**`class ResetPasswordPage extends StatefulWidget`** · line 154

- `final String email`

Class references in source `_ResetPasswordPageState`.

**`class _ResetPasswordPageState extends State<ResetPasswordPage>`** · line 163

- `final _formKey = GlobalKey<FormState>()`
- `late final TextEditingController _emailController`
- `final _codeController = TextEditingController()`
- `final _passwordController = TextEditingController()`
- `final _confirmPasswordController = TextEditingController()`
- `final _authService = AuthService()`
- `bool _isLoading`
- `bool _obscurePassword`
- `bool _obscureConfirmPassword`

Class references in source `AppButton`, `AppTextField`, `AuthService`, `PasswordResetException`, `ResetPasswordPage`.

#### personal_budget_tracking_app/lib/features/auth/presentation/pages/registration_page.dart

**`class RegistrationPage extends StatefulWidget`** · line 8

No declared fields or accessors.

Class references in source `_RegistrationPageState`.

**`class _RegistrationPageState extends State<RegistrationPage>`** · line 15

- `final _formKey = GlobalKey<FormState>()`
- `final _fullNameController = TextEditingController()`
- `final _emailController = TextEditingController()`
- `final _passwordController = TextEditingController()`
- `final _confirmPasswordController = TextEditingController()`
- `final _authService = AuthService()`
- `bool _isLoading`

Class references in source `AppButton`, `AppTextField`, `AuthService`, `EmailVerificationPage`, `RegistrationException`, `RegistrationPage`.

#### personal_budget_tracking_app/lib/features/categories/category_store.dart

**`class Category`** · line 22

- `final int? id`
- `String name`
- `String iconKey`
- `double spent`
- `int expenseCount`
- `final DateTime? createdAt`
- `final bool isDefault`
- `get (IconData, Color) _style`
- `get IconData icon`
- `get Color color`
- `get Color softColor`

**`class CategoryStore`** · line 63

- `static CategoryService service`
- `static final categories = <Category>[]`
- `static int uncategorisedCount`
- `static String? month`
- `static get Category defaultCategory`
- `static get double totalSpent`
- `static get List<Category> sorted`

Class references in source `Category`, `CategoryService`.

#### personal_budget_tracking_app/lib/features/categories/data/category_service.dart

**`class CategoryException implements Exception`** · line 12

- `final String message`
- `final Map<String, String> fieldErrors`

**`class CategoryList`** · line 22

- `final String month`
- `final int uncategorisedCount`
- `final List<Category> categories`

Class references in source `Category`.

**`class CategoryService`** · line 31

- `final http.Client? _client`
- `final AuthService _authService`
- `static const _timeout = Duration(seconds: 10)`

Class references in source `AuthService`, `Category`, `CategoryException`, `CategoryList`.

#### personal_budget_tracking_app/lib/features/categories/presentation/categorisation_feedback.dart

**`class CategorisationFeedback`** · line 14

- `static Duration interval`
- `static Duration limit`

Class references in source `CategoryStore`, `ExpenseRecord`, `ExpenseService`.

#### personal_budget_tracking_app/lib/features/categories/presentation/pages/categories_page.dart

**`class CategoryIconTile extends StatelessWidget`** · line 17

- `final Category category`
- `final double size`

Class references in source `Category`.

**`class CategoryIndex extends StatefulWidget`** · line 42

No declared fields or accessors.

Class references in source `_CategoryIndexState`.

**`class _CategoryIndexState extends State<CategoryIndex>`** · line 72

- `bool _loading`
- `String? _error`

Class references in source `AppBottomNav`, `AppButton`, `AppTab`, `Category`, `CategoryIndex`, `CategoryStore`, `EditCategoryPage`, `ExpenseColors`, `UserProfileAvatar`, `_CategoryRow`, `_StatCard`.

**`class _StatCard extends StatelessWidget`** · line 288

- `final String label`
- `final String value`

Class references in source `ExpenseColors`.

**`class _CategoryRow extends StatelessWidget`** · line 320

- `final Category category`
- `final double share`
- `final VoidCallback onTap`

Class references in source `Category`, `CategoryIconTile`, `ExpenseColors`.

**`class EditCategoryPage extends StatelessWidget`** · line 446

- `final Category category`

Class references in source `AppButton`, `Category`, `CategoryForm`, `CategoryIconTile`, `CategoryStore`, `ExpenseColors`, `_CategoryDialog`.

**`class CategoryForm extends StatefulWidget`** · line 588

- `final Widget header`
- `final String submitLabel`
- `final CategorySubmit onSubmit`
- `final Category? initial`
- `final String? note`

Class references in source `Category`, `_CategoryFormState`.

**`class _CategoryFormState extends State<CategoryForm>`** · line 608

- `late final _name = TextEditingController(text: widget.initial?.name)`
- `late String _icon`
- `bool _submitted`
- `bool _saving`
- `String? _serverNameError`
- `String? _nameAtServerError`
- `get bool _isDefault`
- `get String? _nameError`
- `static const _label = TextStyle(color: ExpenseColors.muted, fontSize: 13, fontWeight: FontWeight.w600)`

Class references in source `AppButton`, `AppTextField`, `BubbleInputTheme`, `CategoryException`, `CategoryForm`, `CategoryStore`, `ExpenseColors`, `_IconChoice`.

**`class _IconChoice extends StatelessWidget`** · line 760

- `final IconData icon`
- `final Color color`
- `final bool selected`
- `final VoidCallback onTap`

Class references in source `ExpenseColors`.

**`class _CategoryDialog extends StatelessWidget`** · line 804

- `final IconData icon`
- `final Color iconColor`
- `final Color iconBackground`
- `final String title`
- `final String message`
- `final List<Widget> actions`

Class references in source `ExpenseColors`.

#### personal_budget_tracking_app/lib/features/challenges/challenge_store.dart

**`enum RuleType`** · line 3

Values `success`, `penalty`.

No declared fields or accessors.

**`class ChallengeApiException implements Exception`** · line 5

- `final String message`
- `final Map<String, String> fieldErrors`

**`class ChallengeRule`** · line 15

- `final String title`
- `final String description`
- `final RuleType type`
- `final int points`
- `get String formattedPoints`

Class references in source `RuleType`.

**`class Participant`** · line 50

- `final String id`
- `final String username`
- `final String name`
- `int points`
- `String status`
- `bool isCurrentUser`
- `List<String> trackedCategories`
- `int breaksCount`
- `bool isSelected`
- `String joinedDate`
- `get bool isBrokeRule`
- `get String avatarLetter`
- `get Color avatarColor`

**`class Challenge`** · line 150

- `final String id`
- `String title`
- `String description`
- `String status`
- `String type`
- `String categoryName`
- `String trackedCategory`
- `List<String> trackedCategoryNames`
- `String organiserName`
- `String organiserAvatar`
- `bool isOrganiser`
- `bool isJoined`
- `String limitAmount`
- `int maxStrikes`
- `double? targetAmount`
- `DateTime? startDate`
- `DateTime? endDate`
- `int? currentDay`
- `int? totalDays`
- `int? startsInDays`
- `int? _participantsCount`
- `IconData icon`
- `Color iconBgColor`
- `Color iconColor`
- `List<ChallengeRule> rules`
- `List<Participant> participants`
- `get int participantsCount`
- `set participantsCount`
- `get String dateRange`

Class references in source `ChallengeRule`, `Participant`.

**`class ChallengeStore`** · line 331

- `static const String _genericError`
- `static final List<Challenge> challenges`

Class references in source `Challenge`, `ChallengeApiException`.

#### personal_budget_tracking_app/lib/features/challenges/data/challenge_service.dart

**`class ChallengeApiException implements Exception`** · line 11

- `final String message`
- `final Map<String, String> fieldErrors`

**`class ChallengeService`** · line 21

- `final http.Client? _client`
- `final AuthService _authService`
- `static const _timeout = Duration(seconds: 10)`

Class references in source `AuthService`, `Challenge`, `ChallengeApiException`, `ChallengeStore`, `Participant`.

#### personal_budget_tracking_app/lib/features/challenges/presentation/pages/challenge_details_page.dart

**`class ChallengeDetailsPage extends StatefulWidget`** · line 11

- `final String challengeId`
- `final String? currentUsername`

Class references in source `_ChallengeDetailsPageState`.

**`class _ChallengeDetailsPageState extends State<ChallengeDetailsPage>`** · line 25

- `static const green = Color(0xFF08785C)`
- `static const greenSoft = Color(0xFFDCEDE5)`
- `static const background = Color(0xFFF4F7F5)`
- `static const dark = Color(0xFF17231F)`
- `static const muted = Color(0xFF718078)`
- `static const border = Color(0xFFE2E9E5)`
- `static const danger = Color(0xFFD14343)`
- `static const dangerSoft = Color(0xFFFDECEC)`
- `final ChallengeService _challengeService`
- `final CategoryService _categoryService`
- `Challenge? challenge`
- `bool _isLoading`
- `bool _isBusy`

Class references in source `Category`, `CategoryService`, `Challenge`, `ChallengeDetailsPage`, `ChallengeService`, `ChallengeStore`, `EditChallengePage`, `LeaderboardPage`, `ParticipantsPage`.

#### personal_budget_tracking_app/lib/features/challenges/presentation/pages/challenges_page.dart

**`class ChallengesPage extends StatefulWidget`** · line 15

- `final String? currentUsername`
- `final bool isOrganiser`

Class references in source `_ChallengesPageState`.

**`class _ChallengesPageState extends State<ChallengesPage>`** · line 29

- `static const green = Color(0xFF08785C)`
- `static const greenSoft = Color(0xFFDCEDE5)`
- `static const background = Color(0xFFF4F7F5)`
- `static const dark = Color(0xFF17231F)`
- `static const muted = Color(0xFF718078)`
- `static const border = Color(0xFFE2E9E5)`
- `final ChallengeService _challengeService`
- `String selectedFilter`
- `String? selectedStatus`
- `String? selectedType`
- `String? _searchQuery`
- `bool _isSearching`
- `bool _isLoading`
- `String? _errorMessage`
- `final TextEditingController _searchController`
- `get String? _effectiveUsername`
- `get bool _canCreateChallenge`
- `get List<Challenge> filteredChallenges`

Class references in source `AppBottomNav`, `AppTab`, `CategoryIndex`, `Challenge`, `ChallengeDetailsPage`, `ChallengeService`, `ChallengeStore`, `ChallengesPage`, `CreateChallengePage`, `ExpenseListPage`, `InsightsPage`, `LoginPage`, `ScanReceiptPage`, `UserProfileAvatar`.

#### personal_budget_tracking_app/lib/features/challenges/presentation/pages/create_challenge_page.dart

**`class CreateChallengePage extends StatefulWidget`** · line 6

- `final String? currentUsername`

Class references in source `_CreateChallengePageState`.

**`class _CreateChallengePageState extends State<CreateChallengePage>`** · line 18

- `static const green = Color(0xFF08785C)`
- `static const background = Color(0xFFF4F7F5)`
- `static const dark = Color(0xFF17231F)`
- `static const muted = Color(0xFF718078)`
- `static const border = Color(0xFFE2E9E5)`
- `final ChallengeService _challengeService`
- `final _titleController = TextEditingController()`
- `final _descriptionController = TextEditingController()`
- `final _limitController = TextEditingController(text: '50')`
- `final _maxStrikesController = TextEditingController(text: '2')`
- `DateTime _startDate`
- `DateTime _endDate`
- `String selectedType`
- `bool _isSubmitting`

Class references in source `ChallengeService`, `ChallengeStore`, `CreateChallengePage`.

#### personal_budget_tracking_app/lib/features/challenges/presentation/pages/edit_challenge_page.dart

**`class EditChallengePage extends StatefulWidget`** · line 6

- `final Challenge challenge`
- `final String? currentUsername`

Class references in source `Challenge`, `_EditChallengePageState`.

**`class _EditChallengePageState extends State<EditChallengePage>`** · line 20

- `static const green = Color(0xFF08785C)`
- `static const greenSoft = Color(0xFFDCEDE5)`
- `static const background = Color(0xFFF4F7F5)`
- `static const dark = Color(0xFF17231F)`
- `static const muted = Color(0xFF718078)`
- `static const border = Color(0xFFE2E9E5)`
- `final ChallengeService _challengeService`
- `late TextEditingController _titleController`
- `late TextEditingController _descriptionController`
- `late TextEditingController _limitController`
- `late TextEditingController _maxStrikesController`
- `late DateTime _startDate`
- `late DateTime _endDate`
- `late String selectedType`
- `bool _isSaving`
- `get bool _hasStarted`

Class references in source `ChallengeService`, `ChallengeStore`, `EditChallengePage`.

#### personal_budget_tracking_app/lib/features/challenges/presentation/pages/leaderboard_page.dart

**`class LeaderboardPage extends StatefulWidget`** · line 6

- `final String challengeId`
- `final String? currentUsername`

Class references in source `_LeaderboardPageState`.

**`class _LeaderboardPageState extends State<LeaderboardPage>`** · line 20

- `static const green = Color(0xFF08785C)`
- `static const greenSoft = Color(0xFFDCEDE5)`
- `static const background = Color(0xFFF4F7F5)`
- `static const dark = Color(0xFF17231F)`
- `static const muted = Color(0xFF718078)`
- `static const border = Color(0xFFE2E9E5)`
- `static const danger = Color(0xFFD14343)`
- `static const dangerSoft = Color(0xFFFDECEC)`
- `final ChallengeService _challengeService`
- `Challenge? _challenge`
- `List<Participant> _entries`
- `bool _isLoading`
- `String? _errorMessage`

Class references in source `Challenge`, `ChallengeService`, `ChallengeStore`, `LeaderboardPage`, `Participant`.

#### personal_budget_tracking_app/lib/features/challenges/presentation/pages/participants_page.dart

**`class ParticipantsPage extends StatefulWidget`** · line 6

- `final String challengeId`
- `final String? currentUsername`

Class references in source `_ParticipantsPageState`.

**`class _ParticipantsPageState extends State<ParticipantsPage>`** · line 20

- `static const green = Color(0xFF08785C)`
- `static const background = Color(0xFFF4F7F5)`
- `static const dark = Color(0xFF17231F)`
- `static const muted = Color(0xFF718078)`
- `static const border = Color(0xFFE2E9E5)`
- `static const danger = Color(0xFFD14343)`
- `static const dangerSoft = Color(0xFFFDECEC)`
- `final ChallengeService _challengeService`
- `final TextEditingController _searchController`
- `Challenge? challenge`
- `List<Participant> _participants`
- `bool filterFlaggedOnly`
- `bool _isLoading`
- `bool _isRemoving`
- `String? _errorMessage`
- `final Set<String> selectedParticipantIds`
- `get List<Participant> filteredParticipants`

Class references in source `Challenge`, `ChallengeService`, `ChallengeStore`, `Participant`, `ParticipantsPage`.

#### personal_budget_tracking_app/lib/features/expense_input/data/expense_service.dart

**`class ExpenseNotFoundException implements Exception`** · line 8

No declared fields or accessors.

**`class ExpenseService`** · line 15

- `final AuthService _authService`

Class references in source `AuthService`, `ExpenseNotFoundException`, `ExpenseRecord`.

#### personal_budget_tracking_app/lib/features/expense_input/data/receipt_service.dart

**`class ReceiptService`** · line 9

- `final AuthService _authService`

Class references in source `AuthService`.

#### personal_budget_tracking_app/lib/features/expense_input/data/recurring_expense_service.dart

**`class RecurringExpenseService`** · line 8

- `final AuthService _authService`

Class references in source `AuthService`, `RecurringExpenseRecord`.

#### personal_budget_tracking_app/lib/features/expense_input/models/expense_model.dart

**`class ExpenseRecord`** · line 1

- `final int? id`
- `final String merchant`
- `final double amount`
- `final String currency`
- `final DateTime date`
- `final String category`
- `final bool recurring`
- `final List<ExpenseItemRecord> items`
- `final DateTime? createdAt`
- `final DateTime? updatedAt`
- `final String source`
- `get double calculatedTotal`

Class references in source `ExpenseItemRecord`.

**`class ExpenseItemRecord`** · line 90

- `final int? id`
- `final String productName`
- `final double quantity`
- `final double? unitPrice`
- `final double? totalPrice`
- `final String category`
- `final String detail`
- `final bool isSummary`
- `get String name`
- `get double amount`

#### personal_budget_tracking_app/lib/features/expense_input/models/recurring_expense_model.dart

**`class RecurringExpenseRecord`** · line 1

- `final int? id`
- `final String name`
- `final double amount`
- `final String currency`
- `final String category`
- `final DateTime startDate`
- `final String frequency`
- `final DateTime nextDueDate`
- `final bool isActive`

#### personal_budget_tracking_app/lib/features/expense_input/presentation/pages/create_expense_page.dart

**`class CreatedExpense`** · line 11

- `final ExpenseRecord? expense`
- `final RecurringExpenseRecord? schedule`

Class references in source `ExpenseRecord`, `RecurringExpenseRecord`.

**`class CreateExpensePage extends StatefulWidget`** · line 19

- `final int? receiptId`
- `final String? initialMerchant`
- `final bool allowRecurring`

Class references in source `_CreateExpensePageState`.

**`class _CreateExpensePageState extends State<CreateExpensePage>`** · line 39

- `final _formKey = GlobalKey<ExpenseFormState>()`
- `bool _isSaving`

Class references in source `CreateExpensePage`, `CreatedExpense`, `ExpenseForm`, `ExpenseFormData`, `ExpenseFormState`, `ExpenseRecord`, `ExpenseService`, `ReceiptService`, `RecurringExpenseRecord`, `RecurringExpenseService`, `SaveTextButton`.

#### personal_budget_tracking_app/lib/features/expense_input/presentation/pages/edit_expense_page.dart

**`class EditExpensePage extends StatefulWidget`** · line 8

- `final ExpenseRecord expense`
- `final VoidCallback onMissing`

Class references in source `ExpenseRecord`, `_EditExpensePageState`.

**`class _EditExpensePageState extends State<EditExpensePage>`** · line 22

- `final ExpenseService _expenseService`
- `final GlobalKey<ExpenseFormState> _formKey`
- `bool _isSaving`

Class references in source `EditExpensePage`, `ExpenseForm`, `ExpenseFormData`, `ExpenseFormState`, `ExpenseNotFoundException`, `ExpenseRecord`, `ExpenseService`, `ReceiptLineItem`, `SaveTextButton`.

#### personal_budget_tracking_app/lib/features/expense_input/presentation/pages/edit_recurring_expense_page.dart

**`class EditRecurringExpensePage extends StatefulWidget`** · line 7

- `final RecurringExpenseRecord record`

Class references in source `RecurringExpenseRecord`, `_EditRecurringExpensePageState`.

**`class _EditRecurringExpensePageState extends State<EditRecurringExpensePage>`** · line 17

- `final _formKey = GlobalKey<ExpenseFormState>()`

Class references in source `EditRecurringExpensePage`, `ExpenseForm`, `ExpenseFormData`, `ExpenseFormState`, `RecurringExpenseRecord`, `SaveTextButton`.

#### personal_budget_tracking_app/lib/features/expense_input/presentation/pages/expense_details_page.dart

**`class ExpenseDetailsPage extends StatefulWidget`** · line 21

- `final ExpenseRecord? expense`
- `final RecurringExpenseRecord? schedule`
- `final bool watchCategorisation`
- `final VoidCallback? onCategorised`

Class references in source `ExpenseRecord`, `RecurringExpenseRecord`, `_ExpenseDetailsPageState`.

**`class _ExpenseDetailsPageState extends State<ExpenseDetailsPage>`** · line 45

- `static const _valueStyle = TextStyle(color: ExpenseColors.dark, fontSize: 13, fontWeight: FontWeight.w600)`
- `final ExpenseService _expenseService`
- `final RecurringExpenseService _recurringService`
- `ExpenseRecord? _expense`
- `RecurringExpenseRecord? _schedule`
- `bool _isDeleting`
- `bool _isUpdatingCategory`
- `bool _isOpeningEditor`
- `bool _isChangingSchedule`
- `bool _hasChanges`
- `bool _isHandlingPop`
- `get bool _actionInProgress`
- `get String _merchant`
- `get double _amount`
- `get String _currency`
- `get String _categoryName`
- `get String _category`
- `get List<ReceiptLineItem> _displayItems`
- `get IconData _categoryIcon`

Class references in source `CategorisationFeedback`, `CategoryPill`, `CategoryStore`, `DeleteExpenseDialog`, `EditExpensePage`, `EditRecurringExpensePage`, `ExpenseColors`, `ExpenseDetailsPage`, `ExpenseNotFoundException`, `ExpenseRecord`, `ExpenseService`, `ReceiptLineItem`, `RecurringExpenseRecord`, `RecurringExpenseService`, `_Card`, `_InfoRow`, `_ItemRow`.

**`class DeleteExpenseDialog extends StatelessWidget`** · line 635

- `final ExpenseRecord? expense`
- `final RecurringExpenseRecord? schedule`

Class references in source `AppButton`, `ExpenseColors`, `ExpenseRecord`, `RecurringExpenseRecord`.

**`class _Card extends StatelessWidget`** · line 736

- `final Widget child`
- `final EdgeInsets padding`

Class references in source `ExpenseColors`.

**`class _InfoRow extends StatelessWidget`** · line 759

- `final IconData icon`
- `final String label`
- `final Widget value`
- `final bool showDivider`

Class references in source `ExpenseColors`.

**`class _ItemRow extends StatelessWidget`** · line 802

- `final ReceiptLineItem item`
- `final String currency`
- `final bool showDivider`

Class references in source `CategoryPill`, `ExpenseColors`, `ReceiptLineItem`.

#### personal_budget_tracking_app/lib/features/expense_input/presentation/pages/expense_form.dart

**`class ExpenseFormData`** · line 7

- `final String merchant`
- `final double amount`
- `final String currency`
- `final DateTime date`
- `final String category`
- `final bool recurring`
- `final String frequency`
- `final List<ReceiptLineItem> items`

Class references in source `ReceiptLineItem`.

**`class ExpenseForm extends StatefulWidget`** · line 30

- `final double? initialAmount`
- `final String initialCurrency`
- `final String? initialMerchant`
- `final DateTime? initialDate`
- `final String? initialCategory`
- `final List<ReceiptLineItem>? initialItems`
- `final bool showTodayLabel`
- `final bool initialRecurring`
- `final String initialFrequency`
- `final bool canChangeRecurring`
- `final bool calculateAmountFromItems`
- `final bool requiresPricedItems`
- `final bool showRecurringFrequency`
- `final bool createScheduleOnly`
- `final ValueChanged<ExpenseFormData> onSubmit`
- `final bool isSubmitting`

Class references in source `ExpenseFormData`, `ExpenseFormState`, `ReceiptLineItem`.

**`class ExpenseFormState extends State<ExpenseForm>`** · line 73

- `final _formKey = GlobalKey<FormState>()`
- `late final TextEditingController _merchantController`
- `late final TextEditingController _amountController`
- `final _scheduleAmountController = TextEditingController()`
- `late final TextEditingController _currencyController`
- `late DateTime _date`
- `DateTime _firstDueDate`
- `late String _frequency`
- `String? _category`
- `late List<ReceiptLineItem> _items`
- `late bool _recurring`
- `bool _addingItem`
- `int? _editingItemIndex`
- `get double _itemsTotal`
- `get bool _createsSchedule`
- `get TextEditingController _activeAmountController`
- `get bool _usesItemTotal`
- `get String _currency`

Class references in source `AddItemButton`, `AmountInput`, `AppPickerField`, `AppTextField`, `BubbleInputTheme`, `CategoryPill`, `EditableItemTile`, `ExpenseForm`, `ExpenseFormData`, `FieldLabel`, `ReceiptLineItem`, `RecurringFrequencyField`, `RecurringToggleCard`, `_ItemInputCard`.

**`class _ItemInputCard extends StatefulWidget`** · line 436

- `final ValueChanged<ReceiptLineItem> onSave`
- `final VoidCallback onCancel`
- `final bool showLineTotal`
- `final ReceiptLineItem? initialItem`
- `final String currency`

Class references in source `ReceiptLineItem`, `_ItemInputCardState`.

**`class _ItemInputCardState extends State<_ItemInputCard>`** · line 456

- `late final TextEditingController _nameController`
- `late final TextEditingController _quantityController`
- `late final TextEditingController _priceController`
- `late final TextEditingController _lineTotalController`

Class references in source `AppButton`, `AppTextField`, `ExpenseColors`, `ReceiptLineItem`, `_ItemInputCard`.

#### personal_budget_tracking_app/lib/features/expense_input/presentation/pages/expense_list_page.dart

**`enum _ExpenseFilter`** · line 19

Values `all`, `month`, `category`, `uncategorised`.

No declared fields or accessors.

**`class ExpenseListPage extends StatefulWidget`** · line 21

No declared fields or accessors.

Class references in source `_ExpenseListPageState`.

**`class _ExpenseListPageState extends State<ExpenseListPage>`** · line 28

- `static const green = Color(0xFF08785C)`
- `static const background = Color(0xFFF3F6F4)`
- `static const dark = Color(0xFF17231F)`
- `final AuthService _authService`
- `final ExpenseService _expenseService`
- `final RecurringExpenseService _recurringService`
- `String userName`
- `_ExpenseFilter _filter`
- `String? _selectedCategory`
- `bool _loading`
- `String? _error`
- `bool _newestFirst`
- `int _loadVersion`
- `bool _openingExpense`
- `bool _hasLoadedSummary`
- `int _scheduleLoadVersion`
- `bool _scheduleLoadFailed`
- `List<ExpenseRecord> expenses`
- `List<ExpenseRecord> _matchingExpenses`
- `List<RecurringExpenseRecord> _schedules`
- `get List<ExpenseRecord> filteredExpenses`
- `get List<String> availableCategories`
- `get List<RecurringExpenseRecord> matchingSchedules`
- `get Map<String, double> monthlyTotals`
- `get int uncategorisedCount`

Class references in source `AppBottomNav`, `AppTab`, `AuthService`, `CategorisationFeedback`, `CategoryStore`, `CreateExpensePage`, `CreatedExpense`, `ExpenseColors`, `ExpenseDetailsPage`, `ExpenseListPage`, `ExpenseNotFoundException`, `ExpenseRecord`, `ExpenseService`, `RecurringExpenseRecord`, `RecurringExpenseService`, `ScanReceiptPage`, `UserProfileAvatar`, `_ExpenseFilter`.

#### personal_budget_tracking_app/lib/features/expense_input/presentation/pages/expense_ui.dart

**`class ExpenseColors`** · line 12

- `static const green = Color(0xFF08785C)`
- `static const greenSoft = Color(0xFFE3F2EB)`
- `static const dark = Color(0xFF17231F)`
- `static const label = Color(0xFF34443D)`
- `static const muted = Color(0xFF718078)`
- `static const hint = Color(0xFF9AA59F)`
- `static const border = Color(0xFFE2E9E5)`
- `static const divider = Color(0xFFEDF0EE)`
- `static const danger = Color(0xFFD14343)`
- `static const dangerSoft = Color(0xFFFDECEC)`
- `static const amber = Color(0xFFB07100)`
- `static const amberSoft = Color(0xFFFFF6E3)`

**`class ReceiptLineItem`** · line 37

- `final int? id`
- `final String productName`
- `final double quantity`
- `final double? unitPrice`
- `final double? totalPrice`
- `final String? category`
- `final String detail`
- `final bool isSummary`
- `get String name`
- `get double amount`

Class references in source `ExpenseItemRecord`.

**`class RecurringFrequencyField extends StatelessWidget`** · line 204

- `final String frequency`
- `final ValueChanged<String> onChanged`

**`class _CategoryPickerSheet extends StatefulWidget`** · line 315

- `final String? initial`
- `final String? subtitle`
- `final String? suggested`

Class references in source `_CategoryPickerSheetState`.

**`class _CategoryPickerSheetState extends State<_CategoryPickerSheet>`** · line 326

- `late String? _selected`
- `String? _error`
- `get List<Category> _ordered`

Class references in source `AppButton`, `Category`, `CategoryIconTile`, `CategoryStore`, `ExpenseColors`, `_CategoryPickerSheet`, `_RadioDot`, `_SuggestedBadge`.

**`class _SuggestedBadge extends StatelessWidget`** · line 481

No declared fields or accessors.

Class references in source `ExpenseColors`.

**`class _RadioDot extends StatelessWidget`** · line 511

- `final bool selected`

Class references in source `ExpenseColors`.

**`class SaveTextButton extends StatelessWidget`** · line 613

- `final VoidCallback onPressed`

**`class BubbleInputTheme extends StatelessWidget`** · line 632

- `final Widget child`

Class references in source `ExpenseColors`.

**`class AppPickerField extends StatelessWidget`** · line 672

- `final String label`
- `final VoidCallback onTap`
- `final String? value`
- `final String? hint`
- `final IconData? prefixIcon`
- `final Widget? child`

**`class FieldLabel extends StatelessWidget`** · line 724

- `final String text`
- `final Widget? trailing`

**`class CategoryPill extends StatelessWidget`** · line 744

- `final String category`

Class references in source `CategoryStore`.

**`class AddItemButton extends StatelessWidget`** · line 794

- `final VoidCallback onPressed`

Class references in source `ExpenseColors`.

**`class AmountInput extends StatelessWidget`** · line 820

- `final TextEditingController controller`
- `final bool enabled`

Class references in source `ExpenseColors`.

**`class EditableItemTile extends StatelessWidget`** · line 868

- `final ReceiptLineItem item`
- `final String currency`
- `final bool showTotal`
- `final VoidCallback? onEdit`
- `final VoidCallback? onRemove`

Class references in source `ExpenseColors`, `ReceiptLineItem`.

**`class RecurringToggleCard extends StatelessWidget`** · line 954

- `final bool value`
- `final ValueChanged<bool> onChanged`
- `final String description`

Class references in source `ExpenseColors`.

#### personal_budget_tracking_app/lib/features/expense_input/presentation/pages/receipt_crop_page.dart

**`class ReceiptCropPage extends StatefulWidget`** · line 9

- `final XFile photo`

Class references in source `_ReceiptCropPageState`.

**`class _ReceiptCropPageState extends State<ReceiptCropPage>`** · line 18

- `static const _handleSize = 48.0`
- `static const _cornerNames = ['Top left corner', 'Top right corner', 'Bottom right corner', 'Bottom left corner']`
- `static const _fullPhoto = [Offset.zero, Offset(1, 0), Offset(1, 1), Offset(0, 1)]`
- `List<Offset> _corners`
- `final _previewTransform = TransformationController()`
- `Key _viewerKey`
- `final _dragStarts = <int, ({Offset pointer, Offset corner})>{}`
- `ui.Image? _image`
- `String? _error`
- `bool _saving`

Class references in source `ReceiptCropPage`, `_CropOutline`.

**`class _CropOutline extends CustomPainter`** · line 337

- `final Rect photoRect`
- `final List<Offset> points`

#### personal_budget_tracking_app/lib/features/expense_input/presentation/pages/review_receipt_page.dart

**`class _ReceiptDraftItem`** · line 12

- `final TextEditingController productName`
- `final TextEditingController quantity`
- `final TextEditingController unitPrice`
- `final TextEditingController totalPrice`
- `get double? lineTotal`

**`class ReviewReceiptPage extends StatefulWidget`** · line 86

- `final Map<String, dynamic> receiptData`
- `final XFile? image`

Class references in source `_ReviewReceiptPageState`.

**`class _ReviewReceiptPageState extends State<ReviewReceiptPage>`** · line 96

- `final ReceiptService _receiptService`
- `late final TextEditingController _merchantController`
- `late final double? _printedTotal`
- `late final TextEditingController _dateController`
- `late final TextEditingController _currencyController`
- `Future<Uint8List>? _imageBytes`
- `late final int? _receiptId`
- `late final List<_ReceiptDraftItem> _items`
- `late final List<String> _warnings`
- `bool _isSaving`
- `String? _category`
- `get String _currency`
- `get double _itemsTotal`
- `get bool _hasIncompleteLineTotals`

Class references in source `AppButton`, `AppPickerField`, `AppTextField`, `BubbleInputTheme`, `ExpenseColors`, `ExpenseRecord`, `FieldLabel`, `ReceiptService`, `ReviewReceiptPage`, `_ReceiptDraftItem`.

#### personal_budget_tracking_app/lib/features/expense_input/presentation/pages/scan_receipt_page.dart

**`class ScanReceiptPage extends StatefulWidget`** · line 12

- `final VoidCallback? onCategorised`
- `final Future<XFile?> Function(ImageSource)? pickImage`

Class references in source `_ScanReceiptPageState`.

**`class _ScanReceiptPageState extends State<ScanReceiptPage>`** · line 26

- `final ImagePicker _picker`
- `final ReceiptService _receiptService`
- `bool _isProcessing`
- `XFile? _image`
- `Map<String, dynamic>? _draft`
- `String? _error`
- `get int? _draftId`

Class references in source `CreateExpensePage`, `CreatedExpense`, `ExpenseDetailsPage`, `ExpenseRecord`, `ReceiptCropPage`, `ReceiptService`, `ReviewReceiptPage`, `ScanReceiptPage`.

#### personal_budget_tracking_app/lib/features/insights/data/spending_analysis_service.dart

**`class SpendingAnalysis`** · line 7

- `final int expenseCount`
- `final double total`
- `final double average`
- `final double dailyAverage`
- `final double minimum`
- `final double maximum`
- `final double previousTotal`
- `final DateTime previousFrom`
- `final DateTime previousTo`
- `final String topCategory`
- `final String direction`
- `final double? percentageChange`
- `final List<({String name, double total})> categories`
- `final Map<DateTime, double> daily`

**`enum ChartType`** · line 48

Values `donut`, `bar`, `line`.

- `final String label`

**`class Visualisation`** · line 57

- `final int? id`
- `final String name`
- `final ChartType type`
- `final DateTime from`
- `final DateTime to`
- `final Set<String> categories`

Class references in source `ChartType`.

**`class MonthlyReport`** · line 91

- `final int id`
- `final DateTime month`
- `final DateTime generatedAt`
- `final SpendingAnalysis analysis`

Class references in source `SpendingAnalysis`.

**`class MonthlyReportEmailSchedule`** · line 103

- `final bool enabled`
- `final int dayOfMonth`
- `final TimeOfDayValue sendTime`
- `final String timezone`
- `final String verifiedEmail`
- `final DateTime? lastSentAt`

Class references in source `TimeOfDayValue`.

**`class TimeOfDayValue`** · line 145

- `final int hour`
- `final int minute`

**`class SpendingAnalysisService`** · line 150

No declared fields or accessors.

Class references in source `AuthException`, `AuthService`, `MonthlyReport`, `MonthlyReportEmailSchedule`, `SpendingAnalysis`, `Visualisation`.

#### personal_budget_tracking_app/lib/features/insights/presentation/pages/insights_page.dart

**`class InsightsPage extends StatefulWidget`** · line 27

No declared fields or accessors.

Class references in source `_InsightsPageState`.

**`class _InsightsPageState extends State<InsightsPage>`** · line 33

- `int tab`
- `DateTime endDate`
- `get DateTime monthStart`
- `String? category`
- `Future<List<Visualisation>>? savedCharts`
- `Future<List<MonthlyReport>>? reportHistory`
- `final deletingReports = <int>{}`
- `final deletedReportIds = <int>{}`
- `final reportDeleteErrors = <int, String>{}`
- `final deletingCharts = <int>{}`
- `bool generating`
- `String? generationError`

Class references in source `AppBottomNav`, `AppTab`, `ChartType`, `InsightChart`, `InsightsPage`, `MonthlyReport`, `UserProfileAvatar`, `Visualisation`, `VisualisationDetailsPage`, `VisualisationFormPage`, `_AnalysisData`, `_ApiError`, `_ApiResult`, `_Loading`, `_MonthlyReportEmailSettings`, `_ReportDetailsPage`.

**`class _MonthlyReportEmailSettings extends StatefulWidget`** · line 505

No declared fields or accessors.

Class references in source `_MonthlyReportEmailSettingsState`.

**`class _MonthlyReportEmailSettingsState extends State<_MonthlyReportEmailSettings>`** · line 513

- `late Future<MonthlyReportEmailSchedule> _schedule`
- `MonthlyReportEmailSchedule? _current`
- `bool _enabled`
- `int _day`
- `TimeOfDay _time`
- `bool _saving`
- `String? _error`

Class references in source `MonthlyReportEmailSchedule`, `TimeOfDayValue`, `_ApiError`, `_MonthlyReportEmailSettings`.

**`class _ReportDetailsPage extends StatefulWidget`** · line 700

- `final MonthlyReport report`

Class references in source `MonthlyReport`, `_ReportDetailsPageState`.

**`class _ReportDetailsPageState extends State<_ReportDetailsPage>`** · line 708

- `late Future<MonthlyReport> report`

Class references in source `MonthlyReport`, `_ApiResult`, `_ReportDetailsPage`.

**`class VisualisationDetailsPage extends StatefulWidget`** · line 804

- `final bool showEmptyDays`
- `final Visualisation chart`

Class references in source `Visualisation`, `_VisualisationDetailsPageState`.

**`class _VisualisationDetailsPageState extends State<VisualisationDetailsPage>`** · line 818

- `late Future<Visualisation> chart`

Class references in source `InsightChart`, `Visualisation`, `VisualisationDetailsPage`, `_ApiResult`.

**`class VisualisationFormPage extends StatefulWidget`** · line 883

- `final DateTime? endDate`
- `final Visualisation? initial`

Class references in source `Visualisation`, `_VisualisationFormPageState`.

**`class _VisualisationFormPageState extends State<VisualisationFormPage>`** · line 891

- `final form = GlobalKey<FormState>()`
- `late final name = TextEditingController(text: widget.initial?.name ?? 'Spending by category')`
- `late ChartType type`
- `late final defaultEnd = widget.endDate ?? DateUtils.dateOnly(DateTime.now())`
- `late DateTime from`
- `late DateTime to`
- `bool saving`
- `String? saveError`
- `late Set<String> categories`
- `String range`
- `bool invalidDate`

Class references in source `ChartType`, `Visualisation`, `VisualisationFormPage`, `_AnalysisData`, `_Loading`.

**`class _AnalysisData extends StatefulWidget`** · line 1147

- `final DateTime from`
- `final DateTime to`
- `final Set<String> categories`
- `final Widget Function(SpendingAnalysis) builder`

Class references in source `SpendingAnalysis`, `_AnalysisDataState`.

**`class _AnalysisDataState extends State<_AnalysisData>`** · line 1163

- `late Future<SpendingAnalysis> _result`

Class references in source `SpendingAnalysis`, `SpendingAnalysisService`, `_AnalysisData`, `_ApiResult`.

**`class _Loading extends StatelessWidget`** · line 1196

No declared fields or accessors.

**`class _ApiError extends StatelessWidget`** · line 1206

- `final String message`
- `final VoidCallback retry`

**`class _ApiResult extends StatelessWidget`** · line 1221

- `final Widget Function(Widget)? placeholder`
- `final Future<T> future`
- `final String errorMessage`
- `final VoidCallback retry`
- `final Widget Function(T) builder`

Class references in source `_ApiError`, `_Loading`.

**`class InsightChart extends StatelessWidget`** · line 1257

- `final bool showEmptyDays`
- `final Visualisation chart`
- `final bool showTotals`

Class references in source `ChartType`, `SpendingAnalysis`, `Visualisation`, `_AnalysisData`, `_ChartPainter`.

**`class _ChartPainter extends CustomPainter`** · line 1423

- `final ChartType type`
- `final List<double> values`

Class references in source `ChartType`.

### Flutter tests (3 declarations)

#### personal_budget_tracking_app/test/app_bottom_nav_test.dart

**`class _PushCounter extends NavigatorObserver`** · line 30

- `int pushes`

#### personal_budget_tracking_app/test/categories_test.dart

**`class FakeApi`** · line 18

- `final categories = <Map<String, dynamic>>[]`
- `final requests = <http.Request>[]`
- `Map<String, dynamic> expense`
- `late final client = MockClient((request) async {requests.add(request); return _handle(request);})`

#### personal_budget_tracking_app/test/insights_test.dart

**`class _InsightsApi`** · line 331

- `final requests = <http.Request>[]`
- `final charts = <int, Map<String, dynamic>>{}`
- `final generatedMonths = <(int, int)>[]`
- `final _reports = <(int, int), Map<String, dynamic>>{}`
- `Future<http.Response>? nextReportList`
- `int _chartId`
- `bool failReportDelete`
- `Map<String, dynamic> reportEmailSchedule`

### Python application (91 classes)

#### be/api/apps.py

**`ApiConfig(AppConfig)`** · line 4

- `name = 'api'` · class attribute

#### be/api/categorisation/llm_client.py

**`LLMTimeout(Exception)`** · line 15

No directly declared class or instance attributes.

**`LLMUnavailable(Exception)`** · line 19

No directly declared class or instance attributes.

**`LLMClient`** · line 23

No directly declared class or instance attributes.

**`OpenAICompatibleLLM(LLMClient)`** · line 49

- `client = openai.OpenAI(base_url=settings.LLM_BASE_URL or None, api_key=settings.LLM_API_KEY, timeout=settings.LLM_TIMEOUT_SECONDS, max_retries=0)` · instance attribute

Class references in source `LLMClient`, `LLMTimeout`, `LLMUnavailable`.

**`FakeLLM(LLMClient)`** · line 83

No directly declared class or instance attributes.

Class references in source `LLMClient`.

**`DisabledLLM(LLMClient)`** · line 90

No directly declared class or instance attributes.

Class references in source `LLMClient`, `LLMUnavailable`.

#### be/api/categorisation/serializers.py

**`CategorySerializer(serializers.ModelSerializer)`** · line 11

- `name = serializers.CharField(max_length=100, error_messages={'blank': 'Enter a name.', 'required': 'Enter a name.', 'max_length': 'Use 100 characters or fewer.'})` · class attribute
- `icon = serializers.ChoiceField(choices=ICONS, error_messages={'invalid_choice': 'Choose an icon from the list.'})` · class attribute
- `spent = serializers.DecimalField(max_digits=12, decimal_places=2, read_only=True)` · class attribute
- `expense_count = serializers.IntegerField(read_only=True)` · class attribute
- `is_default = serializers.BooleanField(source='isDefault', read_only=True)` · class attribute
- `created_at = serializers.DateTimeField(source='createdAt', read_only=True)` · class attribute

Class references in source `Category`.

**`CategorySerializer.Meta`** · line 31

- `model = Category` · class attribute
- `fields = ['id', 'name', 'icon', 'is_default', 'created_at', 'spent', 'expense_count']` · class attribute
- `read_only_fields = ['id']` · class attribute

Class references in source `Category`.

**`AssignCategorySerializer(serializers.Serializer)`** · line 47

- `category_id = serializers.IntegerField(error_messages={'required': 'Choose a category.'})` · class attribute

Class references in source `Category`.

#### be/api/categorisation/views.py

**`CategoryController(mixins.CreateModelMixin, mixins.RetrieveModelMixin, mixins.UpdateModelMixin, mixins.DestroyModelMixin, viewsets.GenericViewSet)`** · line 44

- `serializer_class = CategorySerializer` · class attribute
- `http_method_names = ['get', 'post', 'patch', 'delete', 'head', 'options']` · class attribute

Class references in source `AssignCategorySerializer`, `Category`, `CategorySerializer`, `Expense`, `LLMTimeout`, `LLMUnavailable`, `RecurringExpense`.

**`ExpenseCategoryController(APIView)`** · line 219

No directly declared class or instance attributes.

Class references in source `Category`, `CategorySerializer`.

#### be/api/challenges/challenge_serializers.py

**`ChallengeSerializer(serializers.ModelSerializer)`** · line 7

- `organiser_username = serializers.CharField(source='organiser.username', read_only=True)` · class attribute
- `participant_count = serializers.IntegerField(source='participants.count', read_only=True)` · class attribute
- `is_joined = serializers.SerializerMethodField()` · class attribute
- `is_organiser = serializers.SerializerMethodField()` · class attribute
- `category_ids = serializers.ListField(child=serializers.IntegerField(), write_only=True, required=False)` · class attribute
- `tracked_categories = serializers.SerializerMethodField(read_only=True)` · class attribute

Class references in source `Category`, `Challenge`, `ChallengeCategory`.

**`ChallengeSerializer.Meta`** · line 19

- `model = Challenge` · class attribute
- `fields = ['id', 'organiser', 'organiser_username', 'is_organiser', 'title', 'description', 'challenge_type', 'start_date', 'end_date', 'created_date', 'max_budget', 'max_strikes', 'is_active', 'category_ids', 'tracked_categories', 'participant_count', 'is_joined']` · class attribute
- `read_only_fields = ['id', 'organiser', 'is_organiser', 'created_date']` · class attribute

Class references in source `Challenge`.

**`LeaderboardEntrySerializer(serializers.ModelSerializer)`** · line 106

- `rank = serializers.IntegerField(read_only=True)` · class attribute
- `username = serializers.CharField(source='user.username', read_only=True)` · class attribute
- `score = serializers.DecimalField(max_digits=6, decimal_places=2, read_only=True)` · class attribute

Class references in source `ChallengeParticipant`.

**`LeaderboardEntrySerializer.Meta`** · line 111

- `model = ChallengeParticipant` · class attribute
- `fields = ['rank', 'username', 'score', 'strike_count', 'status']` · class attribute

Class references in source `ChallengeParticipant`.

#### be/api/challenges/challenge_views.py

**`IsChallengeOrganiser(permissions.BasePermission)`** · line 23

- `message = 'Only users in the Organiser group who own this challenge can modify or delete it.'` · class attribute

**`ChallengeViewSet(viewsets.ModelViewSet)`** · line 32

- `serializer_class = ChallengeSerializer` · class attribute
- `permission_classes = [permissions.IsAuthenticated, IsChallengeOrganiser]` · class attribute
- `http_method_names = ['get', 'post', 'patch', 'delete', 'head', 'options']` · class attribute

Class references in source `Challenge`, `ChallengeParticipant`, `ChallengeSerializer`, `IsChallengeOrganiser`, `LeaderboardEntrySerializer`.

**`ChallengeJoinView(APIView)`** · line 136

- `permission_classes = [permissions.IsAuthenticated]` · class attribute

Class references in source `Category`, `Challenge`, `ChallengeCategory`, `ChallengeParticipant`.

**`ChallengeWithdrawView(APIView)`** · line 185

- `permission_classes = [permissions.IsAuthenticated]` · class attribute

Class references in source `Challenge`, `ChallengeParticipant`.

#### be/api/insights.py

**`SpendingAnalysisView(APIView)`** · line 125

- `permission_classes = [IsAuthenticated]` · class attribute

**`VisualisationSerializer(serializers.ModelSerializer)`** · line 183

- `categories = serializers.ListField(child=serializers.CharField(max_length=100), required=False)` · class attribute

Class references in source `Visualisation`.

**`VisualisationSerializer.Meta`** · line 188

- `model = Visualisation` · class attribute
- `fields = ('id', 'name', 'chart_type', 'date_from', 'date_to', 'categories')` · class attribute
- `read_only_fields = ('id',)` · class attribute

Class references in source `Visualisation`.

**`VisualisationViewSet(viewsets.ModelViewSet)`** · line 207

- `permission_classes = [IsAuthenticated]` · class attribute
- `serializer_class = VisualisationSerializer` · class attribute

Class references in source `Visualisation`, `VisualisationSerializer`.

**`MonthlyReportSerializer(serializers.ModelSerializer)`** · line 218

- `month = serializers.IntegerField(min_value=1, max_value=12)` · class attribute
- `year = serializers.IntegerField(min_value=2, max_value=9999)` · class attribute

Class references in source `MonthlyReport`.

**`MonthlyReportSerializer.Meta`** · line 222

- `model = MonthlyReport` · class attribute
- `fields = ('id', 'month', 'year', 'generated_at')` · class attribute
- `read_only_fields = ('id', 'generated_at')` · class attribute

Class references in source `MonthlyReport`.

**`MonthlyReportViewSet(mixins.ListModelMixin, mixins.RetrieveModelMixin, mixins.DestroyModelMixin, viewsets.GenericViewSet)`** · line 238

- `permission_classes = [IsAuthenticated]` · class attribute
- `serializer_class = MonthlyReportSerializer` · class attribute

Class references in source `MonthlyReport`, `MonthlyReportSerializer`.

#### be/api/management/commands/generate_recurring_expenses.py

**`Command(BaseCommand)`** · line 6

- `help = 'Generate expenses for recurring templates that are due.'` · class attribute

#### be/api/management/commands/runserver.py

**`Command(StaticFilesRunserver)`** · line 57

No directly declared class or instance attributes.

#### be/api/management/commands/send_due_monthly_reports.py

**`Command(BaseCommand)`** · line 20

- `help = 'Send due previous-month reports to users with enabled schedules.'` · class attribute

Class references in source `MonthlyReport`, `MonthlyReportEmailSchedule`.

#### be/api/models.py

**`Challenge(models.Model)`** · line 11

- `organiser = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='organised_challenges')` · class attribute
- `title = models.CharField(max_length=150)` · class attribute
- `description = models.TextField(blank=True, default='')` · class attribute
- `challenge_type = models.CharField(max_length=20, choices=ChallengeType.choices)` · class attribute
- `start_date = models.DateField()` · class attribute
- `end_date = models.DateField()` · class attribute
- `created_date = models.DateField(auto_now_add=True)` · class attribute
- `max_budget = models.IntegerField(null=True, blank=True)` · class attribute
- `max_strikes = models.IntegerField(default=2)` · class attribute
- `is_active = models.BooleanField(default=True)` · class attribute
- `has_started` · property

Class references in source `ChallengeType`.

**`Challenge.ChallengeType(models.TextChoices)`** · line 12

- `BUDGET_CAP = ('Budget_Cap', 'Budget Cap')` · class attribute
- `ZERO_SPEND = ('Zero_Spend', 'Zero Spend')` · class attribute

**`Challenge.Meta`** · line 31

- `ordering = ['-created_date', '-id']` · class attribute

**`ChallengeCategory(models.Model)`** · line 42

- `challenge = models.ForeignKey(Challenge, on_delete=models.CASCADE, related_name='challenge_categories')` · class attribute
- `category = models.ForeignKey('Category', on_delete=models.CASCADE, related_name='challenge_links')` · class attribute

Class references in source `Challenge`.

**`ChallengeCategory.Meta`** · line 54

- `constraints = [models.UniqueConstraint(fields=['challenge', 'category'], name='unique_challenge_category')]` · class attribute

**`ChallengeParticipant(models.Model)`** · line 63

- `challenge = models.ForeignKey(Challenge, on_delete=models.CASCADE, related_name='participants')` · class attribute
- `user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='challenge_participations')` · class attribute
- `status = models.CharField(max_length=20, choices=Status.choices, default=Status.ACTIVE)` · class attribute
- `strike_count = models.IntegerField(default=0)` · class attribute
- `current_spent = models.FloatField(default=0.0)` · class attribute
- `joined_date = models.DateField(auto_now_add=True)` · class attribute

Class references in source `Challenge`.

**`ChallengeParticipant.Status(models.TextChoices)`** · line 64

- `ACTIVE = ('Active', 'Active')` · class attribute
- `FAILED = ('Failed', 'Failed')` · class attribute
- `COMPLETED = ('Completed', 'Completed')` · class attribute

**`ChallengeParticipant.Meta`** · line 84

- `constraints = [models.UniqueConstraint(fields=['challenge', 'user'], name='unique_challenge_participant')]` · class attribute
- `ordering = ['-joined_date', 'id']` · class attribute

**`EmailVerification(models.Model)`** · line 91

- `user = models.OneToOneField(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='email_verification')` · class attribute
- `code_hash = models.CharField(max_length=128)` · class attribute
- `expires_at = models.DateTimeField()` · class attribute
- `last_sent_at = models.DateTimeField()` · class attribute
- `verified_at = models.DateTimeField(null=True, blank=True)` · class attribute

**`PasswordResetCode(models.Model)`** · line 108

- `user = models.OneToOneField(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='password_reset_code')` · class attribute
- `code_hash = models.CharField(max_length=128)` · class attribute
- `created_at = models.DateTimeField(auto_now_add=True)` · class attribute
- `expires_at = models.DateTimeField()` · class attribute
- `last_sent_at = models.DateTimeField()` · class attribute
- `used_at = models.DateTimeField(null=True, blank=True)` · class attribute

**`MonthlyReportEmailSchedule(models.Model)`** · line 126

- `user = models.OneToOneField(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='monthly_report_email_schedule')` · class attribute
- `enabled = models.BooleanField(default=False)` · class attribute
- `day_of_month = models.PositiveSmallIntegerField(default=1)` · class attribute
- `send_time = models.TimeField(default='09:00:00')` · class attribute
- `timezone = models.CharField(max_length=64, default=settings.TIME_ZONE)` · class attribute
- `last_sent_at = models.DateTimeField(null=True, blank=True)` · class attribute
- `last_sent_year = models.PositiveSmallIntegerField(null=True, blank=True)` · class attribute
- `last_sent_month = models.PositiveSmallIntegerField(null=True, blank=True)` · class attribute
- `updated_at = models.DateTimeField(auto_now=True)` · class attribute

**`MonthlyReportEmailSchedule.Meta`** · line 143

- `constraints = [models.CheckConstraint(condition=models.Q(day_of_month__gte=1, day_of_month__lte=31), name='monthly_schedule_day_between_1_and_31')]` · class attribute

**`Expense(models.Model)`** · line 155

- `user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='expenses')` · class attribute
- `merchant = models.CharField(max_length=255)` · class attribute
- `amount = models.DecimalField(max_digits=12, decimal_places=2)` · class attribute
- `currency = models.CharField(max_length=3, default='EUR')` · class attribute
- `date = models.DateField()` · class attribute
- `category = models.CharField(max_length=100, blank=True, default='')` · class attribute
- `recurring = models.BooleanField(default=False)` · class attribute
- `source = models.CharField(max_length=20, choices=Source.choices, default=Source.MANUAL)` · class attribute
- `created_at = models.DateTimeField(auto_now_add=True)` · class attribute
- `updated_at = models.DateTimeField(auto_now=True)` · class attribute

Class references in source `Source`.

**`Expense.Source(models.TextChoices)`** · line 156

- `MANUAL = ('manual', 'Manual')` · class attribute
- `RECEIPT = ('receipt', 'Receipt')` · class attribute
- `RECURRING = ('recurring', 'Recurring')` · class attribute

**`Expense.Meta`** · line 180

- `ordering = ['-date', '-created_at']` · class attribute

**`ExpenseItem(models.Model)`** · line 187

- `expense = models.ForeignKey(Expense, on_delete=models.CASCADE, related_name='items')` · class attribute
- `product_name = models.CharField(max_length=255)` · class attribute
- `quantity = models.DecimalField(max_digits=12, decimal_places=3, default=1)` · class attribute
- `unit_price = models.DecimalField(max_digits=12, decimal_places=4, null=True, blank=True)` · class attribute
- `total_price = models.DecimalField(max_digits=12, decimal_places=2, null=True, blank=True)` · class attribute
- `category = models.CharField(max_length=100, blank=True, default='')` · class attribute
- `detail = models.CharField(max_length=255, blank=True, default='')` · class attribute
- `is_summary = models.BooleanField(default=False)` · class attribute
- `created_at = models.DateTimeField(auto_now_add=True)` · class attribute

Class references in source `Expense`.

**`ExpenseItem.Meta`** · line 220

- `ordering = ['id']` · class attribute

**`Receipt(models.Model)`** · line 227

- `user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='receipts')` · class attribute
- `expense = models.OneToOneField(Expense, on_delete=models.CASCADE, null=True, blank=True, related_name='receipt')` · class attribute
- `image = models.ImageField(upload_to='receipts/%Y/%m/')` · class attribute
- `ocr_text = models.TextField(blank=True, default='')` · class attribute
- `extracted_data = models.JSONField(default=dict, blank=True)` · class attribute
- `status = models.CharField(max_length=20, choices=Status.choices, default=Status.UPLOADED)` · class attribute
- `processing_error = models.CharField(max_length=500, blank=True, default='')` · class attribute
- `created_at = models.DateTimeField(auto_now_add=True)` · class attribute
- `updated_at = models.DateTimeField(auto_now=True)` · class attribute

Class references in source `Expense`.

**`Receipt.Status(models.TextChoices)`** · line 228

- `UPLOADED = ('uploaded', 'Uploaded')` · class attribute
- `PROCESSED = ('processed', 'Processed')` · class attribute
- `FAILED = ('failed', 'Failed')` · class attribute
- `SAVED = ('saved', 'Saved')` · class attribute

**`RecurringExpense(models.Model)`** · line 266

- `user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='recurring_expenses')` · class attribute
- `name = models.CharField(max_length=255)` · class attribute
- `amount = models.DecimalField(max_digits=12, decimal_places=2)` · class attribute
- `currency = models.CharField(max_length=3, default='EUR')` · class attribute
- `category = models.CharField(max_length=100, blank=True, default='')` · class attribute
- `start_date = models.DateField()` · class attribute
- `frequency = models.CharField(max_length=20, choices=Frequency.choices)` · class attribute
- `next_due_date = models.DateField()` · class attribute
- `is_active = models.BooleanField(default=True)` · class attribute
- `created_at = models.DateTimeField(auto_now_add=True)` · class attribute
- `updated_at = models.DateTimeField(auto_now=True)` · class attribute

Class references in source `Frequency`.

**`RecurringExpense.Frequency(models.TextChoices)`** · line 267

- `WEEKLY = ('weekly', 'Weekly')` · class attribute
- `MONTHLY = ('monthly', 'Monthly')` · class attribute
- `YEARLY = ('yearly', 'Yearly')` · class attribute

**`RecurringExpense.Meta`** · line 291

- `ordering = ['next_due_date', 'name']` · class attribute

**`RecurringExpenseOccurrence(models.Model)`** · line 298

- `recurring_expense = models.ForeignKey(RecurringExpense, on_delete=models.CASCADE, related_name='occurrences')` · class attribute
- `expense = models.OneToOneField(Expense, on_delete=models.CASCADE, related_name='recurring_occurrence')` · class attribute
- `due_date = models.DateField()` · class attribute
- `created_at = models.DateTimeField(auto_now_add=True)` · class attribute

Class references in source `Expense`, `RecurringExpense`.

**`RecurringExpenseOccurrence.Meta`** · line 312

- `constraints = [models.UniqueConstraint(fields=['recurring_expense', 'due_date'], name='unique_recurring_expense_occurrence')]` · class attribute
- `ordering = ['-due_date']` · class attribute

**`Category(models.Model)`** · line 325

- `user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='categories')` · class attribute
- `name = models.CharField(max_length=100)` · class attribute
- `icon = models.CharField(max_length=40)` · class attribute
- `isDefault = models.BooleanField(default=False)` · class attribute
- `createdAt = models.DateTimeField(auto_now_add=True)` · class attribute

**`Category.Meta`** · line 338

- `constraints = [models.UniqueConstraint(Lower('name'), 'user', name='unique_category_name_per_user'), models.UniqueConstraint(fields=['user'], condition=Q(isDefault=True), name='one_default_category_per_user')]` · class attribute
- `ordering = ['name']` · class attribute

**`Visualisation(models.Model)`** · line 357

- `CHART_TYPES = [('donut', 'Donut'), ('bar', 'Bar'), ('line', 'Line')]` · class attribute
- `user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='visualisations')` · class attribute
- `name = models.CharField(max_length=100)` · class attribute
- `chart_type = models.CharField(max_length=20, choices=CHART_TYPES, default='donut')` · class attribute
- `date_from = models.DateField()` · class attribute
- `date_to = models.DateField()` · class attribute
- `categories = models.JSONField(default=list, blank=True)` · class attribute
- `created_at = models.DateTimeField(auto_now_add=True)` · class attribute
- `updated_at = models.DateTimeField(auto_now=True)` · class attribute

**`SpendingAnalysis(models.Model)`** · line 388

- `user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='spending_analyses')` · class attribute
- `period_start = models.DateField()` · class attribute
- `period_end = models.DateField()` · class attribute
- `total_spending = models.DecimalField(max_digits=12, decimal_places=2, default=0)` · class attribute
- `average_spending = models.DecimalField(max_digits=12, decimal_places=2, default=0)` · class attribute
- `min_spending = models.DecimalField(max_digits=12, decimal_places=2, default=0)` · class attribute
- `max_spending = models.DecimalField(max_digits=12, decimal_places=2, default=0)` · class attribute
- `top_category = models.CharField(max_length=100, blank=True, default='')` · class attribute
- `spending_trend = models.CharField(max_length=50, blank=True, default='')` · class attribute
- `created_at = models.DateTimeField(auto_now_add=True)` · class attribute

**`MonthlyReport(models.Model)`** · line 432

- `user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='monthly_reports')` · class attribute
- `month = models.PositiveSmallIntegerField()` · class attribute
- `year = models.PositiveSmallIntegerField()` · class attribute
- `recommendation_summary = models.TextField(blank=True, default='')` · class attribute
- `generated_at = models.DateTimeField(auto_now_add=True)` · class attribute
- `email_sent = models.BooleanField(default=False)` · class attribute
- `sent_at = models.DateTimeField(null=True, blank=True)` · class attribute

**`MonthlyReport.Meta`** · line 451

- `constraints = [models.UniqueConstraint(fields=['user', 'year', 'month'], name='unique_monthly_report_per_user')]` · class attribute

#### be/api/receipt_views.py

**`ReceiptDecimalField(serializers.DecimalField)`** · line 39

No directly declared class or instance attributes.

**`ReceiptItemSerializer(ExpenseItemSerializer)`** · line 54

- `quantity = ReceiptDecimalField(max_digits=12, decimal_places=3, min_value=Decimal('0.001'), default=Decimal('1'))` · class attribute
- `unit_price = ReceiptDecimalField(max_digits=12, decimal_places=4, min_value=Decimal('0'), required=False, allow_null=True)` · class attribute
- `total_price = ReceiptDecimalField(max_digits=12, decimal_places=2, min_value=Decimal('0'), required=False, allow_null=True)` · class attribute

Class references in source `ExpenseItemSerializer`, `ReceiptDecimalField`.

**`ReceiptExpenseSerializer(ExpenseSerializer)`** · line 68

- `receipt_amount_from_items = True` · class attribute
- `items = ReceiptItemSerializer(many=True, required=False, max_length=200)` · class attribute

Class references in source `ExpenseSerializer`, `ReceiptItemSerializer`.

**`ReceiptUploadView(APIView)`** · line 98

- `permission_classes = [IsAuthenticated]` · class attribute
- `parser_classes = [MultiPartParser, FormParser]` · class attribute

Class references in source `Receipt`.

**`ReceiptDraftView(APIView)`** · line 126

- `permission_classes = [IsAuthenticated]` · class attribute

Class references in source `Receipt`.

**`ReceiptSaveView(APIView)`** · line 150

- `permission_classes = [IsAuthenticated]` · class attribute
- `parser_classes = [JSONParser]` · class attribute

Class references in source `Expense`, `Receipt`, `ReceiptExpenseSerializer`.

#### be/api/receipts/service.py

**`ReceiptProcessingError(Exception)`** · line 41

No directly declared class or instance attributes.

#### be/api/recurring_serializers.py

**`RecurringExpenseSerializer(serializers.ModelSerializer)`** · line 8

- `currency = serializers.RegexField('\\A[A-Za-z]{3}\\Z', required=False)` · class attribute

Class references in source `RecurringExpense`.

**`RecurringExpenseSerializer.Meta`** · line 11

- `model = RecurringExpense` · class attribute
- `fields = ['id', 'name', 'amount', 'currency', 'start_date', 'category', 'frequency', 'next_due_date', 'is_active', 'created_at', 'updated_at']` · class attribute
- `read_only_fields = ['id', 'next_due_date', 'created_at', 'updated_at']` · class attribute

Class references in source `RecurringExpense`.

#### be/api/recurring_views.py

**`RecurringExpenseViewSet(viewsets.ModelViewSet)`** · line 10

- `serializer_class = RecurringExpenseSerializer` · class attribute
- `permission_classes = [IsAuthenticated]` · class attribute

Class references in source `CategoryController`, `RecurringExpense`, `RecurringExpenseSerializer`.

#### be/api/serializers.py

**`RegistrationSerializer(serializers.Serializer)`** · line 22

- `full_name = serializers.CharField(max_length=150)` · class attribute
- `email = serializers.EmailField(max_length=150)` · class attribute
- `password = serializers.CharField(write_only=True, validators=[validate_password])` · class attribute
- `confirm_password = serializers.CharField(write_only=True)` · class attribute

**`LoginSerializer(serializers.Serializer)`** · line 63

- `email = serializers.EmailField()` · class attribute
- `password = serializers.CharField(write_only=True)` · class attribute

**`ForgotPasswordSerializer(serializers.Serializer)`** · line 96

- `email = serializers.EmailField()` · class attribute

**`ResetPasswordSerializer(serializers.Serializer)`** · line 100

- `email = serializers.EmailField()` · class attribute
- `code = serializers.CharField(min_length=6, max_length=6)` · class attribute
- `new_password = serializers.CharField(write_only=True)` · class attribute
- `confirm_password = serializers.CharField(write_only=True)` · class attribute

**`ReportEmailScheduleSerializer(serializers.ModelSerializer)`** · line 119

- `verified_email = serializers.SerializerMethodField(read_only=True)` · class attribute

Class references in source `MonthlyReportEmailSchedule`.

**`ReportEmailScheduleSerializer.Meta`** · line 122

- `model = MonthlyReportEmailSchedule` · class attribute
- `fields = ('enabled', 'day_of_month', 'send_time', 'timezone', 'verified_email', 'last_sent_at')` · class attribute
- `read_only_fields = ('timezone', 'verified_email', 'last_sent_at')` · class attribute

Class references in source `MonthlyReportEmailSchedule`.

**`ExpenseItemSerializer(serializers.ModelSerializer)`** · line 151

- `id = serializers.IntegerField(min_value=1, required=False)` · class attribute

Class references in source `ExpenseItem`.

**`ExpenseItemSerializer.Meta`** · line 154

- `model = ExpenseItem` · class attribute
- `fields = ['id', 'product_name', 'quantity', 'unit_price', 'total_price', 'category', 'detail', 'is_summary']` · class attribute
- `read_only_fields = ['detail', 'is_summary']` · class attribute

Class references in source `ExpenseItem`.

**`ExpenseSerializer(serializers.ModelSerializer)`** · line 169

- `items = ExpenseItemSerializer(many=True, required=False)` · class attribute
- `currency = serializers.RegexField('\\A[A-Za-z]{3}\\Z', required=False)` · class attribute
- `frequency = serializers.ChoiceField(choices=RecurringExpense.Frequency.choices, required=False, write_only=True)` · class attribute
- `receipt_amount_from_items = False` · class attribute

Class references in source `Expense`, `ExpenseItem`, `ExpenseItemSerializer`, `RecurringExpense`, `RecurringExpenseOccurrence`.

**`ExpenseSerializer.Meta`** · line 177

- `model = Expense` · class attribute
- `fields = ['id', 'merchant', 'amount', 'currency', 'date', 'category', 'recurring', 'frequency', 'source', 'items', 'created_at', 'updated_at']` · class attribute
- `read_only_fields = ['id', 'source', 'created_at', 'updated_at']` · class attribute

Class references in source `Expense`.

#### be/api/views.py

**`RegistrationView(APIView)`** · line 54

- `permission_classes = [AllowAny]` · class attribute

Class references in source `RegistrationSerializer`.

**`VerifyEmailView(APIView)`** · line 89

- `permission_classes = [AllowAny]` · class attribute

**`ResendVerificationView(APIView)`** · line 118

- `permission_classes = [AllowAny]` · class attribute

Class references in source `EmailVerification`.

**`LoginView(APIView)`** · line 161

- `permission_classes = [AllowAny]` · class attribute

Class references in source `LoginSerializer`.

**`ForgotPasswordView(APIView)`** · line 193

- `permission_classes = [AllowAny]` · class attribute

Class references in source `ForgotPasswordSerializer`, `PasswordResetCode`.

**`ResetPasswordView(APIView)`** · line 225

- `permission_classes = [AllowAny]` · class attribute

Class references in source `PasswordResetCode`, `ResetPasswordSerializer`.

**`LogoutView(APIView)`** · line 280

- `permission_classes = [IsAuthenticated]` · class attribute

**`CurrentUserView(APIView)`** · line 292

- `permission_classes = [IsAuthenticated]` · class attribute

**`ExpenseListFilters(serializers.Serializer)`** · line 308

- `category = serializers.CharField(required=False, allow_blank=True)` · class attribute
- `date_from = serializers.DateField(required=False)` · class attribute
- `date_to = serializers.DateField(required=False)` · class attribute
- `uncategorised = serializers.BooleanField(required=False)` · class attribute

**`ReportEmailScheduleView(APIView)`** · line 322

- `permission_classes = [IsAuthenticated]` · class attribute

Class references in source `MonthlyReportEmailSchedule`, `ReportEmailScheduleSerializer`.

**`ExpenseViewSet(viewsets.ModelViewSet)`** · line 367

- `serializer_class = ExpenseSerializer` · class attribute
- `permission_classes = [IsAuthenticated]` · class attribute

Class references in source `Expense`, `ExpenseListFilters`, `ExpenseSerializer`.

### Python tests (18 classes)

#### be/api/test_categorisation.py

**`DefaultCategoryTests(APITestCase)`** · line 28

No directly declared class or instance attributes.

Class references in source `Category`.

**`CategoryApiTestCase(APITestCase)`** · line 42

- `user = make_user('a@example.com')` · instance attribute
- `default = Category.objects.get(user=self.user, isDefault=True)` · instance attribute

Class references in source `Category`, `Expense`, `ExpenseItem`.

**`CreateCategoryTests(CategoryApiTestCase)`** · line 61

No directly declared class or instance attributes.

Class references in source `Category`, `CategoryApiTestCase`.

**`UpdateCategoryTests(CategoryApiTestCase)`** · line 95

No directly declared class or instance attributes.

Class references in source `CategoryApiTestCase`.

**`DeleteCategoryTests(CategoryApiTestCase)`** · line 126

No directly declared class or instance attributes.

Class references in source `Category`, `CategoryApiTestCase`.

**`ListCategoryTests(CategoryApiTestCase)`** · line 146

No directly declared class or instance attributes.

Class references in source `CategoryApiTestCase`.

**`IsolationTests(CategoryApiTestCase)`** · line 194

No directly declared class or instance attributes.

Class references in source `CategoryApiTestCase`.

**`AssignCategoryTests(CategoryApiTestCase)`** · line 208

No directly declared class or instance attributes.

Class references in source `CategoryApiTestCase`.

**`ScriptedLLM(llm_client.LLMClient)`** · line 248

- `results = list(results)` · instance attribute
- `calls = []` · instance attribute

**`AutoCategorisationTests(CategoryApiTestCase)`** · line 264

- `expense = self.make_expense('3.20', merchant='Maxima', items=['Milk', 'Bread'])` · instance attribute

Class references in source `Category`, `CategoryApiTestCase`, `CategoryController`, `Expense`, `ExpenseItem`, `LLMTimeout`, `LLMUnavailable`, `ManualChoiceDuringCall`, `RecurringExpense`, `ScriptedLLM`.

**`AutoCategorisationTests.test_late_answer_does_not_overwrite_manual_choice.ManualChoiceDuringCall(ScriptedLLM)`** · line 323

No directly declared class or instance attributes.

Class references in source `ScriptedLLM`.

**`OpenAICompatibleLLMTests(CategoryApiTestCase)`** · line 411

- `OpenAI = patcher.start()` · instance attribute
- `create = self.OpenAI.return_value.chat.completions.create` · instance attribute

Class references in source `CategoryApiTestCase`, `CategoryController`, `LLMTimeout`, `LLMUnavailable`.

#### be/api/test_email_features.py

**`EmailVerificationTests(TestCase)`** · line 19

- `client = APIClient()` · instance attribute
- `password = 'StrongPassword123!'` · instance attribute
- `payload = {'full_name': 'New User', 'email': 'new@example.com', 'password': self.password, 'confirm_password': self.password}` · instance attribute

Class references in source `EmailVerification`.

**`MonthlyReportEmailTests(TestCase)`** · line 122

- `user = User.objects.create_user(username='report@example.com', email='report@example.com', first_name='Report User', password='StrongPassword123!')` · instance attribute
- `client = APIClient()` · instance attribute

Class references in source `Expense`, `MonthlyReport`, `MonthlyReportEmailSchedule`.

#### be/api/test_expense_receipts.py

**`ExpenseReceiptTests(APITestCase)`** · line 22

- `user = user_model.objects.create_user(username='owner')` · instance attribute
- `other_user = user_model.objects.create_user(username='other')` · instance attribute

Class references in source `Expense`, `ExpenseItem`, `Receipt`, `ReceiptProcessingError`, `RecurringExpense`.

#### be/api/test_password_reset.py

**`PasswordResetTests(TestCase)`** · line 16

- `client = APIClient()` · instance attribute
- `password = 'OriginalPassword123!'` · instance attribute
- `user = User.objects.create_user(username='reset@example.com', email='reset@example.com', first_name='Reset User', password=self.password)` · instance attribute

Class references in source `PasswordResetCode`.

#### be/api/test_saved_insights.py

**`SavedInsightsTests(APITestCase)`** · line 9

- `owner = users.create_user(username='insights-owner')` · instance attribute
- `other = users.create_user(username='insights-other')` · instance attribute

Class references in source `Expense`, `MonthlyReport`.

#### be/api/test_spending_analysis.py

**`SpendingAnalysisTests(APITestCase)`** · line 9

- `user = get_user_model().objects.create_user(username='analysis')` · instance attribute
- `url = reverse('spending-analysis')` · instance attribute
- `period = {'date_from': '2026-03-01', 'date_to': '2026-03-03'}` · instance attribute

Class references in source `Expense`.

### Django migrations (16 classes)

#### be/api/migrations/0001_initial.py

**`Migration(migrations.Migration)`** · line 8

- `initial = True` · class attribute
- `dependencies = [migrations.swappable_dependency(settings.AUTH_USER_MODEL)]` · class attribute
- `operations` · class attribute
  See the migration source for the ordered schema operations.

#### be/api/migrations/0002_category.py

**`Migration(migrations.Migration)`** · line 9

- `dependencies = [('api', '0001_initial'), migrations.swappable_dependency(settings.AUTH_USER_MODEL)]` · class attribute
- `operations` · class attribute
  See the migration source for the ordered schema operations.

#### be/api/migrations/0003_challenge_challengecategory_challengeparticipant.py

**`Migration(migrations.Migration)`** · line 8

- `dependencies = [('api', '0002_category'), migrations.swappable_dependency(settings.AUTH_USER_MODEL)]` · class attribute
- `operations` · class attribute
  See the migration source for the ordered schema operations.

#### be/api/migrations/0003_expense_source_receipt_recurringexpense_and_more.py

**`Migration(migrations.Migration)`** · line 8

- `dependencies = [('api', '0002_category'), migrations.swappable_dependency(settings.AUTH_USER_MODEL)]` · class attribute
- `operations` · class attribute
  See the migration source for the ordered schema operations.

#### be/api/migrations/0003_monthlyreport_spendinganalysis_visualisation.py

**`Migration(migrations.Migration)`** · line 8

- `dependencies = [('api', '0002_category'), migrations.swappable_dependency(settings.AUTH_USER_MODEL)]` · class attribute
- `operations` · class attribute
  See the migration source for the ordered schema operations.

#### be/api/migrations/0004_rename_name_expenseitem_product_name_and_more.py

**`Migration(migrations.Migration)`** · line 34

- `dependencies = [('api', '0003_expense_source_receipt_recurringexpense_and_more')]` · class attribute
- `operations` · class attribute
  See the migration source for the ordered schema operations.

#### be/api/migrations/0004_unique_monthly_report.py

**`Migration(migrations.Migration)`** · line 7

- `dependencies = [('api', '0003_monthlyreport_spendinganalysis_visualisation'), migrations.swappable_dependency(settings.AUTH_USER_MODEL)]` · class attribute
- `operations` · class attribute
  See the migration source for the ordered schema operations.

#### be/api/migrations/0005_category_camelcase_fields.py

**`Migration(migrations.Migration)`** · line 7

- `dependencies = [('api', '0004_unique_monthly_report'), migrations.swappable_dependency(settings.AUTH_USER_MODEL)]` · class attribute
- `operations` · class attribute
  See the migration source for the ordered schema operations.

#### be/api/migrations/0005_emailverification_monthlyreportemailschedule.py

**`Migration(migrations.Migration)`** · line 8

- `dependencies = [('api', '0004_unique_monthly_report'), migrations.swappable_dependency(settings.AUTH_USER_MODEL)]` · class attribute
- `operations` · class attribute
  See the migration source for the ordered schema operations.

#### be/api/migrations/0005_merge_20261208_1143.py

**`Migration(migrations.Migration)`** · line 6

- `dependencies = [('api', '0004_rename_name_expenseitem_product_name_and_more'), ('api', '0004_unique_monthly_report')]` · class attribute
- `operations` · class attribute
  See the migration source for the ordered schema operations.

#### be/api/migrations/0006_expense_currency_and_receipt_lifecycle.py

**`Migration(migrations.Migration)`** · line 7

- `dependencies = [('api', '0005_merge_20261208_1143')]` · class attribute
- `operations` · class attribute
  See the migration source for the ordered schema operations.

#### be/api/migrations/0006_vilnius_report_schedule_timezone.py

**`Migration(migrations.Migration)`** · line 14

- `dependencies = [('api', '0005_emailverification_monthlyreportemailschedule')]` · class attribute
- `operations` · class attribute
  See the migration source for the ordered schema operations.

#### be/api/migrations/0007_passwordresetcode.py

**`Migration(migrations.Migration)`** · line 6

- `dependencies = [migrations.swappable_dependency(settings.AUTH_USER_MODEL), ('api', '0006_vilnius_report_schedule_timezone')]` · class attribute
- `operations` · class attribute
  See the migration source for the ordered schema operations.

#### be/api/migrations/0008_merge_expense_and_email_features.py

**`Migration(migrations.Migration)`** · line 4

- `dependencies = [('api', '0006_expense_currency_and_receipt_lifecycle'), ('api', '0007_passwordresetcode')]` · class attribute
- `operations` · class attribute
  See the migration source for the ordered schema operations.

#### be/api/migrations/0009_merge_category_controller_branch.py

**`Migration(migrations.Migration)`** · line 4

- `dependencies = [('api', '0005_category_camelcase_fields'), ('api', '0008_merge_expense_and_email_features')]` · class attribute
- `operations` · class attribute
  See the migration source for the ordered schema operations.

#### be/api/migrations/0010_merge_20261214_1301.py

**`Migration(migrations.Migration)`** · line 6

- `dependencies = [('api', '0003_challenge_challengecategory_challengeparticipant'), ('api', '0009_merge_category_controller_branch')]` · class attribute
- `operations` · class attribute
  See the migration source for the ordered schema operations.

### Native platform classes

- Android `MainActivity : FlutterActivity`. Flutter host entry point with no declared fields.
- iOS `AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate`. Registers Flutter plugins and has no declared fields.
- iOS `SceneDelegate: FlutterSceneDelegate`. iOS scene entry point with no declared fields.
- iOS `RunnerTests: XCTestCase`. Native test class with no declared fields.
- Plugin registrants and generated build output are Flutter tooling artifacts. The index covers authored Python, Dart, and native application or test classes.

## Diagram comparison status

Once the diagrams are supplied, check every diagram label against the code, every listed source entity and boundary/controller against the diagrams, and every relationship against its direction and multiplicity. Confirm whether the diagrams include framework infrastructure and test classes before treating either as missing.
