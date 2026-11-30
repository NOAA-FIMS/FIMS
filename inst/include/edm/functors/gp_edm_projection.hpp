/**
 * @file gp_edm_projection.hpp
 * @brief Implements the GP-EDM prediction algorithm with ARD priors.
 *
 * @details GP-EDM (Gaussian Process Empirical Dynamic Modelling) predicts the
 * next value of a time series using a Gaussian Process regression fitted to
 * the delay embedding library.  The kernel uses per-dimension inverse
 * length-scale parameters (Automatic Relevance Determination, ARD) that are
 * estimated using the GPEDM Rprop update.
 *
 * ### Mathematical formulation
 *
 * Given N library rows \f$X \in \mathbb{R}^{N \times E}\f$ and target vector
 * \f$y \in \mathbb{R}^N\f$, the covariance matrix is:
 * \f[
 *   \Sigma_{ij} = \sigma^2 \exp\!\Bigl(-\sum_{d=1}^{E}
 *                 \phi_d (x_{id}-x_{jd})^2\Bigr) + v_e\,\delta_{ij}
 * \f]
 *
 * Hyperparameters optimized by Rprop:
 *  - \f$\boldsymbol{\phi} = [\phi_1,\ldots,\phi_E]\f$ — ARD inverse
 *    length-scales; one per embedding dimension (prior: half-Normal).
 *  - \f$\sigma^2\f$ — signal variance (prior: Beta-shaped on (0, 5)).
 *  - \f$v_e\f$ — process noise / nugget variance (prior: Beta-shaped on (0, 5)).
 *
 * The posterior mean prediction for a query point \f$q\f$ is:
 * \f[
 *   \hat{y}(q) = k^*(q)^\top \Sigma^{-1} y
 * \f]
 * where \f$k^*(q)_i = \sigma^2 \exp\!\bigl(-\sum_d \phi_d(q_d-x_{id})^2\bigr)\f$.
 *
 * ### Usage
 * ```cpp
 * GPEdmProjection<double> gp;
 * gp.library            = &train_embedding;
 * gp.embedding_dimension = E;
 * gp.phi                = std::vector<double>(E, 0.5); // initial ARD params
 * gp.fit();                  // optimize phi, sigma2, ve from library
 * gp.predict(test_embedding); // fill gp.predictions
 * ```
 *
 * @references
 *  Munch, S. B., Poynor, V., and Arriaza, J. L. (2017). Circumventing
 *  structural uncertainty: a Bayesian perspective on nonlinear forecasting
 *  for ecology. Ecological Complexity, 32: 134.
 *
 *  Rogers, T. (2023). GPEDM: Gaussian process empirical dynamic modeling.
 *  https://github.com/tanyarogers/GPEDM  (R reference implementation)
 *
 * @copyright This file is part of the NOAA, National Marine Fisheries Service
 * Fisheries Integrated Modeling System project. See LICENSE in the source
 * folder for reuse information.
 */
#ifndef FIMS_EDM_GP_EDM_PROJECTION_HPP
#define FIMS_EDM_GP_EDM_PROJECTION_HPP

#include <cmath>
#include <cstddef>
#include <limits>
#include <stdexcept>
#include <vector>
#include <Eigen/Dense>

#include "../../common/fims_math.hpp"
#include "../utilities/edm_kernels.hpp"
#include "../utilities/edm_linear_algebra.hpp"
#include "edm_predictor_base.hpp"


namespace fims_edm {

/**
 * @brief GP-EDM prediction functor with per-dimension ARD length-scale priors.
 *
 * Inherits from EDMPredictorBase<Type>. The caller must set `library` and
 * `embedding_dimension` before calling fit() or predict_one() / predict().
 *
 * Hyperparameters (`phi`, `sigma2`, `ve`) may be set manually or estimated
 * from the library by calling fit().
 *
 * @tparam Type Numeric scalar type (double or TMB AD scalar).
 */
template <typename Type>
struct GPEdmProjection : public EDMPredictorBase<Type> {
  // -----------------------------------------------------------------------
  // Hyperparameters (can be set manually or estimated via fit())
  // -----------------------------------------------------------------------

