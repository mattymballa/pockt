-- =====================================================================
-- FAKE TEST DATA ONLY. Run AFTER schema.sql. Never use for real users.
-- =====================================================================
USE pockt;

SET @u1 = UUID();
SET @u2 = UUID();
SET @goal = UUID();
SET @utang1 = UUID();
SET @utang2 = UUID();
SET @sub1 = UUID();

INSERT INTO users (user_id, name, email, password_hash) VALUES
  (@u1, 'Test Student', 'test@example.com', 'FAKE_HASH_FOR_TESTING'),
  (@u2, 'Second User',  'second@example.com', 'FAKE_HASH_FOR_TESTING');

-- Allowance: started 2 days ago, ends in 4 days (so the daily-limit view returns a row)
INSERT INTO allowances (user_id, total_allowance, period, start_date, end_date)
VALUES (@u1, 1500.00, 'Weekly', CURDATE() - INTERVAL 2 DAY, CURDATE() + INTERVAL 4 DAY);

INSERT INTO expenses (user_id, amount, description, category) VALUES
  (@u1, 85.00, 'Lunch',     'Food'),
  (@u1, 20.00, 'Jeep fare', 'Transport');

-- Savings (backend normally updates current_balance; done by hand here)
INSERT INTO savings_goals (goal_id, user_id, goal_name, target_amount, current_balance, deadline)
VALUES (@goal, @u1, 'New phone', 10000.00, 500.00, CURDATE() + INTERVAL 90 DAY);
INSERT INTO savings_contributions (goal_id, user_id, amount) VALUES (@goal, @u1, 500.00);

-- Utang: one borrowed (partially paid) and one lent
INSERT INTO utang (utang_id, user_id, person_name, transaction_type, description,
                   total_amount, outstanding_balance, due_date, status)
VALUES (@utang1, @u1, 'Juan', 'Borrowed', 'Lunch money', 300.00, 200.00,
        CURDATE() + INTERVAL 7 DAY, 'Partially Paid'),
       (@utang2, @u1, 'Maria', 'Lent', 'School project', 150.00, 150.00,
        CURDATE() + INTERVAL 3 DAY, 'Pending');
INSERT INTO utang_payments (utang_id, amount) VALUES (@utang1, 100.00);

-- Subscription
INSERT INTO subscriptions (subscription_id, user_id, subscription_name, payment_amount,
                           billing_cycle, next_due_date)
VALUES (@sub1, @u1, 'Spotify', 129.00, 'Monthly', CURDATE() + INTERVAL 3 DAY);

INSERT INTO notifications (user_id, type, message, remind_at) VALUES
  (@u1, 'SUBSCRIPTION_REMINDER', 'Spotify is due in 3 days', NOW()),
  (@u1, 'UTANG_REMINDER', 'Maria owes you P150, due in 3 days', NOW());

-- =====================================================================
-- TEST QUERIES: run these one at a time and check the results
-- =====================================================================

-- 1. Daily limit: expect remaining 1395.00, days_remaining 5, daily_limit 279.00
SELECT * FROM daily_limit_summary;

-- 2. Dashboard: expect total_saved 500, total_i_owe 200, total_owed_to_me 150, subs due 129
SELECT * FROM dashboard_summary WHERE name = 'Test Student';

-- 3. Transaction history: expect 6 rows (2 expenses, 1 saving, 2 utang records, 1 utang payment)
SELECT * FROM transaction_history ORDER BY occurred_at DESC;

-- 4. Notifications
SELECT * FROM notifications WHERE is_read = FALSE;

-- ---------- CRUD practice (Create / Read / Update / Delete) ----------
-- UPDATE: edit an expense
UPDATE expenses SET amount = 90.00 WHERE description = 'Lunch';
-- UPDATE: mark notifications as read
UPDATE notifications SET is_read = TRUE WHERE type = 'SUBSCRIPTION_REMINDER';
-- DELETE: remove an expense
DELETE FROM expenses WHERE description = 'Jeep fare';

-- ---------- Rules check: each of these SHOULD FAIL with an error ----------
-- (remove the leading -- from ONE line at a time, run it, expect an error)
-- INSERT INTO expenses (user_id, amount, description) VALUES (@u1, -5, 'bad');          -- amount must be > 0
-- INSERT INTO users (name, email, password_hash) VALUES ('X','test@example.com','h');  -- duplicate email
-- UPDATE utang SET outstanding_balance = 999 WHERE person_name = 'Juan';                -- more than total_amount
