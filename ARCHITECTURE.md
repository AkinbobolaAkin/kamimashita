# Kamimashita Architecture

This document describes the current codebase under `lib/` and `kami-dl/`.
Kamimashita is a Flutter desktop-first LANraragi client with an embedded
companion downloader process for nhentai galleries.

## 1. System Overview

The repository contains two cooperating applications:

- The Flutter app in `lib/` provides the user interface for browsing a
  LANraragi library, searching and filtering archives, managing categories,
  reading pages, saving local preferences, and controlling the local downloader.
- The Go service in `kami-dl/` runs on `127.0.0.1:8765`. It searches nhentai,
  queues gallery downloads, builds CBZ files with ComicInfo metadata, scans the
  local library for already-owned galleries, and exposes status/log endpoints to
  Flutter.

LANraragi remains the source of truth for the main library. The app talks to it
through `LanraragiClient`. Local storage is used for connection settings,
library UI preferences, reader preferences, and an On Deck fallback when
server-side progress tracking is unavailable.

## 2. Flutter Layout

The Flutter app is organized by role:

- `lib/main.dart`: application startup, desktop window setup, shared
  Riverpod container installation, and `kami-dl.exe` launch.
- `lib/api/`: HTTP clients for LANraragi and the local downloader.
- `lib/models/`: immutable app models such as `Archive`, `OnDeckEntry`, and
  `LibrarySortOption`.
- `lib/providers/`: Riverpod `Notifier` objects and provider exports.
- `lib/services/`: persistent storage service.
- `lib/screens/`: top-level screens for library, reader, and settings.
- `lib/widgets/`: reusable UI surfaces pulled out of the screens.
- `lib/utils/`: app lifecycle and centralized strings.

The UI is intentionally screen-driven. Shared state exists, but most workflows
remain close to the screen that owns them.

## 3. Startup And Window Lifecycle

`lib/main.dart` creates and reuses `settingsProviderContainer`, initializes
`window_manager` on desktop platforms, sets the minimum window size to
`800 x 600`, hides the native title bar, and runs `MyApp` inside
`UncontrolledProviderScope`.

During desktop startup, `_startKamaDlIfConfigured()` checks whether port `8765`
is already accepting connections. If not, it waits for settings to load, requires
a configured content folder, looks for `kami-dl.exe` next to the Flutter app
executable, and launches it detached with:

- `--output <contentFolderPath>`
- `--api-key <nhentaiApiKey>` when one is configured

`MyApp` is a small `MaterialApp` using `AppStrings.appTitle`,
`AppTheme.theme`, and `LibraryScreen` as `home`. There is no named route table;
screens are opened imperatively with `Navigator.push`.

`lib/utils/app_lifecycle.dart` currently defines `closeApp()`, which force-kills
`kami-dl.exe` with `taskkill` and then exits the Flutter process.

## 4. State Management

The app uses Riverpod as the access path for shared settings and library state.
The shared models are `Notifier` instances that return themselves from
`build()`, while screens and widgets read or watch them through providers.

### Settings

`settingsProvider` exposes `SettingsModel`, a Riverpod `Notifier<SettingsModel>`.
App code reads it with `ref.read(settingsProvider)`, watches it with
`ref.watch(settingsProvider)`, or subscribes with `ref.listenManual(...)`.
`main.dart` reads the same provider from the shared `settingsProviderContainer`
before `runApp()` so startup code can wait for persisted settings.

`SettingsModel` stores:

- LANraragi connection: `serverUrl`, `apiKey`
- local downloader config: `contentFolderPath`, `nhentaiApiKey`
- library preferences: selected category, sort id, sort order, new-only,
  untagged-only, and hide-completed filters
- reader preferences: fit mode, continuous scroll, right-to-left navigation,
  auto-hide chrome, zoom level, and fullscreen preference
- fallback reading history: `onDeckEntries` and `useLocalOnDeckFallback`
- load state: `isLoaded`

It persists through `SettingsStorageService` and notifies Riverpod dependents
when settings or preferences change.

### Library State

