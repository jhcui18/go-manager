-- 057: a store order keeps two numbers. qty is what was ordered; received_qty is what
-- arrived (null until counted). Sellers send extras or run short, and both numbers are
-- needed to see the difference.
alter table store_orders add column if not exists received_qty int check (received_qty is null or received_qty >= 0);
