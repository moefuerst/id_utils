# CHANGELOG

All notable changes to this project will be documented in this file.

## [Unreleased]

### Added

  * IDUtils now generates Compact URI (CURIE) representations of an identifier with
    `IDUtils.to_curie/3`. Added callback `build_curie/1` to the `IDUtils.Scheme` behaviour and
    implementations for built-in schemes.
  * Scheme modules `IDUtils.Schemes.PMID`, `IDUtils.Schemes.PMCID`

### Changed

  * `IDUtils.Schemes.ARK.normalize/1` now returns the identifier without the `ark:` label for
    consistency with the rest of the library. To build a compact ARK with the label, compose
    normalization with the new CURIE functionality (`IDUtils.to_curie/3`,
    `IDUtils.Schemes.ARK.build_curie/1`) **(BREAKING CHANGE)**.
  * `IDUtils.Checksum` is now considered part of the Public API of IDUtils.

### Fixed

  * Several schemes would not match with URL-shaped input in certain edge cases.

### Performance

  * Improved scheme matching performance for `IDUtils.Schemes.ARK`, `IDUtils.Schemes.DOI`,
    `IDUtils.Schemes.Handle`, `IDUtils.Schemes.OpenAlex`, `IDUtils.Schemes.RAID`,
    `IDUtils.Schemes.ROR`, and `IDUtils.Schemes.VIAF`.

### Documentation

  * Documented `IDUtils.Checksum`.
  * Various minor improvements.

### Development

  * Improved test coverage.


## [v0.1.0] – 2026-11-24

### Added

  * API entrypoint module `IDUtils`
  * Scheme modules `IDUtils.Schemes.ARK`, `IDUtils.Schemes.DOI`, `IDUtils.Schemes.GND`,
    `IDUtils.Schemes.Handle`, `IDUtils.Schemes.ISNI`, `IDUtils.Schemes.ISSN`,
    `IDUtils.Schemes.OpenAlex`, `IDUtils.Schemes.ORCID`, `IDUtils.Schemes.RAID`,
    `IDUtils.Schemes.ROR`, `IDUtils.Schemes.URL`, `IDUtils.Schemes.URN`, and
    `IDUtils.Schemes.VIAF`.
  * `IDUtils.Checksum` shared checksum algorithm module.
  * `IDUtils.Scheme.Catalog` and `IDUtils.Scheme.Disambiguation` modules for scheme detection 
    rules.
  * `IDUtils.Scheme` behaviour.

### Documentation

  * Basic documentation of all modules.

### Development

  * Added basic test coverage.
  * Added sampled test data.
  * Added `IDUtils.FixtureCase` test infrastructure.
  * Added container tooling.
  * Added CI setup.
  * Hex package setup.
  * Initialized project.


[Unreleased]: https://github.com/moefuerst/id_utils/compare/v0.1.0...HEAD
[v0.1.0]: https://github.com/moefuerst/id_utils/releases/tag/v0.1.0
