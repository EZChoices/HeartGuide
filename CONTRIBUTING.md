# Contributing

Project licensing and contributor terms are pending. Please wait for those terms before submitting code or redistributing the project. For discussion, use minimal invented sentences and describe expected behavior, observed behavior, OS major version and processor architecture. Never include real replies, recordings, dictionary output, secrets or machine identifiers.

Keep the synthetic suites separate from live capture. Prefer general fixes and include a regression case, failure handling and cancellation coverage where applicable. Label pronunciation estimates as estimates. The benchmark files use four pipe-separated fields per line (group, target, approximate phone alternatives separated by slashes, sentence). Preserve the frozen samples for comparisons. Review any intentional fixture change and update Bench/fixtures.sha256 and suite counts together.

Review the allowlist in .gitignore before adding files. Review the actual staged diff and scan for secrets separately. Ignore rules cannot protect tracked or force-added files. Keep runtime inputs, generated products and local test results outside source control. Document new provenance and licensing obligations. Never work around macOS security warnings.