`libraryStateProvider` exposes `LibraryState`, another `Notifier` that returns
itself from `build()`. It stores the currently visible archive list, sidebar
On Deck entries, and the last known archive count. `LibraryScreen` subscribes to
this provider-backed state while reader workflows update it through `ref.read`.

`libraryProvider` is a simple invalidation trigger. `LibraryScreen` listens to
it, and category mutations call `ref.invalidate(libraryProvider)` to reload the
current view.

### Client Provider

`lanraragiClientProvider` returns a `LanraragiClient` when settings are valid,
otherwise `null`. Reader and library workflows use this provider for most server
requests.

## 5. Persistence

`lib/services/settings_storage_service.dart` persists non-sensitive values in
`SharedPreferences` and the LANraragi API key in `FlutterSecureStorage`.

Stored shared-preference values include:

- server URL
- content folder path
- nhentai API key
- persisted library category/sort/filter preferences
- reader fit mode, continuous scroll, right-to-left mode, auto-hide chrome,
  zoom level, and fullscreen mode
- local On Deck entries
- local On Deck fallback flag

The service also migrates a legacy API key from shared preferences into secure
storage, normalizes trailing commas from server URLs, and drops completed or
invalid On Deck entries while loading.

## 6. API Clients

### LANraragi

`lib/api/lanraragi_client.dart` owns all LANraragi HTTP details. It normalizes a
base URL by removing a trailing slash and a trailing `/api`, accepts raw or
base64-encoded API keys, builds bearer auth headers, and retries 401 responses
with an explicitly encoded key when useful.

The client wraps Dio exceptions in `LanraragiException` with UI-friendly
messages. It also normalizes inconsistent response shapes by unwrapping lists
from direct arrays, `results`, `data`, or the first list value in an object.

Main LANraragi capabilities:

- `getServerInfo()` for settings connection tests
- `fetchArchivePage()` and `search()` for paginated library search
- category CRUD and archive/category membership updates
- `deleteArchive()`
- `updateArchiveMetadata()` for tag/rating updates
- `getOnDeckArchives()` using `sortBy: lastread` and `hideCompleted`
- `getRandomArchive()`
- `getArchive()` for full archive metadata
- `getTagStats()` and `getArchiveCount()`
- `updateArchiveProgress()` and `clearArchiveIsNew()`
- `getPageUrls()`, which prefers OPDS page URLs when a page count is known and
  otherwise falls back to `/api/archives/{id}/files`

API-facing helper types live in this same file:
`LanraragiException`, `LanraragiTagStat`, `ArchivePage`,
`ArchiveSearchOptions`, and `LanraragiCategory`.

### Local Downloader

`lib/api/kami_dl_client.dart` is the Flutter wrapper for `http://localhost:8765`.
It has short Dio timeouts and JSON helpers for status and logs.

It exposes:

- `getStatus()` -> `GET /status`
- `addJobs(ids)` -> `POST /queue`
- `getOwnedGalleryIds()` -> `GET /owned`
- `searchGalleries(...)` -> `GET /search`
- `queueGalleryIds(ids)` -> `POST /queue`
- `thumbnailUrl(path)` -> builds the local `/thumbnail` URL
- `startQueue()` -> `POST /start`
- `pauseQueue()` -> `POST /pause`
- `clearFailed()` -> `DELETE /jobs`
- `cancelJob(id)` -> `DELETE /jobs/{id}`
- `retryJob(id)` -> `POST /jobs/{id}/retry`
- `getLogs()` -> `GET /logs`

The download panel, downloader logs dialog, and nhentai search modal all use
this client for local downloader API access.

## 7. Models

`Archive` is the primary LANraragi archive model. It stores id, title, cover,
filename, source URL, raw tag string, progress, last-read timestamp, new flag,
year, and page count. It defensively parses multiple LANraragi key variants,
derives a `sourceUrl` from a `source:` tag when needed, builds authenticated
thumbnail URLs from the configured server, exposes `parsedTags`, and uses
`copyWith()` for progress and metadata updates.

`OnDeckEntry` lives in `lib/models/on_deck_entry.dart`. It is the local
"continue reading" model with archive id, title, current page, total pages, and
updated timestamp. It can be built from JSON or from an `Archive`, and completed
entries are filtered out by storage and update paths.

`LibrarySortOption` maps UI sort choices to LANraragi `sortby` values. It has
known options for title, date added, common tag namespaces, rating, category,
and last-read, and it can create namespace-derived options from tag stats.

## 8. Library Screen

`lib/screens/library_screen.dart` is the main workspace. It coordinates the
LANraragi library, categories, search suggestions, On Deck data, random picks,
archive details, persistent library filters, and the local download panel.

Important owned state includes:

- current archive list and pagination (`_items`, `_nextStart`, `_hasMore`)
- search query, active query, tag stats, and suggestions
- selected category, sort field/order, and boolean filters
- persisted library history for the back-to-previous-filter button
- category cache and selected archive category state
- selected archive and delete/rating/category update flags
- On Deck sidebar entries and fallback/error messages
- focus revalidation flags and archive-count cache comparison
- download panel open state

The library load flow is:

1. Apply persisted library preferences once settings have loaded.
2. Load categories, On Deck, and the first page when settings are valid.
3. Use `fetchArchivePage()` for initial loads and infinite scroll.
4. Deduplicate appended archive IDs.
5. Mirror results into `LibraryState`.
6. Prefetch the first few thumbnails on desktop.

When `ReaderScreen` closes and control returns to `LibraryScreen`, the
`Navigator.push` await completes. At that point `_items` is cleared, pagination
is reset (`_nextStart`, `_hasMore`), the scroll controller jumps to the top, and
a fresh load from page 1 is triggered. This replaces any stale list state
without requiring a result object from the reader.

When the desktop window regains focus, the screen debounces revalidation, checks
`getArchiveCount()`, and only background-refreshes visible data when the server
count changed.

Search suggestions combine LANraragi tag stats with title-derived suggestions
from loaded items. Selecting a suggestion rewrites the active query token and
appends an exact-match `$` suffix.

Category management supports create, edit, delete, assign selected archive to a
static category, and remove selected archive from a category. Dynamic categories
are filterable but not assignment targets.

The details drawer workflow supports:

- selecting an archive
- loading its static categories
- reading it in `ReaderScreen`
- deleting it from LANraragi
- toggling a star rating by replacing `rating:` tags
- adding/removing static categories
- filtering by clicked tags
- opening source URLs

On Deck prefers LANraragi last-read search data. If reader progress sync fails
in a way that suggests the LANraragi progress feature is disabled, the app
switches to local fallback and the sidebar displays persisted `OnDeckEntry`
data.

## 9. Reader Screen

`lib/screens/reader_screen.dart` handles archive reading. It supports paged and
continuous modes, keyboard/mouse/trackpad input, zoom, fullscreen, local and
server progress sync, boundary actions, sequential archive navigation, and
reader preferences.

Reader startup:

1. Apply stored reader preferences when settings finish loading.
2. Accept the opened archive plus, when launched from the library, a snapshot of
   the visible archive list and the current archive index for sequential
   navigation.
3. Fetch full archive metadata if the passed archive is incomplete.
4. Load page URLs, preferring OPDS URLs when page count is known.
5. Resolve the initial page from explicit input or saved progress.
6. Build authenticated `NetworkImage` providers.
7. Create page keys and page controller state.
8. Clear the LANraragi `isnew` flag.
9. Record an On Deck entry.
10. Prefetch nearby pages and sync viewport position.

The `_reloadToken` prevents stale async document loads from mutating state after
a reload.

Paged mode uses a non-scrollable `PageView`; page turns are driven manually by
keys, taps, wheel-edge confirmation, and reader buttons. Each `_ReaderPageState`
owns its own vertical `ScrollController` so tall pages can scroll before page
navigation occurs.

Continuous mode renders all pages in a vertical list using the screen-level
`_scrollController`. Visible-page tracking measures page widget positions
against the viewport center.

The reader input model includes:

