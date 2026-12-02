-- INVESTLAB permissions and competition-flow hardening.
-- Apply after schema.sql and simulation_migration.sql.

-- Supabase REST access needs SQL grants in addition to RLS policies.
grant usage on schema public to authenticated;
grant select on public.profiles,public.competitions,public.competition_players,public.market_prices,public.holdings,public.orders to authenticated;
grant delete on public.competition_players to authenticated;

-- Room creation and membership changes must pass the SECURITY DEFINER RPCs.
drop policy if exists competitions_create_host on public.competitions;
drop policy if exists competitions_host_remove on public.competitions;
drop policy if exists competitions_update_host on public.competitions;
drop policy if exists profiles_read on public.profiles;
create policy profiles_read_self on public.profiles for select to authenticated using(id=auth.uid());
revoke insert,update,delete on public.competitions from anon,authenticated;

create or replace function public.join_competition(p_code text) returns uuid
language plpgsql security definer set search_path=public,pg_temp as $$
declare v_player uuid:=auth.uid();v_id uuid;v_cash numeric;v_max int;v_count int;v_status text;
begin
 if v_player is null then raise exception 'Sign in is required';end if;
 select id,starting_cash,max_players,status into v_id,v_cash,v_max,v_status
 from public.competitions where code=upper(trim(p_code)) for update;
 if not found then raise exception 'Room code was not found';end if;
 if exists(select 1 from public.competition_players where competition_id=v_id and player_id=v_player) then return v_id;end if;
 if v_status<>'waiting' then raise exception 'This room is not accepting players. Ask the host to create a new round.';end if;
 select count(*) into v_count from public.competition_players where competition_id=v_id;
 if v_count>=v_max then raise exception 'This room is full';end if;
 insert into public.competition_players(competition_id,player_id,cash) values(v_id,v_player,v_cash);
 return v_id;
end;$$;
revoke all on function public.join_competition(text) from public;
grant execute on function public.join_competition(text) to authenticated;

create or replace function public.place_virtual_order(p_competition uuid,p_symbol text,p_side text,p_quantity numeric)
returns public.orders language plpgsql security definer set search_path=public,pg_temp as $$
declare v_player uuid:=auth.uid();v_cash numeric;v_qty numeric;v_cost numeric;v_new_qty numeric;v_price numeric;v_base numeric;v_id uuid;v_room public.competitions;v_elapsed_ms double precision;v_phase double precision;
begin
 if v_player is null or not public.is_competition_player(p_competition) then raise exception 'Join the competition first';end if;
 if p_symbol !~ '^[A-Z0-9.]{1,16}$' or p_side not in('buy','sell') or p_quantity<=0 or p_quantity<>trunc(p_quantity) then raise exception 'Enter a whole number of units';end if;
 select * into v_room from public.competitions where id=p_competition for update;
 if not found or v_room.status<>'live' then raise exception 'Competition is not live';end if;
 v_elapsed_ms:=v_room.elapsed_seconds*1000.0+case when v_room.segment_started_at is null then 0 else greatest(0,extract(epoch from(clock_timestamp()-v_room.segment_started_at))*1000.0) end;
 if v_elapsed_ms>=v_room.duration_seconds*1000.0 then raise exception 'This round has ended';end if;
 v_phase:=(v_elapsed_ms/1000.0)/v_room.sim_year_seconds-floor((v_elapsed_ms/1000.0)/v_room.sim_year_seconds);
 select price into v_base from public.market_prices where symbol=p_symbol;
 if v_base is null then raise exception 'Unknown instrument';end if;
 v_price:=public.simulated_market_price(p_symbol,v_base,v_phase);
 select cash into v_cash from public.competition_players where competition_id=p_competition and player_id=v_player for update;
 if not found then raise exception 'Join the competition first';end if;
 select quantity,average_cost into v_qty,v_cost from public.holdings where competition_id=p_competition and player_id=v_player and symbol=p_symbol for update;
 v_qty:=coalesce(v_qty,0);v_cost:=coalesce(v_cost,0);
 if p_side='buy' then
  if v_cash<p_quantity*v_price then raise exception 'Insufficient virtual cash';end if;
  update public.competition_players set cash=cash-p_quantity*v_price where competition_id=p_competition and player_id=v_player;
  v_new_qty:=v_qty+p_quantity;
  insert into public.holdings(competition_id,player_id,symbol,quantity,average_cost,updated_at) values(p_competition,v_player,p_symbol,v_new_qty,((v_qty*v_cost)+(p_quantity*v_price))/v_new_qty,now()) on conflict(competition_id,player_id,symbol) do update set quantity=excluded.quantity,average_cost=excluded.average_cost,updated_at=now();
 else
  if v_qty<p_quantity then raise exception 'Insufficient units';end if;
  update public.competition_players set cash=cash+p_quantity*v_price where competition_id=p_competition and player_id=v_player;
  v_new_qty:=v_qty-p_quantity;
  if v_new_qty=0 then delete from public.holdings where competition_id=p_competition and player_id=v_player and symbol=p_symbol;
  else update public.holdings set quantity=v_new_qty,updated_at=now() where competition_id=p_competition and player_id=v_player and symbol=p_symbol;end if;
 end if;
 insert into public.orders(competition_id,player_id,symbol,side,quantity,price) values(p_competition,v_player,p_symbol,p_side,p_quantity,v_price) returning id into v_id;
 return (select o from public.orders o where o.id=v_id);
end;$$;
revoke all on function public.place_virtual_order(uuid,text,text,numeric) from public;
grant execute on function public.place_virtual_order(uuid,text,text,numeric) to authenticated;

create or replace function public.get_competition_leaderboard(p_competition uuid)
returns table(player_id uuid,display_name text,cash numeric,portfolio_value numeric)
language plpgsql stable security definer set search_path=public,pg_temp as $$
declare v_room public.competitions;v_elapsed_ms double precision;v_phase double precision;
begin
 if auth.uid() is null or not public.is_competition_player(p_competition) then raise exception 'Join this competition first';end if;
 select * into v_room from public.competitions where id=p_competition;
 v_elapsed_ms:=v_room.elapsed_seconds*1000.0;
 if v_room.status='live' and v_room.segment_started_at is not null then v_elapsed_ms:=v_elapsed_ms+greatest(0,extract(epoch from(clock_timestamp()-v_room.segment_started_at))*1000.0);end if;
 v_phase:=(v_elapsed_ms/1000.0)/v_room.sim_year_seconds-floor((v_elapsed_ms/1000.0)/v_room.sim_year_seconds);
 return query select cp.player_id,coalesce(p.display_name,'Investor'),cp.cash,
  cp.cash+coalesce(sum(h.quantity*public.simulated_market_price(mp.symbol,mp.price,v_phase)),0) as portfolio_value
 from public.competition_players cp left join public.profiles p on p.id=cp.player_id
 left join public.holdings h on h.competition_id=cp.competition_id and h.player_id=cp.player_id
 left join public.market_prices mp on mp.symbol=h.symbol
 where cp.competition_id=p_competition
 group by cp.player_id,p.display_name,cp.cash,cp.joined_at
 order by portfolio_value desc,cp.joined_at asc;
end;$$;
revoke all on function public.get_competition_leaderboard(uuid) from public;
grant execute on function public.get_competition_leaderboard(uuid) to authenticated;
