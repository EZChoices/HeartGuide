# HeartGuide

Experimental macOS reader for a rectangle of English text. A Swift panel can cover the area while Vision recognizes text beneath it. The local worker converts phrases to phonemes and runs Kokoro with the US English af_heart voice on the CPU.

**Source preview.** The standalone build and synthetic checks passed on one development Mac. A clean-machine build and live validation remain outstanding. No project license has been selected. No app, model weights, voice bank, dictionary exports or Python installation are included. See [privacy](PRIVACY.md) before granting access and [third-party terms](THIRD_PARTY_NOTICES.md) before sourcing inputs.

## Local developer setup

Target Apple silicon and macOS 14 or newer. Use installed Apple developer tools with the macOS SDK, Swift 5 language mode, clang, codesign, otool and install_name_tool. Use a clean native CPython 3.11 framework installation with headers and standard library. The reference layout was Homebrew Python 3.11.15 with liblzma 5.8.3, mpdecimal 4.0.1 and SQLite 3.53.3. No virtual environment or pip installation is needed. A different framework layout or dynamic library set may fail. Review your interpreter and native libraries first. The build copies portions of them into the app.

An available English system voice is required by the panel even with Heart selected. An installed American English dictionary with compatible Dictionary Services notation improves coverage. The app checks the notation at runtime and otherwise relies on its built-in words and spelling rules. Dictionary-dependent tests require the compatible format.

1. Review [models.json](models.json) and [wheels.json](wheels.json). Each entry records an upstream location, exact filename, byte count and SHA-256 measured from local reference inputs. Verify provenance, upstream checksums and rights independently. Stop on discrepancies. No downloader is provided.
2. If authorized, supply the original full precision kokoro-v1.0.onnx and voices-v1.0.bin under assets/ and the four exact unmodified wheels under wheelhouse/ at the project root. Leave the archives intact. The entire voice bank is needed even though only af_heart is selected. Keep these directories private.
3. From the project root, use the following commands. The first runs Swift synthetic and AppKit fixture checks and type-checks the reader without model files. The second assembles build/HeartGuide.app and signs it locally ad hoc. Neither command is a live reading trial. Use a clean checkout and move an older build aside first.

```sh
export PYTHON=python3.11
bash build.sh test
bash build.sh build
```

The packager verifies input bytes, extracts selected files, compiles the worker launcher and relocates local libraries in the build copy. It skips site-packages, the Kokoro Python wrapper, phonemizer and eSpeak. It uses only the inference subset of ONNX Runtime dependencies. Full package functionality and portability are unverified. Do not disable security controls if a component is blocked.

## Synthetic checks after building

Run from the project root with the same PYTHON variable. The Swift harnesses compile temporary sandboxed executables. The silent tests render PCM to memory and use simulated playback. Allow time and disk space for temporary copies. No live reader launch or recording permission should be needed.

```sh
"$PYTHON" -ISB Bench/verify.py
"$PYTHON" -ISB Bench/optional.py
"$PYTHON" -ISB Bench/check_rules.py
"$PYTHON" -ISB Bench/compare.py
bash sandbox-test.sh --accelerated
bash guide-silent.sh
```

These check packaged sources and assets, normalization, optional sounds, malformed input, 18 development phrases, 80 benchmark and 24 additional phrases, corrections, queueing, cancellation and silent synthesis. Omit --accelerated for paced simulation. The scorer reports aggregate segment, stress and joint matches against approximate synthetic targets. It needs no saved baseline. Matching a target or producing valid samples cannot establish intelligibility, capture correctness or smooth playback.

## Local validation record

A temporary copy of the 44 files was built on Apple silicon with macOS 26.6.2, Swift 6.2.3 in Swift 5 mode and CPython 3.11.15. The only additional project inputs were the two model assets and four wheels. Both builds passed strict signature verification. Updating the notices changed the bundled notice and signing data. Other worker resources matched byte for byte.

- All 20 Swift test groups passed, including hidden AppKit controls, the 1,000-item fake queue and 480 growing words.
- Package checks passed for 310 fixed entries, 16 expansions and 33 signs. Four base and inflected forms, 39 non-stress notation symbols, 12 malformed cases and 18 development phrases passed their checks.
- The 80-target benchmark matched segments on 70, stress on 78 and both on 69. All 24 additional targets matched both. Eleven joint misses remain. These small development sets do not estimate accuracy on ordinary replies.
- All 104 sentences reached the silent sink with exact joined request text and finite, bounded, non-silent PCM. The first sentence took 1,883 ms. The next 103 had a median of 474 ms and a nearest-rank 95th percentile of 678 ms. These are harness wall times for short phrases. Other validation work overlapped part of the run.
- Both accelerated and paced integration runs passed. Five scenarios used simulated real-time drain in the paced run. Signs and punctuation still used accelerated drain. Corrections and cancellation during prefetch passed. The unsupported-symbol fixture deliberately reports an error and requires zero delivered buffers. No system voice was requested by the synthetic sinks.

No live reader launch, screen or audio capture, audible playback, fresh permission flow or clean-machine installation was tested. The synthetic results cannot establish OCR quality, real device timing, listening quality, portability to macOS 14 or security of third-party inputs.

## Optional live use

Only after reviewing the source, permissions and test results, open the local build in Finder. Select region and drag tightly around a small, harmless text sample on one display. Keep the panel outside. Confirm Use local Heart, enable Hide replies if desired, then Start. macOS may prompt for access. Decline if uncertain. Reveal removes the overlay while reading continues. Pause interrupts reading and Resume may repeat a phrase. Stop ends the session, removes the cover and clears the selection. Quit when finished.

Automatic system voice fallback is off. Preview uses a system voice. Deselecting Heart also selects system speech. A Heart failure can pause reading with the cover still present. Use Reveal or Stop.

OCR can miss, join, repeat or change words during scrolling, corrections and partial updates. Covered windows may stop drawing. Names, abbreviations, punctuation, math, ambiguous words and long text can be misread or rejected. Pronunciation, stress, latency and gaps vary. Check the visible original for anything consequential.

See [contribution guidance](CONTRIBUTING.md).
