//! Value-level agreement of opnca's censored-lognormal terminal fit with the
//! PKNCA Tobit half-life on the pinned window (the same fit and fixture as
//! opnca-likelihood/tests/pknca_tobit_equivalence.rs, printing the values).
//! Usage: tobit-agreement <fixture.json> > tobit-agreement.csv

use ndarray::Array2;
use opnca_likelihood::{fit_local_censored, BoundedOptimizerConfig};
use opnca_types::{AxisLayout, BatchInput, BatchMetadata, ProfileId, Route, UnitSpecification};
use serde::Deserialize;

#[derive(Debug, Deserialize)]
struct Fixture {
    profile: FixtureProfile,
}

#[derive(Debug, Deserialize)]
struct FixtureProfile {
    times: Vec<f64>,
    concentrations: Vec<f64>,
    blq: Vec<bool>,
    lloq: Vec<f64>,
    expected: ExpectedFit,
}

#[derive(Debug, Deserialize)]
struct ExpectedFit {
    intercept: f64,
    slope: f64,
    sigma: f64,
    half_life: f64,
}

fn load_fixture(path: &str) -> Fixture {
    let raw = std::fs::read_to_string(path).expect("fixture must exist");
    serde_json::from_str(&raw).expect("fixture must parse")
}

fn batch_from_fixture(profile: &FixtureProfile) -> BatchInput {
    let n_time = profile.times.len();
    let actual_time = Array2::from_shape_fn((1, n_time), |(_, t)| profile.times[t]);
    let concentration = Array2::from_shape_fn((1, n_time), |(_, t)| profile.concentrations[t]);
    let blq = Array2::from_shape_fn((1, n_time), |(_, t)| profile.blq[t]);
    let observed = Array2::from_shape_fn((1, n_time), |(_, t)| !profile.blq[t]);
    let lloq = Array2::from_shape_fn((1, n_time), |(_, t)| profile.lloq[t]);

    BatchInput {
        concentration,
        actual_time,
        nominal_time: None,
        structural: Array2::from_elem((1, n_time), false),
        observed,
        blq,
        missing: Array2::from_elem((1, n_time), false),
        excluded: Array2::from_elem((1, n_time), false),
        lloq: Some(lloq),
        layout: AxisLayout::DenseRectangular,
        metadata: BatchMetadata {
            profile_ids: vec![ProfileId("S1".into())],
            dose: Array2::ones((1, 1)),
            route: vec![Route::Extravascular],
            infusion_duration: None,
            interval_bounds: None,
            urine: None,
            first_dose_profile_index: None,
            units: UnitSpecification {
                concentration: "ng/mL".into(),
                time: "h".into(),
                dose: "mg".into(),
            },
        },
    }
}


fn main() {
    let path = std::env::args().nth(1).expect("fixture path");
    let fixture = load_fixture(&path);
    let batch = batch_from_fixture(&fixture.profile);
    let config = BoundedOptimizerConfig { max_iterations: 1000, ..BoundedOptimizerConfig::default() };
    let fit = fit_local_censored(&batch, &config).expect("fit");
    let slope = fit.parameters.slope[[0, 0]];
    let rows = [
        ("intercept", fit.parameters.intercept[[0, 0]], fixture.profile.expected.intercept),
        ("slope", slope, fixture.profile.expected.slope),
        ("sigma", fit.parameters.sigma[[0, 0]], fixture.profile.expected.sigma),
        ("half_life", std::f64::consts::LN_2 / -slope, fixture.profile.expected.half_life),
    ];
    println!("metric,comparator,opnca");
    for (m, a, e) in rows {
        println!("{m},{e:.17e},{a:.17e}");
    }
}
