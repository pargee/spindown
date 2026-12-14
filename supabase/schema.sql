-- ============================================
-- Spindown - Complete Database Schema
-- Nuke & rebuild: run this in Supabase SQL Editor
-- Generated from iOS models (2026-02-08)
-- ============================================

-- ============================================
-- NUKE: Drop everything in dependency order
-- ============================================
drop trigger if exists game_events_sequence_trigger on game_events;
drop trigger if exists on_auth_user_created on auth.users;
drop trigger if exists sync_participant_ids_insert on session_players;
drop trigger if exists sync_participant_ids_delete on session_players;

drop function if exists assign_event_sequence() cascade;
drop function if exists handle_new_user() cascade;
drop function if exists get_next_event_sequence cascade;
drop function if exists get_next_seat_position cascade;
drop function if exists generate_session_code cascade;
drop function if exists claim_seat cascade;
drop function if exists cycle_team_assignment cascade;
drop function if exists move_player cascade;
drop function if exists start_game cascade;
drop function if exists rewind_to_snapshot cascade;
drop function if exists undo_to_event cascade;
drop function if exists transfer_host cascade;
drop function if exists apply_life_delta cascade;
drop function if exists apply_poison_delta cascade;
drop function if exists apply_commander_delta cascade;
drop function if exists set_monarch cascade;
drop function if exists set_initiative cascade;
drop function if exists get_placeholder_names cascade;
drop function if exists add_placeholder cascade;
drop function if exists remove_placeholder cascade;
drop function if exists fill_empty_seats cascade;
drop function if exists join_session_by_code cascade;
drop function if exists join_session cascade;
drop function if exists leave_session cascade;
drop function if exists send_friend_request cascade;
drop function if exists get_starting_life cascade;
drop function if exists sync_participant_ids cascade;

drop table if exists game_events cascade;
drop table if exists commander_damage cascade;
drop table if exists session_players cascade;
drop table if exists game_sessions cascade;
drop table if exists friendships cascade;
drop table if exists profiles cascade;

-- ============================================
-- Enable extensions
-- ============================================
create extension if not exists "uuid-ossp";

-- ============================================
-- Profiles (extends auth.users)
-- ============================================
create table profiles (
  id uuid references auth.users on delete cascade primary key,
  username text unique,
  display_name text,
  avatar_url text,
  created_at timestamptz default now() not null
);

alter table profiles enable row level security;

create policy "Public profiles are viewable by everyone"
  on profiles for select
  using (true);

create policy "Users can insert their own profile"
  on profiles for insert
  with check (auth.uid() = id);

create policy "Users can update their own profile"
  on profiles for update
  using (auth.uid() = id);

-- Auto-create profile on signup
create or replace function public.handle_new_user()
returns trigger as $$
begin
  insert into public.profiles (id, avatar_url)
  values (new.id, new.raw_user_meta_data->>'avatar_url');
  return new;
end;
$$ language plpgsql security definer;

create or replace trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

-- ============================================
-- Friendships
-- ============================================
create table friendships (
  id uuid primary key default uuid_generate_v4(),
  user_id uuid references profiles(id) on delete cascade not null,
  friend_id uuid references profiles(id) on delete cascade not null,
  status text default 'pending' check (status in ('pending', 'accepted')) not null,
  created_at timestamptz default now() not null,
  unique(user_id, friend_id)
);

alter table friendships enable row level security;

create policy "Users can view their own friendships"
  on friendships for select
  using (auth.uid() = user_id or auth.uid() = friend_id);

create policy "Users can send friend requests"
  on friendships for insert
  with check (auth.uid() = user_id);

create policy "Users can update friendships they're part of"
  on friendships for update
  using (auth.uid() = user_id or auth.uid() = friend_id);

create policy "Users can delete their own friendships"
  on friendships for delete
  using (auth.uid() = user_id or auth.uid() = friend_id);

-- ============================================
-- Game Sessions
-- ============================================
create table game_sessions (
  id uuid primary key default uuid_generate_v4(),
  host_id uuid references profiles(id) on delete set null,
  code text unique not null,
  format_id text not null,
  player_count int not null check (player_count >= 2 and player_count <= 8),
  status text default 'waiting' check (status in ('waiting', 'active', 'ended')) not null,
  winner_id uuid, -- FK added after session_players exists
  is_draw boolean default false not null,
  -- Custom format overrides
  custom_starting_life int,
  custom_commander_damage boolean,
  custom_poison boolean,
  custom_team_based boolean,
  -- Participant IDs array for fast "my sessions" queries
  participant_ids text[] default '{}' not null,
  -- Timestamps
  created_at timestamptz default now() not null,
  started_at timestamptz,
  ended_at timestamptz
);

create index idx_game_sessions_code on game_sessions(code);
create index idx_game_sessions_status on game_sessions(status) where status != 'ended';

alter table game_sessions enable row level security;

create policy "Anyone can view sessions"
  on game_sessions for select
  using (true);

create policy "Authenticated users can create sessions"
  on game_sessions for insert
  with check (auth.uid() = host_id);

-- Delete & update policies moved below session_players (they reference it)

-- ============================================
-- Session Players (Seats)
-- ============================================
create table session_players (
  id uuid primary key default uuid_generate_v4(),
  session_id uuid references game_sessions(id) on delete cascade not null,
  user_id uuid references profiles(id) on delete cascade,
  placeholder_name text,
  seat_position int check (seat_position is null or seat_position >= 0),
  seat_position_at_leave int check (seat_position_at_leave is null or seat_position_at_leave >= 0),
  team_id int check (team_id is null or team_id in (0, 1)),
  -- Game state
  life_total int not null,
  poison_counters int default 0 not null,
  has_monarch boolean default false not null,
  has_initiative boolean default false not null,
  -- Timestamps
  joined_at timestamptz default now() not null,
  left_at timestamptz,
  first_viewed_at timestamptz,
  -- Either a real user OR a placeholder, never both
  constraint check_user_or_placeholder check (
    (user_id is not null and placeholder_name is null) or
    (user_id is null and placeholder_name is not null)
  ),
  -- One seat per real player per session
  unique(session_id, user_id)
);

create unique index idx_session_players_seat
  on session_players(session_id, seat_position)
  where seat_position is not null and left_at is null;

create index idx_session_players_session on session_players(session_id);

alter table session_players enable row level security;

create policy "Anyone can view session players"
  on session_players for select
  using (true);