  /**
   * @brief Per-dimension ARD inverse length-scales (length = embedding_dimension).
   *
   * Each entry \f$\phi_d \geq 0\f$ controls how quickly the kernel decays
   * along embedding dimension d:
   *  - \f$\phi_d \approx 0\f$: dimension d is nearly irrelevant (dropped by ARD).
   *  - Large \f$\phi_d\f$: strong locality / high nonlinearity along d.
   *
   * If empty when fit() is called, initialised to 0.1 per dimension.
   */
  std::vector<double> phi;

  /**
   * @brief Signal variance \f$\sigma^2 > 0\f$.
   * Controls the overall amplitude of the covariance function.
   */
  double sigma2 = 0.999;

  /**
   * @brief Process noise variance \f$v_e > 0\f$ (nugget).
   * Added to the diagonal of the covariance matrix for numerical stability
   * and to represent observation / process uncertainty.
   */
  double ve = 0.001;

  /**
   * @brief Maximum Rprop iterations for hyperparameter optimization.
   * Matches the default in the GPEDM R package (Rogers 2023).
   */
  size_t max_fit_iterations = 200;

  // -----------------------------------------------------------------------
  // Public interface
  // -----------------------------------------------------------------------

  /**
   * @brief Estimate hyperparameters using the GPEDM Rprop update.
   *
   * @details Uses the log posterior:
   * \f[
   *   \ln p(\boldsymbol{\phi}, \sigma^2, v_e \mid y) =
   *   -\tfrac{1}{2} y^\top \Sigma^{-1} y - \tfrac{1}{2} \ln|\Sigma|
   *   + \ln \pi(\boldsymbol{\phi}) + \ln \pi(\sigma^2) + \ln \pi(v_e)
   * \f]
   * with the Rprop (Resilient Backpropagation) update from the GPEDM R
   * package. GPEDM halves the phi likelihood gradient again, so this update
   * is not the exact gradient of the log posterior above.
   *
   * Parameters are optimised in transformed (unconstrained) space:
   *  - \f$\phi_d\f$: \f$\ln \phi_d\f$ (log transform)
   *  - \f$\sigma^2\f$: logit on (0.0001, 5)
   *  - \f$v_e\f$: logit on (0.0001, 5)
   *
   * After calling fit(), `phi`, `sigma2`, and `ve` contain the fitted values.
   *
   * @throws std::runtime_error if library is null or N < 2.
   * @throws std::invalid_argument if embedding_dimension mismatches library.
   */
  void fit() {
    this->ValidateLibrary();
    const size_t N = this->library->n_rows;
    const size_t E = this->embedding_dimension;

    if (N < 2) {
      throw std::runtime_error(
          "GPEdmProjection::fit: library must have at least 2 rows.");
    }

    // --- Initialize phi if empty ---
    if (phi.empty()) {
      phi.assign(E, 0.1);
    }
    if (phi.size() != E) {
      throw std::invalid_argument(
          "GPEdmProjection::fit: phi.size() must equal embedding_dimension.");
    }

    // --- Bounds for sigma2 and ve (same as GPEDM R package) ---
    const double kVeMin = 0.0001, kVeMax = 4.9999;
    const double kS2Min = 0.0001, kS2Max = 4.9999;

    // --- Build initial parameter vector in transformed space ---
    // parst = [log(phi[0]), ..., log(phi[E-1]), logit(ve), logit(sigma2)]
    const size_t np = E + 2;
    std::vector<double> parst(np);
    for (size_t d = 0; d < E; ++d) {
      parst[d] = std::log(phi[d] > 1e-12 ? phi[d] : 1e-12);
    }
    parst[E]     = logit_transform(ve,     kVeMin, kVeMax);
    parst[E + 1] = logit_transform(sigma2, kS2Min, kS2Max);

    // --- Extract library targets into a plain double vector ---
    std::vector<double> y(N);
    for (size_t i = 0; i < N; ++i) {
      y[i] = static_cast<double>(*(this->library->target_values[i]));
    }

    // --- Pre-compute per-dimension squared-distance matrices (N x N) ---
    // D[d][i*N + j] = (x_id - x_jd)^2
    std::vector<std::vector<double>> D(E, std::vector<double>(N * N, 0.0));
    for (size_t d = 0; d < E; ++d) {
      for (size_t i = 0; i < N; ++i) {
        double xi =
            static_cast<double>(*(this->library->embedded_values[i * E + d]));
        for (size_t j = i; j < N; ++j) {
          double xj =
              static_cast<double>(*(this->library->embedded_values[j * E + d]));
          double diff = xi - xj;
          double sq   = diff * diff;
          D[d][i * N + j] = sq;
          D[d][j * N + i] = sq;
        }
      }
    }

    // --- Rprop optimizer ---
    // Adaptive per-parameter step sizes, sign-based descent.
    const double kEtaPlus  = 0.2;   // step growth  (factor 1+eta)
    const double kEtaMinus = -0.5;  // step shrink  (factor 1+eta)
    const double kDeltaMin = 1e-6;
    const double kDeltaMax = 50.0;

    std::vector<double> delta(np, 0.1);
    std::vector<double> grad_prev(np, 0.0);
    double nllpost_prev = std::numeric_limits<double>::max();

    // Compute initial gradient
    LogPosteriorResult res = compute_log_posterior_grad(
        parst, y, D, N, E, kVeMin, kVeMax, kS2Min, kS2Max);

    for (size_t iter = 0; iter < max_fit_iterations; ++iter) {
      // Convergence check (gradient norm and relative change in objective)
      double gnorm = 0.0;
      for (size_t k = 0; k < np; ++k) gnorm += res.grad[k] * res.grad[k];
      gnorm = std::sqrt(gnorm);
      double df = std::abs(res.nllpost / (nllpost_prev + 1e-15) - 1.0);
      if (gnorm <= 1e-4 || df <= 1e-7) break;
      nllpost_prev = res.nllpost;

      // --- Rprop step ---
      std::vector<double> parst_new(np);
      for (size_t k = 0; k < np; ++k) {
        parst_new[k] = parst[k] - fims_math::sign(res.grad[k]) * delta[k];
      }


      LogPosteriorResult res_new = compute_log_posterior_grad(
          parst_new, y, D, N, E, kVeMin, kVeMax, kS2Min, kS2Max);

      // Update adaptive step sizes
      for (size_t k = 0; k < np; ++k) {
        double gc = res.grad[k] * res_new.grad[k];
        double tdelta =
            delta[k] * (1.0 + (gc > 0.0 ? kEtaPlus : (gc < 0.0 ? kEtaMinus : 0.0)));
        delta[k] = tdelta < kDeltaMin ? kDeltaMin
                   : (tdelta > kDeltaMax ? kDeltaMax : tdelta);
      }

      parst     = parst_new;
      res       = res_new;
    }

    // --- Untransform optimized parameters ---
    for (size_t d = 0; d < E; ++d) {
      phi[d] = std::exp(parst[d]);
    }
    ve     = logit_inverse(parst[E],     kVeMin, kVeMax);
    sigma2 = logit_inverse(parst[E + 1], kS2Min, kS2Max);
  }