- arrow keys for page or document scrolling
- `PageUp`, `PageDown`, `A`, `D`, `Space`, and `Shift+Space` for paged
  navigation
- `M` for chrome visibility, `F` for fullscreen, and `Escape` for popover,
  fullscreen, boundary-card, or reader exit behavior
- mouse wheel scrolling with edge-armed page turns in paged mode
- `Ctrl + wheel` or `Ctrl + pan/zoom` zooming
- trackpad pan/zoom normalization
- left/middle/right tap zones in paged mode
- double-tap zoom reset inside reader pages

Reader progress is debounced before calling `updateArchiveProgress()`. On
success, `LibraryState` is updated and local On Deck fallback is disabled. On
failure that looks like unsupported server progress, `SettingsModel` enables
local fallback and the user gets a one-time snack bar.

At archive boundaries, repeated attempts to move past the first or last page
show `_ArchiveBoundaryCard`. That card can return to the library, dismiss, rate
the archive, or add it to a static category.

Reader-private widgets include `_ReaderPage`, `_ReaderSettingsPopover`,
`_ReaderZoomControl`, `_ReaderBarButton`, `_ArchiveBoundaryCard`,
`_ArchiveRatingRow`, and `_BoundaryCategoryMenuButton`.

## 10. Settings Screen

`lib/screens/settings_screen.dart` edits the connection and downloader launch
settings:

- LANraragi server URL
- LANraragi API key
- local content folder
- optional nhentai API key

The screen preloads values from `settingsProvider`, uses `file_picker` for the
content folder, can obscure both API fields, tests the LANraragi connection with
`LanraragiClient.getServerInfo()`, refuses to save when the connection test
fails, and persists through `SettingsModel.update()`.

Reader and library preferences are not edited here. They are changed from their
own UI surfaces and persisted through `SettingsModel`.

## 11. Widget Layer

Reusable widgets in `lib/widgets/` are real ownership boundaries now, not just
small visual helpers.

- `WindowControls` shows custom minimize/maximize/close controls on desktop.
  Close calls `closeApp()`.
- `AppTheme` defines the global dark theme, Inter typography, cyan accent,
  input/chip/menu/button/scrollbar styling, and click cursors.
- `CoverCard` renders library archive tiles. `ArchiveThumbnail` builds
  authenticated thumbnail requests from `SettingsModel`.
- `LibrarySidebar` renders expanded and compact sidebar variants, app branding,
  random-pick action, settings action, and On Deck entries.
- `DownloadPanel` owns local downloader polling, queue controls, failed-job
  cleanup, cancel/retry actions, and the button that opens nhentai search.
- `NhentaiSearchModal` searches the local `kami-dl` `/search` endpoint, loads
  `/owned` IDs, filters owned results, supports sort and pagination, lets users
  select galleries, and queues selected or visible unowned IDs through `/queue`.
- `ArchiveDetailsDrawer` renders the selected archive details surface, grouped
  tags, source link, star rating, category chips, add-to-category menu, delete
  action, and read action.

`library_screen.dart` still contains private widgets for toolbar menus, search
field and suggestions, empty/error/unconfigured states, dialogs, downloader logs,
top bar, and hover buttons.

## 12. Flutter Navigation

Navigation is fully imperative:

- app launch -> `LibraryScreen`
- library settings button -> `SettingsScreen`
- archive details or On Deck entry -> `ReaderScreen`
- reader/library back actions -> `Navigator.pop()`

There is no router layer, no deep linking, and no named route registry.

## 13. Go Downloader Layout

The Go service is a small local HTTP server:

- `kami-dl/main.go`: flags, logging ring buffer, output folder prep, stale
  `*.tmp.cbz` cleanup, manager startup, library scan, chi router, and graceful
  shutdown.
- `internal/api/`: chi router, CORS restriction to localhost origins, JSON/SSE
  handlers.
- `internal/downloader/`: queue manager, gallery workers, page workers,
  cancellation, retry, status snapshots, progress subscribers, and job routes.
- `internal/nhentai/`: API/search/thumbnail/page-download client and nhentai
  response models.
