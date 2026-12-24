-- تطبيق تعلّم الإنجليزية — جداول Supabase
-- الصق هذا الملف في Supabase Dashboard > SQL Editor ثم Run

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text,
  level text not null default 'beginner',
  goal text not null default 'conversation',
  created_at timestamptz not null default now()
);

create table public.user_progress (
  user_id uuid primary key references auth.users (id) on delete cascade,
  completed_lessons text[] not null default '{}',
  favorite_lessons text[] not null default '{}',
  favorite_phrases text[] not null default '{}',
  streak_days int not null default 0,
  last_active_day date,
  last_lesson_id text,
  dark_mode boolean not null default false,
  speech_rate double precision not null default 0.45,
  updated_at timestamptz not null default now()
);

create table public.quiz_results (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  category text not null,
  score int not null,
  total int not null,
  created_at timestamptz not null default now()
);

create table public.subscriptions (
  user_id uuid primary key references auth.users (id) on delete cascade,
  plan text not null default 'free' check (plan in ('free', 'pro')),
  status text not null default 'inactive',
  source text,
  purchase_token text,
  started_at timestamptz,
  expires_at timestamptz,
  updated_at timestamptz not null default now()
);

create table public.device_tokens (
  user_id uuid not null references auth.users (id) on delete cascade,
  fcm_token text not null,
  platform text not null default 'android',
  updated_at timestamptz not null default now(),
  primary key (user_id, fcm_token)
);

-- الأمان: كل مستخدم يرى بياناته فقط
alter table public.profiles enable row level security;
alter table public.user_progress enable row level security;
alter table public.quiz_results enable row level security;
alter table public.subscriptions enable row level security;
alter table public.device_tokens enable row level security;

create policy "own profile" on public.profiles
  for all using (auth.uid() = id) with check (auth.uid() = id);
create policy "own progress" on public.user_progress
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "own quiz results" on public.quiz_results
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "read own subscription" on public.subscriptions
  for select using (auth.uid() = user_id);
create policy "own device tokens" on public.device_tokens
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
-- ملحوظة: كتابة subscriptions تتم من الخادم فقط (service_role) بعد التحقق من الشراء.
