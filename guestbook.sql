-- The guest book behind asmaic.github.io.
-- Run once in Supabase: SQL Editor → New query → paste all of this → Run.
-- Visitors (the public key) can read every note and add new ones. Nobody can edit or delete through the site;
-- remove a note from Table Editor → guestbook (deleting a note deletes its replies too).

create table public.guestbook (
  id         uuid primary key default gen_random_uuid(),
  reply_to   uuid references public.guestbook(id) on delete cascade,   -- empty for a note, the note's id for a reply
  name       text check (char_length(name) <= 40),
  body       text not null check (char_length(trim(body)) between 1 and 400),
  created_at timestamptz not null default now()
);
create index on public.guestbook (created_at desc);

alter table public.guestbook enable row level security;
create policy "anyone can read the book" on public.guestbook for select to anon using (true);
create policy "anyone can sign the book" on public.guestbook for insert to anon with check (true);

-- the public key may read, and may write only these three columns (so nobody can backdate a note or pick its id)
revoke all on public.guestbook from anon, authenticated;
grant select on public.guestbook to anon;
grant insert (reply_to, name, body) on public.guestbook to anon;

-- flood guard: at most 30 notes in any 10 minutes, across everyone
create function public.guestbook_flood_guard() returns trigger
language plpgsql set search_path = '' as $$
begin
  if (select count(*) from public.guestbook where created_at > now() - interval '10 minutes') >= 30 then
    raise exception 'the guest book is busy, try again in a few minutes';
  end if;
  return new;
end $$;
create trigger guestbook_flood_guard before insert on public.guestbook
  for each row execute function public.guestbook_flood_guard();
