-- Almond House Accounts Desk — Supabase setup
-- Paste the entire file into Supabase SQL Editor and run. Safe to re-run.

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default '',
  role text not null default 'uploader' check (role in ('uploader','poster','admin')),
  created_at timestamptz not null default now()
);
create table if not exists public.invoices (
  id uuid primary key default gen_random_uuid(),
  vendor_name text, vendor_gstin text, invoice_number text, invoice_date date, due_date date,
  document_type text not null default 'Tax Invoice',
  status text not null default 'unposted' check (status in ('unposted','work_in_progress','query_raised','posted','paid','on_hold','cancelled','filed')),
  taxable_value numeric(14,2), gst_total numeric(14,2), total numeric(14,2), paid_total numeric(14,2) not null default 0,
  posting_notes text, checked boolean not null default false,
  storage_path text, original_filename text, mime_type text, file_size bigint,
  uploader_id uuid not null references auth.users(id), assigned_to uuid references auth.users(id),
  posted_by uuid references auth.users(id), posted_by_name text, posted_at timestamptz, erp_reference text,
  query_reason text, previous_status text, reopen_reason text,
  tags text[] not null default '{}', created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.activity (
  id bigint generated always as identity primary key, invoice_id uuid references public.invoices(id) on delete cascade,
  actor_id uuid references auth.users(id), action text not null, details jsonb not null default '{}', created_at timestamptz not null default now()
);
create table if not exists public.comments (
  id bigint generated always as identity primary key, invoice_id uuid not null references public.invoices(id) on delete cascade,
  author_id uuid not null references auth.users(id), body text not null check (char_length(body) between 1 and 3000), created_at timestamptz not null default now()
);
create table if not exists public.payments (
  id bigint generated always as identity primary key, invoice_id uuid not null references public.invoices(id) on delete cascade,
  amount numeric(14,2) not null check (amount > 0), paid_on date not null, reference text, recorded_by uuid not null references auth.users(id), created_at timestamptz not null default now()
);
create table if not exists public.approvals (
  id bigint generated always as identity primary key, invoice_id uuid not null references public.invoices(id) on delete cascade,
  requested_by uuid not null references auth.users(id), status text not null default 'requested' check(status in ('requested','approved','rejected')),
  reason text, decision_reason text, decided_by uuid references auth.users(id), created_at timestamptz not null default now(), decided_at timestamptz
);

create index if not exists invoices_created_idx on public.invoices(created_at desc);
create index if not exists invoices_status_idx on public.invoices(status);
create index if not exists invoices_vendor_idx on public.invoices(vendor_gstin, invoice_number);
create index if not exists comments_invoice_idx on public.comments(invoice_id, created_at);
create index if not exists activity_invoice_idx on public.activity(invoice_id, created_at desc);

create or replace function public.current_role() returns text language sql stable security definer set search_path=public as $$ select role from public.profiles where id=auth.uid() $$;
create or replace function public.is_admin() returns boolean language sql stable security definer set search_path=public as $$ select coalesce(public.current_role()='admin',false) $$;
create or replace function public.log_activity(p_invoice uuid,p_action text,p_details jsonb default '{}'::jsonb) returns void language sql security definer set search_path=public as $$ insert into public.activity(invoice_id,actor_id,action,details) values(p_invoice,auth.uid(),p_action,coalesce(p_details,'{}'::jsonb)) $$;

create or replace function public.handle_new_user() returns trigger language plpgsql security definer set search_path=public as $$ begin insert into public.profiles(id,display_name,role) values(new.id,coalesce(new.raw_user_meta_data->>'display_name',''), 'uploader') on conflict(id) do nothing; return new; end $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users for each row execute procedure public.handle_new_user();

create or replace function public.start_work(p_invoice_id uuid) returns void language plpgsql security definer set search_path=public as $$ declare v public.invoices; begin if public.current_role() not in ('poster','admin') then raise exception 'not authorized'; end if; select * into v from public.invoices where id=p_invoice_id for update; if not found or v.status not in ('unposted','on_hold') then raise exception 'invoice is not available to start'; end if; update public.invoices set status='work_in_progress',assigned_to=auth.uid(),updated_at=now() where id=p_invoice_id; perform public.log_activity(p_invoice_id,'work_started','{}'); end $$;
create or replace function public.raise_issue(p_invoice_id uuid,p_reason text) returns void language plpgsql security definer set search_path=public as $$ declare v public.invoices; begin if public.current_role() not in ('poster','admin') then raise exception 'not authorized'; end if; if length(trim(coalesce(p_reason,'')))=0 then raise exception 'issue reason is required'; end if; select * into v from public.invoices where id=p_invoice_id for update; if v.status not in ('work_in_progress','unposted') then raise exception 'invoice cannot be flagged from its current status'; end if; update public.invoices set previous_status=v.status,status='query_raised',query_reason=trim(p_reason),assigned_to=auth.uid(),updated_at=now() where id=p_invoice_id; perform public.log_activity(p_invoice_id,'issue_raised',jsonb_build_object('reason',trim(p_reason))); end $$;
create or replace function public.clear_issue(p_invoice_id uuid) returns void language plpgsql security definer set search_path=public as $$ declare v public.invoices; begin if public.current_role() not in ('poster','admin') then raise exception 'not authorized'; end if; select * into v from public.invoices where id=p_invoice_id for update; if v.status<>'query_raised' then raise exception 'no open issue'; end if; update public.invoices set status=coalesce(v.previous_status,'work_in_progress'),previous_status=null,query_reason=null,updated_at=now() where id=p_invoice_id; perform public.log_activity(p_invoice_id,'issue_cleared','{}'); end $$;
create or replace function public.post_invoice(p_invoice_id uuid,p_erp_reference text) returns void language plpgsql security definer set search_path=public as $$ declare v public.invoices; begin if public.current_role() not in ('poster','admin') then raise exception 'not authorized'; end if; if length(trim(coalesce(p_erp_reference,'')))=0 then raise exception 'ERP reference is required'; end if; select * into v from public.invoices where id=p_invoice_id for update; if v.status<>'work_in_progress' then raise exception 'invoice must be in progress before posting'; end if; if v.assigned_to<>auth.uid() and public.current_role()<>'admin' then raise exception 'not assigned to you'; end if; update public.invoices set status='posted',erp_reference=trim(p_erp_reference),posted_by=auth.uid(),posted_by_name=coalesce((select display_name from public.profiles where id=auth.uid()),''),posted_at=now(),updated_at=now() where id=p_invoice_id; perform public.log_activity(p_invoice_id,'posted',jsonb_build_object('erp_reference',trim(p_erp_reference))); end $$;
create or replace function public.correct_erp_reference(p_invoice_id uuid,p_erp_reference text) returns void language plpgsql security definer set search_path=public as $$ declare v public.invoices; begin if public.current_role() not in ('poster','admin') then raise exception 'not authorized'; end if; if length(trim(coalesce(p_erp_reference,'')))=0 then raise exception 'ERP reference is required'; end if; select * into v from public.invoices where id=p_invoice_id for update; if v.status not in ('posted','paid') then raise exception 'invoice is not posted'; end if; update public.invoices set erp_reference=trim(p_erp_reference),updated_at=now() where id=p_invoice_id; perform public.log_activity(p_invoice_id,'erp_reference_corrected',jsonb_build_object('old',v.erp_reference,'new',trim(p_erp_reference))); end $$;
create or replace function public.reopen_invoice(p_invoice_id uuid,p_reason text) returns void language plpgsql security definer set search_path=public as $$ declare v public.invoices; begin if public.current_role() not in ('poster','admin') then raise exception 'not authorized'; end if; if length(trim(coalesce(p_reason,'')))=0 then raise exception 'reopen reason is required'; end if; select * into v from public.invoices where id=p_invoice_id for update; if v.status not in ('posted','paid') then raise exception 'invoice is not posted'; end if; if v.paid_total>0 then raise exception 'invoice with payments cannot be reopened'; end if; update public.invoices set status='work_in_progress',assigned_to=auth.uid(),reopen_reason=trim(p_reason),posted_by=null,posted_by_name=null,posted_at=null,updated_at=now() where id=p_invoice_id; perform public.log_activity(p_invoice_id,'reopened',jsonb_build_object('reason',trim(p_reason))); end $$;
create or replace function public.record_payment(p_invoice_id uuid,p_amount numeric,p_paid_on date,p_reference text default null) returns void language plpgsql security definer set search_path=public as $$ declare v public.invoices; new_paid numeric; begin if public.current_role() not in ('poster','admin') then raise exception 'not authorized'; end if; select * into v from public.invoices where id=p_invoice_id for update; if v.status not in ('posted','paid') then raise exception 'only posted invoices can receive payments'; end if; if p_amount<=0 or v.total is null then raise exception 'payment amount must be positive and invoice total must be entered'; end if; new_paid:=v.paid_total+p_amount; if new_paid>v.total then raise exception 'payment exceeds outstanding balance'; end if; insert into public.payments(invoice_id,amount,paid_on,reference,recorded_by) values(p_invoice_id,p_amount,p_paid_on,nullif(trim(p_reference),''),auth.uid()); update public.invoices set paid_total=new_paid,status=case when new_paid>=v.total then 'paid' else 'posted' end,updated_at=now() where id=p_invoice_id; perform public.log_activity(p_invoice_id,'payment_recorded',jsonb_build_object('amount',p_amount,'paid_on',p_paid_on)); end $$;
create or replace function public.add_comment(p_invoice_id uuid,p_body text) returns void language plpgsql security definer set search_path=public as $$ begin if auth.uid() is null or length(trim(coalesce(p_body,''))) not between 1 and 3000 then raise exception 'comment must be between 1 and 3000 characters'; end if; insert into public.comments(invoice_id,author_id,body) values(p_invoice_id,auth.uid(),trim(p_body)); perform public.log_activity(p_invoice_id,'comment_added','{}'); end $$;

alter table public.profiles enable row level security;
alter table public.invoices enable row level security;
alter table public.activity enable row level security;
alter table public.comments enable row level security;
alter table public.payments enable row level security;
alter table public.approvals enable row level security;
drop policy if exists "profiles read own or admin" on public.profiles;
create policy "profiles read own or admin" on public.profiles for select to authenticated using (id=auth.uid() or public.is_admin());
drop policy if exists "admin manage profiles" on public.profiles;
create policy "admin manage profiles" on public.profiles for update to authenticated using(public.is_admin()) with check(public.is_admin());
drop policy if exists "signed in read invoices" on public.invoices;
create policy "signed in read invoices" on public.invoices for select to authenticated using(true);
drop policy if exists "uploader insert invoice" on public.invoices;
create policy "uploader insert invoice" on public.invoices for insert to authenticated with check(uploader_id=auth.uid() and public.current_role() in ('uploader','admin'));
drop policy if exists "admin delete invoices" on public.invoices;
create policy "admin delete invoices" on public.invoices for delete to authenticated using(public.is_admin());
drop policy if exists "read activity" on public.activity;
create policy "read activity" on public.activity for select to authenticated using(true);
drop policy if exists "read comments" on public.comments;
create policy "read comments" on public.comments for select to authenticated using(true);
drop policy if exists "read payments" on public.payments;
create policy "read payments" on public.payments for select to authenticated using(true);
drop policy if exists "read approvals" on public.approvals;
create policy "read approvals" on public.approvals for select to authenticated using(true);

revoke update on public.invoices from authenticated;
revoke insert,update,delete on public.activity,public.comments,public.payments,public.approvals from authenticated;
grant select,insert,delete on public.invoices to authenticated;
grant select on public.profiles,public.activity,public.comments,public.payments,public.approvals to authenticated;
grant update(display_name,role) on public.profiles to authenticated;
grant execute on function public.start_work(uuid),public.raise_issue(uuid,text),public.clear_issue(uuid),public.post_invoice(uuid,text),public.correct_erp_reference(uuid,text),public.reopen_invoice(uuid,text),public.record_payment(uuid,numeric,date,text),public.add_comment(uuid,text) to authenticated;

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values('invoice-documents','invoice-documents',false,15728640,array['application/pdf','image/jpeg','image/png','application/vnd.openxmlformats-officedocument.spreadsheetml.sheet','application/vnd.ms-excel','text/csv','application/octet-stream']) on conflict(id) do update set public=false,file_size_limit=15728640;
drop policy if exists "signed in read invoice documents" on storage.objects;
create policy "signed in read invoice documents" on storage.objects for select to authenticated using(bucket_id='invoice-documents');
drop policy if exists "users upload own invoice documents" on storage.objects;
create policy "users upload own invoice documents" on storage.objects for insert to authenticated with check(bucket_id='invoice-documents' and (storage.foldername(name))[1]=auth.uid()::text);
drop policy if exists "users delete own or admin invoice documents" on storage.objects;
create policy "users delete own or admin invoice documents" on storage.objects for delete to authenticated using(bucket_id='invoice-documents' and ((storage.foldername(name))[1]=auth.uid()::text or public.is_admin()));

-- Add invoices to the realtime publication, if not already present.
do $$ begin alter publication supabase_realtime add table public.invoices; exception when duplicate_object then null; when undefined_object then null; end $$;
