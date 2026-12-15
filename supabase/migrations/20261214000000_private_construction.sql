-- Additive, isolated server-side construction. Do not copy client balances or
-- specialist levels into these tables. Requires an approved economy bridge.
create table tycoon.private_build_accounts (
  player uuid primary key references auth.users(id),
  city_balance bigint not null default 0 check (city_balance >= 0)
);

create table tycoon.private_build_specialists (
  player uuid not null references auth.users(id),
  specialist smallint not null check (specialist between 0 and 39),
  level smallint not null check (level between 1 and 11),
  primary key (player, specialist)
);

create table tycoon.private_build_homes (
  id bigint generated always as identity primary key,
  owner_id uuid not null references auth.users(id),
  city_id text not null references public.cities(id),
  request_id uuid not null,
  name text not null check (char_length(name) between 1 and 48),
  floors smallint not null check (floors between 1 and 8),
  area smallint not null check (area between 24 and 300),
  phase smallint not null default 0 check (phase between 0 and 10),
  step_idx integer not null default 0 check (step_idx >= 0),
  progress numeric not null default 0 check (progress >= 0),
  completed_at timestamptz,
  unique (owner_id, request_id)
);

create table tycoon.private_build_orders (
  id bigint generated always as identity primary key,
  home_id bigint not null references tycoon.private_build_homes(id),
  phase smallint not null,
  step_idx integer not null,
  request_id uuid not null,
  rate bigint not null check (rate between 0 and 9007199254740991),
  status text not null default 'open' check (status in ('open', 'active', 'finished', 'cancelled')),
  worker uuid,
  specialist smallint,
  started_at timestamptz,
  last_beat timestamptz,
  last_beat_seq bigint not null default 0,
  start_progress numeric not null,
  worked numeric not null default 0 check (worked >= 0),
  payout bigint not null default 0 check (payout >= 0 and payout <= rate),
  foreign key (worker, specialist) references tycoon.private_build_specialists(player, specialist),
  unique (home_id, request_id)
);

create unique index private_build_one_live_order
  on tycoon.private_build_orders(home_id) where status in ('open', 'active');
create unique index private_build_one_job_per_manager
  on tycoon.private_build_orders(worker, specialist) where status = 'active';
create index private_build_city_homes on tycoon.private_build_homes(city_id, id);
create index private_build_worker_orders on tycoon.private_build_orders(worker, id);

alter table tycoon.private_build_accounts enable row level security;
alter table tycoon.private_build_specialists enable row level security;
alter table tycoon.private_build_homes enable row level security;
alter table tycoon.private_build_orders enable row level security;
revoke all on tycoon.private_build_accounts, tycoon.private_build_specialists,
  tycoon.private_build_homes, tycoon.private_build_orders from public, anon, authenticated;

create function tycoon.private_build_actor() returns uuid
language plpgsql stable security invoker set search_path = '' as $$
declare a uuid := (select auth.uid()); claims jsonb := (select auth.jwt());
begin
  if a is null or coalesce((claims->>'is_anonymous')::boolean, false)
    or not (coalesce(claims->'app_metadata'->>'provider' = 'google', false)
      or coalesce((claims->'app_metadata'->'providers') ? 'google', false)) then
    raise exception 'Требуется вход через Google' using errcode = '28000';
  end if;
  return a;
end $$;

create function tycoon.private_build_city(a uuid) returns text
language sql stable security invoker set search_path = '' as $$
  select c.id from public.city_members m join public.cities c on c.display_name = m.city where m.user_id = a
$$;

-- Rule version 1. Integer work units are seconds for a level-one specialist.
create function tycoon.private_build_work(f integer, a integer, p integer, s integer)
returns integer language sql immutable security invoker set search_path = '' as $$
  with input as (select ceil(4 * sqrt(a::numeric))::integer as perimeter),
  measures as (
    select (array[a,a,f*a,f*a,a,perimeter*f,f*a,perimeter*f,f*a,f*a+perimeter])[p+1] as volume,
      (array[36,32,34,30,30,28,32,30,24,70])[p+1] as per_step,
      (array[22,38,42,33,38,30,38,29,42,18])[p+1] as factor
    from input
  )
  select greatest(0, least(per_step, volume - s * per_step)) * factor from measures
