-- Практическая работа №3. Межтабличные связи. Вариант 26.
-- Выполнять блоки по очереди в учебной базе lab1_variant26.

-- 1. Проверить обеспечение ссылочной целостности данных в базе данных.
SELECT conname AS constraint_name,
       conrelid::regclass AS dependent_table,
       confrelid::regclass AS referenced_table,
       pg_get_constraintdef(oid) AS definition
FROM pg_constraint
WHERE conrelid = 'correspondence_receipt'::regclass
  AND contype = 'f';

-- 2. Нарушить ссылочную целостность данных.
-- Выполнять только в учебной базе lab1_variant26.
-- Пример 1: зарегистрированное отправление пока не поступало на отделения.
-- Пример 2: приём отправления, которого нет в correspondence.
-- ВАЖНО: по окончании заданий 03–05 обязательно выполнить файл 06.
BEGIN;

INSERT INTO correspondence (
    tracking_number, correspondence_type_id, weight_g,
    length_cm, width_cm, height_cm, sender_id, stamp_amount
)
VALUES (89999999999999, 2, 300.00, 25.00, 18.00, 10.00, 9999, 0.00);

ALTER TABLE correspondence_receipt
  DROP CONSTRAINT receipt_tracking_fk;

INSERT INTO correspondence_receipt (
    post_office_id, tracking_number, accepted_at,
    declared_value, total_shipping_cost, paid, dispatched_at
)
VALUES (
    9999, 90000000000000, TIMESTAMP '2026-12-01 10:00:00',
    0.00, 150.00, FALSE, NULL
);

COMMIT;

-- 3. Выполнить запрос с левосторонним соединением.
-- Отправление без приёма остаётся в результате.
SELECT C.*, R.tracking_number AS received_tracking_number,
       R.post_office_id, R.accepted_at, R.declared_value,
       R.total_shipping_cost, R.paid, R.dispatched_at
FROM correspondence C
LEFT JOIN correspondence_receipt R ON C.tracking_number = R.tracking_number
ORDER BY C.tracking_number, R.accepted_at;

-- 4. Выполнить запрос с правосторонним соединением.
-- Приём незарегистрированного отправления остаётся в результате.
SELECT C.*, R.tracking_number AS received_tracking_number,
       R.post_office_id, R.accepted_at, R.declared_value,
       R.total_shipping_cost, R.paid, R.dispatched_at
FROM correspondence C
RIGHT JOIN correspondence_receipt R ON C.tracking_number = R.tracking_number
ORDER BY R.tracking_number, R.accepted_at;

-- Дополнительно. Симметричное внешнее соединение.
SELECT *
FROM correspondence C
FULL OUTER JOIN correspondence_receipt R ON C.tracking_number = R.tracking_number;

-- 5. Выявить нарушение ссылочной целостности.
SELECT R.*
FROM correspondence C
RIGHT JOIN correspondence_receipt R ON C.tracking_number = R.tracking_number
WHERE C.tracking_number IS NULL;

-- 6. Восстановить ссылочную целостность данных.
-- Запустить после заданий 03–05: убрать учебные записи и вернуть FK.
BEGIN;

DELETE FROM correspondence_receipt
WHERE tracking_number = 90000000000000
  AND post_office_id = 9999
  AND accepted_at = TIMESTAMP '2026-12-01 10:00:00';

DELETE FROM correspondence
WHERE tracking_number = 89999999999999 AND sender_id = 9999;

ALTER TABLE correspondence_receipt
  ADD CONSTRAINT receipt_tracking_fk
  FOREIGN KEY (tracking_number)
  REFERENCES correspondence (tracking_number)
  ON UPDATE CASCADE ON DELETE CASCADE;

COMMIT;

-- Должно вернуть 0: записей приёма без отправления больше нет.
SELECT COUNT(*) AS orphan_receipts
FROM correspondence_receipt AS r
LEFT JOIN correspondence AS c
  ON c.tracking_number = r.tracking_number
WHERE c.tracking_number IS NULL;

-- Проверить, что внешний ключ восстановлен.
SELECT conname AS constraint_name,
       conrelid::regclass AS dependent_table,
       confrelid::regclass AS referenced_table,
       pg_get_constraintdef(oid) AS definition
FROM pg_constraint
WHERE conrelid = 'correspondence_receipt'::regclass
  AND contype = 'f';
