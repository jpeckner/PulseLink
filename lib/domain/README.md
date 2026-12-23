# domain

Plain Dart models (`HeartRateSample`, `StoredReading` and `ConnectionEvent`;
later `Session` and `BluetoothConnectionState`) and the heart-rate packet parser. No Flutter, no
plugins, no I/O.

`HeartRateHistory` is the heart rate over a range of time, split wherever
there's a gap (`readingGapThreshold`), with why, so a gap can't be drawn as if
it were readings.

Terminology: "skin contact" (`SkinContact`) means the strap touching the
wearer's skin. Bluetooth connectivity is a separate concern and never uses the
word "contact".
