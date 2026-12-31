# blocs

State management. Blocs (event-driven) for the BLE connection state machine and
session recording; Cubits for simpler screens. No Flutter widget imports here.

`watch_sync/` isn't a Cubit: `WatchSync` follows `LiveHeartRateCubit` and sends
each change to the Apple Watch app through `WatchBridge`, as a live message and
as the application context.

`readings_chart/` reads stored readings for the History tab's chart, only
while that tab shows.

Readings are stored, and deleted once they're 30 days old, in the data layer:
`SwitchableStrapDataSource` and `ReadingRetention`. `storage_warning/` says
when they aren't being saved, following `ReadingRecorder`, or when the phone
is nearly full, following `LowStorageMonitor`, for the banner above the heart
rate.