create policy "Users can join or be added to sessions"
  on session_players for insert
  with check (
    auth.uid() = user_id
    or exists (
      select 1 from session_players
      where session_id = session_players.session_id
      and user_id = auth.uid()
      and left_at is null
    )
    or (
      user_id is null and exists (
        select 1 from game_sessions
        where id = session_players.session_id
        and host_id = auth.uid()
      )
    )
  );

create policy "Session participants can update player state"
  on session_players for update
  using (
    exists (
      select 1 from session_players sp
      where sp.session_id = session_players.session_id
      and sp.user_id = auth.uid()
    )
  );

create policy "Users can leave sessions"
  on session_players for delete
  using (
    auth.uid() = user_id
    or (
      user_id is null and exists (
        select 1 from game_sessions
        where id = session_players.session_id
        and host_id = auth.uid()
      )
    )
  );

-- Now add winner_id FK and deferred policies (session_players exists now)
alter table game_sessions
  add constraint game_sessions_winner_id_fkey
  foreign key (winner_id) references session_players(id) on delete set null;

create policy "Session participants can delete sessions"
  on game_sessions for delete
  using (
    auth.uid() = host_id
    or exists (
      select 1 from session_players
      where session_id = game_sessions.id
      and user_id = auth.uid()
    )
  );

create policy "Session participants can update sessions"
  on game_sessions for update
  using (
    auth.uid() = host_id or
    exists (
      select 1 from session_players
      where session_id = game_sessions.id
      and user_id = auth.uid()
    )
  );

-- ============================================
-- Commander Damage Tracking
-- ============================================
create table commander_damage (
  id uuid primary key default uuid_generate_v4(),
  session_id uuid references game_sessions(id) on delete cascade not null,
  receiver_id uuid not null references session_players(id) on delete cascade,
  dealer_id uuid not null references session_players(id) on delete cascade,
  damage int default 0 not null,
  unique(session_id, receiver_id, dealer_id)
);

create index idx_commander_damage_session on commander_damage(session_id);

alter table commander_damage enable row level security;

create policy "Anyone can view commander damage"
  on commander_damage for select
  using (true);

create policy "Session participants can insert commander damage"
  on commander_damage for insert
  with check (
    exists (
      select 1 from session_players
      where session_id = commander_damage.session_id
      and user_id = auth.uid()
    )
  );

create policy "Session participants can update commander damage"
  on commander_damage for update
  using (
    exists (
      select 1 from session_players
      where session_id = commander_damage.session_id
      and user_id = auth.uid()
    )
  );

create policy "Session participants can delete commander damage"
  on commander_damage for delete
  using (
    exists (
      select 1 from session_players
      where session_id = commander_damage.session_id
      and user_id = auth.uid()
    )
  );

-- ============================================
-- Game Events (Combat Log)
-- ============================================
create table game_events (
  id uuid primary key default uuid_generate_v4(),
  session_id uuid references game_sessions(id) on delete cascade not null,
  sequence int not null,
  event_type text not null check (event_type in (
    'life_change', 'poison_change', 'commander_damage',
    'monarch_change', 'initiative_change', 'turn_change',
    'player_join', 'player_leave', 'game_start', 'game_end'
  )),
  target_player_id uuid references session_players(id) on delete set null,
  performed_by_id uuid references profiles(id) on delete set null not null,
  payload jsonb,  -- nullable: iOS model has payload: [String: String]?
  is_aggregated boolean default false not null,
  aggregation_count int default 1 not null,
  created_at timestamptz default now() not null
);

create index idx_game_events_session_seq on game_events(session_id, sequence);

alter table game_events enable row level security;

create policy "Anyone can view game events"
  on game_events for select
  using (true);

create policy "Session participants can create events"
  on game_events for insert
  with check (
    auth.uid() = performed_by_id and
    exists (
      select 1 from session_players
      where session_id = game_events.session_id
      and user_id = auth.uid()
    )
  );

create policy "Session participants can delete events (for undo)"
  on game_events for delete
  using (
    exists (
      select 1 from session_players
      where session_id = game_events.session_id
      and user_id = auth.uid()
    )
  );

-- ============================================
-- Real-time Subscriptions
-- ============================================
alter publication supabase_realtime add table session_players;
alter publication supabase_realtime add table commander_damage;
alter publication supabase_realtime add table game_sessions;
alter publication supabase_realtime add table game_events;
alter publication supabase_realtime add table friendships;

-- ============================================
-- Participant IDs Sync Trigger
-- ============================================
-- Keeps game_sessions.participant_ids in sync with session_players
-- Only tracks real users (not placeholders)

create or replace function sync_participant_ids()
returns trigger as $$
begin
  if TG_OP = 'INSERT' then
    -- Only add real users (not placeholders)
    if NEW.user_id is not null then
      update game_sessions
      set participant_ids = array_append(participant_ids, NEW.user_id::text)
      where id = NEW.session_id
        and not (participant_ids @> array[NEW.user_id::text]);
    end if;
    return NEW;
  elsif TG_OP = 'DELETE' then
    if OLD.user_id is not null then
      update game_sessions
      set participant_ids = array_remove(participant_ids, OLD.user_id::text)
      where id = OLD.session_id;
    end if;
    return OLD;
  end if;
  return null;
end;
$$ language plpgsql security definer;

create trigger sync_participant_ids_insert
  after insert on session_players
  for each row execute function sync_participant_ids();

create trigger sync_participant_ids_delete
  after delete on session_players
  for each row execute function sync_participant_ids();

-- ============================================
-- Helper Functions
-- ============================================

-- Get next sequence number (deprecated, use trigger)
create or replace function get_next_event_sequence(session_id uuid)
returns int as $$
declare
  next_seq int;
begin
  select coalesce(max(ge.sequence), 0) + 1
  into next_seq
  from game_events ge
  where ge.session_id = get_next_event_sequence.session_id;
  return next_seq;
end;
$$ language plpgsql;

-- Atomic sequence assignment trigger
create or replace function assign_event_sequence()
returns trigger as $$
begin
  perform 1 from game_sessions where id = NEW.session_id for update;
  NEW.sequence := (
    select coalesce(max(sequence), 0) + 1
    from game_events
    where session_id = NEW.session_id
  );
  return NEW;
end;
$$ language plpgsql;

create trigger game_events_sequence_trigger
  before insert on game_events
  for each row execute function assign_event_sequence();

