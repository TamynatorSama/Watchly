# Watchly (Online Edition)

Watchly is a cross-platform Flutter streaming discovery app for mobile and desktop (Windows/macOS/Linux) with optional **Supabase** cloud sync for watch history and full **Guest Mode** support.

## Features

- **Cross-Platform UI**: Dedicated mobile navigation and animated PC sidebar layout with keyboard shortcuts (`Ctrl+K`, `Alt+1..5`).
- **Optional Cloud Sync (Supabase)**: Sign in or create an account to automatically merge and sync your Continue Watching history and display name across mobile and PC.
- **Guest Mode First**: Works 100% locally without an account; local history merges automatically if you sign in later.
- **Continue Watching**: Tracks TV show season & episode progress and resumes right where you left off.
- **Custom Local Profile & Settings**: Local avatar presets, color themes, stream server selection, Data Saver mode, and privacy controls.

## Environment Setup

Create a `.env` file in the project root (already ignored by `.gitignore`):

```env
TMDB_API_KEY=your_tmdb_api_key
SUPABASE_URL=https://your-project-ref.supabase.co
SUPABASE_ANON_KEY=your_supabase_anon_key
```

> `SUPABASE_PUBLISHABLE_KEY` is also supported as an alias for `SUPABASE_ANON_KEY`. If Supabase keys are omitted, Watchly runs cleanly in Guest Mode.

## Supabase Database Setup

Run [supabase_schema.sql](supabase_schema.sql) in your Supabase project's SQL Editor to create the `public.watch_history` table and Row Level Security (RLS) policies.

## Development

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```
