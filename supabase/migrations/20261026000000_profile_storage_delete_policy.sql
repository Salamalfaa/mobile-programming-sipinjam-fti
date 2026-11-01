drop policy if exists "Users can delete their own documents" on storage.objects;
create policy "Users can delete their own documents"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'student-documents'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );
