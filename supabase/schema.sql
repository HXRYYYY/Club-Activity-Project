-- INVESTLAB India. Apply through Supabase SQL Editor.
create extension if not exists pgcrypto;
create table public.profiles(id uuid primary key references auth.users on delete cascade,display_name text not null default 'Investor',created_at timestamptz not null default now());
create table public.competitions(
 id uuid primary key default gen_random_uuid(),code text not null unique default upper(substr(encode(gen_random_bytes(6),'hex'),1,6)),
 name text not null check(char_length(name) between 3 and 60),host_id uuid not null references auth.users on delete cascade,
 status text not null default 'waiting' check(status in('waiting','live','paused','completed')),
 starting_cash numeric(14,2) not null default 250000 check(starting_cash>0),max_players int not null default 50 check(max_players between 2 and 50),
 created_at timestamptz not null default now(),ends_at timestamptz
);
create table public.competition_players(
 competition_id uuid not null references public.competitions on delete cascade,player_id uuid not null references auth.users on delete cascade,
 cash numeric(14,2) not null default 250000 check(cash>=0),joined_at timestamptz not null default now(),primary key(competition_id,player_id)
);
create table public.holdings(
 competition_id uuid not null,player_id uuid not null,symbol text not null check(symbol ~ '^[A-Z0-9.]{1,16}$'),
 quantity numeric(16,4) not null default 0 check(quantity>=0),average_cost numeric(14,4) not null default 0 check(average_cost>=0),updated_at timestamptz not null default now(),
 primary key(competition_id,player_id,symbol),foreign key(competition_id,player_id) references public.competition_players(competition_id,player_id) on delete cascade
);
create table public.orders(
 id uuid primary key default gen_random_uuid(),competition_id uuid not null,player_id uuid not null,symbol text not null check(symbol ~ '^[A-Z0-9.]{1,16}$'),
 side text not null check(side in('buy','sell')),quantity numeric(16,4) not null check(quantity>0),price numeric(14,4) not null check(price>0),created_at timestamptz not null default now(),
 foreign key(competition_id,player_id) references public.competition_players(competition_id,player_id) on delete cascade
);
create index competition_players_player on public.competition_players(player_id);
create index orders_competition_time on public.orders(competition_id,created_at desc);
alter table public.profiles enable row level security;alter table public.competitions enable row level security;alter table public.competition_players enable row level security;alter table public.holdings enable row level security;alter table public.orders enable row level security;
create or replace function public.create_competition(p_name text) returns public.competitions language plpgsql security definer set search_path=public,pg_temp as $$
declare v_player uuid:=auth.uid();v_room public.competitions;begin
 if v_player is null then raise exception 'Sign in is required';end if;
 if char_length(trim(p_name)) not between 3 and 60 then raise exception 'Room name must be 3 to 60 characters';end if;
 insert into public.competitions(name,host_id) values(trim(p_name),v_player) returning * into v_room;
 insert into public.competition_players(competition_id,player_id,cash) values(v_room.id,v_player,v_room.starting_cash);
 return v_room;
end;$$;
revoke all on function public.create_competition(text) from public;grant execute on function public.create_competition(text) to authenticated;
create policy profiles_read on public.profiles for select to authenticated using(true);
create policy profiles_insert_self on public.profiles for insert to authenticated with check(id=auth.uid());
create policy profiles_update_self on public.profiles for update to authenticated using(id=auth.uid()) with check(id=auth.uid());
-- Invite codes are checked only by a SECURITY DEFINER RPC; no public room enumeration policy.
create policy competitions_read_member on public.competitions for select to authenticated using(host_id=auth.uid() or exists(select 1 from public.competition_players cp where cp.competition_id=competitions.id and cp.player_id=auth.uid()));
create policy competitions_create_host on public.competitions for insert to authenticated with check(host_id=auth.uid());
create policy competitions_host_select_return on public.competitions for select to authenticated using(host_id=auth.uid());
create policy competitions_update_host on public.competitions for update to authenticated using(host_id=auth.uid()) with check(host_id=auth.uid());
create policy players_read_room on public.competition_players for select to authenticated using(player_id=auth.uid() or exists(select 1 from public.competition_players mine where mine.competition_id=competition_players.competition_id and mine.player_id=auth.uid()));
-- Membership writes occur only through join RPC, preventing users from choosing cash/room IDs.
create policy players_leave_self on public.competition_players for delete to authenticated using(player_id=auth.uid());
create policy holdings_read_room on public.holdings for select to authenticated using(player_id=auth.uid() or exists(select 1 from public.competition_players mine where mine.competition_id=holdings.competition_id and mine.player_id=auth.uid()));
create policy orders_read_room on public.orders for select to authenticated using(player_id=auth.uid() or exists(select 1 from public.competition_players mine where mine.competition_id=orders.competition_id and mine.player_id=auth.uid()));

