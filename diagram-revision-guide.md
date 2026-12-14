# Changes needed to match the ER and robustness diagrams to the code

Reviewed the seven supplied diagrams against the working tree of `Kateryna/Challenges-be` at commit `7488068`. This specification treats the current application behavior as the target. Where keeping an original diagram requirement would require a product or schema change, that option is called out separately. See the [difference audit](diagram-differences.md) for the comparison and the [class inventory](diagram-code-inventory.md) for exact schema details and API routes.

## Current receipt design after the implementation change

The audit below describes the earlier receipt lifecycle. The agreed design now keeps only `Expense` and `ExpenseItem` when the user approves a scan. The application no longer stores a `Receipt` row, OCR text, or the uploaded image. Migration `0011_remove_receipt` drops the receipt table. Leave `Receipt` and its relationships out of the ER diagram.

Deploy the backend and updated Flutter app together. The old app expects a draft ID, which the scanner no longer returns. The migration removes database rows. If another installation retained legacy uploaded images, clean up its receipt storage separately.

For `CaptureUploadReceipt`, show `ExpenseListPage → ScanReceiptPage → ReceiptCropPage → ScanReceiptPage`. The scanner calls `ReceiptService → ReceiptUploadView` at `POST /api/receipts/upload/`. Tesseract reads the image and returns text through process streams. The extraction service returns structured review fields without a draft ID. Show retry as another upload of the image. Cancel closes the flow locally. The successful scan opens `ReviewReceiptPage`. Approval or manual receipt fallback calls `ExpenseService → ReceiptExpenseCreateView` at `POST /api/expenses/from-receipt/`, creates an expense and items, then opens `ExpenseDetailsPage`. Keep recurring schedules out of this diagram.

## Current recurring occurrence relationship

Migration `0012_unlink_recurring_occurrence_expense` removes the link from `RecurringExpenseOccurrence` to `Expense`. Keep only the many-to-one relationship from occurrence to `RecurringExpense` in the ER diagram. Each occurrence belongs to exactly one schedule, each schedule has zero or more occurrences, and `(recurring_expense_id, due_date)` remains unique. The generator records the occurrence and creates the expense in the same transaction. Deleting the generated expense leaves the due date marked as processed. Change or stop recurrence from the schedule, where the Flutter app already manages it.

## 1. Earlier diagram audit

| Diagram | Does it make sense as a use-case diagram? | Required revision |
|---|---|---|
| ERModel | The main domain entities are recognizable. Several lines mix stored associations with how the application calculates or looks up data. | Revise the entities, field types, and persisted relationships. |
| ViewExpenseList | Yes. It captures the user opening an expense list. | Keep that flow and split or annotate the three controller responsibilities. Add the expense-item read if the diagram accounts for all entities touched. |
| ViewExpense | Yes. List and details form a valid view flow. | Show what happens when the user selects an ordinary expense versus a recurring schedule. |
| UpdateExpense | Partly. It shows the right screens for an ordinary edit, but one edit form and one controller imply that expense rows and recurring schedules use the same path. | Branch by record type. Put the list at the entry and refresh points. |
| DeleteExpense | Yes, at a high level. It omits the confirmation and the effects of the two delete operations. | Add the confirmation boundary, separate the delete handlers, and annotate cascade behavior. |
| CreateExpense | Partly. It represents ordinary creation reasonably well, but places details as a parallel entry and conflates saving a schedule with saving an expense. | Start at the list. Split the save outcomes and show details only after ordinary creation. |
| CaptureUploadReceipt | The boundaries represent useful screens, but the connections imply the wrong order and persistence behavior. | Redraw the crop, upload, review/fallback, and save stages. Add the receipt draft and expense items. |

For the revised robustness diagrams, keep the actor on the UI side. Use a boundary for each screen or confirmation the user interacts with, a control for each distinct request or workflow, and an entity for the domain state the control reads or changes. Mark authentication as a precondition or ownership filter. Add a `User` entity connection where the flow actually reads or changes user data, or where the connection is explicitly labeled as use of authenticated identity. Label actions such as “load”, “submit”, “confirm”, “return”, and “refresh”. If the robustness layout is meant to show collaborations only, put ordered screen transitions in a numbered note or a small companion sequence diagram. The diagrams can keep conceptual names if each name maps unambiguously to the implementation. For a strict class-name submission, use the code names below.

