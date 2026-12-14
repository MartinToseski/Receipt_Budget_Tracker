# Diagram differences against the current code

Compared all seven supplied diagrams with the working tree of `Kateryna/Challenges-be` at commit `7488068`. The [code inventory](diagram-code-inventory.md) gives the full field lists, route names, and relationship cardinalities. This report flags differences for an implementation-level match. Where the diagrams use conceptual names or logical relationships, the report identifies the corresponding implementation.

## ERModel.png

### Entities and associations

| Diagram | Difference in the code |
|---|---|
| Receipt is absent | `Receipt` belongs to exactly one `User`. A user can have zero or more receipts. `Receipt.expense` is an optional one-to-one link, so each receipt can have zero or one expense and each expense can have zero or one receipt. The receipt is saved as a draft before an expense exists. Receipt attributes are `id`, `user`, `expense`, `image`, `ocr_text`, `extracted_data`, `status`, `processing_error`, `created_at`, and `updated_at`. Status values are `uploaded`, `processed`, `failed`, and `saved`. |
| `RecurringExpenseOccurrence` connects only to its schedule | Add the required one-to-one field `RecurringExpenseOccurrence.expense`. Each occurrence has exactly one expense, and each expense has zero or one occurrence. The existing required link from occurrence to schedule matches. The pair `(recurring_expense, due_date)` is unique. |
| `Expense` and `RecurringExpense` have optional relationships to `Category` | Both store the category name in a non-nullable string field that permits an empty string. `ExpenseItem` also has this field. Category lookup uses the user and name, so show the existing diagram edges as logical associations if you keep them. The database has no foreign keys for these three fields. |
| `SpendingAnalysis` “analyse” association requires one or more expenses | No persisted expense relationship exists. `SpendingAnalysisView` queries expenses by user, dates, and optional categories and returns a calculated result. The request can cover a period with no expenses. |
| `SpendingAnalysis` “produces” `Visualisation` | There is no foreign key between them. Saved `Visualisation` rows store user, chart type, date range, and category names. Flutter can render a saved configuration using calculated spending data. Any dependency belongs at the behavior level. |
| Authentication and scheduling support entities are absent | `EmailVerification`, `PasswordResetCode`, and `MonthlyReportEmailSchedule` each have a required one-to-one link to `User`. A user can have zero or one of each. For a database-wide ER diagram, also include Django `Group`, `Permission`, `ContentType`, and DRF `Token` with the relations listed in the inventory. Django admin and sessions are infrastructure tables. |
| Keys and constraints are implicit | Each application entity and `User` has an `id` primary key. Include the FK columns if this is a physical ERD. Also show the unique pairs `ChallengeCategory(challenge, category)` and `ChallengeParticipant(challenge, user)`, unique `MonthlyReport(user, year, month)`, and Category's case-insensitive unique name per user and limit of one default category per user. |

### Attribute and enum differences

| Diagram class | Difference in the code |
|---|---|
| `User` | Django's `auth.User` has `username`, `email`, `password`, `first_name`, and `last_name`. It also has `id`, `last_login`, `date_joined`, `is_active`, `is_staff`, `is_superuser`, `groups`, and `user_permissions`. The diagram's `age`, `gender`, `nationality`, and `role` fields do not exist. The diagram's `UserRole` enum has no equivalent column or enum. Challenge organiser access uses the `Organiser` group, with ownership checked for operations on a specific challenge. |
| `Expense` | `date` is a `DateField`, rather than the diagram's String. `amount` is decimal (12,2). Missing fields are `category` and `recurring` (boolean, default false). Its stored source values are `manual`, `receipt`, and `recurring`. The diagram's `OCR` should map to `receipt` for current code. |
| `ExpenseItem` | `quantity` is decimal (12,3), `unit_price` is nullable decimal (12,4), and `total_price` is nullable decimal (12,2). `category` is missing. |
| `RecurringExpense` | `amount` is decimal (12,2). `category` is missing. The frequency labels match conceptually, and persisted values are lowercase `weekly`, `monthly`, and `yearly`. |
| `SpendingAnalysis` | Missing `created_at`. `total_spending`, `average_spending`, `min_spending`, and `max_spending` are decimal (12,2). |
| `Visualisation` | The name displayed is `Visualization`; the Django class is `Visualisation`. `categories` is a JSON field with a list default. The API accepts a list of strings. `donut`, `bar`, and `line` match as choices. Django uses `CHART_TYPES` and stores a string. |
| `Category` | The displayed `isDefault` and `createdAt` names match Python. `createdAt` is a datetime. |
| `Challenge` and `ChallengeParticipant` | `Budget_Cap`, `Zero_Spend`, `Active`, `Failed`, and `Completed` match the stored values. Show `Challenge.max_budget` as nullable. The API requires a positive budget for `Budget_Cap`. `ChallengeParticipant.current_spent` really is floating-point. |
| Timestamp fields | Use datetime for `Expense.created_at/updated_at`, `ExpenseItem.created_at`, `RecurringExpense.created_at/updated_at`, `RecurringExpenseOccurrence.created_at`, `Category.createdAt`, `Visualisation.created_at/updated_at`, `SpendingAnalysis.created_at`, and `MonthlyReport.generated_at/sent_at`. `MonthlyReport.sent_at` is nullable. Challenge start/end/creation, participant join, expense date, schedule dates, occurrence due date, visualisation dates, and analysis period dates are date-only. |

