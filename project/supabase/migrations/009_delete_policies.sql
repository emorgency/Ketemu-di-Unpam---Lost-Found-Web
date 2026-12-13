-- Migration 009: DELETE policy untuk laporan & barang (admin & officer)
-- Izinkan LOST_FOUND_OFFICER dan ADMIN menghapus laporan dan barang yang melanggar.

-- lost_reports: DELETE
drop policy if exists p_lost_delete on public.lost_reports;
create policy p_lost_delete on public.lost_reports
  for delete using (public.is_officer());

-- found_reports: DELETE
drop policy if exists p_found_delete on public.found_reports;
create policy p_found_delete on public.found_reports
  for delete using (public.is_officer());

-- items: DELETE (hapus barang beserta laporan terkait via cascade)
drop policy if exists p_items_delete on public.items;
create policy p_items_delete on public.items
  for delete using (public.is_officer());

-- claims: DELETE (admin/officer dapat menghapus klaim)
drop policy if exists p_claims_delete on public.claims;
create policy p_claims_delete on public.claims
  for delete using (public.is_officer());

-- notifications: DELETE (admin/officer dapat menghapus notifikasi)
drop policy if exists p_notif_delete on public.notifications;
create policy p_notif_delete on public.notifications
  for delete using (public.is_officer());

-- audit_logs: DELETE (hanya ADMIN, via trigger/app; RLS mencegah non-admin)
drop policy if exists p_audit_delete on public.audit_logs;
create policy p_audit_delete on public.audit_logs
  for delete using (public.current_role() = 'ADMIN');
