//! E4 scalar arms: the trial simulation as plain loops over trials, subjects, periods and times, one thread or all cores.
//! Usage: e4_scalar DRAWS N_FILE TOTAL_TRIALS REPS 1t|mt|1t32|mt32 OUT   (trials beyond N_FILE reuse the draws cyclically)
use rayon::prelude::*;
use std::time::Instant;

const S: usize = 24;
const K: usize = 12;
const PER_TRIAL: usize = S * 3 + S * 2 + S * 2 * K;
const TIMES: [f64; K] = [0.0, 0.25, 0.5, 1.0, 2.0, 3.0, 4.0, 6.0, 8.0, 12.0, 16.0, 24.0];
const TCRIT: f64 = 1.7138715277470482;

macro_rules! make_trial {
    ($name:ident, $t:ty) => {
        fn $name(d: &[$t]) -> (bool, f64, f64) {
            let (eta, rest) = d.split_at(S * 3);
            let (iov, eps) = rest.split_at(S * 2);
            let mut dauc = [0.0 as $t; S];
            let mut dcmax = [0.0 as $t; S];
            for s in 0..S {
                let v = 20.0 as $t * (0.25 as $t * eta[s * 3 + 1]).exp();
                let ka = 1.5 as $t * (0.4 as $t * eta[s * 3 + 2]).exp();
                let mut auc = [0.0 as $t; 2];
                let mut cmax = [0.0 as $t; 2];
                for p in 0..2 {
                    let cl = 5.0 as $t * (0.3 as $t * eta[s * 3] + 0.2 as $t * iov[s * 2 + p]).exp();
                    let ke = cl / v;
                    let amp = 100.0 as $t * ka / (v * (ka - ke)) * 1.0;
                    let e = &eps[(s * 2 + p) * K..(s * 2 + p) * K + K];
                    let (mut prev, mut a, mut m) = (0.0 as $t, 0.0 as $t, 0.0 as $t);
                    for k in 0..K {
                        let tk = TIMES[k] as $t;
                        let c = amp * ((-ke * tk).exp() - (-ka * tk).exp()) * (0.1 as $t * e[k]).exp();
                        if k > 0 {
                            a += 0.5 as $t * (tk - TIMES[k - 1] as $t) * (prev + c);
                        }
                        m = m.max(c);
                        prev = c;
                    }
                    auc[p] = a;
                    cmax[p] = m;
                }
                dauc[s] = auc[1].ln() - auc[0].ln();
                dcmax[s] = cmax[1].ln() - cmax[0].ln();
            }
            let (lo, hi) = (0.8_f64.ln() as $t, 1.25_f64.ln() as $t);
            let mut ok = true;
            let mut g = [0.0 as $t; 2];
            for (q, dd) in [&dauc, &dcmax].into_iter().enumerate() {
                let m = dd.iter().sum::<$t>() / S as $t;
                let var = dd.iter().map(|x| (x - m) * (x - m)).sum::<$t>() / (S - 1) as $t;
                let se = var.sqrt() / (S as $t).sqrt();
                ok = ok && m - TCRIT as $t * se >= lo && m + TCRIT as $t * se <= hi;
                g[q] = m.exp();
            }
            (ok, g[0] as f64, g[1] as f64)
        }
    };
}
make_trial!(trial, f64);
make_trial!(trial32, f32);

fn main() {
    let a: Vec<String> = std::env::args().collect();
    let bytes = std::fs::read(&a[1]).unwrap();
    let draws: Vec<f64> = bytes.chunks_exact(8).map(|b| f64::from_le_bytes(b.try_into().unwrap())).collect();
    let n_file: usize = a[2].parse().unwrap();
    let total: usize = a[3].parse().unwrap();
    let reps: usize = a[4].parse().unwrap();
    let mt = a[5].starts_with("mt");
    let f32mode = a[5].ends_with("32");
    let draws32: Vec<f32> = if f32mode { draws.iter().map(|x| *x as f32).collect() } else { Vec::new() };
    assert!(draws.len() >= n_file * PER_TRIAL);
    let mut times = Vec::new();
    let mut out: Vec<(bool, f64, f64)> = Vec::new();
    for _ in 0..reps {
        let start = Instant::now();
        let r: Vec<(bool, f64, f64)> = if mt {
            (0..total).into_par_iter().map(|i| { let j = i % n_file; if f32mode { trial32(&draws32[j * PER_TRIAL..(j + 1) * PER_TRIAL]) } else { trial(&draws[j * PER_TRIAL..(j + 1) * PER_TRIAL]) } }).collect()
        } else {
            (0..total).map(|i| { let j = i % n_file; if f32mode { trial32(&draws32[j * PER_TRIAL..(j + 1) * PER_TRIAL]) } else { trial(&draws[j * PER_TRIAL..(j + 1) * PER_TRIAL]) } }).collect()
        };
        times.push(start.elapsed().as_secs_f64());
        out = r;
    }
    let mut buf = Vec::new();
    for (ok, ga, gc) in out.iter().take(n_file) {
        buf.push(*ok as u8);
        buf.extend_from_slice(&ga.to_le_bytes());
        buf.extend_from_slice(&gc.to_le_bytes());
    }
    std::fs::write(&a[6], buf).unwrap();
    println!("{}", times.iter().map(|t| format!("{t:.6}")).collect::<Vec<_>>().join(" "));
}
