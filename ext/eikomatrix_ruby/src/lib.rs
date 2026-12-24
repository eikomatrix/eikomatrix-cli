//! Ruby bindings for `eikomatrix`: the Eikomatrix Matrix Symbol Model — the
//! format-free 2-D matrix-symbol super-model.
//!
//! The Ruby surface is the `Eikomatrix` module:
//!
//! ```ruby
//! require "eikomatrix"
//!
//! matrix = Eikomatrix::Matrix.new(3, 2, [true, false, false, false, false, true], 2)
//! matrix.width      # => 3
//! matrix.height     # => 2
//! matrix.quiet_zone # => 2
//! matrix.modules    # => [true, false, false, false, false, true]
//! matrix.rows       # => [[true, false, false], [false, false, true]]
//! matrix.module(1, 2) # => true
//! matrix.dark?(2, 0)  # => false (out of bounds is light)
//! matrix.to_ascii   # => "#..\n..#\n"
//! ```
//!
//! `Matrix.new` raises `Eikomatrix::LossError` (carrying the
//! `Eikomatrix::LossReport`) when the grid is rejected as a loss report;
//! malformed argument values raise `TypeError` / `ArgumentError` in the usual
//! Ruby way.

use std::borrow::Cow;
use std::cell::RefCell;

use eikomatrix::{LossEntry as CoreLossEntry, LossReport as CoreLossReport, Matrix as CoreMatrix};
use magnus::value::{Qfalse, Qtrue};
use magnus::{
    function, method, prelude::*, scan_args::scan_args, typed_data::Obj, Error, ExceptionClass,
    Integer, RArray, RString, Ruby, Symbol, Value,
};

// ---------------------------------------------------------------------------
// Error helpers
// ---------------------------------------------------------------------------

/// The `Eikomatrix::LossError` class, or `StandardError` if someone removed
/// the constant.
fn loss_error_class(ruby: &Ruby) -> ExceptionClass {
    ruby.define_module("Eikomatrix")
        .and_then(|module| module.const_get::<_, ExceptionClass>("LossError"))
        .unwrap_or_else(|_| ruby.exception_standard_error())
}

/// A `LossReport` raised as `Eikomatrix::LossError`, carrying the report.
fn loss_error(ruby: &Ruby, report: CoreLossReport) -> Error {
    let message = report.to_string();
    let class = loss_error_class(ruby);
    let report_object = ruby.obj_wrap(LossReport::from_core(report));
    match class.new_instance((ruby.str_new(&message), report_object)) {
        Ok(exception) => Error::from(exception),
        Err(error) => error,
    }
}

fn type_error(ruby: &Ruby, message: impl Into<Cow<'static, str>>) -> Error {
    Error::new(ruby.exception_type_error(), message)
}

fn arg_error(ruby: &Ruby, message: impl Into<Cow<'static, str>>) -> Error {
    Error::new(ruby.exception_arg_error(), message)
}

// ---------------------------------------------------------------------------
// Argument coercion
// ---------------------------------------------------------------------------

fn coerce_string(ruby: &Ruby, value: Value, name: &str) -> Result<String, Error> {
    if let Some(s) = RString::from_value(value) {
        return s.to_string();
    }
    if let Some(sym) = Symbol::from_value(value) {
        return Ok(sym.name()?.into_owned());
    }
    Err(type_error(
        ruby,
        format!("{name} must be a String or Symbol"),
    ))
}

fn integer_arg(ruby: &Ruby, value: Value, name: &str) -> Result<Integer, Error> {
    Integer::try_convert(value).map_err(|_| type_error(ruby, format!("{name} must be an Integer")))
}

fn usize_arg(ruby: &Ruby, value: Value, name: &str) -> Result<usize, Error> {
    let n = integer_arg(ruby, value, name)?.to_i64()?;
    usize::try_from(n)
        .map_err(|_| arg_error(ruby, format!("{name} must be a non-negative Integer")))
}

fn u8_arg(ruby: &Ruby, value: Value, name: &str) -> Result<u8, Error> {
    let n = integer_arg(ruby, value, name)?.to_i64()?;
    u8::try_from(n).map_err(|_| arg_error(ruby, format!("{name} must be an Integer in 0..255")))
}

