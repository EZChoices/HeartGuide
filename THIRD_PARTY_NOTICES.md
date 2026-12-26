# Third-party inputs and release review

No project license has been chosen. The notices here apply only to their respective components. This inventory reflects local artifacts. Upstream rights, release metadata and redistribution conditions still require independent review.

## External speech assets

[models.json](models.json) records the original ONNX model and multi-voice bank from thewh1teagle/kokoro-onnx release model-files-v1.0. The model family is hexgrad/Kokoro-82M. Prior descriptions identify Apache-2.0 for the base model, but that does not establish terms for the conversion, configuration, voice bank, individual voice rights or use of names. Check exact versions, attribution and any restrictions with the publishers. Local SHA-256 measurements identify bytes only. Neither asset is distributed here.

## Local build inputs

[wheels.json](wheels.json) specifies the four PyPI artifacts. The packager keeps these notices with the relevant files in the local build.

- kokoro-onnx 0.4.9, MIT. See [the license](notices/kokoro-onnx.txt). Only config.json, trim.py and the wheel license are selected. The librosa-derived trim.py includes the 2013–2023 librosa development team permission and disclaimer (ISC terms) and upstream source references. Preserve the complete file header. Verify the configuration provenance separately.
- NumPy 2.2.6, BSD-3-Clause plus bundled component licenses. Keep the dist-info LICENSE.txt and internal notices.
- ONNX Runtime 1.22.1, MIT plus bundled components. Keep onnxruntime/LICENSE and ThirdPartyNotices.txt. Its metadata also declares coloredlogs, flatbuffers, protobuf and sympy, omitted from this narrow CPU inference build. Reassess if other APIs are used.
- packaging 26.4, Apache-2.0 or BSD-2-Clause. Retain the dist-info licenses directory.
- CPython 3.11, PSF license and historical and component terms in the framework standard library LICENSE.txt. Review every bundled extension before distribution.
- The reference framework links mpdecimal under [BSD terms](notices/mpdecimal.txt), XZ liblzma under [0BSD](notices/liblzma.txt) and SQLite (upstream public domain dedication). Verify the actual linked builds and vendor changes before reuse. Reference notices may differ from those of other installations.
- Apple SDKs, frameworks and dictionary content remain subject to their own terms. No SDK or system dictionary is shipped. The source includes small pronunciation rules, fixed word mappings, notation probes and synthetic regression targets. Review their authorship and the permitted use of Dictionary Services before publication. Do not add extracted entries or definitions.

A local app includes dependencies and assets absent from the source tree. Do not distribute a built bundle without separate rights review, complete notices, dependency and security review, signing and notarization planning.

## Project source history

Local development records show AI-assisted source creation and revisions in a sequence of macOS reader prototypes. The rectangle selector and OCR panel began in the local reader. Voice selection and the cover followed in successive versions. An experimental phrase reader was derived from the local reader and later substantially rewritten. The local synthesis bridge, buffering, pronunciation adapter and tests were developed in subsequent versions. No separate upstream reader repository or third-party reader license was identified in the reviewed materials.

The 310 fixed word pronunciations in english.py can be traced to three earlier stages (229 initial entries retained, three additions for a short phrase and 78 further entries including numbers and signs). The creation records show literal mappings and spelling rules. No bulk lexicon import was identified. The 80 and 24 synthetic benchmark rows match the original fixture-writing records. These are approximate targets, not authoritative transcriptions.

The notation converter was developed against American respellings returned by Dictionary Services. The reference environment used the New Oxford American Dictionary. Sources/Lexicon.swift includes three short compatibility checks. The source and tests also contain notation examples. Full entries and dictionary dumps are excluded. Review the applicable dictionary and platform terms for programmatic lookups, conversion and reuse of short examples. These terms are distinct from the licenses of the inference software.

Local creation records establish development history only. Before selecting a project license, confirm authority to license earlier work and contributions, including any employment or assignment obligations and applicable AI tool terms. No outside ownership claim was identified in the examined files. This review does not establish exclusive rights or copyright protection.