$$;

create function public.private_build_create_v1(p_request uuid, p_name text, p_floors integer, p_area integer)
returns bigint language plpgsql volatile security definer set search_path = '' as $$
declare a uuid := tycoon.private_build_actor(); c text; hid bigint;
begin
  perform public.game_assert_gameplay_allowed();
  perform pg_advisory_xact_lock(hashtextextended(a::text, 61710));
  select h.id into hid from tycoon.private_build_homes h where h.owner_id = a and h.request_id = p_request;
  if found then return hid; end if;
  c := tycoon.private_build_city(a);
  if c is null or p_request is null or p_floors is null or p_area is null or p_name is null or
     p_floors not between 1 and 8 or p_area not between 24 and 300 or char_length(btrim(p_name)) not between 1 and 48
     then raise exception 'Проверьте параметры дома и членство в городе' using errcode = '22023'; end if;
  if not exists (select 1 from tycoon.private_build_homes h where h.owner_id = a)
      and (p_floors <> 1 or p_area > 60) then raise exception 'Первый дом должен быть небольшим и одноэтажным'; end if;
  insert into tycoon.private_build_homes(owner_id, city_id, request_id, name, floors, area)
    values (a, c, p_request, btrim(p_name), p_floors, p_area) returning id into hid;
  return hid;
end $$;

create function public.private_build_post_v1(p_home bigint, p_request uuid, p_rate bigint)
returns bigint language plpgsql volatile security definer set search_path = '' as $$
declare a uuid := tycoon.private_build_actor(); h tycoon.private_build_homes; oid bigint;
begin
  perform public.game_assert_gameplay_allowed();
  select * into h from tycoon.private_build_homes where id = p_home and owner_id = a for update;
  if not found or tycoon.private_build_city(a) is distinct from h.city_id then
    raise exception 'Дом не найден в вашем городе' using errcode = '42501';
  end if;
  select o.id into oid from tycoon.private_build_orders o where o.home_id = h.id and o.request_id = p_request;
  if found then return oid; end if;
  if h.phase >= 10 or p_request is null or p_rate is null or p_rate < 0 or p_rate > 9007199254740991 then
    raise exception 'Недопустимый заказ'; end if;
  -- Zero-rate rows are only assignable by the owner; never visible as orders.
  if p_rate > 0 then
    update tycoon.private_build_accounts set city_balance = city_balance - p_rate
      where player = a and city_balance >= p_rate;
    if not found then raise exception 'Недостаточно городских средств'; end if;
  end if;
  insert into tycoon.private_build_orders(home_id, phase, step_idx, request_id, rate, start_progress)
    values (h.id, h.phase, h.step_idx, p_request, p_rate, h.progress) returning id into oid;
  return oid;
end $$;

create function public.private_build_accept_v1(p_order bigint, p_specialist integer)
returns void language plpgsql volatile security definer set search_path = '' as $$
declare a uuid := tycoon.private_build_actor(); h tycoon.private_build_homes;
  o tycoon.private_build_orders; t timestamptz := clock_timestamp();
begin
  perform public.game_assert_gameplay_allowed();
  select * into h from tycoon.private_build_homes where id =
    (select home_id from tycoon.private_build_orders where id = p_order) for update;
  select * into o from tycoon.private_build_orders where id = p_order for update;
  if not found or tycoon.private_build_city(a) is distinct from h.city_id
      or tycoon.private_build_city(h.owner_id) is distinct from h.city_id
      or (o.rate = 0) <> (a = h.owner_id) then raise exception 'Заказ недоступен' using errcode = '42501'; end if;
  if o.status = 'active' and o.worker = a and o.specialist = p_specialist then return; end if;
  if o.status <> 'open' or o.phase <> h.phase or o.step_idx <> h.step_idx then raise exception 'Заказ уже недоступен'; end if;
  perform 1 from tycoon.private_build_specialists s where s.player = a and s.specialist = p_specialist for update;
  if not found then raise exception 'У вас нет этого менеджера'; end if;
  update tycoon.private_build_orders set status = 'active', worker = a, specialist = p_specialist,
    started_at = t, last_beat = t where id = o.id;
