# Changelog

## [3.1.0](https://github.com/haras-unicorn/haraspkgs/compare/v3.0.0...v3.1.0) (2027-01-02)


### Features

* cspell scope ([#70](https://github.com/haras-unicorn/haraspkgs/issues/70)) ([92376e1](https://github.com/haras-unicorn/haraspkgs/commit/92376e10a9f6d5df41672ee261f912eea105de67)), closes [#46](https://github.com/haras-unicorn/haraspkgs/issues/46)

## [3.0.0](https://github.com/haras-unicorn/haraspkgs/compare/v2.0.0...v3.0.0) (2026-12-30)


### ⚠ BREAKING CHANGES

* replace `bwrap.files.<path>` with `file.<path>.bwrap`.

### Features

* keep dev shells free of import from derivation ([#68](https://github.com/haras-unicorn/haraspkgs/issues/68)) ([b83be4c](https://github.com/haras-unicorn/haraspkgs/commit/b83be4c479e51f5a0ff994dbec41bd6a7dc45fdc))

## [2.0.0](https://github.com/haras-unicorn/haraspkgs/compare/v1.7.0...v2.0.0) (2026-12-11)


### ⚠ BREAKING CHANGES

* bwrapArgs and extraBwrapArgs are replaced by nixpakModule, and self.lib.bwrap by self.lib.nixpak. Sandboxes run in their own process group unless bubblewrap.sharePgid is set.

### Bug Fixes

* overlay improvements ([#65](https://github.com/haras-unicorn/haraspkgs/issues/65)) ([1118ace](https://github.com/haras-unicorn/haraspkgs/commit/1118ace537c8afc2415729574c49f99e5c27031c))
* overlay leaks ([#61](https://github.com/haras-unicorn/haraspkgs/issues/61)) ([4986081](https://github.com/haras-unicorn/haraspkgs/commit/49860813c563d4ed62e9922e1f586eb6b412675b))
* podman max jobs and kvm fix ([#63](https://github.com/haras-unicorn/haraspkgs/issues/63)) ([4e31b8a](https://github.com/haras-unicorn/haraspkgs/commit/4e31b8a78c12f7c45a1966d76e67378c9ce299d6))

## [1.7.0](https://github.com/haras-unicorn/haraspkgs/compare/v1.6.0...v1.7.0) (2026-12-08)


### Features

* mustache rendered, nougat, bash interactive in shell by default, contributing default, nushell improvements ([#55](https://github.com/haras-unicorn/haraspkgs/issues/55)) ([83214b2](https://github.com/haras-unicorn/haraspkgs/commit/83214b238d064d4cf61c72a8ea7d78a3b9d4dd44))


### Bug Fixes

* bwrap args on mcps, git wrapper fix, shell enter subdir not leaving files ([#57](https://github.com/haras-unicorn/haraspkgs/issues/57)) ([d7a6615](https://github.com/haras-unicorn/haraspkgs/commit/d7a66159dc6c98843c146ae0569799e0015ef3a7)), closes [#47](https://github.com/haras-unicorn/haraspkgs/issues/47)

## [1.6.0](https://github.com/haras-unicorn/haraspkgs/compare/v1.5.2...v1.6.0) (2026-11-19)


### Features

* **package/learnharness:** init at 0.6.1 ([#44](https://github.com/haras-unicorn/haraspkgs/issues/44)) ([d753d39](https://github.com/haras-unicorn/haraspkgs/commit/d753d39e9ddc68967d2a05517c7b487a8e4293dc))

## [1.5.2](https://github.com/haras-unicorn/haraspkgs/compare/v1.5.1...v1.5.2) (2026-11-10)


### Bug Fixes

* checks ([#37](https://github.com/haras-unicorn/haraspkgs/issues/37)) ([61fb169](https://github.com/haras-unicorn/haraspkgs/commit/61fb169912f0141343485a4a3cc811c1ece70aad))

## [1.5.1](https://github.com/haras-unicorn/haraspkgs/compare/v1.5.0...v1.5.1) (2026-11-10)


### Bug Fixes

* add podman options to shell checks ([#34](https://github.com/haras-unicorn/haraspkgs/issues/34)) ([df55046](https://github.com/haras-unicorn/haraspkgs/commit/df55046b540a89934ef0bc3aed9e5ea35f9e4120))

## [1.5.0](https://github.com/haras-unicorn/haraspkgs/compare/v1.4.0...v1.5.0) (2026-11-09)


### Features

* db containers ([#31](https://github.com/haras-unicorn/haraspkgs/issues/31)) ([d861818](https://github.com/haras-unicorn/haraspkgs/commit/d861818b344d536559b9731792ea61f071a17d93))
* mustache substitution ([#33](https://github.com/haras-unicorn/haraspkgs/issues/33)) ([21a1e47](https://github.com/haras-unicorn/haraspkgs/commit/21a1e4791db59dfddcb2c2b9f125917988e06847))

## [1.4.0](https://github.com/haras-unicorn/haraspkgs/compare/v1.3.0...v1.4.0) (2026-11-09)


### Features

* containers in nix sandbox ([#25](https://github.com/haras-unicorn/haraspkgs/issues/25)) ([d281fa4](https://github.com/haras-unicorn/haraspkgs/commit/d281fa48e6361fce6461e824795874b57928d1c2))


### Bug Fixes

* cuda in containers checks and tests ([#27](https://github.com/haras-unicorn/haraspkgs/issues/27)) ([b792314](https://github.com/haras-unicorn/haraspkgs/commit/b7923142cc0e9a1fb4abf9681fb3a7f3674cbf09))
* direnv proper flake rebuild ([#28](https://github.com/haras-unicorn/haraspkgs/issues/28)) ([cefe517](https://github.com/haras-unicorn/haraspkgs/commit/cefe51736d917103110f1ad6eb7308af336a0093))

## [1.3.0](https://github.com/haras-unicorn/haraspkgs/compare/v1.2.1...v1.3.0) (2026-11-04)


### Features

* partial file writes ([#22](https://github.com/haras-unicorn/haraspkgs/issues/22)) ([0cf65a6](https://github.com/haras-unicorn/haraspkgs/commit/0cf65a640910f8ca0fd5158c48118a1dd54dd21b))


### Bug Fixes

* no write on shell hook ([#20](https://github.com/haras-unicorn/haraspkgs/issues/20)) ([537f010](https://github.com/haras-unicorn/haraspkgs/commit/537f01020f5ddd160c42ea1284ed4cc6e0b8b45d))

## [1.2.1](https://github.com/haras-unicorn/haraspkgs/compare/v1.2.0...v1.2.1) (2026-10-30)


### Bug Fixes

* checkout with fetch depth 0 ([#14](https://github.com/haras-unicorn/haraspkgs/issues/14)) ([daee0cd](https://github.com/haras-unicorn/haraspkgs/commit/daee0cdd14b997c4bc07496ec7898ed811419d86))

## [1.2.0](https://github.com/haras-unicorn/haraspkgs/compare/v1.1.2...v1.2.0) (2026-10-29)


### Features

* bwrap materialize env var ([#10](https://github.com/haras-unicorn/haraspkgs/issues/10)) ([1d4a9da](https://github.com/haras-unicorn/haraspkgs/commit/1d4a9da22da7684185f0b530e9c5ce3fe33f7b16))


### Bug Fixes

* disable macos ci ([#12](https://github.com/haras-unicorn/haraspkgs/issues/12)) ([dbf1712](https://github.com/haras-unicorn/haraspkgs/commit/dbf1712cc0a6c03a465781749e3fa2e28633407e))
* nix-unit inputs ([#13](https://github.com/haras-unicorn/haraspkgs/issues/13)) ([497432b](https://github.com/haras-unicorn/haraspkgs/commit/497432b7091fce115c5f5159f20871e87cf2fef7))

## [1.1.2](https://github.com/haras-unicorn/haraspkgs/compare/v1.1.1...v1.1.2) (2026-10-28)


### Bug Fixes

* recursive attrs on nixpkgs config and list merging ([#8](https://github.com/haras-unicorn/haraspkgs/issues/8)) ([031ba72](https://github.com/haras-unicorn/haraspkgs/commit/031ba720a076df45bf9a13f966dd5f4ca771d635))

## [1.1.1](https://github.com/haras-unicorn/haraspkgs/compare/v1.1.0...v1.1.1) (2026-10-28)


### Bug Fixes

* home-manager shared modules ([#6](https://github.com/haras-unicorn/haraspkgs/issues/6)) ([3a163a8](https://github.com/haras-unicorn/haraspkgs/commit/3a163a8cddf31ca7ae82442780ab4fe2c6a70670))

## [1.1.0](https://github.com/haras-unicorn/haraspkgs/compare/v1.0.0...v1.1.0) (2026-10-28)


### Features

* corm mcps ([#4](https://github.com/haras-unicorn/haraspkgs/issues/4)) ([6e40d50](https://github.com/haras-unicorn/haraspkgs/commit/6e40d50a11ae797ab3cd3e254dd2556cff442190))

## 1.0.0 (2026-10-27)


### Features

* init ([b9a8788](https://github.com/haras-unicorn/haraspkgs/commit/b9a8788aafc874bfeaacfd707f01e9f9893ed8a0))
