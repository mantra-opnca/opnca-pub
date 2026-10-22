//! E4 scalar arms: the trial simulation as plain loops over trials, subjects, periods and times, one thread or all cores.
//! Usage: e4_scalar DRAWS N_FILE TOTAL_TRIALS REPS 1t|mt OUT   (trials beyond N_FILE reuse the draws cyclically)
use rayon::prelude::*;
use std::time::Instant;

const S: usize = 24;
const K: usize = 12;
const PER_TRIAL: usize = S * 3 + S * 2 + S * 2 * K;
const TIMES: [f64; K] = [0.0, 0.25, 0.5, 1.0, 2.0, 3.0, 4.0, 6.0, 8.0, 12.0, 16.0, 24.0];
const TCRIT: f64 = 1.7138715277470482;

fn trial(d: &[f64]) -> (bool, f64, f64) {
    let (eta, rest) = d.split_at(S * 3);
    let (iov, eps) = rest.split_at(S * 2);
    let mut dauc = [0.0; S];
    let mut dcmax = [0.0; S];
    for s in 0..S {
        let v = 20.0 * (0.25 * eta[s * 3 + 1]).exp();
        let ka = 1.5 * (0.4 * eta[s * 3 + 2]).exp();
        let mut auc = [0.0; 2];
        let mut cmax = [0.0; 2];
        for p in 0..2 {
            let cl = 5.0 * (0.3 * eta[s * 3] + 0.2 * iov[s * 2 + p]).exp();
            let ke = cl / v;
            let amp = 100.0 * ka / (v * (ka - ke)) * 1.0;
            let e = &eps[(s * 2 + p) * K..(s * 2 + p) * K + K];
            let (mut prev, mut a, mut m) = (0.0, 0.0, 0.0_f64);
            for k in 0..K {
                let c = amp * ((-ke * TIMES[k]).exp() - (-ka * TIMES[k]).exp()) * (0.1 * e[k]).exp();
                if k > 0 {
                    a += 0.5 * (TIMES[k] - TIMES[k - 1]) * (prev + c);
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
    let (lo, hi) = (0.8_f64.ln(), 1.25_f64.ln());
    let mut ok = true;
    let mut g = [0.0; 2];
    for (q, dd) in [&dauc, &dcmax].into_iter().enumerate() {
        let m = dd.iter().sum::<f64>() / S as f64;
        let var = dd.iter().map(|x| (x - m) * (x - m)).sum::<f64>() / (S - 1) as f64;
        let se = var.sqrt() / (S as f64).sqrt();
        ok = ok && m - TCRIT * se >= lo && m + TCRIT * se <= hi;
        g[q] = m.exp();
    }
    (ok, g[0], g[1])
}

fn main() {
    let a: Vec<String> = std::env::args().collect();
    let bytes = std::fs::read(&a[1]).unwrap();
    let draws: Vec<f64> = bytes.chunks_exact(8).map(|b| f64::from_le_bytes(b.try_into().unwrap())).collect();
    let n_file: usize = a[2].parse().unwrap();
    let total: usize = a[3].parse().unwrap();
    let reps: usize = a[4].parse().unwrap();
    let mt = a[5] == "mt";
    assert!(draws.len() >= n_file * PER_TRIAL);
    let mut times = Vec::new();
    let mut out: Vec<(bool, f64, f64)> = Vec::new();
    for _ in 0..reps {
        let start = Instant::now();
        let r: Vec<(bool, f64, f64)> = if mt {
            (0..total).into_par_iter().map(|i| { let j = i % n_file; trial(&draws[j * PER_TRIAL..(j + 1) * PER_TRIAL]) }).collect()
        } else {
            (0..total).map(|i| { let j = i % n_file; trial(&draws[j * PER_TRIAL..(j + 1) * PER_TRIAL]) }).collect()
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