  /**
   * @brief Predict the next value for a single query embedding point.
   *
   * @details Computes the GP posterior mean:
   * \f[
   *   \hat{y}(q) = k^*(q)^\top \Sigma^{-1} y
   * \f]
   * using the current values of `phi`, `sigma2`, and `ve`.  If fit() has
   * not been called, the default hyperparameters are used directly.
   *
   * @param query_point  Length-E vector of lagged coordinates for the query.
   * @return Predicted value at the next time step.
   * @throws std::runtime_error if library is null or has fewer than 2 rows.
   * @throws std::invalid_argument if query_point.size() != embedding_dimension.
   */
  Type predict_one(const fims::Vector<Type>& query_point) override {
    this->ValidateLibrary();
    this->ValidateQueryPoint(query_point);

    const auto weights = solve_library_weights();
    return predict_with_weights(query_point, weights);
  }

  /**
   * @brief Predict for every row of a test embedding matrix.
   *
   * @details Solves for the library weights once per nonempty batch, then
   * computes each query's posterior mean using those weights. Weights are local
   * to this call so library and hyperparameter updates are always reflected.
   *
   * @param test_embedding  Query manifold (n_cols must equal embedding_dimension).
   * @throws std::runtime_error if library is null or a nonempty batch has fewer
   *   than 2 library rows.
   * @throws std::invalid_argument if test_embedding.n_cols != embedding_dimension
   *   or a nonempty batch has incompatible phi dimensions.
   */
  void predict(const DelayEmbeddingMatrix<Type>& test_embedding) override {
    this->ValidateLibrary();
    if (test_embedding.n_cols != this->embedding_dimension) {
      throw std::invalid_argument(
          "GPEdmProjection::predict: test_embedding.n_cols does not match "
          "embedding_dimension.");
    }

    const size_t n_test = test_embedding.n_rows;
    this->predictions.resize(n_test);
    if (n_test == 0) {
      return;
    }

    const auto weights = solve_library_weights();
    fims::Vector<Type> query(this->embedding_dimension);
    for (size_t row = 0; row < n_test; ++row) {
      for (size_t col = 0; col < this->embedding_dimension; ++col) {
        query[col] = test_embedding.at(row, col);
      }
      this->predictions[row] = predict_with_weights(query, weights);
    }
  }