## 2. ER diagram revisions

### Add the receipt lifecycle and complete the recurring links

- Add `Receipt` with `id`, `user_id`, nullable unique `expense_id`, `image`, `ocr_text`, `extracted_data`, `status`, `processing_error`, `created_at`, and `updated_at`. Each receipt belongs to exactly one user. A user can have zero or more receipts. An expense can have zero or one receipt, and a receipt can have zero or one expense. Upload creates the draft. Saving links the draft to the expense. Deleting a linked expense cascades to the receipt row in Django.
- Add the required unique `expense_id` on `RecurringExpenseOccurrence`. Each occurrence refers to exactly one expense, and any expense has zero or one occurrence. Keep the required schedule reference. Each schedule can have zero or more occurrences. Add the unique constraint on `(recurring_expense_id, due_date)`.
- Keep `ExpenseItem.expense_id` required. An expense can have zero or more items. Deleting an expense removes its items. A schedule deletion removes its occurrence rows, and recorded expenses remain.

### Separate physical relationships from lookups and calculations

- Draw `Expense.category`, `ExpenseItem.category`, and `RecurringExpense.category` as non-nullable strings that permit a blank value. Remove the category arrows as physical foreign keys. A separate logical diagram can show a dotted name lookup qualified by user. Keep `Category.user_id` and the real `ChallengeCategory.category_id` relationship.
- Remove the stored `SpendingAnalysis → Expense` edge. A spending-analysis request reads zero or more expenses selected by the authenticated user, date interval, and optional category filters. The current endpoint calculates its response on demand. The Django `SpendingAnalysis` model exists and has a required `user_id`, but the endpoint does not save a model row for each response.
- Remove the stored `SpendingAnalysis → Visualisation` edge. A `Visualisation` row belongs to a user and stores chart configuration. The application renders the chart using spending data. Represent that as a behavioral dependency if you want to show it.
- Keep `Challenge → ChallengeParticipant`, `User → ChallengeParticipant`, `Challenge → ChallengeCategory`, and `Category → ChallengeCategory`. Each link row requires both parents. Each parent can have zero or more link rows. Enforce uniqueness per challenge/user and per challenge/category. In the current join flow, the API links categories owned by the joining user to the challenge, and scoring filters those links by category owner. Do not draw a direct `ChallengeParticipant → Category` foreign key.
- Keep ownership links from `User` to `Expense`, `RecurringExpense`, `Category`, `Challenge` via `organiser_id`, `SpendingAnalysis`, `Visualisation`, and `MonthlyReport`. Every child row has exactly one owner, with zero or more child rows per user.

### Correct fields, enum values, defaults, and constraints