- `internal/builder/`: library scanner, ComicInfo metadata generation, CBZ
  creation, verification, and atomic-ish move into the output folder.
- `internal/models/`: JSON-facing job and progress structs.

The service listens only on `127.0.0.1:8765`. Its CORS middleware accepts
browser origins only from `localhost` or `127.0.0.1`.

## 14. Downloader API

`internal/api/router.go` registers:

- `POST /queue`
- `POST /start`
- `POST /pause`
- `GET /search`
- `GET /thumbnail`
- `GET /owned`
- `GET /jobs`
- `DELETE /jobs`
- `GET /status`
- `GET /progress`
- `GET /logs`
- `DELETE /jobs/{id}`
- `POST /jobs/{id}/retry`

`/queue` accepts numeric gallery IDs only, dedupes and sorts them, and creates
pending jobs. `/start` schedules pending jobs onto the manager queue. `/pause`
cancels active downloads and drains queued IDs back to pending. `/status`
returns counts, jobs, total job count, and current progress. `/progress` streams
progress as server-sent events and sends keepalives. `/logs` returns the recent
ring buffer from `main.go`.

`/search` and `/thumbnail` proxy nhentai search and thumbnail fetching through
the manager/client. `/owned` exposes the scanned and newly downloaded gallery ID
set so the search modal can hide already-owned items.

## 15. Downloader Internals

`downloader.Manager` keeps separate mutex-protected state for jobs/progress and
owned gallery IDs. It uses:

- `galleryWorkers = 3` concurrent gallery workers
- `pageWorkers = 10` concurrent page download workers
- `scheduledIDs` to avoid enqueueing the same pending job repeatedly
- `currentCancels` to cancel active gallery downloads
- progress subscribers for SSE clients

The normal gallery flow is:

1. A pending ID is scheduled by `StartPending()`.
2. A gallery worker marks it downloading and publishes preparing progress.
3. `nhentai.Client.FetchGallery()` loads metadata with retry handling for 429s.
4. `builder.HasGallery()` checks whether `<id>.cbz` already exists.
5. If duplicate, the ID is marked owned and the job is removed.
6. Otherwise pages download into a temporary directory with retrying page
   workers.
7. The builder creates a CBZ with page files and `ComicInfo.xml`.
8. The CBZ is verified and moved to the library folder as `<id>.cbz`.
9. The ID is marked owned, the job is removed, and final progress is published.

Failed jobs remain in the job map with their error message until retried,
cancelled, or cleared by `DELETE /jobs`. Completed and duplicate jobs are
removed from the job list but still affect the owned set.

The nhentai client uses a custom user-agent, optional `Authorization: Key ...`,
metadata and page timeouts, retry/backoff for metadata 429s, path extension
fallbacks, and concurrent mirror racing across `i1` through `i7` image hosts.

The builder writes stored ZIP entries, includes `ComicInfo.xml`, naturally sorts
page files, verifies the CBZ by opening it, and falls back to copy/remove when
rename across filesystems fails.

## 16. Practical Map

Common change points:

- library search, filters, history, categories, random picks, selected archive
  state -> `lib/screens/library_screen.dart`
- archive details visual surface -> `lib/widgets/archive_details_drawer.dart`
- sidebar and On Deck presentation -> `lib/widgets/library_sidebar.dart`
- local downloader panel -> `lib/widgets/download_panel.dart`
- nhentai search modal -> `lib/widgets/nhentai_search_modal.dart`
- reader input, rendering, fullscreen, progress sync, boundary actions ->
  `lib/screens/reader_screen.dart`
- LANraragi endpoints or response normalization -> `lib/api/lanraragi_client.dart`
- downloader HTTP client -> `lib/api/kami_dl_client.dart`
- persistent settings -> `lib/providers/settings_provider.dart` and
  `lib/services/settings_storage_service.dart`
- local downloader queue/search/download/build logic -> `kami-dl/internal/`

The most important architectural fact is that the app is direct and
workflow-oriented. `LibraryScreen` and `ReaderScreen` coordinate most behavior,
while API clients, providers, models, and extracted widgets keep the repeated
edges manageable.