 private:
  using PredictionWeights = Eigen::Matrix<Type, Eigen::Dynamic, 1>;

  /** @brief Solve the current library covariance system for prediction weights. */
  PredictionWeights solve_library_weights() const {
    const size_t N = this->library->n_rows;
    const size_t E = this->embedding_dimension;

    if (N < 2) {
      throw std::runtime_error(
          "GPEdmProjection::predict_one: library must have at least 2 rows.");
    }
    if (phi.size() != E) {
      throw std::invalid_argument(
          "GPEdmProjection::predict_one: phi.size() must equal "
          "embedding_dimension. Call fit() first or set phi manually.");
    }

    // --- Build N×N covariance matrix Sigma = K + ve*I ---
    std::vector<Type> Sigma;
    BuildCovarianceMatrix<Type>(this->library->embedded_values, N, E,
                                phi, sigma2, ve, Sigma);

    // --- Solve Sigma * alpha = y via Cholesky (Eigen::LDLT) ---
    Eigen::Matrix<Type, Eigen::Dynamic, Eigen::Dynamic> Sigma_mat(N, N);
    for (size_t i = 0; i < N; ++i) {
      for (size_t j = 0; j < N; ++j) {
        Sigma_mat(i, j) = Sigma[i * N + j];
      }
    }
    PredictionWeights y_mat(N);
    for (size_t i = 0; i < N; ++i) {
      y_mat(i) = *(this->library->target_values[i]);
    }
    Eigen::LDLT<Eigen::Matrix<Type, Eigen::Dynamic, Eigen::Dynamic>> ldlt(Sigma_mat);
    return ldlt.solve(y_mat).eval();
  }

  /** @brief Compute a query's posterior mean using solved library weights. */
  Type predict_with_weights(const fims::Vector<Type>& query_point,
                            const PredictionWeights& weights) const {
    const size_t N = this->library->n_rows;
    const size_t E = this->embedding_dimension;
    // --- Build k_star: covariance between query and every library row ---
    std::vector<Type> k_star;
    BuildKStarVector<Type>(query_point.data(), this->library->embedded_values,
                           N, E, phi, sigma2, k_star);

    // --- Posterior mean: y_hat = k_star^T alpha ---
    Type y_hat = Type(0);
    for (size_t i = 0; i < N; ++i) {
      y_hat += k_star[i] * weights(i);
    }
    return y_hat;
  }

  // -----------------------------------------------------------------------
  // Rprop helpers (all in double arithmetic, not in the AD trace)
  // -----------------------------------------------------------------------

  /** @brief Result of one log-posterior evaluation. */
  struct LogPosteriorResult {
    double nllpost;           ///< Negative log posterior value.
    std::vector<double> grad; ///< GPEDM update in transformed parameter space.
  };

  /** @brief Logit transform: maps x in (lo, hi) to the real line. */
  static double logit_transform(double x, double lo, double hi) {
    double p = (x - lo) / (hi - lo);
    p = p < 1e-9 ? 1e-9 : (p > 1.0 - 1e-9 ? 1.0 - 1e-9 : p);
    return std::log(p / (1.0 - p));
  }

  /** @brief Inverse logit: maps real line back to (lo, hi). */
  static double logit_inverse(double t, double lo, double hi) {
    return (hi - lo) / (1.0 + fims_math::exp(-t)) + lo;
  }


