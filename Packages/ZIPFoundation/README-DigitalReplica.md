# ZIPFoundation (local copy)

Copy of ZIPFoundation 0.9.20 (https://github.com/weichsel/ZIPFoundation, MIT licence, see LICENSE)
with one fix in `Sources/ZIPFoundation/Entry.swift` (`effective…` properties): ZIP64 values are
used whenever the 32-bit field is the ZIP64 marker, even when the value is 0. Without it, X/Twitter
data exports (which mark every entry as ZIP64, the first one at offset 0) read as empty archives.
