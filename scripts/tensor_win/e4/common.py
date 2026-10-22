"""Shared constants of the E4 trial simulation (PROTOCOL.md): a two-period crossover bioequivalence trial."""
import numpy as np

S = 24                      # subjects per trial
K = 12                      # sampling times, the first is 0 (concentration 0)
TIMES = np.array([0.0, 0.25, 0.5, 1.0, 2.0, 3.0, 4.0, 6.0, 8.0, 12.0, 16.0, 24.0])
DOSE, CL0, V0, KA0 = 100.0, 5.0, 20.0, 1.5
OMEGA_CL, OMEGA_V, OMEGA_KA, OMEGA_IOV, SIGMA = 0.3, 0.25, 0.4, 0.2, 0.1
THETA = (1.0, 1.0)          # relative bioavailability of reference and test
TCRIT = 1.7138715277470482  # t(0.95, 23)
LO, HI = float(np.log(0.8)), float(np.log(1.25))
PER_TRIAL = S * 3 + S * 2 + S * 2 * K   # doubles of standard normals per trial: eta, iov, eps
