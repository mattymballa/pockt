-- =====================================================================
-- POCKT Database Schema  (MySQL 8.0.16+)
-- Based on: POCKT Phase 1 & 2 Planning (Data Models, Conditions, Screens)
--           + the User-Flow Diagram
--
-- WARNING: the next line DELETES the old `pockt` database and rebuilds it.
-- That is fine during development. Remove it once real data exists.
-- =====================================================================
DROP DATABASE IF EXISTS pockt;

CREATE DATABASE pockt
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE pockt;

-- ---------------------------------------------------------------------
-- 1. USERS  (Sign up, Login, Profile and Settings)
--    IDs are UUIDs (CHAR(36)) as stated in the Data Models section.
-- ---------------------------------------------------------------------
CREATE TABLE users (
  user_id       CHAR(36)     NOT NULL DEFAULT (UUID()),
  name          VARCHAR(100) NOT NULL,
  email         VARCHAR(150) NOT NULL,
  password_hash VARCHAR(255) NOT NULL,          -- hashed by backend, NEVER plain text
  created_at    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (user_id),
  UNIQUE KEY uq_users_email (email)              -- "email must not be already registered"
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 2. USER SESSIONS  (login token + expiry after X days of inactivity)
--    If the backend uses stateless JWT, this table can stay unused.
-- ---------------------------------------------------------------------
CREATE TABLE user_sessions (
  session_id     CHAR(36)  NOT NULL DEFAULT (UUID()),
  user_id        CHAR(36)  NOT NULL,
  token_hash     CHAR(64)  NOT NULL,             -- store a hash of the token, not the token
  created_at     DATETIME  NOT NULL DEFAULT CURRENT_TIMESTAMP,
  last_active_at DATETIME  NOT NULL DEFAULT CURRENT_TIMESTAMP,
  expires_at     DATETIME  NOT NULL,
  PRIMARY KEY (session_id),
  UNIQUE KEY uq_sessions_token (token_hash),
  CONSTRAINT fk_sessions_user FOREIGN KEY (user_id)
    REFERENCES users(user_id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 3. ALLOWANCES  (Allowance Setup / Edit Allowance)
-- ---------------------------------------------------------------------
CREATE TABLE allowances (
  allowance_id    CHAR(36)      NOT NULL DEFAULT (UUID()),
  user_id         CHAR(36)      NOT NULL,
  total_allowance DECIMAL(10,2) NOT NULL,
  period          ENUM('Daily','Weekly','Biweekly','Monthly') NULL,
  start_date      DATE          NOT NULL,
  end_date        DATE          NOT NULL,        -- next allowance date
  created_at      DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (allowance_id),
  -- Rules: allowance > 0, capped at Php 999,999, end date after start date
  CONSTRAINT chk_allowance_amount CHECK (total_allowance > 0 AND total_allowance <= 999999),
  CONSTRAINT chk_allowance_dates  CHECK (end_date >= start_date),
  CONSTRAINT fk_allowances_user FOREIGN KEY (user_id)
    REFERENCES users(user_id) ON DELETE CASCADE,
  INDEX idx_allowances_user_dates (user_id, start_date, end_date)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 4. EXPENSES  (Add Expense / Daily Spending Limit screen)
-- ---------------------------------------------------------------------
CREATE TABLE expenses (
  expense_id        CHAR(36)      NOT NULL DEFAULT (UUID()),
  user_id           CHAR(36)      NOT NULL,
  amount            DECIMAL(10,2) NOT NULL,
  description       VARCHAR(255)  NOT NULL,
  category          VARCHAR(50)   NULL,          -- history screen shows "categories"
  expense_timestamp DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (expense_id),
  CONSTRAINT chk_expense_amount CHECK (amount > 0),
  CONSTRAINT fk_expenses_user FOREIGN KEY (user_id)
    REFERENCES users(user_id) ON DELETE CASCADE,
  INDEX idx_expenses_user_time (user_id, expense_timestamp)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 5. SAVINGS GOALS
-- ---------------------------------------------------------------------
CREATE TABLE savings_goals (
  goal_id         CHAR(36)      NOT NULL DEFAULT (UUID()),
  user_id         CHAR(36)      NOT NULL,        -- owner of the goal
  goal_name       VARCHAR(100)  NOT NULL,
  target_amount   DECIMAL(10,2) NOT NULL,
  current_balance DECIMAL(10,2) NOT NULL DEFAULT 0,
  deadline        DATE          NULL,
  is_completed    BOOLEAN       NOT NULL DEFAULT FALSE,
  created_at      DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (goal_id),
  CONSTRAINT chk_goal_target  CHECK (target_amount > 0),
  CONSTRAINT chk_goal_balance CHECK (current_balance >= 0),
  CONSTRAINT fk_goals_user FOREIGN KEY (user_id)
    REFERENCES users(user_id) ON DELETE CASCADE,
  UNIQUE KEY uq_goal_per_user (user_id, goal_name)   -- "duplicate records" warning
) ENGINE=InnoDB;

CREATE TABLE savings_contributions (
  contribution_id CHAR(36)      NOT NULL DEFAULT (UUID()),
  goal_id         CHAR(36)      NOT NULL,
  amount          DECIMAL(10,2) NOT NULL,
  contributed_at  DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (contribution_id),
  CONSTRAINT chk_contribution_amount CHECK (amount > 0),
  CONSTRAINT fk_contrib_goal FOREIGN KEY (goal_id)
    REFERENCES savings_goals(goal_id) ON DELETE CASCADE,
  INDEX idx_contrib_goal (goal_id, contributed_at)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 6. UTANG TRACKER
-- ---------------------------------------------------------------------
CREATE TABLE utang (
  utang_id            CHAR(36)      NOT NULL DEFAULT (UUID()),
  user_id             CHAR(36)      NOT NULL,
  person_name         VARCHAR(100)  NOT NULL,
  transaction_type    ENUM('Borrowed','Lent') NOT NULL,
  description         VARCHAR(255)  NULL,        -- "transaction details"
  total_amount        DECIMAL(10,2) NOT NULL,
  outstanding_balance DECIMAL(10,2) NOT NULL,
  due_date            DATE          NULL,
  -- Planning doc: Pending / Overdue / Paid. Flowchart also has "Partially Paid".
  status              ENUM('Pending','Partially Paid','Overdue','Paid') NOT NULL DEFAULT 'Pending',
  created_at          DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (utang_id),
  CONSTRAINT chk_utang_total    CHECK (total_amount > 0),
  CONSTRAINT chk_utang_balance  CHECK (outstanding_balance >= 0 AND outstanding_balance <= total_amount),
  CONSTRAINT fk_utang_user FOREIGN KEY (user_id)
    REFERENCES users(user_id) ON DELETE CASCADE,
  INDEX idx_utang_user_status (user_id, status),
  INDEX idx_utang_due (due_date)
) ENGINE=InnoDB;

CREATE TABLE utang_payments (
  payment_id CHAR(36)      NOT NULL DEFAULT (UUID()),
  utang_id   CHAR(36)      NOT NULL,
  amount     DECIMAL(10,2) NOT NULL,
  paid_at    DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (payment_id),
  CONSTRAINT chk_utang_payment_amount CHECK (amount > 0),
  CONSTRAINT fk_utang_payments FOREIGN KEY (utang_id)
    REFERENCES utang(utang_id) ON DELETE CASCADE,
  INDEX idx_utang_payments (utang_id, paid_at)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 7. SUBSCRIPTIONS
-- ---------------------------------------------------------------------
CREATE TABLE subscriptions (
  subscription_id   CHAR(36)      NOT NULL DEFAULT (UUID()),
  user_id           CHAR(36)      NOT NULL,
  subscription_name VARCHAR(100)  NOT NULL,
  payment_amount    DECIMAL(10,2) NOT NULL,
  billing_cycle     ENUM('Weekly','Monthly','Annually') NOT NULL,
  next_due_date     DATE          NOT NULL,
  is_paid           BOOLEAN       NOT NULL DEFAULT FALSE,  -- paid for the CURRENT cycle?
  is_active         BOOLEAN       NOT NULL DEFAULT TRUE,   -- FALSE = cancelled
  created_at        DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (subscription_id),
  CONSTRAINT chk_sub_amount CHECK (payment_amount > 0),
  CONSTRAINT fk_subs_user FOREIGN KEY (user_id)
    REFERENCES users(user_id) ON DELETE CASCADE,
  UNIQUE KEY uq_sub_per_user (user_id, subscription_name),  -- "duplicate records" warning
  INDEX idx_subs_due (user_id, is_active, next_due_date)
) ENGINE=InnoDB;

-- Needed so the Transaction History screen can show subscription payments.
CREATE TABLE subscription_payments (
  payment_id      CHAR(36)      NOT NULL DEFAULT (UUID()),
  subscription_id CHAR(36)      NOT NULL,
  amount          DECIMAL(10,2) NOT NULL,
  paid_at         DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (payment_id),
  CONSTRAINT chk_sub_payment_amount CHECK (amount > 0),
  CONSTRAINT fk_sub_payments FOREIGN KEY (subscription_id)
    REFERENCES subscriptions(subscription_id) ON DELETE CASCADE,
  INDEX idx_sub_payments (subscription_id, paid_at)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 8. NOTIFICATIONS  (spending warnings, savings done, utang + subscription reminders)
-- ---------------------------------------------------------------------
CREATE TABLE notifications (
  notification_id CHAR(36)     NOT NULL DEFAULT (UUID()),
  user_id         CHAR(36)     NOT NULL,
  type            ENUM('SPENDING_WARNING','SAVINGS_COMPLETED','UTANG_REMINDER',
                       'UTANG_SETTLED','SUBSCRIPTION_REMINDER') NOT NULL,
  message         VARCHAR(255) NOT NULL,
  remind_at       DATETIME     NULL,
  is_read         BOOLEAN      NOT NULL DEFAULT FALSE,
  created_at      DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (notification_id),
  CONSTRAINT fk_notif_user FOREIGN KEY (user_id)
    REFERENCES users(user_id) ON DELETE CASCADE,
  INDEX idx_notif_user (user_id, is_read, created_at)
) ENGINE=InnoDB;

-- =====================================================================
-- VIEWS (read-only helpers: the backend can SELECT from these directly)
-- =====================================================================

-- A. Daily Spending Limit  -> formula from the planning doc:
--    (Total Allowance - Total Expenses) / Days Remaining in Period
CREATE VIEW daily_limit_summary AS
SELECT
  a.user_id,
  a.allowance_id,
  a.total_allowance,

  COALESCE(e.total_expenses, 0) AS total_expenses,
  COALESCE(s.total_savings_contributions, 0) AS total_savings_contributions,

  a.total_allowance
    - COALESCE(e.total_expenses, 0)
    - COALESCE(s.total_savings_contributions, 0) AS remaining_allowance,

  GREATEST(DATEDIFF(a.end_date, CURDATE()) + 1, 1) AS days_remaining,

  ROUND(
    (
      a.total_allowance
      - COALESCE(e.total_expenses, 0)
      - COALESCE(s.total_savings_contributions, 0)
    ) / GREATEST(DATEDIFF(a.end_date, CURDATE()) + 1, 1),
    2
  ) AS daily_limit

FROM allowances a

LEFT JOIN (
  SELECT
    a2.allowance_id,
    SUM(e.amount) AS total_expenses
  FROM allowances a2
  LEFT JOIN expenses e
    ON e.user_id = a2.user_id
    AND e.expense_timestamp >= a2.start_date
    AND e.expense_timestamp < a2.end_date + INTERVAL 1 DAY
  GROUP BY a2.allowance_id
) e ON e.allowance_id = a.allowance_id

LEFT JOIN (
  SELECT
    a2.allowance_id,
    SUM(c.amount) AS total_savings_contributions
  FROM allowances a2
  JOIN savings_goals g
    ON g.user_id = a2.user_id
  JOIN savings_contributions c
    ON c.goal_id = g.goal_id
    AND c.contributed_at >= a2.start_date
    AND c.contributed_at < a2.end_date + INTERVAL 1 DAY
  GROUP BY a2.allowance_id
) s ON s.allowance_id = a.allowance_id

WHERE CURDATE() BETWEEN a.start_date AND a.end_date;

-- B. Dashboard overview (one row per user)
CREATE VIEW dashboard_summary AS
SELECT
  u.user_id,
  u.name,
  (SELECT COALESCE(SUM(g.current_balance), 0)
     FROM savings_goals g WHERE g.user_id = u.user_id)                       AS total_saved,
  (SELECT COALESCE(SUM(t.outstanding_balance), 0) FROM utang t
     WHERE t.user_id = u.user_id AND t.transaction_type = 'Borrowed'
       AND t.status <> 'Paid')                                               AS total_i_owe,
  (SELECT COALESCE(SUM(t.outstanding_balance), 0) FROM utang t
     WHERE t.user_id = u.user_id AND t.transaction_type = 'Lent'
       AND t.status <> 'Paid')                                               AS total_owed_to_me,
  (SELECT COALESCE(SUM(s.payment_amount), 0) FROM subscriptions s
     WHERE s.user_id = u.user_id AND s.is_active = TRUE AND s.is_paid = FALSE
       AND s.next_due_date <= CURDATE() + INTERVAL 7 DAY)                    AS subscriptions_due_7_days
FROM users u;

-- C. Transaction History (all records, by date)
--    Usage: SELECT * FROM transaction_history
--           WHERE user_id = '...' ORDER BY occurred_at DESC;
CREATE VIEW transaction_history AS
  SELECT e.user_id, 'EXPENSE' AS type, e.amount,
         e.description, e.category, e.expense_timestamp AS occurred_at
  FROM expenses e
  UNION ALL
  SELECT g.user_id, 'SAVINGS', c.amount,
         CONCAT('Saved to ', g.goal_name), 'Savings', c.contributed_at
  FROM savings_contributions c
  JOIN savings_goals g ON g.goal_id = c.goal_id
  UNION ALL
  SELECT t.user_id, IF(t.transaction_type = 'Borrowed', 'UTANG_BORROWED', 'UTANG_LENT'),
         t.total_amount, CONCAT(t.transaction_type, ': ', t.person_name), 'Utang', t.created_at
  FROM utang t
  UNION ALL
  SELECT t.user_id, 'UTANG_PAYMENT', p.amount,
         CONCAT('Payment: ', t.person_name), 'Utang', p.paid_at
  FROM utang_payments p
  JOIN utang t ON t.utang_id = p.utang_id
  UNION ALL
  SELECT s.user_id, 'SUBSCRIPTION_PAYMENT', sp.amount,
         CONCAT('Subscription: ', s.subscription_name), 'Subscription', sp.paid_at
  FROM subscription_payments sp
  JOIN subscriptions s ON s.subscription_id = sp.subscription_id;