| Entity or enum | Exact change |
|---|---|
| `User` | Use Django `auth.User`. Remove `age`, `gender`, `nationality`, and the custom `role` attribute. Include `id`, `username`, `email`, `password` (stored hash), `first_name`, `last_name`, nullable `last_login`, `date_joined`, `is_active`, `is_staff`, and `is_superuser`. Show the `groups` and `user_permissions` associations if auth is in scope. Organiser access uses the `Organiser` group and object ownership when relevant. Remove `UserRole` as a stored enum. |
| `Expense` | Use date-only `date`, decimal(12,2) `amount`, `category` string, and boolean `recurring` default false. Use string source choices `manual`, `receipt`, `recurring`. Receipt processing uses OCR, but the source written by current code is `receipt`. |
| `ExpenseItem` | Use decimal(12,3) `quantity` default 1, nullable decimal(12,4) `unit_price`, and nullable decimal(12,2) `total_price`. Add the `category` string. Keep `detail` and `is_summary`. |
| `RecurringExpense` | Use decimal(12,2) `amount` and add the `category` string. Show the stored frequency values `weekly`, `monthly`, and `yearly`. |
| `Receipt.Status` | Add `uploaded`, `processed`, `failed`, and `saved`. `extracted_data` is JSON with an empty-object default. |
| `SpendingAnalysis` | Use decimal(12,2) for `total_spending`, `average_spending`, `min_spending`, and `max_spending`. Add `created_at`. Keep `top_category` and `spending_trend` as strings in the stored model. The live analysis response has a separate shape, including category/daily totals and a structured trend. |
| `Visualisation` | Use this spelling for the class. Store `chart_type` as a string with `donut`, `bar`, and `line` choices. The `categories` DB field is JSON with a list default. The API validates a list of strings. |
| `Category` | Keep `isDefault` and `createdAt` with their exact case. Add case-insensitive name uniqueness per user and a conditional unique constraint allowing at most one default category per user. |
| `Challenge` | `challenge_type` stores `Budget_Cap` and `Zero_Spend`. `max_budget` is nullable in the schema. The API requires a positive value for a budget-cap challenge. Keep `max_strikes` as an integer defaulting to 2. |
| `ChallengeParticipant` | Keep `Active`, `Failed`, and `Completed` as stored status values and `current_spent` as a floating-point field. Score and rank are calculated at runtime. |
| `MonthlyReport` | Show unique `(user_id, year, month)`, boolean `email_sent`, and nullable datetime `sent_at`. |
| Keys and time types | Include one `id` primary key on each application model and show the actual FK columns for a physical ERD. Use datetime for timestamps such as `created_at`, `updated_at`, `createdAt`, `generated_at`, and `sent_at`. Use date-only for expense dates, schedule start/due dates, challenge start/end/creation dates, participant join dates, chart date ranges, and analysis period dates. |

Add `EmailVerification`, `PasswordResetCode`, and `MonthlyReportEmailSchedule`, each with a required unique `user_id`. Each user can have zero or one row of each kind. Include their exact fields from the [class inventory](diagram-code-inventory.md). A physical database-wide ERD also needs Django's `Group`, `Permission`, `ContentType`, token, join tables, and framework infrastructure. If your marking rubric is for a domain ERD, identify framework tables in a scope note and detail the application-owned entities in the diagram.

Sources [models.py](be/api/models.py), [insights.py](be/api/insights.py), [challenge_views.py](be/api/challenges/challenge_views.py), [challenge_serializers.py](be/api/challenges/challenge_serializers.py), and [categorisation/links.py](be/api/categorisation/links.py).

## 3. What to draw for each robustness diagram

### ViewExpenseList

1. Keep **Individual User → ExpenseListPage**. From the list, show three reads. `ExpenseService → ExpenseViewSet` uses `GET /api/expenses/` for the user's expenses and prefetched items. `RecurringExpenseService → RecurringExpenseViewSet` uses `GET /api/recurring-expenses/` for schedules. `CategoryStore → CategoryService → ExpenseCategoryController` uses `GET /api/categories/summary/` for categories and totals.
2. Connect `ExpenseViewSet` to `Expense` and `ExpenseItem`, `RecurringExpenseViewSet` to `RecurringExpense`, and `ExpenseCategoryController` to `Category` and the expenses it aggregates. Label owner filtering on the controls. The name rendered in the header comes from cached user data through `AuthService`.
3. If you keep one conceptual “Load expenses” control, attach a note naming these three handlers. That is a valid use-case abstraction and preserves the implementation mapping.

### ViewExpense

1. Start at `ExpenseListPage` with “select expense”. For an existing ordinary expense, the list calls `ExpenseService → ExpenseViewSet` with `GET /api/expenses/<id>/`. The control reads the expense and items for the owner. The list opens `ExpenseDetailsPage` with the returned record.
2. For a recurring row, the initial details screen uses the `RecurringExpenseRecord` already loaded by the list. Use `ExpenseDetailsPage.recurring` to name this boundary variant. Do not route that initial open through ordinary expense retrieval.
3. You can show the user opening or interacting with details as a separate boundary association. Label details-to-control calls with their actual purpose, such as refresh or categorisation polling. The initial fetch and later refresh are distinct.

### UpdateExpense