-- Find next available seat
create or replace function get_next_seat_position(session_id uuid)
returns int as $$
declare
  next_seat int;
begin
  select coalesce(max(sp.seat_position), -1) + 1
  into next_seat
  from session_players sp
  where sp.session_id = get_next_seat_position.session_id
  and sp.left_at is null;
  return next_seat;
end;
$$ language plpgsql;

-- Generate unique session code
create or replace function generate_session_code()
returns text as $$
declare
  chars text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  result text := '';
  i int;
begin
  for i in 1..5 loop
    result := result || substr(chars, floor(random() * length(chars) + 1)::int, 1);
  end loop;
  return result;
end;
$$ language plpgsql;

-- ============================================
-- Seat Selection Functions
-- ============================================

create or replace function claim_seat(
  session_id uuid,
  seat int
) returns boolean as $$
declare
  v_session record;
  v_caller_id uuid := auth.uid();
begin
  if v_caller_id is null then
    raise exception 'Not authenticated';
  end if;

  select status, player_count into v_session
  from game_sessions where id = claim_seat.session_id for update;

  if v_session is null then
    raise exception 'Session not found';
  end if;

  if v_session.status != 'waiting' then
    raise exception 'Game already started';
  end if;

  if claim_seat.seat < 0 or claim_seat.seat >= v_session.player_count then
    raise exception 'Invalid seat position';
  end if;

  if not exists (
    select 1 from session_players sp
    where sp.session_id = claim_seat.session_id
    and sp.user_id = v_caller_id
    and sp.left_at is null
    and sp.seat_position is null
  ) then
    return false;
  end if;

  if exists (
    select 1 from session_players sp
    where sp.session_id = claim_seat.session_id
    and sp.seat_position = claim_seat.seat
    and sp.left_at is null
  ) then
    return false;
  end if;

  update session_players
  set seat_position = claim_seat.seat
  where session_players.session_id = claim_seat.session_id
  and user_id = v_caller_id
  and left_at is null;

  return true;
end;
$$ language plpgsql security definer;

-- Cycle team assignment (NULL -> 0 -> 1 -> NULL)
create or replace function cycle_team_assignment(
  session_id uuid,
  seat int
) returns int as $$
declare
  v_session record;
  v_caller_id uuid := auth.uid();
  v_player_at_seat uuid;
  v_current_team int;
  v_new_team int;
begin
  if v_caller_id is null then
    raise exception 'Not authenticated';
  end if;

  select host_id, status into v_session
  from game_sessions where id = cycle_team_assignment.session_id;

  if v_session is null then
    raise exception 'Session not found';
  end if;

  if v_session.status != 'waiting' then
    raise exception 'Cannot change teams after game started';
  end if;

  select sp.user_id, sp.team_id into v_player_at_seat, v_current_team
  from session_players sp
  where sp.session_id = cycle_team_assignment.session_id
  and sp.seat_position = cycle_team_assignment.seat
  and sp.left_at is null;

  if v_session.host_id != v_caller_id and v_player_at_seat != v_caller_id then
    raise exception 'Only the host or the seated player can change this team';
  end if;

  v_new_team := case
    when v_current_team is null then 0
    when v_current_team = 0 then 1
    else null
  end;

  update session_players
  set team_id = v_new_team
  where session_players.session_id = cycle_team_assignment.session_id
  and seat_position = cycle_team_assignment.seat
  and left_at is null;

  return v_new_team;
end;
$$ language plpgsql security definer;

-- Move player to seat or lobby
create or replace function move_player(
  session_id uuid,
  target_user_id uuid,
  destination int
) returns boolean as $$
declare
  v_session record;
  v_caller_id uuid := auth.uid();
  v_target_current_seat int;
begin
  if v_caller_id is null then
    raise exception 'Not authenticated';
  end if;

  select status, player_count into v_session
  from game_sessions where id = move_player.session_id for update;

  if v_session is null then
    raise exception 'Session not found';
  end if;

  if v_session.status != 'waiting' then
    raise exception 'Game already started';
  end if;

  if move_player.destination is not null and (move_player.destination < 0 or move_player.destination >= v_session.player_count) then
    raise exception 'Invalid seat position';
  end if;

  if not exists (
    select 1 from session_players sp
    where sp.session_id = move_player.session_id
    and sp.user_id = v_caller_id
    and sp.left_at is null
  ) then
    raise exception 'Not a session participant';
  end if;

  select sp.seat_position into v_target_current_seat
  from session_players sp
  where sp.session_id = move_player.session_id
  and sp.user_id = move_player.target_user_id
  and sp.left_at is null;

  if not found then
    return false;
  end if;

  if move_player.destination is not null then
    if exists (
      select 1 from session_players sp
      where sp.session_id = move_player.session_id
      and sp.seat_position = move_player.destination
      and sp.user_id != move_player.target_user_id
      and sp.left_at is null
    ) then
      return false;
    end if;
  end if;

  update session_players
  set seat_position = move_player.destination
  where session_players.session_id = move_player.session_id
  and user_id = move_player.target_user_id
  and left_at is null;

  return true;
end;
$$ language plpgsql security definer;

-- ============================================
-- Start Game (atomic)
-- ============================================
-- Format IDs use hyphens to match iOS: 'two-headed-giant', 'pauper-commander'

create or replace function start_game(
  session_id uuid
) returns jsonb as $$
#variable_conflict use_column
declare
  v_session record;
  v_caller_id uuid := auth.uid();
  v_seated_count int;
  v_has_commander_damage boolean;
  v_host_seat int;
  v_unassigned int;
  v_team0_count int;
  v_team1_count int;
  v_snapshot jsonb;
