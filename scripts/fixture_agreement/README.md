Scratch crate that reads the opnca PKNCA fixtures and prints, for every pinned
value, the PKNCA value and the values from the tensor and reference engines
(`fixture_agreement`), and the same for the censored terminal fit
(`tobit_agreement`). It depends on the opnca crates by path and changes nothing
in that repository. Output is stored in `OUTPUTS/validation/`.