Sources [models.py](be/api/models.py), [challenge_views.py](be/api/challenges/challenge_views.py), [challenge_serializers.py](be/api/challenges/challenge_serializers.py), [insights.py](be/api/insights.py), and [categorisation/links.py](be/api/categorisation/links.py).

## Robustness diagrams

### Names shared across the diagrams

| Diagram label | Exact code boundary or controller |
|---|---|
| `ExpenseList` | `ExpenseListPage` |
| `ExpenseDetails` | `ExpenseDetailsPage`, with a separate constructor for displaying a recurring schedule |
| `EditExpenseForm` | `EditExpensePage` uses `ExpenseForm`. Schedule editing uses `EditRecurringExpensePage` with the same shared form. |
| `CreateManualExpenseForm` | `CreateExpensePage` uses `ExpenseForm`. Scanner fallback uses `CreateExpensePage.fromScanner`. |
| `ExpenseController` | Flutter `ExpenseService` calls Django `ExpenseViewSet`. Flutter `RecurringExpenseService` calls Django `RecurringExpenseViewSet`. Category summary and categorisation have their own flows. There is no class called `ExpenseController`. |
| `ReceiptInput`, `ReceiptCrop`, `ReceiptReview` | `ScanReceiptPage`, `ReceiptCropPage`, `ReviewReceiptPage` |
| `ReceiptController` | Flutter `ReceiptService` calls Django `ReceiptUploadView`, `ReceiptDraftView`, and `ReceiptSaveView`. There is no class called `ReceiptController`. |
| `Individual User`, `User` | The actor is an authenticated user. `User` corresponds to Django `auth.User`. The expense and receipt paths scope records to the authenticated user. |

### ViewExpenseList_Robustness.png

- The list uses **three requests**, for expenses, recurring schedules, and category summary. `ExpenseService` calls `GET /api/expenses/` through `ExpenseViewSet`. `RecurringExpenseService` calls `GET /api/recurring-expenses/` through `RecurringExpenseViewSet`. `CategoryStore.load()` calls the summary endpoint through `ExpenseCategoryController`. The diagram shows all three behind one controller.
- `ExpenseViewSet.get_queryset()` prefetches `ExpenseItem` for the expense list and the serializer returns those items. Include `ExpenseItem` if the robustness diagram shows all entities read by the list request.
- The display name comes from saved user data via `AuthService` in Flutter. Django uses the authenticated user for ownership filtering.

Sources [expense_list_page.dart](personal_budget_tracking_app/lib/features/expense_input/presentation/pages/expense_list_page.dart), [views.py](be/api/views.py), [recurring_views.py](be/api/recurring_views.py), and [categorisation/views.py](be/api/categorisation/views.py).

### ViewExpense_Robustness.png

- For an existing expense, `ExpenseListPage` fetches the expense and its items before opening `ExpenseDetailsPage`. The details page can make its own expense requests for refresh or categorisation polling. Show list-to-details navigation as well as requests from the details boundary.
- Opening a recurring entry passes an already loaded `RecurringExpenseRecord` into `ExpenseDetailsPage.recurring`. The regular expense detail endpoint does not fetch a schedule or its occurrence. A recurring schedule has no expense-item list of its own.
- The diagram's `ExpenseItem` relationship matches the ordinary expense detail path. Split the regular and recurring paths if you want to show which entities each request actually reads.

Sources [expense_list_page.dart](personal_budget_tracking_app/lib/features/expense_input/presentation/pages/expense_list_page.dart), [expense_details_page.dart](personal_budget_tracking_app/lib/features/expense_input/presentation/pages/expense_details_page.dart), and [views.py](be/api/views.py).

### UpdateExpense_Robustness.png

- The ordinary expense path opens `EditExpensePage` from `ExpenseDetailsPage` and submits `PUT /api/expenses/<id>/`. `ExpenseSerializer.update` can add, edit, or remove items. Flutter omits the `recurring` field, so the ordinary editor does not convert an expense to or from a schedule. The backend serializer also has a compatibility path for direct API requests that explicitly change the flag.
- A recurring schedule opens `EditRecurringExpensePage`, which returns values to `ExpenseDetailsPage`. The details page submits `PATCH /api/recurring-expenses/<id>/` via `RecurringExpenseService`. This path edits the schedule without changing previously generated expenses or their items.
- The list refreshes when control returns to it. Update initiation happens from details and its editor.
- For an implementation-wide flow on this branch, add the challenge evaluation after a regular expense update. The callback can consult challenge categories and update challenge participation based on the saved expense.