begin
  if v_caller_id is null then
    raise exception 'Not authenticated';
  end if;

  select gs.id, gs.host_id, gs.status, gs.player_count, gs.format_id, gs.custom_commander_damage
  into v_session
  from game_sessions gs where gs.id = start_game.session_id for update;

  if v_session is null then
    raise exception 'Session not found';
  end if;

  if v_session.host_id != v_caller_id then
    raise exception 'Only the host can start the game';
  end if;

  if v_session.status != 'waiting' then
    raise exception 'Game already started';
  end if;

  select count(*) into v_seated_count
  from session_players sp
  where sp.session_id = start_game.session_id
  and sp.seat_position is not null
  and sp.left_at is null;

  if v_seated_count < 2 then
    raise exception 'Need at least 2 seated players to start';
  end if;

  select sp.seat_position into v_host_seat
  from session_players sp
  where sp.session_id = start_game.session_id and sp.user_id = v_session.host_id and sp.left_at is null;

  if v_host_seat is null then
    raise exception 'Host must be seated to start game';
  end if;

  -- Team validation for 2HG formats (hyphens match iOS format IDs)
  if v_session.format_id in ('two-headed-giant', 'two-headed-giant-edh') then
    select count(*) into v_unassigned
    from session_players sp
    where sp.session_id = start_game.session_id
      and sp.seat_position is not null
      and sp.left_at is null
      and sp.team_id is null;

    if v_unassigned > 0 then
      raise exception 'All players must be assigned to teams for Two-Headed Giant';
    end if;

    select
      count(*) filter (where sp.team_id = 0),
      count(*) filter (where sp.team_id = 1)
    into v_team0_count, v_team1_count
    from session_players sp
    where sp.session_id = start_game.session_id
      and sp.seat_position is not null
      and sp.left_at is null;

    if v_team0_count != 2 or v_team1_count != 2 then
      raise exception 'Two-Headed Giant requires exactly 2 players per team';
    end if;
  end if;

  update game_sessions
  set status = 'active', started_at = now()
  where id = start_game.session_id;

  -- Commander damage formats (hyphens match iOS)
  v_has_commander_damage := v_session.custom_commander_damage is true
    or (v_session.custom_commander_damage is null and v_session.format_id in (
      'commander', 'cedh', 'duel-commander', 'oathbreaker', 'brawl',
      'historic-brawl', 'pauper-commander', 'two-headed-giant-edh'
    ));

  if v_has_commander_damage then
    insert into commander_damage (session_id, receiver_id, dealer_id, damage)
    select start_game.session_id, p1.id, p2.id, 0
    from session_players p1
    cross join session_players p2
    where p1.session_id = start_game.session_id
    and p2.session_id = start_game.session_id
    and p1.id != p2.id
    and p1.seat_position is not null
    and p2.seat_position is not null
    and p1.left_at is null
    and p2.left_at is null
    on conflict (session_id, receiver_id, dealer_id) do nothing;
  end if;

  select json_build_object(
    'players', (select json_agg(json_build_object(
      'player_id', sp.id, 'user_id', sp.user_id, 'placeholder_name', sp.placeholder_name,
      'life_total', sp.life_total, 'poison_counters', sp.poison_counters,
      'has_monarch', sp.has_monarch, 'has_initiative', sp.has_initiative
    )) from session_players sp where sp.session_id = start_game.session_id and sp.left_at is null),
    'commander_damage', (select coalesce(json_agg(json_build_object(
      'receiver_id', cd.receiver_id, 'dealer_id', cd.dealer_id, 'damage', cd.damage
    )), '[]'::json) from commander_damage cd where cd.session_id = start_game.session_id)
  ) into v_snapshot;

  return v_snapshot;
end;
$$ language plpgsql security definer;

-- ============================================
-- Rewind to Snapshot (atomic undo)
-- ============================================

create or replace function rewind_to_snapshot(
  session_id uuid,
  snapshot jsonb,
  delete_after_sequence int,
  restore_session_status boolean default false
) returns void as $$
#variable_conflict use_column
declare
  rec record;
begin
  perform 1 from game_sessions where id = rewind_to_snapshot.session_id for update;

  if rewind_to_snapshot.restore_session_status then
    update game_sessions
    set status = 'active', winner_id = null, is_draw = null, ended_at = null
    where id = rewind_to_snapshot.session_id;
  end if;

  for rec in select * from jsonb_array_elements(rewind_to_snapshot.snapshot->'players') loop
    update session_players set
      life_total = (rec.value->>'life_total')::int,
      poison_counters = (rec.value->>'poison_counters')::int,
      has_monarch = (rec.value->>'has_monarch')::boolean,
      has_initiative = (rec.value->>'has_initiative')::boolean
    where session_players.session_id = rewind_to_snapshot.session_id
      and session_players.id = (rec.value->>'player_id')::uuid;
  end loop;

  delete from commander_damage cd
  where cd.session_id = rewind_to_snapshot.session_id
    and not exists (
      select 1 from jsonb_array_elements(rewind_to_snapshot.snapshot->'commander_damage') as elem
      where (elem->>'receiver_id')::uuid = cd.receiver_id
        and (elem->>'dealer_id')::uuid = cd.dealer_id
    );

  for rec in select * from jsonb_array_elements(rewind_to_snapshot.snapshot->'commander_damage') loop
    if exists (select 1 from session_players sp where sp.id = (rec.value->>'receiver_id')::uuid and sp.session_id = rewind_to_snapshot.session_id)
       and exists (select 1 from session_players sp where sp.id = (rec.value->>'dealer_id')::uuid and sp.session_id = rewind_to_snapshot.session_id)
    then
      insert into commander_damage (session_id, receiver_id, dealer_id, damage)
      values (
        rewind_to_snapshot.session_id,
        (rec.value->>'receiver_id')::uuid,
        (rec.value->>'dealer_id')::uuid,
        (rec.value->>'damage')::int
      )
      on conflict (session_id, receiver_id, dealer_id)
      do update set damage = (rec.value->>'damage')::int;
    end if;
  end loop;

  delete from game_events ge
  where ge.session_id = rewind_to_snapshot.session_id and ge.sequence > rewind_to_snapshot.delete_after_sequence;
end;
$$ language plpgsql security definer;

-- ============================================
-- Undo to Event (delta-based undo)
-- ============================================

