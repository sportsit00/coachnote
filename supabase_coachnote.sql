-- COACH NOTE · 선착순 10명 평생 PRO
-- Supabase 대시보드 > SQL Editor 에 통째로 붙여 넣고 Run 하세요. (한 번만)

create table if not exists public.coach_members (
  user_id    uuid primary key references auth.users(id) on delete cascade,
  seq        int  not null,
  pro        boolean not null default false,
  created_at timestamptz not null default now()
);

alter table public.coach_members enable row level security;

-- 자기 행만 읽기 가능. 쓰기는 아래 함수로만 (직접 insert/update 불가)
drop policy if exists "coach read own" on public.coach_members;
create policy "coach read own" on public.coach_members
  for select using (auth.uid() = user_id);

-- 로그인한 사람의 가입 순서를 정하고, 10번째까지만 PRO
create or replace function public.coach_claim_seat()
returns table(seq int, pro boolean)
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); n int;
begin
  if uid is null then raise exception 'login required'; end if;
  perform pg_advisory_xact_lock(724001);            -- 동시에 눌러도 순서가 꼬이지 않게
  if not exists (select 1 from coach_members m where m.user_id = uid) then
    select count(*) into n from coach_members;
    insert into coach_members(user_id, seq, pro) values (uid, n + 1, n + 1 <= 10);
  end if;
  return query select m.seq, m.pro from coach_members m where m.user_id = uid;
end $$;

-- 남은 PRO 자리 수 (로그인 안 해도 볼 수 있음)
create or replace function public.coach_seats_left()
returns int language sql security definer set search_path = public as $$
  select greatest(0, 10 - (select count(*) from coach_members where pro))::int
$$;

revoke all on function public.coach_claim_seat() from public, anon;
grant execute on function public.coach_claim_seat() to authenticated;
grant execute on function public.coach_seats_left() to anon, authenticated;
