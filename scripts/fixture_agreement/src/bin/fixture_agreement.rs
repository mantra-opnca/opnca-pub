//! Value-level agreement of the PKNCA fixtures with both engines.
//!
//! `opnca validate --fixtures` reports only pass or fail. Here each fixture is run
//! with a negative tolerance, so that every pinned value is returned as a
//! disagreement together with the value from the tensor engine and from the
//! reference engine; the comparator value comes from the fixture file. Nothing in
//! the opnca repository is modified.
//!
//! Usage: fixture-agreement <fixture-dir> > fixture-agreement.csv

use std::collections::BTreeMap;
use std::path::Path;

use opnca_io::validate::{load_fixture, run_fixture};

fn main() {
    let dir = std::env::args().nth(1).expect("fixture directory");
    let mut paths: Vec<_> = std::fs::read_dir(&dir)
        .unwrap()
        .filter_map(|e| e.ok().map(|e| e.path()))
        .filter(|p| p.extension().and_then(|e| e.to_str()) == Some("json"))
        .collect();
    paths.sort();
    println!("fixture,tolerance,profile,metric,comparator,tensor,reference");
    for path in paths {
        let mut fx = load_fixture(&path).unwrap();
        let tol = fx.tolerance;
        fx.tolerance = -1.0;
        let report = run_fixture(&fx).unwrap();
        let mut seen: BTreeMap<(usize, String), (Option<f64>, Option<f64>)> = BTreeMap::new();
        for d in &report.disagreements {
            let name = d.metric.split(" (").next().unwrap().to_string();
            seen.insert((d.profile, name), (d.tensor, d.reference));
        }
        let fname = Path::new(&path).file_name().unwrap().to_string_lossy().to_string();
        for (i, p) in fx.profiles.iter().enumerate() {
            for (metric, expected) in &p.expected {
                let (t, r) = seen.get(&(i, metric.clone())).copied().unwrap_or((None, None));
                let f = |v: Option<f64>| v.map(|x| format!("{x:.17e}")).unwrap_or_default();
                println!("{fname},{tol:e},{},{metric},{expected:.17e},{},{}", p.id, f(t), f(r));
            }
        }
    }
}