  /**
   * @brief Evaluate the negative log posterior and GPEDM's Rprop update.
   *
   * @details This runs entirely in double arithmetic (not on the AD tape).
   * The analytic gradient derived from the GP marginal likelihood is:
   * \f{align*}{
   *   \ln p &= -\tfrac{1}{2} y^\top \Sigma^{-1} y
   *            -\tfrac{1}{2} \ln|\Sigma| + \ln\pi(\boldsymbol{\phi},
   *            \sigma^2, v_e) \\
   *   \nabla_{\phi_d} \ln L &= \tfrac{1}{2} \operatorname{tr}
   *     \bigl((\alpha\alpha^\top - \Sigma^{-1}) \partial_{\phi_d}\Sigma\bigr)\\
   *   \partial_{\phi_d}\Sigma_{ij} &= -D_{d,ij}\, K_{ij}
   * \f}
   * where \f$\alpha = \Sigma^{-1} y\f$ and \f$D_{d,ij} = (x_{id}-x_{jd})^2\f$.
   * For compatibility, GPEDM applies an additional factor of 0.5 to the
   * phi likelihood gradient, but not to its prior gradient.
   *
   * @param parst   Transformed parameters (log phi; logit ve; logit sigma2).
   * @param y       Target vector (length N, plain double).
   * @param D       Per-dimension squared-distance matrices (E × N*N).
   * @param N, E    Library dimensions.
   * @param ve_min, ve_max, s2_min, s2_max  Parameter bounds.
   */
  LogPosteriorResult compute_log_posterior_grad(
      const std::vector<double>& parst, const std::vector<double>& y,
      const std::vector<std::vector<double>>& D, size_t N, size_t E,
      double ve_min, double ve_max, double s2_min, double s2_max) const {
    const size_t np = E + 2;

    // --- Untransform parameters ---
    std::vector<double> phi_cur(E);
    for (size_t d = 0; d < E; ++d) phi_cur[d] = std::exp(parst[d]);
    double ve_cur     = logit_inverse(parst[E],     ve_min, ve_max);
    double sigma2_cur = logit_inverse(parst[E + 1], s2_min, s2_max);

    // --- Jacobian factors (chain rule through transforms) ---
    // d(nllpost)/d(parst[d]) = d(nllpost)/d(phi[d]) * d(phi[d])/d(parst[d])
    // d(phi[d])/d(log phi[d]) = phi[d]
    // d(ve)/d(logit ve) = (ve - ve_min)(1 - (ve - ve_min)/(ve_max - ve_min))
    std::vector<double> dpars(np, 0.0);
    for (size_t d = 0; d < E; ++d) dpars[d] = phi_cur[d];
    dpars[E]     = (ve_cur     - ve_min) * (1.0 - (ve_cur     - ve_min) / (ve_max - ve_min));
    dpars[E + 1] = (sigma2_cur - s2_min) * (1.0 - (sigma2_cur - s2_min) / (s2_max - s2_min));

    // --- Build covariance matrix Sigma = K + ve*I (double version) ---
    std::vector<double> Sigma_d(N * N, 0.0);
    std::vector<double> K0(N * N, 0.0);  // K without nugget, for gradient
    for (size_t i = 0; i < N; ++i) {
      for (size_t j = i; j < N; ++j) {
        double sq = 0.0;
        for (size_t d = 0; d < E; ++d) sq += phi_cur[d] * D[d][i * N + j];
        double k_ij = sigma2_cur * std::exp(-sq);
        K0[i * N + j] = k_ij;
        K0[j * N + i] = k_ij;
        Sigma_d[i * N + j] = k_ij;
        Sigma_d[j * N + i] = k_ij;
      }
      Sigma_d[i * N + i] += ve_cur;
    }

    // --- Solve Sigma * alpha = y and compute logdet & iKVs via Eigen::LDLT ---
    Eigen::MatrixXd Sigma_mat(N, N);
    for (size_t i = 0; i < N; ++i) {
      for (size_t j = 0; j < N; ++j) {
        Sigma_mat(i, j) = Sigma_d[i * N + j];
      }
    }
    Eigen::VectorXd y_eig(N);
    for (size_t i = 0; i < N; ++i) {
      y_eig(i) = y[i];
    }

    Eigen::LDLT<Eigen::MatrixXd> ldlt(Sigma_mat);
    Eigen::VectorXd alpha_eig = ldlt.solve(y_eig).eval();
    std::vector<double> alpha(N);
    for (size_t i = 0; i < N; ++i) {
      alpha[i] = alpha_eig(i);
    }

    // Inverse matrix iKVs = Sigma^{-1}
    Eigen::MatrixXd I_mat = Eigen::MatrixXd::Identity(N, N);
    Eigen::MatrixXd iKVs_mat = ldlt.solve(I_mat).eval();
    std::vector<double> iKVs(N * N, 0.0);
    for (size_t i = 0; i < N; ++i) {
      for (size_t j = 0; j < N; ++j) {
        iKVs[i * N + j] = iKVs_mat(i, j);
      }
    }

    // Log determinant from LDLT vectorD
    double logdet = ldlt.vectorD().array().abs().log().sum();

    double ytAlpha = 0.0;
    for (size_t i = 0; i < N; ++i) ytAlpha += y[i] * alpha[i];
    double like = -0.5 * ytAlpha - 0.5 * logdet;


    // --- Priors (matching GPEDM R package: Rogers 2023, getpriors()) ---
    // phi: half-Normal prior
    // lam_phi = (2^(modeprior-1))^2 * pi/2
    // Default modeprior=1: lam = pi/2.
    const double kLamPhi = std::acos(-1.0) / 2.0;
    double lp_phi = 0.0;
    std::vector<double> dlp_phi(E, 0.0);
    for (size_t d = 0; d < E; ++d) {
      lp_phi     += -0.5 * phi_cur[d] * phi_cur[d] / kLamPhi;
      dlp_phi[d]  = -phi_cur[d] / kLamPhi;
    }
    // sigma2 and ve: Beta-shaped (a=2, b=2) on (0, max)
    // lp = (a-1)*log(x/xmax) + (b-1)*log(1 - x/xmax)  with a=b=2 → (a-1)=1
    double lp_ve = std::log(ve_cur / ve_max) + std::log(1.0 - ve_cur / ve_max);
    double lp_s2 = std::log(sigma2_cur / s2_max) + std::log(1.0 - sigma2_cur / s2_max);
    // dlp = (a-1)/x - (b-1)/(xmax-x)  with a=b=2 → (a-1)=1
    double dlp_ve = 1.0 / ve_cur - 1.0 / (ve_max - ve_cur);
    double dlp_s2 = 1.0 / sigma2_cur - 1.0 / (s2_max - sigma2_cur);

    // GPEDM includes the constant rho prior at rho=0.5 for one population;
    // it affects the relative-objective stopping criterion.
    double lp = lp_phi + lp_ve + lp_s2 + 2.0 * std::log(0.5);
    double nllpost = -(like + lp);

    // --- GPEDM's log-posterior update ---
    // vQ[i,j] = 0.5 * (alpha[i]*alpha[j] - iKVs[i,j])
    // dl[d]    = 0.5 * sum_{i,j} vQ[i,j] * dSigma[i,j]/dphi[d]
    //          = 0.5 * sum_{i,j} vQ[i,j] * (-D[d][i,j] * K0[i,j])
    std::vector<double> grad_unconstrained(np, 0.0);

    for (size_t d = 0; d < E; ++d) {
      double dl_d = 0.0;
      for (size_t i = 0; i < N; ++i) {
        for (size_t j = 0; j < N; ++j) {
          double vQ_ij = 0.5 * (alpha[i] * alpha[j] - iKVs[i * N + j]);
          dl_d += vQ_ij * (-D[d][i * N + j] * K0[i * N + j]);
        }
      }
      grad_unconstrained[d] = 0.5 * dl_d + dlp_phi[d];
    }

    // ve gradient: dSigma/dve = I
    {
      double dl_ve = 0.0;
      for (size_t i = 0; i < N; ++i) {
        dl_ve += 0.5 * (alpha[i] * alpha[i] - iKVs[i * N + i]);
      }
      grad_unconstrained[E] = dl_ve + dlp_ve;
    }

    // sigma2 gradient: dSigma/dsigma2 = K0 / sigma2
    {
      double dl_s2 = 0.0;
      for (size_t i = 0; i < N; ++i) {
        for (size_t j = 0; j < N; ++j) {
          double vQ_ij = 0.5 * (alpha[i] * alpha[j] - iKVs[i * N + j]);
          dl_s2 += vQ_ij * (K0[i * N + j] / (sigma2_cur + 1e-300));
        }
      }
      grad_unconstrained[E + 1] = dl_s2 + dlp_s2;
    }

    // Chain-rule through parameter transforms: grad_parst = -J * dpars
    LogPosteriorResult result;
    result.nllpost = nllpost;
    result.grad.resize(np);
    for (size_t k = 0; k < np; ++k) {
      result.grad[k] = -grad_unconstrained[k] * dpars[k];
    }
    return result;
  }
};

}  // namespace fims_edm

#endif  // FIMS_EDM_GP_EDM_PROJECTION_HPP
