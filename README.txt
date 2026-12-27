Alakhawayn store v2
Upload index.html, logo.jpg, config.js to GitHub repository root.
Supabase setup: create project, run setup.sql once in SQL Editor, set project URL and publishable key in config.js (never use service_role key). Enable email auth. Create admin user in Authentication, then insert their UUID into public.admins in SQL Editor.
Example: insert into public.admins(id) values ('ADMIN_USER_UUID');
Set site URL in Supabase Auth settings to your GitHub Pages URL.
Admin must add shipping province entries before orders can be placed.
WhatsApp uses 07753252577. Online payments are not integrated.