create or replace function undo_to_event(
  p_session_id uuid,
  p_target_sequence int
) returns void as $$
declare rec record;
begin
  perform 1 from game_sessions where id = p_session_id for update;
  for rec in
    select * from game_events
    where session_id = p_session_id and sequence >= p_target_sequence
    order by sequence desc
  loop
    case rec.event_type
      when 'life_change' then
        update session_players set life_total = life_total - (rec.payload->>'delta')::int
        where id = rec.target_player_id and session_id = p_session_id;
      when 'poison_change' then
        update session_players
        set poison_counters = greatest(0, poison_counters - (rec.payload->>'delta')::int)
        where id = rec.target_player_id and session_id = p_session_id;
      when 'commander_damage' then
        update commander_damage
        set damage = greatest(0, damage - (rec.payload->>'delta')::int)
        where receiver_id = rec.target_player_id
          and dealer_id = (rec.payload->>'dealer_id')::uuid
          and session_id = p_session_id;
      when 'monarch_change' then
        update session_players set has_monarch = false
        where session_id = p_session_id and has_monarch = true;
        if rec.payload->>'previous_holder_id' is not null and rec.payload->>'previous_holder_id' != '' then
          update session_players set has_monarch = true
          where id = (rec.payload->>'previous_holder_id')::uuid and session_id = p_session_id;
        end if;
      when 'initiative_change' then
        update session_players set has_initiative = false
        where session_id = p_session_id and has_initiative = true;
        if rec.payload->>'previous_holder_id' is not null and rec.payload->>'previous_holder_id' != '' then
          update session_players set has_initiative = true
          where id = (rec.payload->>'previous_holder_id')::uuid and session_id = p_session_id;
        end if;
      when 'game_end' then
        update game_sessions
        set status = 'active', winner_id = null, is_draw = false, ended_at = null
        where id = p_session_id;
      else null;
    end case;
  end loop;
  delete from game_events where session_id = p_session_id and sequence >= p_target_sequence;
end;
$$ language plpgsql security definer;

-- Transfer host to next player
create or replace function transfer_host(
  session_id uuid
) returns uuid as $$
declare
  v_new_host_id uuid;
begin
  select sp.user_id into v_new_host_id
  from session_players sp
  where sp.session_id = transfer_host.session_id
  and sp.left_at is null
  and sp.user_id is not null
  and sp.user_id != (select host_id from game_sessions where id = transfer_host.session_id)
  order by sp.joined_at asc, sp.user_id asc
  limit 1;

  if v_new_host_id is not null then
    update game_sessions
    set host_id = v_new_host_id
    where id = transfer_host.session_id;
  end if;

  return v_new_host_id;
end;
$$ language plpgsql security definer;

-- ============================================
-- Atomic Delta Functions
-- ============================================

create or replace function apply_life_delta(
  session_id uuid,
  player_id uuid,
  delta int
) returns int as $$
declare
  v_old int; v_new int;
begin
  select life_total into v_old from session_players
  where session_players.session_id = apply_life_delta.session_id
    and session_players.id = apply_life_delta.player_id;
  v_new := v_old + apply_life_delta.delta;
  update session_players set life_total = v_new
  where session_players.session_id = apply_life_delta.session_id
    and session_players.id = apply_life_delta.player_id;
  insert into game_events (session_id, event_type, target_player_id, performed_by_id, payload)
  values (apply_life_delta.session_id, 'life_change', apply_life_delta.player_id, auth.uid(),
    jsonb_build_object('delta', apply_life_delta.delta::text, 'before', v_old::text, 'after', v_new::text));
  return v_new;
end;
$$ language plpgsql security definer;

create or replace function apply_poison_delta(
  session_id uuid,
  player_id uuid,
  delta int
) returns int as $$
declare
  v_old int; v_new int;
begin
  select poison_counters into v_old from session_players
  where session_players.session_id = apply_poison_delta.session_id
    and session_players.id = apply_poison_delta.player_id;
  v_new := greatest(0, v_old + apply_poison_delta.delta);
  update session_players set poison_counters = v_new
  where session_players.session_id = apply_poison_delta.session_id
    and session_players.id = apply_poison_delta.player_id;
  insert into game_events (session_id, event_type, target_player_id, performed_by_id, payload)
  values (apply_poison_delta.session_id, 'poison_change', apply_poison_delta.player_id, auth.uid(),
    jsonb_build_object('delta', apply_poison_delta.delta::text, 'before', v_old::text, 'after', v_new::text));
  return v_new;
end;
$$ language plpgsql security definer;

create or replace function apply_commander_delta(
  session_id uuid,
  receiver_id uuid,
  dealer_id uuid,
  delta int
) returns int as $$
declare
  v_old int; v_new int;
begin
  select damage into v_old from commander_damage
  where commander_damage.session_id = apply_commander_delta.session_id
    and commander_damage.receiver_id = apply_commander_delta.receiver_id
    and commander_damage.dealer_id = apply_commander_delta.dealer_id;
  v_new := greatest(0, v_old + apply_commander_delta.delta);
  update commander_damage set damage = v_new
  where commander_damage.session_id = apply_commander_delta.session_id
    and commander_damage.receiver_id = apply_commander_delta.receiver_id
    and commander_damage.dealer_id = apply_commander_delta.dealer_id;
  insert into game_events (session_id, event_type, target_player_id, performed_by_id, payload)
  values (apply_commander_delta.session_id, 'commander_damage', apply_commander_delta.receiver_id, auth.uid(),
    jsonb_build_object('delta', apply_commander_delta.delta::text, 'before', v_old::text, 'after', v_new::text,
      'dealer_id', apply_commander_delta.dealer_id::text));
  return v_new;
end;
$$ language plpgsql security definer;

-- ============================================
-- Monarch / Initiative (atomic)
-- ============================================

create or replace function set_monarch(
  session_id uuid,
  new_holder_id uuid
) returns uuid as $$
declare
  v_previous_holder_id uuid;
begin
  select sp.id into v_previous_holder_id
  from session_players sp
  where sp.session_id = set_monarch.session_id and sp.has_monarch = true;

  update session_players
  set has_monarch = (set_monarch.new_holder_id is not null and session_players.id = set_monarch.new_holder_id)
  where session_players.session_id = set_monarch.session_id
    and (has_monarch = true or (set_monarch.new_holder_id is not null and session_players.id = set_monarch.new_holder_id));

  insert into game_events (session_id, event_type, target_player_id, performed_by_id, payload)
  values (set_monarch.session_id, 'monarch_change', set_monarch.new_holder_id, auth.uid(),
    jsonb_build_object('previous_holder_id', coalesce(v_previous_holder_id::text, '')));

  return v_previous_holder_id;
end;
$$ language plpgsql security definer;

create or replace function set_initiative(
  session_id uuid,
  new_holder_id uuid
) returns uuid as $$
declare
  v_previous_holder_id uuid;
begin
  select sp.id into v_previous_holder_id
  from session_players sp
  where sp.session_id = set_initiative.session_id and sp.has_initiative = true;

  update session_players
  set has_initiative = (set_initiative.new_holder_id is not null and session_players.id = set_initiative.new_holder_id)
  where session_players.session_id = set_initiative.session_id
    and (has_initiative = true or (set_initiative.new_holder_id is not null and session_players.id = set_initiative.new_holder_id));

  insert into game_events (session_id, event_type, target_player_id, performed_by_id, payload)
  values (set_initiative.session_id, 'initiative_change', set_initiative.new_holder_id, auth.uid(),
    jsonb_build_object('previous_holder_id', coalesce(v_previous_holder_id::text, '')));

  return v_previous_holder_id;
end;
$$ language plpgsql security definer;

-- ============================================
-- Placeholder Player Functions
-- ============================================

create or replace function get_placeholder_names()
returns text[] as $$
begin
  return array['Jace', 'Chandra', 'Liliana', 'Nissa', 'Gideon',
               'Ajani', 'Teferi', 'Sorin', 'Vraska', 'Kaya'];
end;
$$ language plpgsql immutable;

-- Starting life helper (shared by add_placeholder, fill_empty_seats, join_session_by_code)
-- Format IDs use hyphens to match iOS
create or replace function get_starting_life(format_id text, custom_starting_life int)
returns int as $$
begin
  return coalesce(get_starting_life.custom_starting_life,
    case get_starting_life.format_id
      when 'commander' then 40
      when 'cedh' then 40
      when 'pauper-commander' then 40
      when 'oathbreaker' then 20
      when 'brawl' then 25
      when 'historic-brawl' then 25
      when 'duel-commander' then 20
      when 'two-headed-giant' then 30
      when 'two-headed-giant-edh' then 60
      when 'archenemy' then 40
      when 'planechase' then 20
      else 20
    end);
end;
$$ language plpgsql immutable;

-- Add a single placeholder player
create or replace function add_placeholder(
  session_id uuid,
  seat_position int default null,
  name text default null
) returns jsonb as $$
declare
  v_session record;
  v_caller_id uuid := auth.uid();
  v_starting_life int;
  v_used_names text[];
  v_available_names text[];
  v_placeholder_name text;
  v_seat int;
  v_player_id uuid;
begin
  if v_caller_id is null then
    raise exception 'Not authenticated';
  end if;

  select gs.id, gs.host_id, gs.status, gs.player_count, gs.format_id, gs.custom_starting_life
  into v_session
  from game_sessions gs where gs.id = add_placeholder.session_id for update;

  if v_session is null then
    raise exception 'Session not found';
  end if;

  if v_session.host_id != v_caller_id then
    raise exception 'Only the host can add placeholder players';
  end if;

  if v_session.status != 'waiting' then
    raise exception 'Can only add placeholders to waiting games';
  end if;

  if (select count(*) from session_players sp where sp.session_id = add_placeholder.session_id and sp.left_at is null) >= v_session.player_count then
    raise exception 'Session is full';
  end if;

  v_starting_life := get_starting_life(v_session.format_id, v_session.custom_starting_life);

  if add_placeholder.name is not null then
    v_placeholder_name := add_placeholder.name;
  else
    select array_agg(sp.placeholder_name) into v_used_names
    from session_players sp
    where sp.session_id = add_placeholder.session_id and sp.placeholder_name is not null;

    select array_agg(n) into v_available_names
    from unnest(get_placeholder_names()) as n
    where n != all(coalesce(v_used_names, array[]::text[]));

    if array_length(v_available_names, 1) is null then
      raise exception 'No available placeholder names';
    end if;

    v_placeholder_name := v_available_names[1];
  end if;

  if add_placeholder.seat_position is not null then
    if add_placeholder.seat_position < 0 or add_placeholder.seat_position >= v_session.player_count then
      raise exception 'Invalid seat position';
    end if;
    if exists (select 1 from session_players sp where sp.session_id = add_placeholder.session_id and sp.seat_position = add_placeholder.seat_position and sp.left_at is null) then
      raise exception 'Seat already occupied';
    end if;
    v_seat := add_placeholder.seat_position;
  else
    select s.seat into v_seat
    from generate_series(0, v_session.player_count - 1) as s(seat)
    where not exists (
      select 1 from session_players sp
      where sp.session_id = add_placeholder.session_id
      and sp.seat_position = s.seat
      and sp.left_at is null
    )
    order by s.seat
    limit 1;
  end if;

  insert into session_players (
    session_id, user_id, placeholder_name, seat_position,
    life_total, poison_counters, has_monarch, has_initiative
  ) values (
    add_placeholder.session_id, null, v_placeholder_name, v_seat,
    v_starting_life, 0, false, false
  )
  returning id into v_player_id;

  return jsonb_build_object(
    'id', v_player_id,
    'placeholder_name', v_placeholder_name,
    'seat_position', v_seat
  );
end;
$$ language plpgsql security definer;

-- Remove a placeholder player
create or replace function remove_placeholder(
  session_id uuid,
  player_id uuid
) returns boolean as $$
declare
  v_session record;
  v_caller_id uuid := auth.uid();
  v_player record;
begin
  if v_caller_id is null then
    raise exception 'Not authenticated';
  end if;

  select host_id, status into v_session
  from game_sessions where id = remove_placeholder.session_id;

  if v_session is null then
    raise exception 'Session not found';
  end if;

  if v_session.host_id != v_caller_id then
    raise exception 'Only the host can remove placeholder players';
  end if;

  select sp.id, sp.user_id, sp.placeholder_name into v_player
  from session_players sp
  where sp.id = remove_placeholder.player_id and sp.session_id = remove_placeholder.session_id;

  if v_player is null then
    raise exception 'Player not found';
  end if;

  if v_player.user_id is not null then
    raise exception 'Cannot remove real players with this function';
  end if;

  delete from session_players where session_players.id = remove_placeholder.player_id;

  return true;
end;
$$ language plpgsql security definer;

-- Fill all empty seats with placeholders
create or replace function fill_empty_seats(
  session_id uuid
) returns jsonb as $$
declare
  v_session record;
  v_caller_id uuid := auth.uid();
  v_starting_life int;
  v_used_names text[];
  v_available_names text[];
  v_empty_seats int[];
  v_seat int;
  v_name text;
  v_name_idx int := 1;
  v_created jsonb := '[]'::jsonb;
  v_player_id uuid;
