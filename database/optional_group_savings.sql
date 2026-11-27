-- =====================================================================
-- OPTIONAL: Collaborative / Group Savings  (marked "new (tentative)" by Chloe)
-- Run this ONLY if the group confirms the feature. Run AFTER schema.sql.
-- Personal goals keep working as before.
-- =====================================================================
USE pockt;

ALTER TABLE savings_goals
  ADD COLUMN is_shared BOOLEAN NOT NULL DEFAULT FALSE AFTER is_completed;

CREATE TABLE savings_goal_members (
  goal_id   CHAR(36) NOT NULL,
  user_id   CHAR(36) NOT NULL,
  role      ENUM('Owner','Member')      NOT NULL DEFAULT 'Member',
  status    ENUM('Invited','Joined')    NOT NULL DEFAULT 'Invited',
  joined_at DATETIME NULL,
  PRIMARY KEY (goal_id, user_id),
  CONSTRAINT fk_members_goal FOREIGN KEY (goal_id)
    REFERENCES savings_goals(goal_id) ON DELETE CASCADE,
  CONSTRAINT fk_members_user FOREIGN KEY (user_id)
    REFERENCES users(user_id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- Per-member totals for the "Group Savings Details" screen
CREATE VIEW group_savings_progress AS
SELECT m.goal_id, m.user_id, u.name,
       COALESCE(SUM(c.amount), 0) AS member_total
FROM savings_goal_members m
JOIN users u ON u.user_id = m.user_id
LEFT JOIN savings_contributions c
  ON c.goal_id = m.goal_id AND c.user_id = m.user_id
WHERE m.status = 'Joined'
GROUP BY m.goal_id, m.user_id, u.name;