/// The module grid given as an Array of booleans in row-major order.
fn parse_modules(ruby: &Ruby, value: Value) -> Result<Vec<bool>, Error> {
    let modules = RArray::from_value(value)
        .ok_or_else(|| type_error(ruby, "modules must be an Array of booleans"))?;
    let mut out = Vec::with_capacity(modules.len());
    for index in 0..modules.len() {
        let cell: Value = modules.entry(index as isize)?;
        if Qtrue::from_value(cell).is_some() {
            out.push(true);
        } else if Qfalse::from_value(cell).is_some() {
            out.push(false);
        } else {
            return Err(type_error(
                ruby,
                format!("modules[{index}] must be true or false"),
            ));
        }
    }
    Ok(out)
}

// ---------------------------------------------------------------------------
// Eikomatrix::Matrix — the 2-D matrix symbol
// ---------------------------------------------------------------------------

/// A 2-D matrix symbol: the module grid plus its quiet zone.
///
/// `modules` is the row-major module grid, `true` for a dark module. The quiet
/// zone is metadata — it is not part of the grid; projections apply it.
#[magnus::wrap(class = "Eikomatrix::Matrix", free_immediately, size)]
struct Matrix {
    inner: CoreMatrix,
}

impl Matrix {
    /// `Eikomatrix::Matrix.new(width, height, modules, quiet_zone = 0) -> Eikomatrix::Matrix`
    ///
    /// Builds a matrix symbol from its module grid. Raises
    /// `Eikomatrix::LossError` when the Rust `Matrix::new` returns a
    /// `LossReport` (a zero extent, a module count different from
    /// `width * height`, or a `width * height` overflow).
    fn new(ruby: &Ruby, args: &[Value]) -> Result<Matrix, Error> {
        let args = scan_args::<(Value, Value, Value), (Option<Value>,), (), (), (), ()>(args)?;
        let (width_value, height_value, modules_value) = args.required;
        let width = usize_arg(ruby, width_value, "width")?;
        let height = usize_arg(ruby, height_value, "height")?;
        let modules = parse_modules(ruby, modules_value)?;
        let quiet_zone = match args.optional.0 {
            Some(value) if !value.is_nil() => u8_arg(ruby, value, "quiet_zone")?,
            _ => 0,
        };
        match CoreMatrix::new(width, height, modules, quiet_zone) {
            Ok(inner) => Ok(Matrix { inner }),
            Err(report) => Err(loss_error(ruby, report)),
        }
    }

    /// Grid width in modules, excluding the quiet zone.
    fn width(&self) -> usize {
        self.inner.width
    }

    /// Grid height in modules, excluding the quiet zone.
    fn height(&self) -> usize {
        self.inner.height
    }

    /// Quiet zone width in modules (metadata; not part of the grid).
    fn quiet_zone(&self) -> u8 {
        self.inner.quiet_zone
    }

    /// The module grid flattened in row-major order (`true` = dark).
    fn modules(ruby: &Ruby, rb_self: &Matrix) -> RArray {
        ruby.ary_from_iter(rb_self.inner.modules.iter().copied())
    }

    /// The module grid as an Array of rows, each an Array of booleans
    /// (`true` = dark). The quiet zone is not included.
    fn rows(ruby: &Ruby, rb_self: &Matrix) -> Result<RArray, Error> {
        let rows = ruby.ary_new_capa(rb_self.inner.height);
        for row in rb_self.inner.rows() {
            let rb_row = ruby.ary_new_capa(row.len());
            for &dark in row {
                rb_row.push(dark)?;
            }
            rows.push(rb_row)?;
        }
        Ok(rows)
    }

    /// Whether the module at `(row, column)` is dark; `nil` out of bounds.
    fn module(&self, row: i64, column: i64) -> Option<bool> {
        let row = usize::try_from(row).ok()?;
        let column = usize::try_from(column).ok()?;
        self.inner.module(row, column)
    }

    /// Whether the module at `(row, column)` is dark; out of bounds is light.
    fn dark(&self, row: i64, column: i64) -> bool {
        match (usize::try_from(row), usize::try_from(column)) {
            (Ok(row), Ok(column)) => self.inner.is_dark(row, column),
            _ => false,
        }
    }

