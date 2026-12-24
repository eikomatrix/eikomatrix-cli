# Changelog

## Unreleased

* Declare the `eikomatrix_ruby` extension Ractor-safe (`rb_ext_ractor_safe` in
  its init), so a worker Ractor can build and read `Eikomatrix::Matrix` and
  `Eikomatrix::LossReport`.
* Add the Eikomatrix Matrix Symbol Model native bindings (magnus + rb_sys over
  the `eikomatrix` Rust crate 0.1.1): `Eikomatrix::Matrix`,
  `Eikomatrix::LossReport`, `Eikomatrix::LossEntry` and `Eikomatrix::LossError`.
* Package the native extension as precompiled platform gems with the plain
  source gem; update the repository URLs to `eikomatrix-ruby`.

## 0.1.0 / Unreleased

* Initial release: the `eikomatrix` command with
  `eikomatrix validate FILE... [--json]` (decode a module-grid text file as
  a QR Code, Micro QR Code or rMQR symbol and report whether it is valid)
  and `eikomatrix --version`.
