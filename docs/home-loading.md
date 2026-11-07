# Home dashboard loading

Home shows a skeleton using the existing app theme while profile/progress and
topics load. The learning overview becomes available as soon as those requests
finish; weekly ranking continues independently. A slow or failed ranking request
cannot replace the dashboard with a full-page loading or error screen. Loading,
failed, opted-out and ranked states have distinct displays and accessibility
labels. The ranking card opens Ranking for details or another attempt.

Refresh keeps the last successful dashboard mounted, including its scroll state.
A failed refresh displays an inline retry message above the retained content.
Initial failures without any previous data still use the existing full-page
retry view. Profile identity fields observe the latest saved profile so a cached
learning summary cannot restore an earlier avatar or photo.

The cache is in memory for the current app session. Returning to Home displays
that content during a fresh request; this is not persistent offline storage.
Sign-in preparation continues to invalidate account-scoped providers. Home
ignores responses from earlier requests after reset or invalidation. Progress
initialization also clears its cached future on provider rebuild and ignores
responses from earlier sessions or superseded refreshes. Duplicate initial Home
loads share a request.

Validation: 198 targeted Flutter tests passed across Home, Profile, Progress,
Topik, Leaderboard, Authentication, quiz controllers and shared avatars. New
regressions cover slow ranking, ranking failure/recovery, retained data on failed
refresh, concurrent initial loading, account invalidation, late profile responses,
the latest refresh winning, and skeleton layout at 320 pixels with 200% text.
Flutter-rendered previews cover initial loading, partial ranking loading and
retained content with a refresh error. No Supabase migration is required.

Static analysis reported no issues. The debug APK built successfully.
The first phone installation attempt was rejected by Android with
`INSTALL_FAILED_USER_RESTRICTED: Install canceled by user`; a successful
installation and device launch have not yet been verified for this build.