end $$;

create function public.private_build_work_v1(p_order bigint, p_seq bigint, p_cancel boolean default false, p_resume boolean default false)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare a uuid := tycoon.private_build_actor(); h tycoon.private_build_homes; o tycoon.private_build_orders;
  t timestamptz; needed integer; lvl integer; speed numeric; work_done numeric;
  gap numeric; total numeric; amount bigint; next_phase integer; next_step integer; finished boolean;
begin
  -- Same order of row locks as post/accept. No client elapsed time or work claims.
  select * into h from tycoon.private_build_homes where id =
    (select home_id from tycoon.private_build_orders where id = p_order) for update;
  select * into o from tycoon.private_build_orders where id = p_order for update;
  if not found or (a <> h.owner_id and a is distinct from o.worker) then
    raise exception 'Заказ недоступен' using errcode = '42501'; end if;
  if o.status in ('finished','cancelled') then
    return jsonb_build_object('status',o.status,'payout',o.payout);
  end if;
  needed := tycoon.private_build_work(h.floors,h.area,o.phase,o.step_idx);
  if needed is null or needed <= 0 then raise exception 'Invalid server substep'; end if;
  t := clock_timestamp(); work_done := o.worked;
  if not coalesce(p_cancel,false) then
    perform public.game_assert_gameplay_allowed();
    if o.status <> 'active' or a is distinct from o.worker or p_seq is null or p_seq <= 0
      or tycoon.private_build_city(a) is distinct from h.city_id
      or tycoon.private_build_city(h.owner_id) is distinct from h.city_id then raise exception 'Работа недоступна'; end if;
    if p_seq <= o.last_beat_seq then return jsonb_build_object('status',o.status,'work',h.progress); end if;
    select s.level into strict lvl from tycoon.private_build_specialists s
      where s.player = o.worker and s.specialist = o.specialist;
    speed := case when o.specialist / 4 = o.phase then 1 + (lvl - 1) * 0.10 else 1::numeric / 3 end;
    gap := greatest(0, extract(epoch from t - o.last_beat));
    if o.rate = 0 or (gap <= 15 and not coalesce(p_resume,false)) then
      work_done := least(needed - o.start_progress, work_done + gap * speed);
    end if;
    update tycoon.private_build_orders set last_beat=t,last_beat_seq=p_seq,worked=work_done where id=o.id;
  end if;
  total := least(needed, o.start_progress + work_done);
  finished := total >= needed;
  if not finished and not coalesce(p_cancel,false) then
    update tycoon.private_build_homes set progress = total where id = h.id;
    return jsonb_build_object('status','active','work',total,'needed',needed);
  end if;
  amount := case when o.worker is null then 0 when finished then o.rate
    else floor(o.rate::numeric * work_done / (needed - o.start_progress))::bigint end;
  if o.rate > 0 then
    -- Lock wallets in UUID order, preventing crossed payments from deadlocking.
    if o.worker is not null then
      insert into tycoon.private_build_accounts(player) values (o.worker) on conflict do nothing;
    end if;
    perform 1 from tycoon.private_build_accounts w where w.player in (h.owner_id, o.worker) order by w.player for update;
    update tycoon.private_build_accounts set city_balance=city_balance + (o.rate - amount) where player=h.owner_id;
    if amount > 0 then update tycoon.private_build_accounts set city_balance=city_balance+amount where player=o.worker; end if;
  end if;
  update tycoon.private_build_orders set status=case when finished then 'finished' else 'cancelled' end,
    worked=work_done,payout=amount where id=o.id;
  if finished then
    next_phase := h.phase; next_step := h.step_idx + 1;
    if tycoon.private_build_work(h.floors,h.area,next_phase,next_step) = 0 then
      next_phase := next_phase + 1; next_step := 0;
    end if;
    update tycoon.private_build_homes set phase=next_phase,step_idx=next_step,progress=0,
      completed_at=case when next_phase=10 then t else null end where id=h.id;
  else
    update tycoon.private_build_homes set progress=total where id=h.id;
  end if;
  return jsonb_build_object('status',case when finished then 'finished' else 'cancelled' end,'payout',amount);