begin
  if v_caller_id is null then
    raise exception 'Not authenticated';
  end if;

  select gs.id, gs.host_id, gs.status, gs.player_count, gs.format_id, gs.custom_starting_life
  into v_session
  from game_sessions gs where gs.id = fill_empty_seats.session_id for update;

  if v_session is null then
    raise exception 'Session not found';
  end if;

  if v_session.host_id != v_caller_id then
    raise exception 'Only the host can fill empty seats';
  end if;

  if v_session.status != 'waiting' then
    raise exception 'Can only fill seats in waiting games';
  end if;

  v_starting_life := get_starting_life(v_session.format_id, v_session.custom_starting_life);

  select array_agg(sp.placeholder_name) into v_used_names
  from session_players sp
  where sp.session_id = fill_empty_seats.session_id and sp.placeholder_name is not null;

  select array_agg(n) into v_available_names
  from unnest(get_placeholder_names()) as n
  where n != all(coalesce(v_used_names, array[]::text[]));

  select array_agg(s.seat order by s.seat) into v_empty_seats
  from generate_series(0, v_session.player_count - 1) as s(seat)
  where not exists (
    select 1 from session_players sp
    where sp.session_id = fill_empty_seats.session_id
    and sp.seat_position = s.seat
    and sp.left_at is null
  );

  if v_empty_seats is not null then
    foreach v_seat in array v_empty_seats loop
      if v_name_idx > coalesce(array_length(v_available_names, 1), 0) then
        exit;
      end if;

      v_name := v_available_names[v_name_idx];
      v_name_idx := v_name_idx + 1;

      insert into session_players (
        session_id, user_id, placeholder_name, seat_position,
        life_total, poison_counters, has_monarch, has_initiative
      ) values (
        fill_empty_seats.session_id, null, v_name, v_seat,
        v_starting_life, 0, false, false
      )
      returning id into v_player_id;

      v_created := v_created || jsonb_build_object(
        'id', v_player_id,
        'placeholder_name', v_name,
        'seat_position', v_seat
      );
    end loop;
  end if;

  return v_created;
end;
$$ language plpgsql security definer;

-- ============================================
-- Join Session by Code (RPC)
-- ============================================
-- Called by iOS: supabase.joinSessionByCode(code)
-- Returns: { session_id, player_id }

create or replace function join_session_by_code(code text)
returns jsonb as $$
declare
  v_caller_id uuid := auth.uid();
  v_session record;
  v_starting_life int;
  v_player_id uuid;
  v_seat int;
begin
  if v_caller_id is null then
    raise exception 'Not authenticated';
  end if;

  -- Find waiting session by code (case-insensitive)
  select gs.id, gs.format_id, gs.custom_starting_life, gs.player_count, gs.status
  into v_session
  from game_sessions gs
  where upper(gs.code) = upper(join_session_by_code.code)
  for update;

  if v_session is null then
    raise exception 'Session not found';
  end if;

  if v_session.status != 'waiting' then
    raise exception 'Game already started';
  end if;

  -- Check caller not already in session (active)
  if exists (
    select 1 from session_players sp
    where sp.session_id = v_session.id
    and sp.user_id = v_caller_id
    and sp.left_at is null
  ) then
    -- Already in session, return existing player
    select sp.id into v_player_id
    from session_players sp
    where sp.session_id = v_session.id
    and sp.user_id = v_caller_id
    and sp.left_at is null;

    return jsonb_build_object(
      'session_id', v_session.id,
      'player_id', v_player_id
    );
  end if;

  -- Get starting life for format
  v_starting_life := get_starting_life(v_session.format_id, v_session.custom_starting_life);

  -- Check if caller previously left this session (re-join)
  select sp.id into v_player_id
  from session_players sp
  where sp.session_id = v_session.id
  and sp.user_id = v_caller_id
  and sp.left_at is not null;

  if v_player_id is not null then
    -- Reactivate the old row
    v_seat := null;
    if v_session.player_count = 2 then
      if (select count(*) from session_players sp
          where sp.session_id = v_session.id and sp.seat_position is not null and sp.left_at is null) = 1 then
        select case when sp.seat_position = 0 then 1 else 0 end into v_seat
        from session_players sp
        where sp.session_id = v_session.id and sp.seat_position is not null and sp.left_at is null
        limit 1;
      end if;
    end if;

    update session_players
    set left_at = null,
        seat_position_at_leave = null,
        seat_position = v_seat,
        life_total = v_starting_life,
        poison_counters = 0,
        has_monarch = false,
        has_initiative = false
    where id = v_player_id;

    return jsonb_build_object('session_id', v_session.id, 'player_id', v_player_id);
  end if;

  -- Check session not full
  if (select count(*) from session_players sp where sp.session_id = v_session.id and sp.left_at is null) >= v_session.player_count then
    raise exception 'Session is full';
  end if;

  -- Auto-assign seat for 2-player formats if exactly 1 seated player
  v_seat := null;
  if v_session.player_count = 2 then
    if (select count(*) from session_players sp
        where sp.session_id = v_session.id and sp.seat_position is not null and sp.left_at is null) = 1 then
      select case when sp.seat_position = 0 then 1 else 0 end into v_seat
      from session_players sp
      where sp.session_id = v_session.id and sp.seat_position is not null and sp.left_at is null
      limit 1;
    end if;
  end if;

  -- Insert session_player row (trigger will sync participant_ids)
  insert into session_players (
    session_id, user_id, life_total, poison_counters, has_monarch, has_initiative, seat_position
  ) values (
    v_session.id, v_caller_id, v_starting_life, 0, false, false, v_seat
  )
  returning id into v_player_id;

  return jsonb_build_object(
    'session_id', v_session.id,
    'player_id', v_player_id
  );
end;
$$ language plpgsql security definer;

-- ============================================
-- join_session: join by session_id (for friend list joins)
-- ============================================
create or replace function join_session(session_id uuid)
returns jsonb as $$
declare
  v_caller_id uuid := auth.uid();
  v_session record;
  v_starting_life int;
  v_player_id uuid;
  v_seat int;
