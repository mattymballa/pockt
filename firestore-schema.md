# POCKT Firestore Schema

Money is stored as integer centavos (PHP 150.00 = 15000). Dates are Firestore timestamps.
Everything lives under `users/{uid}` where `{uid}` is the Firebase Auth UID.

| Path | Fields |
|---|---|
| `users/{uid}` | name (string), email (string), createdAt, updatedAt |
| `users/{uid}/allowances/{id}` | totalAllowanceCentavos (int), period ("Daily"/"Weekly"/"Biweekly"/"Monthly"), startDate, endDate, createdAt, updatedAt? |
| `users/{uid}/expenses/{id}` | amountCentavos (int), description (string), category (string/null), expenseAt, createdAt, updatedAt? |
| `users/{uid}/savingsGoals/{id}` | goalName, targetAmountCentavos, currentBalanceCentavos, deadline (timestamp/null), isCompleted (bool), createdAt, updatedAt? |
| `users/{uid}/savingsGoals/{id}/contributions/{id}` | amountCentavos, contributedAt, createdAt |
| `users/{uid}/utang/{id}` | personName, transactionType ("Borrowed"/"Lent"), description (string/null), totalAmountCentavos, outstandingBalanceCentavos, dueDate (timestamp/null), status ("Pending"/"Partially Paid"/"Paid"), createdAt, updatedAt? |
| `users/{uid}/utang/{id}/payments/{id}` | amountCentavos, paidAt, createdAt |
| `users/{uid}/subscriptions/{id}` | subscriptionName, paymentAmountCentavos, billingCycle ("Weekly"/"Monthly"/"Annually"), nextDueDate, isPaid (bool), isActive (bool), createdAt, updatedAt? |
| `users/{uid}/subscriptions/{id}/payments/{id}` | amountCentavos, paidAt, createdAt |
| `users/{uid}/notifications/{id}` | type (SPENDING_WARNING / SAVINGS_COMPLETED / UTANG_REMINDER / UTANG_SETTLED / SUBSCRIPTION_REMINDER), message, remindAt (timestamp/null), isRead (bool), createdAt |

Composite indexes: see `firestore.indexes.json`.