    /// The module grid as ASCII: one line per row, `#` dark and `.` light.
    fn to_ascii(&self) -> String {
        self.inner.to_ascii()
    }

    /// Two matrices are equal when their extents, module grids and quiet
    /// zones are equal.
    fn eq(&self, other: Value) -> bool {
        Obj::<Matrix>::try_convert(other)
            .map(|other| other.inner == self.inner)
            .unwrap_or(false)
    }

    fn inspect(&self) -> String {
        format!(
            "#<Eikomatrix::Matrix width={} height={} quiet_zone={}>",
            self.inner.width, self.inner.height, self.inner.quiet_zone
        )
    }
}

// ---------------------------------------------------------------------------
// Eikomatrix::LossReport / Eikomatrix::LossEntry — the projection contract
// ---------------------------------------------------------------------------

/// The report a projection carries: empty when faithful, one entry per loss
/// when loud. It doubles as the projection error: a projection that cannot run
/// answers with a report whose entry explains the failure.
#[magnus::wrap(class = "Eikomatrix::LossReport", free_immediately, size)]
struct LossReport {
    inner: RefCell<CoreLossReport>,
}

impl LossReport {
    fn from_core(report: CoreLossReport) -> Self {
        LossReport {
            inner: RefCell::new(report),
        }
    }

    /// `Eikomatrix::LossReport.faithful -> Eikomatrix::LossReport` — the
    /// faithful report: nothing was lost.
    fn faithful() -> Self {
        LossReport::from_core(CoreLossReport::faithful())
    }

    /// `Eikomatrix::LossReport.loss(code, detail) -> Eikomatrix::LossReport` —
    /// a one-entry report.
    fn loss(ruby: &Ruby, code_value: Value, detail_value: Value) -> Result<Self, Error> {
        let code = coerce_string(ruby, code_value, "code")?;
        let detail = coerce_string(ruby, detail_value, "detail")?;
        Ok(LossReport::from_core(CoreLossReport::loss(code, detail)))
    }

    /// Whether the projection lost nothing.
    fn is_faithful(&self) -> bool {
        self.inner.borrow().is_faithful()
    }

    /// The recorded losses in order, as `Eikomatrix::LossEntry` objects.
    fn entries(ruby: &Ruby, rb_self: &LossReport) -> Result<RArray, Error> {
        let entries = rb_self.inner.borrow();
        let array = ruby.ary_new_capa(entries.entries().len());
        for entry in entries.entries() {
            array.push(LossEntry {
                inner: entry.clone(),
            })?;
        }
        Ok(array)
    }

    /// Records one loss in this report.
    fn push(
        ruby: &Ruby,
        rb_self: &LossReport,
        code_value: Value,
        detail_value: Value,
    ) -> Result<(), Error> {
        let code = coerce_string(ruby, code_value, "code")?;
        let detail = coerce_string(ruby, detail_value, "detail")?;
        rb_self.inner.borrow_mut().push(code, detail);
        Ok(())
    }

    /// Merges another report's losses into this one.
    fn merge(rb_self: &LossReport, other: Obj<LossReport>) -> Result<(), Error> {
        let other_report = other.inner.borrow().clone();
        rb_self.inner.borrow_mut().merge(other_report);
        Ok(())
    }

    /// The human-readable report; `"faithful projection"` when empty.
    fn to_s(&self) -> String {
        self.inner.borrow().to_string()
    }

    fn eq(&self, other: Value) -> bool {
        Obj::<LossReport>::try_convert(other)
            .map(|other| *other.inner.borrow() == *self.inner.borrow())
            .unwrap_or(false)
    }

    fn inspect(&self) -> String {
        let report = self.inner.borrow();
        if report.is_faithful() {
            return "#<Eikomatrix::LossReport faithful>".to_string();
        }
        let entries: Vec<String> = report
            .entries()
            .iter()
            .map(|entry| format!("{}: {}", entry.code, entry.detail))
            .collect();
        format!("#<Eikomatrix::LossReport [{}]>", entries.join("; "))
    }
}