end $$;

create function public.private_build_view_v1()
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare a uuid := tycoon.private_build_actor(); c text := tycoon.private_build_city(a);
begin
  return jsonb_build_object(
    'city_balance', coalesce((select city_balance from tycoon.private_build_accounts where player=a),0),
    'homes', coalesce((select jsonb_agg(to_jsonb(h)-'request_id'-'owner_id' order by h.id)
        from tycoon.private_build_homes h where h.owner_id=a),'[]'::jsonb),
    'specialists', coalesce((select jsonb_agg(to_jsonb(s)-'player' order by s.specialist)
        from tycoon.private_build_specialists s where s.player=a),'[]'::jsonb),
    'board', coalesce((select jsonb_agg(to_jsonb(q)) from (
      select o.id, h.id as home_id, h.name, o.phase, o.step_idx, o.rate, h.owner_id=a as own,
        tycoon.private_build_work(h.floors,h.area,h.phase,h.step_idx)-h.progress as remaining
      from tycoon.private_build_orders o join tycoon.private_build_homes h on h.id=o.home_id
      where o.status='open' and (o.rate>0 or h.owner_id=a) and h.city_id=c
        and tycoon.private_build_city(h.owner_id)=c order by o.id desc limit 100) q),'[]'::jsonb),
    'my_jobs', coalesce((select jsonb_agg(to_jsonb(q)) from (
      select o.id,h.id as home_id,o.worker=a as mine,h.name,o.phase,o.step_idx,o.status,o.payout,o.rate,o.specialist,o.last_beat_seq,h.owner_id=a as own
      from tycoon.private_build_orders o join tycoon.private_build_homes h on h.id=o.home_id
      where o.worker=a or (h.owner_id=a and o.status in ('open','active')) order by (o.status='active' and o.worker=a) desc nulls last,(o.status='active') desc,o.id desc limit 60) q),'[]'::jsonb),
    'completion_reports', coalesce((select jsonb_agg(jsonb_build_object('home_id',h.id,'helpers',r.helpers,'orders',r.orders,'spent',r.spent))
      from tycoon.private_build_homes h cross join lateral (
        select count(distinct o.worker) filter (where o.worked>0) as helpers,
          count(*) filter (where o.worker is not null) as orders,coalesce(sum(o.payout),0) as spent
        from tycoon.private_build_orders o where o.home_id=h.id and o.rate>0) r
      where h.owner_id=a and h.completed_at is not null),'[]'::jsonb)
  );
end $$;

revoke all on function tycoon.private_build_actor(), tycoon.private_build_city(uuid),
  tycoon.private_build_work(integer,integer,integer,integer) from public, anon, authenticated;
revoke all on function public.private_build_create_v1(uuid,text,integer,integer),
  public.private_build_post_v1(bigint,uuid,bigint), public.private_build_accept_v1(bigint,integer),
  public.private_build_work_v1(bigint,bigint,boolean,boolean), public.private_build_view_v1() from public, anon, authenticated;
grant execute on function public.private_build_create_v1(uuid,text,integer,integer),
  public.private_build_post_v1(bigint,uuid,bigint), public.private_build_accept_v1(bigint,integer),
  public.private_build_work_v1(bigint,bigint,boolean,boolean), public.private_build_view_v1() to authenticated;

