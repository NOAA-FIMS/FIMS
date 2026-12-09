// Small matched models for the RTMB versus C++ TMB investigation.
// Compile this same source with both framework="TMBad" and "CppAD".
#include <TMB.hpp>

template<class Type>
Type objective_function<Type>::operator()() {
  DATA_INTEGER(kind);
  DATA_VECTOR(y);
  DATA_MATRIX(X);
  DATA_IVECTOR(group);
  DATA_SPARSE_MATRIX(Q);
  PARAMETER_VECTOR(beta);
  PARAMETER(log_sd);
  PARAMETER(log_tau);
  PARAMETER_VECTOR(u);

  // Deliberately include both an unsafe ordinary branch and a taped conditional.
  if (kind == 3) {
    if (beta(0) > Type(0)) return beta(0) * beta(0);
    return Type(3) * beta(0) * beta(0);
  }
  if (kind == 4) return exp(beta(0)) - Type(1);
  if (kind == 5) return pnorm(beta(0), Type(0), Type(1));
  if (kind == 6) return CppAD::CondExpGt(beta(0), Type(0),
    beta(0) * beta(0), Type(3) * beta(0) * beta(0));
  if (kind == 7) return Type(1) - exp(-beta(0));
  if (kind == 8) return Type(1) / (Type(1) - exp(-exp(beta(0))));

  Type sigma = exp(log_sd);
  Type tau = exp(log_tau);
  Type nll = 0;
  if (kind == 1 || kind == 9) {
    for (int i = 0; i < u.size(); ++i) nll -= dnorm(u(i), Type(0), tau, true);
  }
  if (kind == 2) {
    nll += density::GMRF(Q)(u / tau) + Type(u.size()) * log_tau;
  }
  vector<Type> eta = X * beta;
  if (kind > 0) for (int i = 0; i < y.size(); ++i) eta(i) += u(group(i));
  for (int i = 0; i < y.size(); ++i) {
    nll -= kind == 9 ? dpois(y(i), exp(eta(i)), true) : dnorm(y(i), eta(i), sigma, true);
  }

  SIMULATE {
    if (kind != 0 && kind != 1) error("This fixture only simulates Gaussian fixed and iid-random models");
    if (kind == 1) {
      for (int i = 0; i < u.size(); ++i) u(i) = rnorm(Type(0), tau);
      eta = X * beta;
      for (int i = 0; i < y.size(); ++i) eta(i) += u(group(i));
    }
    for (int i = 0; i < y.size(); ++i) y(i) = rnorm(eta(i), sigma);
    REPORT(y);
  }
  Type level = exp(beta(0));
  Type latent_level = exp(beta(0) + (u.size() ? u(0) : Type(0)));
  REPORT(eta);
  REPORT(u);
  ADREPORT(level);
  ADREPORT(latent_level);
  return nll;
}