begin
  if v_caller_id is null then
    raise exception 'Not authenticated';
  end if;

  select gs.id, gs.format_id, gs.custom_starting_life, gs.player_count, gs.status
  into v_session
  from game_sessions gs
  where gs.id = join_session.session_id
  for update;

  if v_session is null then
    raise exception 'Session not found';
  end if;

  if v_session.status != 'waiting' then
    raise exception 'Game already started';
  end if;

  -- Check caller not already in session
  if exists (
    select 1 from session_players sp
    where sp.session_id = v_session.id
    and sp.user_id = v_caller_id
    and sp.left_at is null
  ) then
    -- Already in session, return existing player
    select sp.id into v_player_id
    from session_players sp
    where sp.session_id = v_session.id
    and sp.user_id = v_caller_id
    and sp.left_at is null;

    return jsonb_build_object(
      'session_id', v_session.id,
      'player_id', v_player_id
    );
  end if;

  v_starting_life := get_starting_life(v_session.format_id, v_session.custom_starting_life);

  -- Check if caller previously left this session (re-join)
  select sp.id into v_player_id
  from session_players sp
  where sp.session_id = v_session.id
  and sp.user_id = v_caller_id
  and sp.left_at is not null;

  if v_player_id is not null then
    -- Reactivate the old row
    v_seat := null;
    if v_session.player_count = 2 then
      if (select count(*) from session_players sp
          where sp.session_id = v_session.id and sp.seat_position is not null and sp.left_at is null) = 1 then
        select case when sp.seat_position = 0 then 1 else 0 end into v_seat
        from session_players sp
        where sp.session_id = v_session.id and sp.seat_position is not null and sp.left_at is null
        limit 1;
      end if;
    end if;

    update session_players
    set left_at = null,
        seat_position_at_leave = null,
        seat_position = v_seat,
        life_total = v_starting_life,
        poison_counters = 0,
        has_monarch = false,
        has_initiative = false
    where id = v_player_id;

    return jsonb_build_object('session_id', v_session.id, 'player_id', v_player_id);
  end if;

  -- Check session not full
  if (select count(*) from session_players sp where sp.session_id = v_session.id and sp.left_at is null) >= v_session.player_count then
    raise exception 'Session is full';
  end if;

  -- Auto-assign seat for 2-player formats if exactly 1 seated player
  v_seat := null;
  if v_session.player_count = 2 then
    if (select count(*) from session_players sp
        where sp.session_id = v_session.id and sp.seat_position is not null and sp.left_at is null) = 1 then
      -- Assign the other seat (0 or 1)
      select case when sp.seat_position = 0 then 1 else 0 end into v_seat
      from session_players sp
      where sp.session_id = v_session.id and sp.seat_position is not null and sp.left_at is null
      limit 1;
    end if;
  end if;

  insert into session_players (
    session_id, user_id, life_total, poison_counters, has_monarch, has_initiative, seat_position
  ) values (
    v_session.id, v_caller_id, v_starting_life, 0, false, false, v_seat
  )
  returning id into v_player_id;

  return jsonb_build_object(
    'session_id', v_session.id,
    'player_id', v_player_id
  );
end;
$$ language plpgsql security definer;

-- ============================================
-- leave_session: leave a session, transfer host if needed, end if empty
-- ============================================
create or replace function leave_session(session_id uuid)
returns jsonb as $$
declare
  v_caller_id uuid := auth.uid();
  v_session record;
  v_player_id uuid;
  v_remaining_real int;
  v_new_host_id uuid;
begin
  if v_caller_id is null then
    raise exception 'Not authenticated';
  end if;

  select gs.id, gs.host_id, gs.status
  into v_session
  from game_sessions gs
  where gs.id = leave_session.session_id
  for update;

  if v_session is null then
    raise exception 'Session not found';
  end if;

  -- Find the caller's player row
  select sp.id into v_player_id
  from session_players sp
  where sp.session_id = v_session.id
  and sp.user_id = v_caller_id
  and sp.left_at is null;

  if v_player_id is null then
    raise exception 'Not in this session';
  end if;

  -- Mark player as left (preserve seat position)
  update session_players
  set left_at = now(),
      seat_position_at_leave = seat_position,
      seat_position = null
  where id = v_player_id;

  -- Count remaining real (non-placeholder) players
  select count(*) into v_remaining_real
  from session_players sp
  where sp.session_id = v_session.id
  and sp.user_id is not null
  and sp.left_at is null;

  -- If no real players remain, end the session
  if v_remaining_real = 0 then
    update game_sessions
    set status = 'ended', ended_at = now()
    where id = v_session.id;

    return jsonb_build_object('action', 'ended');
  end if;

  -- If caller was host, transfer host
  if v_session.host_id = v_caller_id then
    select sp.user_id into v_new_host_id
    from session_players sp
    where sp.session_id = v_session.id
    and sp.user_id is not null
    and sp.left_at is null
    order by sp.joined_at asc
    limit 1;

    update game_sessions
    set host_id = v_new_host_id
    where id = v_session.id;

    return jsonb_build_object('action', 'transferred', 'new_host_id', v_new_host_id);
  end if;

  return jsonb_build_object('action', 'left');
end;
$$ language plpgsql security definer;

-- ============================================
-- send_friend_request: prevents duplicates, auto-accepts reverse pending
-- ============================================
create or replace function send_friend_request(friend_id uuid)
returns jsonb as $$
declare
  v_caller_id uuid := auth.uid();
  v_existing record;
begin
  if v_caller_id is null then
    raise exception 'Not authenticated';
  end if;

  if v_caller_id = send_friend_request.friend_id then
    raise exception 'Cannot add yourself';
  end if;

  -- Check if friendship exists in either direction
  select f.id, f.user_id, f.friend_id, f.status
  into v_existing
  from friendships f
  where (f.user_id = v_caller_id and f.friend_id = send_friend_request.friend_id)
     or (f.user_id = send_friend_request.friend_id and f.friend_id = v_caller_id)
  limit 1;

  if v_existing is not null then
    if v_existing.status = 'accepted' then
      return jsonb_build_object('action', 'already_friends');
    end if;

    -- If the OTHER person sent a pending request to us, auto-accept
    if v_existing.status = 'pending' and v_existing.user_id = send_friend_request.friend_id then
      update friendships set status = 'accepted' where id = v_existing.id;
      return jsonb_build_object('action', 'accepted');
    end if;

    -- Our own pending request already exists
    return jsonb_build_object('action', 'already_pending');
  end if;

  -- No existing relationship, create new pending request
  insert into friendships (user_id, friend_id, status)
  values (v_caller_id, send_friend_request.friend_id, 'pending');

  return jsonb_build_object('action', 'sent');
end;
$$ language plpgsql security definer;

-- ============================================
-- Backfill: create profiles for existing auth.users
-- (auth.users survives nuke — it's managed by Supabase)
-- ============================================
insert into profiles (id, avatar_url)
select id, raw_user_meta_data->>'avatar_url'
from auth.users
on conflict (id) do nothing;