create function public.private_build_choose_first_v1(p_specialist integer)
returns void language plpgsql volatile security definer set search_path = '' as $$
declare a uuid := tycoon.private_build_actor();
begin
  perform public.game_assert_gameplay_allowed();
  perform pg_advisory_xact_lock(hashtextextended(a::text,61710));
  if tycoon.private_build_city(a) is null or p_specialist is null or p_specialist not between 0 and 39 then
    raise exception 'Выберите город и специализацию';
  end if;
  if exists (select 1 from tycoon.private_build_specialists where player=a and specialist=p_specialist) then return; end if;
  if exists (select 1 from tycoon.private_build_specialists where player=a) then
    raise exception 'Первый специалист уже выбран';
  end if;
  insert into tycoon.private_build_specialists(player,specialist,level) values(a,p_specialist,1);
end $$;
revoke all on function public.private_build_choose_first_v1(integer) from public,anon,authenticated;
grant execute on function public.private_build_choose_first_v1(integer) to authenticated;

-- An administrator may schedule a future tariff. No default monetary amounts.
create table tycoon.private_build_tariffs (
  effective_from timestamptz primary key check (isfinite(effective_from)),
  period_seconds integer not null check (period_seconds > 0),
  owner_net bigint not null check (owner_net >= 0),
  city_tax bigint not null check (city_tax >= 0)
);
create table tycoon.private_build_treasuries (
  city_id text primary key references public.cities(id),
  balance numeric(30,0) not null default 0 check (balance >= 0)
);
create table tycoon.private_build_income (
  home_id bigint primary key references tycoon.private_build_homes(id),
  accounted_to timestamptz not null,
  owner_carry numeric not null default 0,
  tax_carry numeric not null default 0
);
alter table tycoon.private_build_tariffs enable row level security;
alter table tycoon.private_build_treasuries enable row level security;
alter table tycoon.private_build_income enable row level security;
revoke all on tycoon.private_build_tariffs, tycoon.private_build_treasuries, tycoon.private_build_income from public,anon,authenticated;

create function public.private_build_collect_v1() returns void
language plpgsql volatile security definer set search_path = '' as $$
declare a uuid := tycoon.private_build_actor(); h record; rec tycoon.private_build_income;
  cutoff timestamptz; sums record; from_time timestamptz;
begin
  perform public.game_assert_gameplay_allowed();
  perform pg_advisory_xact_lock(hashtextextended(a::text,61710));
  cutoff := clock_timestamp();
  for h in select id,city_id,completed_at from tycoon.private_build_homes
    where owner_id=a and completed_at is not null order by city_id,id loop
    insert into tycoon.private_build_income(home_id,accounted_to) values(h.id,h.completed_at) on conflict do nothing;
    select * into strict rec from tycoon.private_build_income where home_id=h.id for update;
    from_time := greatest(h.completed_at,rec.accounted_to);
    if cutoff <= from_time then continue; end if;
    with spans as (
      select t.*,lead(effective_from,1,cutoff) over (order by effective_from) as until_time
      from tycoon.private_build_tariffs t where effective_from < cutoff
    ), portions as (
      select *,extract(epoch from until_time-greatest(from_time,effective_from)) as seconds
      from spans where until_time > from_time
    )
    select rec.owner_carry + coalesce(sum(seconds*owner_net/period_seconds),0) as owner_sum,
      rec.tax_carry + coalesce(sum(seconds*city_tax/period_seconds),0) as tax_sum into sums from portions;
    if floor(sums.owner_sum)>0 then
      insert into tycoon.private_build_accounts(player,city_balance) values(a,floor(sums.owner_sum)::bigint)
      on conflict(player) do update set city_balance=tycoon.private_build_accounts.city_balance+excluded.city_balance;
    end if;
    if floor(sums.tax_sum)>0 then
      insert into tycoon.private_build_treasuries(city_id,balance) values(h.city_id,floor(sums.tax_sum))
      on conflict(city_id) do update set balance=tycoon.private_build_treasuries.balance+excluded.balance;
    end if;
    update tycoon.private_build_income set accounted_to=cutoff,
      owner_carry=sums.owner_sum-floor(sums.owner_sum),tax_carry=sums.tax_sum-floor(sums.tax_sum) where home_id=h.id;
  end loop;
end $$;
revoke all on function public.private_build_collect_v1() from public,anon,authenticated;
grant execute on function public.private_build_collect_v1() to authenticated;