Sources [expense_details_page.dart](personal_budget_tracking_app/lib/features/expense_input/presentation/pages/expense_details_page.dart), [edit_expense_page.dart](personal_budget_tracking_app/lib/features/expense_input/presentation/pages/edit_expense_page.dart), [expense_service.dart](personal_budget_tracking_app/lib/features/expense_input/data/expense_service.dart), [views.py](be/api/views.py), and [challenge_service.py](be/api/challenges/challenge_service.py).

### DeleteExpense_Robustness.png

- Add `DeleteExpenseDialog`. The user opens a row from the list, starts deletion in `ExpenseDetailsPage`, confirms in the dialog, then returns to the list.
- Regular expense deletion uses `DELETE /api/expenses/<id>/`. Schedule deletion uses `DELETE /api/recurring-expenses/<id>/`. Show the two service/controller branches.
- The ER cascades affect additional entities. Deleting an expense removes its items, its linked receipt row if present, and its occurrence if present. Deleting a schedule removes its occurrence rows. Previously recorded expenses remain after schedule deletion.

Sources [expense_details_page.dart](personal_budget_tracking_app/lib/features/expense_input/presentation/pages/expense_details_page.dart) and [models.py](be/api/models.py).

### CreateExpense_Robustness.png

- The entry boundary is `ExpenseListPage`, which opens `CreateExpensePage` from **Add manually**. On a regular save the list refreshes and opens the returned expense in `ExpenseDetailsPage`. The details page is a post-save boundary.
- With recurring off, `POST /api/expenses/` creates an `Expense` and any supplied `ExpenseItem` rows. With recurring on, the form calls `POST /api/recurring-expenses/`, creates a schedule only, and returns to the list. That branch hides items and does not immediately open an expense detail.
- A separate due-expense workflow creates `Expense` and `RecurringExpenseOccurrence` rows later. If the diagram follows recurring expenses through generation, show this as a separate step.
- Include `CategoryController` for automatic categorisation. A new expense triggers it through a post-save signal, and schedule creation triggers its schedule categorisation via `RecurringExpenseViewSet`. Regular expense creation also schedules challenge evaluation on this branch.

Sources [create_expense_page.dart](personal_budget_tracking_app/lib/features/expense_input/presentation/pages/create_expense_page.dart), [expense_list_page.dart](personal_budget_tracking_app/lib/features/expense_input/presentation/pages/expense_list_page.dart), [categorisation/signals.py](be/api/categorisation/signals.py), [recurring_views.py](be/api/recurring_views.py), [recurring.py](be/api/recurring.py), and [views.py](be/api/views.py).

### CaptureUploadReceipt_Robustness.png

- The implemented order is `ExpenseListPage → ScanReceiptPage → ReceiptCropPage → ScanReceiptPage → ReceiptService → ReceiptUploadView → ReviewReceiptPage`. Cropping is local and happens before the first receipt upload. The diagram connects crop and list to the receipt controller as if both submit requests.
- Upload creates a `Receipt` draft and runs OCR and extraction. Add the `Receipt` entity and the extraction dependency. `ReceiptDraftView` retries processing or discards the draft. A failed extraction can open `CreateExpensePage.fromScanner`; with a draft ID, this uses the same receipt save endpoint as review. Without a draft ID the fallback creates an ordinary expense via `ExpenseService`.
- Approval calls `ReceiptSaveView` through `ReceiptService`. It creates an `Expense` and `ExpenseItem` rows, links the draft to the expense, and marks it saved. The app opens `ExpenseDetailsPage` before returning to the list. Both `ExpenseItem` and the post-save details boundary are missing.
- The arrow to `ExpenseCategoryController` does not represent the receipt save path. That controller provides the list's category summary. Automatic categorisation of the new expense runs through `CategoryController` after the expense is saved.
- Remove `RecurringExpense` from the receipt capture and save flow. Review and scanner fallback do not offer the recurring selector, and their save payloads do not set it.

Sources [scan_receipt_page.dart](personal_budget_tracking_app/lib/features/expense_input/presentation/pages/scan_receipt_page.dart), [review_receipt_page.dart](personal_budget_tracking_app/lib/features/expense_input/presentation/pages/review_receipt_page.dart), [receipt_views.py](be/api/receipt_views.py), [receipts/service.py](be/api/receipts/service.py), and [categorisation/signals.py](be/api/categorisation/signals.py).