1. Draw “choose Edit” from `ExpenseDetailsPage`. For an ordinary expense, the app reloads the record and opens `EditExpensePage`, which uses `ExpenseForm`. Saving submits `PUT /api/expenses/<id>/` through `ExpenseService → ExpenseViewSet → ExpenseSerializer`, updating the expense and any added, changed, or removed items. The ordinary form omits recurrence from the save payload.
2. In a separate branch, recurring details fetch the schedule and open `EditRecurringExpensePage`. That form returns edited values to `ExpenseDetailsPage`, which submits `PATCH /api/recurring-expenses/<id>/` through `RecurringExpenseService → RecurringExpenseViewSet`. A schedule edit does not edit past expense rows or line items.
3. Show the saved result returning to details and the list refreshing on return. The list is the launch and refresh boundary. For a strict branch match, show the regular expense API's post-commit challenge evaluation as a separate control action. Keep it separate from the recurring update branch.

### DeleteExpense

1. Draw “select row” from `ExpenseListPage`, “choose Delete” from `ExpenseDetailsPage`, and “confirm/cancel” on `DeleteExpenseDialog`. Cancel ends the action without sending a delete request.
2. Once confirmed, branch to `ExpenseService → ExpenseViewSet` using `DELETE /api/expenses/<id>/`, or to `RecurringExpenseService → RecurringExpenseViewSet` using `DELETE /api/recurring-expenses/<id>/`. The app returns to the list on success.
3. Annotate the cascade from an expense to its items and any receipt or occurrence. Schedule deletion cascades to occurrences and preserves expenses that were already recorded.

### CreateExpense

1. Move the start to `ExpenseListPage` with “Add manually”. Open `CreateExpensePage` using `ExpenseForm`. Keep the recurring toggle here. The same form may be used on other screens with different settings, so do not infer that every form has the toggle.
2. Branch on the toggle. Ordinary save calls `ExpenseService → ExpenseViewSet` at `POST /api/expenses/`, creating an `Expense` and optional `ExpenseItem` rows. The list refreshes and opens the returned expense in `ExpenseDetailsPage`.
3. Recurring save calls `RecurringExpenseService → RecurringExpenseViewSet` at `POST /api/recurring-expenses/`. That creates a schedule only, returns to the list, and shows confirmation. A separate due-generation workflow writes an expense and occurrence later. Draw it separately if recurring creation needs an end-to-end view.
4. For behaviour after save, link ordinary categorisation to the expense post-save signal and recurring categorisation to schedule creation. Both call `CategoryController` after commit. Regular expense creation also schedules challenge evaluation on this branch.

### CaptureUploadReceipt

The user's **Save expense** action saves the expense and items. There is no separate receipt-library screen in this flow. Django still persists a `Receipt` draft at upload and retains the linked receipt row after approval. Keep `Receipt` in an ER diagram of the current code. If the agreed requirement is to keep only the expense and items, show the transient scan in the robustness diagram and remove long-term receipt persistence from the implementation before dropping the entity from the physical ERD.

1. Start at `ExpenseListPage`, open `ScanReceiptPage`, and choose camera or gallery. Open `ReceiptCropPage` and return the selected image to the scanner. The crop boundary edits the image locally. It does not submit a request to Django.
2. Once crop is confirmed, show `ScanReceiptPage → ReceiptService → ReceiptUploadView` at `POST /api/receipts/upload/`. The handler creates a `Receipt` draft and calls receipt processing to run OCR and extract structured fields. At this stage no expense, items, or schedule are created.
3. For successful extraction, open `ReviewReceiptPage`. For failure, show retry through `ReceiptDraftView`, manual fallback through `CreateExpensePage.fromScanner`, and the option to discard an existing draft. Retry and discard use `POST` and `DELETE` respectively on `/api/receipts/<id>/`.
4. Approval or manual fallback with a draft calls `ReceiptService → ReceiptSaveView` at `POST /api/receipts/<id>/save/`. The handler creates the expense and items, links the receipt, and marks it saved. A fallback without a draft submits an ordinary expense. Both are followed by `ExpenseDetailsPage` and a list refresh. Neither receipt review nor scanner fallback creates a recurring schedule.
5. Remove the direct receipt-to-`ExpenseCategoryController` connection. The category summary controller participates when the list refreshes. If the receipt diagram includes categorisation, draw a post-save control action to `CategoryController` through the expense signal.

