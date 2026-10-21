"""NCA estimands as tensor operations in PyTorch (float64), for automatic differentiation (PROTOCOL.md, E3).

Profiles are rows; there is no loop over profiles. Everything is differentiable with respect to the
concentrations and the sampling times, with `torch.where` guarding the branches so that the unused branch
cannot produce NaN gradients.
"""
import torch


def hybrid_auc(t, c):
    """AUClast, linear-up/log-down trapezoids; t, c: [N, T]."""
    t0, t1, c0, c1 = t[:, :-1], t[:, 1:], c[:, :-1], c[:, 1:]
    dt = t1 - t0
    down = (c0 > 0) & (c1 > 0) & (c1 < c0)
    a, b = torch.where(down, c0, torch.ones_like(c0)), torch.where(down, c1, 0.5 * torch.ones_like(c1))
    seg = torch.where(down, dt * (a - b) / (torch.log(a) - torch.log(b)), 0.5 * dt * (c0 + c1))
    return (seg * (dt > 0)).sum(1)


def lambda_z(t, c, suffix):
    """Terminal rate from the ordinary-least-squares slope of ln C on t over a fixed suffix mask [N, T]."""
    m = suffix & (c > 0)
    n = m.sum(1, keepdim=True)
    y = torch.log(torch.where(m, c, torch.ones_like(c)))
    tm, ym = (t * m).sum(1, keepdim=True) / n, (y * m).sum(1, keepdim=True) / n
    return -(((t - tm) * (y - ym) * m).sum(1) / (((t - tm) ** 2) * m).sum(1))


def one_compartment_oral(times, dose, cl, v, ka, f):
    """Concentrations [S, K] of the first-order-absorption model at shared times [K]; parameters [S]."""
    ke = (cl / v)[:, None]
    ka_, v_ = ka[:, None], v[:, None]
    amp = (dose * f)[:, None] * ka_ / (v_ * (ka_ - ke))
    c = amp * (torch.exp(-ke * times) - torch.exp(-ka_ * times))
    return torch.where(times > 0, c, torch.zeros_like(c))


def design_loss(times, dose, cl, v, ka, f, spacing_weight):
    """Mean squared error of the sampled linear AUC from the true AUC over subjects, plus the spacing penalty."""
    c = one_compartment_oral(times, dose, cl, v, ka, f)
    dt = times[1:] - times[:-1]
    auc = (0.5 * dt * (c[:, :-1] + c[:, 1:]) * (dt > 0)).sum(1)
    err = auc - dose * f / cl
    spacing = (spacing_weight / torch.clamp(dt, min=1e-4) ** 2).sum()
    return (err ** 2).mean() + spacing