create or replace function public.join_competition(p_code text) returns uuid language plpgsql security definer set search_path=public,pg_temp as $$
declare v_player uuid:=auth.uid();v_id uuid;v_cash numeric;v_max int;v_count int;v_status text;
begin
 if v_player is null then raise exception 'Sign in is required';end if;
 select id,starting_cash,max_players,status into v_id,v_cash,v_max,v_status from public.competitions where code=upper(p_code) for update;
 if not found then raise exception 'Room code was not found';end if;
 if v_status in('completed','paused') then raise exception 'This room is not accepting players';end if;
 select count(*) into v_count from public.competition_players where competition_id=v_id;
 if v_count>=v_max and not exists(select 1 from public.competition_players where competition_id=v_id and player_id=v_player) then raise exception 'This room is full';end if;
 insert into public.competition_players(competition_id,player_id,cash) values(v_id,v_player,v_cash) on conflict do nothing;return v_id;
end;$$;
revoke all on function public.join_competition(text) from public;grant execute on function public.join_competition(text) to authenticated;

create or replace function public.place_virtual_order(p_competition uuid,p_symbol text,p_side text,p_quantity numeric,p_price numeric) returns public.orders language plpgsql security definer set search_path=public,pg_temp as $$
declare v_player uuid:=auth.uid();v_cash numeric;v_qty numeric;v_cost numeric;v_new_qty numeric;v_id uuid;
begin
 if v_player is null then raise exception 'Sign in is required';end if;
 if p_symbol !~ '^[A-Z0-9.]{1,16}$' or p_side not in('buy','sell') or p_quantity<=0 or p_price<=0 then raise exception 'Invalid order';end if;
 if not exists(select 1 from public.competitions where id=p_competition and status='live') then raise exception 'Competition is not live';end if;
 select cash into v_cash from public.competition_players where competition_id=p_competition and player_id=v_player for update;
 if not found then raise exception 'Join the competition first';end if;
 select quantity,average_cost into v_qty,v_cost from public.holdings where competition_id=p_competition and player_id=v_player and symbol=p_symbol for update;
 v_qty:=coalesce(v_qty,0);v_cost:=coalesce(v_cost,0);
 if p_side='buy' then
  if v_cash<p_quantity*p_price then raise exception 'Insufficient virtual cash';end if;
  update public.competition_players set cash=cash-p_quantity*p_price where competition_id=p_competition and player_id=v_player;v_new_qty:=v_qty+p_quantity;
  insert into public.holdings(competition_id,player_id,symbol,quantity,average_cost,updated_at) values(p_competition,v_player,p_symbol,v_new_qty,((v_qty*v_cost)+(p_quantity*p_price))/v_new_qty,now()) on conflict(competition_id,player_id,symbol) do update set quantity=excluded.quantity,average_cost=excluded.average_cost,updated_at=now();
 else
  if v_qty<p_quantity then raise exception 'Insufficient units';end if;
  update public.competition_players set cash=cash+p_quantity*p_price where competition_id=p_competition and player_id=v_player;v_new_qty:=v_qty-p_quantity;
  update public.holdings set quantity=v_new_qty,updated_at=now() where competition_id=p_competition and player_id=v_player and symbol=p_symbol;
 end if;
 insert into public.orders(competition_id,player_id,symbol,side,quantity,price) values(p_competition,v_player,p_symbol,p_side,p_quantity,p_price) returning id into v_id;
 return (select o from public.orders o where o.id=v_id);
end;$$;
revoke all on function public.place_virtual_order(uuid,text,text,numeric,numeric) from public;grant execute on function public.place_virtual_order(uuid,text,text,numeric,numeric) to authenticated;

-- Realtime broadcasts participant/portfolio snapshots; client must subscribe only after membership is confirmed.
do $$ begin alter publication supabase_realtime add table public.competition_players;exception when duplicate_object then null;when undefined_object then null;end $$;