Sources [expense_list_page.dart](personal_budget_tracking_app/lib/features/expense_input/presentation/pages/expense_list_page.dart), [expense_details_page.dart](personal_budget_tracking_app/lib/features/expense_input/presentation/pages/expense_details_page.dart), [create_expense_page.dart](personal_budget_tracking_app/lib/features/expense_input/presentation/pages/create_expense_page.dart), [edit_expense_page.dart](personal_budget_tracking_app/lib/features/expense_input/presentation/pages/edit_expense_page.dart), [scan_receipt_page.dart](personal_budget_tracking_app/lib/features/expense_input/presentation/pages/scan_receipt_page.dart), [receipt_views.py](be/api/receipt_views.py), [categorisation/signals.py](be/api/categorisation/signals.py), and [recurring.py](be/api/recurring.py).

## 4. When a code change is actually required

### If the current behavior is the intended design

The diagram revisions above are sufficient for parity. Renaming production classes, adding columns, merging controllers, or changing endpoint behavior just to keep the original drawing would change a working contract. Keep code names as diagram labels or document each conceptual label's implementation.

There is one separate, verified integration defect relevant to the create/update diagrams. A local, in-memory check showed that `evaluate_expense_for_challenges` fails when a matching expense item reaches its amount lookup. The helper uses `ExpenseItem.amount`, while the model uses `total_price` and can store a null total. Before claiming that this path works end to end, update the helper to use the established line-total rules, define what should happen for missing amounts, and verify a matching categorized item reaches the challenge calculation. Also verify the same expense is counted only once when creation, later categorisation, and editing all trigger evaluation. The current implementation adds the matched amount on each qualifying call. These are code behavior checks, separate from the diagram naming differences. [challenge_service.py](be/api/challenges/challenge_service.py), [models.py](be/api/models.py), [views.py](be/api/views.py), and [categorisation/links.py](be/api/categorisation/links.py).

### If the original ER diagram describes an agreed requirement

- **Real category relationships.** If the team requires category IDs and foreign-key enforcement, add nullable FKs in a staged schema change. Backfill by user and case-insensitive category name, define how blank and unmatched legacy values map, and update category assignment, rename/delete, expense filtering, schedules, insights, and challenge matching. Preserve the client-facing name contract until the Flutter callers are updated. Verify the backfill before dropping any old columns.
- **Persisted analysis and chart associations.** If the team requires historical analysis-to-expense membership or a chart-to-analysis link, specify whether each saved analysis is a snapshot, how empty periods work, and what happens when source expenses are edited or deleted. Then add the chosen foreign key or junction table, persist analyses through a deliberate API path, and update the code and diagrams together.
- **Role and profile attributes.** If age, gender, nationality, or a single role are required features, define the fields and permissions explicitly. A profile model can hold additional attributes without replacing Django's user table. If introducing a role field, define how it maps to existing admin and organiser permissions and migrate existing accounts before switching checks.
- **Receipt or scheduling behavior.** If product requirements change the receipt or recurrence workflows, update the API, Flutter entry points, persistence rules, and tests at the same time. The current product rule makes recurring selection available only when adding manually. Keep it out of scanner and edit flows.

## 5. Final review checklist

- Check the ER diagram in both directions. Each drawn FK exists in Django, and every in-scope Django FK has a diagram edge with the correct cardinality and optionality.
- Check every field and enum label against the model inventory. Distinguish string choices, database fields, and values calculated for API responses.
- Walk each robustness diagram from the actor, through the visible UI and the relevant controller, to the actual entity changes. Check the return path and branch conditions.
- Walk ordinary and recurring create/update/delete separately. For receipts, check cancel before upload, failed extraction with retry, manual fallback, successful approval, and draft discard.
- If the diagrams are meant to represent the whole application, add separate robustness diagrams for the challenge and other feature use cases. The six submitted robustness diagrams cover expense and receipt flows.
