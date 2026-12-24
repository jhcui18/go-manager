-- 056: giveaway entries. A joiner enters by leaving feedback about the site in the
-- pop-up (index.html, GIVEAWAY) and ticking the prizes they want. One entry per username per event; entries close when
-- the event ends. Anon can only insert through the function; only the admin reads.
create table if not exists giveaway_entries (
  id         uuid primary key default gen_random_uuid(),
  event      text not null,
  username   citext not null,
  liked      text not null,
  improve    text not null,
  prizes     text[] not null,
  created_at timestamptz not null default now(),
  unique (event, username)
);
alter table giveaway_entries enable row level security;
drop policy if exists admin_all on giveaway_entries;
create policy admin_all on giveaway_entries for all to authenticated using (true) with check (true);
revoke all on giveaway_entries from anon;
grant select, delete on giveaway_entries to authenticated;

drop function if exists submit_giveaway_entry(citext, text, text);
create or replace function submit_giveaway_entry(p_username citext, p_liked text, p_improve text, p_prizes text[])
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_user citext := lower(regexp_replace(trim(p_username::text), '^@', ''));
        v_liked text := trim(coalesce(p_liked, ''));
        v_improve text := trim(coalesce(p_improve, ''));
        -- The winner is drawn on 2027-01-01; entries close at midnight Eastern.
        v_event text := 'newyear-2027';
        v_ends timestamptz := '2027-01-01 00:00 America/New_York';
begin
  if now() >= v_ends then raise exception 'This giveaway is closed'; end if;
  if v_user = '' or length(v_user::text) > 40 or v_user::text ~ '\s' then
    raise exception 'Enter your username, with no spaces';
  end if;
  if length(v_liked) < 3 or length(v_improve) < 3 then
    raise exception 'Please answer both questions';
  end if;
  if length(v_liked) > 1000 or length(v_improve) > 1000 then
    raise exception 'Keep each answer under 1000 characters';
  end if;
  if p_prizes is null or cardinality(p_prizes) < 1 then
    raise exception 'Pick at least one prize';
  end if;
  if cardinality(p_prizes) > 20 or exists (select 1 from unnest(p_prizes) x where x is null or length(x) > 120) then
    raise exception 'Invalid prize list';
  end if;
  if exists (select 1 from giveaway_entries where event = v_event and username = v_user) then
    raise exception 'This username has already entered';
  end if;
  insert into giveaway_entries (event, username, liked, improve, prizes)
  values (v_event, v_user, v_liked, v_improve, p_prizes);
  return jsonb_build_object('ok', true);
end $$;
revoke all on function submit_giveaway_entry(citext, text, text, text[]) from public;
grant execute on function submit_giveaway_entry(citext, text, text, text[]) to anon, authenticated;
