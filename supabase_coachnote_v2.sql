-- COACH NOTE 보안 업데이트 v2 (이 파일 하나만 실행하면 돼요)
-- Supabase 대시보드 > SQL Editor 에 통째로 붙여 넣고 Run 한 번. 이미 가입한 사람 기록은 그대로 유지돼요.

-- 1) 선착순 자리: 카카오 계정만 + 순번 겹침 방지 + PRO는 절대 10명 초과 안 함
create or replace function public.coach_claim_seat()
returns table(seq int, pro boolean)
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); mx int; np int;
begin
  if uid is null then raise exception 'login required'; end if;
  if not exists (select 1 from auth.identities i where i.user_id = uid and i.provider = 'kakao') then
    raise exception 'kakao only';                 -- 이메일·익명 가입으로 자리를 가져가는 것을 막음
  end if;
  perform pg_advisory_xact_lock(724001);
  if not exists (select 1 from coach_members m where m.user_id = uid) then
    select coalesce(max(m.seq), 0) into mx from coach_members m;
    select count(*) into np from coach_members m where m.pro;
    insert into coach_members(user_id, seq, pro) values (uid, mx + 1, np < 10);
  end if;
  return query select m.seq, m.pro from coach_members m where m.user_id = uid;
end $$;

-- 2) COACH NOTE만 탈퇴 (카카오 계정·레드핀 기록은 지우지 않음)
create or replace function public.coach_leave()
returns void language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'login required'; end if;
  delete from coach_members where user_id = auth.uid();
end $$;

-- 3) PRO 전용 세션 구성: PRO 회원에게만 내려줌 (사이트 파일에는 없음)
create or replace function public.coach_pro_content()
returns jsonb language plpgsql security definer stable set search_path = public as $$
begin
  if not exists (select 1 from coach_members m where m.user_id = auth.uid() and m.pro) then
    raise exception 'pro only';
  end if;
  return '{"bu":{"e":["tri","r51","build","mini44"],"m":["sq","r42","build","ssg6"],"h":["r52","build","bait","ssg6"],"u":["r52","build","bait","zone3"]},"long":{"e":["tri","line31","longsecond","mini44"],"m":["sq","longsecond","wallrun","ssg6"],"h":["sq","longsecond","wallrun","ssg8"],"u":["longsecond","wallrun","cross","ssg8"]},"wide":{"e":["tri","line31","overlap","mini44"],"m":["sq","overlap","cross","ssg8"],"h":["r52","overlap","cross","ssg8"],"u":["third","overlap","cross","ssg8"]},"central":{"e":["tri","r51","wallrun","mini44"],"m":["r42","wallrun","third","ssg6"],"h":["r52","third","zone3","ssg6"],"u":["rotate","third","zone3","ssg6"]},"total":{"e":["tri","r51","rotate","mini44"],"m":["sq","rotate","pos","ssg6"],"h":["rotate","pos","zone3","ssg8"],"u":["r52","rotate","zone3","ssg8"]},"mid":{"e":["tri","cover","line31","mini44"],"m":["r42","cover","slide","ssg6"],"h":["duel","cover","slide","ssg8"],"u":["cover","slide","regroup","ssg8"]},"low":{"e":["tri","duel","cover","mini44"],"m":["duel","cover","lowblock","ssg6"],"h":["cover","slide","lowblock","ssg8"],"u":["slide","lowblock","fast3","ssg8"]},"man":{"e":["tri","duel","mark","mini44"],"m":["duel","mark","cover","ssg6"],"h":["duel","mark","press32","ssg6"],"u":["duel","mark","press32","ssg8"]},"bait":{"e":["tri","r51","build","mini44"],"m":["r42","build","bait","ssg6"],"h":["r52","build","bait","counter5"],"u":["build","bait","fast3","counter5"]},"regroup":{"e":["tri","cover","regroup","mini44"],"m":["cover","regroup","slide","ssg6"],"h":["cover","slide","regroup","counter5"],"u":["slide","regroup","lowblock","counter5"]},"mixA":{"e":["tri","r51","gegen6","mini44"],"m":["sq","r42","pos","gegen6"],"h":["r52","pos","gegen6","ssg8"],"u":["r52","build","gegen6","ssg8"]},"mixB":{"e":["tri","press32","fast3","mini44"],"m":["cover","press32","fast3","counter5"],"h":["r52","press32","fast3","counter5"],"u":["press32","gegen6","fast3","counter5"]}}'::jsonb;
end $$;

-- 4) 권한
revoke all on function public.coach_claim_seat() from public, anon;
revoke all on function public.coach_leave() from public, anon;
revoke all on function public.coach_pro_content() from public, anon;
grant execute on function public.coach_claim_seat() to authenticated;
grant execute on function public.coach_leave() to authenticated;
grant execute on function public.coach_pro_content() to authenticated;
grant execute on function public.coach_seats_left() to anon, authenticated;
revoke insert, update, delete on public.coach_members from anon, authenticated;