/// One recorded loss: a stable machine-readable code and a human-readable
/// detail.
#[magnus::wrap(class = "Eikomatrix::LossEntry", free_immediately, size)]
struct LossEntry {
    inner: CoreLossEntry,
}

impl LossEntry {
    /// The stable machine-readable code of the loss.
    fn code(&self) -> String {
        self.inner.code.clone()
    }

    /// The human-readable detail of the loss.
    fn detail(&self) -> String {
        self.inner.detail.clone()
    }

    fn eq(&self, other: Value) -> bool {
        Obj::<LossEntry>::try_convert(other)
            .map(|other| other.inner == self.inner)
            .unwrap_or(false)
    }

    fn inspect(&self) -> String {
        format!(
            "#<Eikomatrix::LossEntry code={:?} detail={:?}>",
            self.inner.code, self.inner.detail
        )
    }
}

// ---------------------------------------------------------------------------
// Extension init
// ---------------------------------------------------------------------------

/// Declares the extension Ractor-safe.
///
/// The crate keeps no `static`, `OnceLock`, `Mutex` or thread-local state:
/// every method is a pure function over its arguments or over the model data
/// owned by the wrapped object. The `RefCell` inside `LossReport` is
/// per-object interior mutability for its `push` method, and an instance is
/// reachable from one Ractor only (typed data is never shareable, so it is
/// never passed between Ractors). Marking the extension safe therefore
/// exposes no shared mutable state.
///
/// CRuby gates extension methods behind this flag by default; magnus 0.9 does
/// not expose `RB_EXT_RACTOR_SAFE`, so the rb-sys binding is called directly.
/// It has to run before the first `define_method`-family call of the init.
/// The symbol is in every Ruby this gem supports (it ships since 3.0).
fn declare_ractor_safe() {
    unsafe { rb_sys::rb_ext_ractor_safe(true) };
}

#[magnus::init]
fn init(ruby: &Ruby) -> Result<(), Error> {
    declare_ractor_safe();

    let eikomatrix = ruby.define_module("Eikomatrix")?;
    let matrix = eikomatrix.define_class("Matrix", ruby.class_object())?;
    let loss_report = eikomatrix.define_class("LossReport", ruby.class_object())?;
    let loss_entry = eikomatrix.define_class("LossEntry", ruby.class_object())?;

    matrix.define_singleton_method("new", function!(Matrix::new, -1))?;
    matrix.define_method("width", method!(Matrix::width, 0))?;
    matrix.define_method("height", method!(Matrix::height, 0))?;
    matrix.define_method("modules", method!(Matrix::modules, 0))?;
    matrix.define_method("quiet_zone", method!(Matrix::quiet_zone, 0))?;
    matrix.define_method("module", method!(Matrix::module, 2))?;
    matrix.define_method("dark?", method!(Matrix::dark, 2))?;
    matrix.define_method("rows", method!(Matrix::rows, 0))?;
    matrix.define_method("to_ascii", method!(Matrix::to_ascii, 0))?;
    matrix.define_method("==", method!(Matrix::eq, 1))?;
    matrix.define_method("inspect", method!(Matrix::inspect, 0))?;

    loss_report.define_singleton_method("faithful", function!(LossReport::faithful, 0))?;
    loss_report.define_singleton_method("loss", function!(LossReport::loss, 2))?;
    loss_report.define_method("faithful?", method!(LossReport::is_faithful, 0))?;
    loss_report.define_method("entries", method!(LossReport::entries, 0))?;
    loss_report.define_method("push", method!(LossReport::push, 2))?;
    loss_report.define_method("merge", method!(LossReport::merge, 1))?;
    loss_report.define_method("to_s", method!(LossReport::to_s, 0))?;
    loss_report.define_method("==", method!(LossReport::eq, 1))?;
    loss_report.define_method("inspect", method!(LossReport::inspect, 0))?;

    loss_entry.define_method("code", method!(LossEntry::code, 0))?;
    loss_entry.define_method("detail", method!(LossEntry::detail, 0))?;
    loss_entry.define_method("==", method!(LossEntry::eq, 1))?;
    loss_entry.define_method("inspect", method!(LossEntry::inspect, 0))?;

    Ok(())
}
