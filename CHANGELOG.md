# CHANGELOG

All notable changes to this project will be documented in this file.

## [Unreleased]

### Added

  * IDUtils now generates Compact URI (CURIE) representations of an identifier with
    `IDUtils.to_curie/3`. Added callback `build_curie/1` to the `IDUtils.Scheme` behaviour and
    implementations for built-in schemes.
  * `IDUtils.supports?/3` reports whether a scheme supports a `:uri`, `:url` or `:curie`
    representation.
  * Scheme modules `IDUtils.Schemes.PMID`, `IDUtils.Schemes.PMCID`

### Changed

  * `IDUtils.Schemes.ARK.normalize/1` now returns the identifier without the `ark:` label for
    consistency with the rest of the library. To build a compact ARK with the label, compose
    normalization with the new CURIE functionality (`IDUtils.to_curie/3`,
    `IDUtils.Schemes.ARK.build_curie/1`) **(BREAKING CHANGE)**.
  * `normalize/1` of `IDUtils.Schemes.DOI`, `IDUtils.Schemes.Handle` and `IDUtils.Schemes.RAID`
    now decodes input that carries the identifier as an URL path. It's advised to re-normalize
    stored values that were derived from URL input **(BREAKING CHANGE)**.
  * `IDUtils.to_uri/3` and `IDUtils.to_url/3` now return the representation directly instead of a
    result tuple to follow the conventions of the Elixir standard library more closely. If needed,
    use `IDUtils.supports?/3` to check beforehand if a scheme supports URI/URL representation
    **(BREAKING CHANGE)**.
  * The `IDUtils.Scheme.build_uri/1` callback now returns the `t:URI.t/0` directly. All scheme
    implementations have been changed to reflect that behaviour and may raise for input that is
    not in canonical form **(BREAKING CHANGE)**.
  * `IDUtils.Scheme.Catalog.list/0` has been renamed to `IDUtils.Scheme.Catalog.names/0` to avoid 
    confusion **(BREAKING CHANGE)**.
  * `IDUtils.Checksum` is now considered part of the Public API of IDUtils.

### Fixed

  * `build_uri/1` of `IDUtils.Schemes.DOI`, `IDUtils.Schemes.Handle` and `IDUtils.Schemes.RAID`,
    whose identifiers have a permissive character repertoire, produced URIs with characters that 
    RFC 3986 does not permit in a path.
  * Several schemes would not match with URL-shaped input in certain edge cases.

### Performance

  * Improved scheme matching performance for `IDUtils.Schemes.ARK`, `IDUtils.Schemes.DOI`,
    `IDUtils.Schemes.Handle`, `IDUtils.Schemes.OpenAlex`, `IDUtils.Schemes.RAID`,
    `IDUtils.Schemes.ROR`, and `IDUtils.Schemes.VIAF`.

### Documentation

  * Documented `IDUtils.Checksum` module.
  * Various minor improvements.

### Development

  * Improved test coverage.
  * Fixed a bug in the suffix generator used in PBT of the DOI module.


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
