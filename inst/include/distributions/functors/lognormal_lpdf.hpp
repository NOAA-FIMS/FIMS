/**
 * @file lognormal_lpdf.hpp
 * @brief Implements the LogNormalLPDF distribution functor used by FIMS to
 * evaluate observation-level and total log-likelihood contributions under a
 * lognormal error model for data, priors, and random effects.
 * @copyright This file is part of the NOAA, National Marine Fisheries Service
 * Fisheries Integrated Modeling System project. See LICENSE in the source
 * folder for reuse information.
 */
#ifndef LOGNORMAL_LPDF
#define LOGNORMAL_LPDF

#include "density_components_base.hpp"
#include "../../common/fims_vector.hpp"

namespace fims_distributions {
/**
 * @copybrief lognormal_lpdf.hpp
 *
 * @details This implementation relies on [TMB's R-style `dnorm()` utility](
 * https://kaskr.github.io/adcomp/group__R__style__distribution.html) for
 * normal log-density calculations on log-transformed values. Specifically,
 * when evaluating the lognormal likelihood, observations are transformed with
 * `log(x)` and passed to `dnorm(..., give_log = true)` to obtain log-density
 * values. For data inputs, the Jacobian adjustment `-log(x)` is applied where
 * appropriate to convert from normal density on the log scale to the lognormal
 * density on the original scale.
 *
 * For `data` input, values equal to `na_value` are skipped and contribute zero
 * to the objective. Per-observation contributions are stored in `lpdf_vec`;
 * the summed total is returned by `evaluate()` and stored in `lpdf`.
 */
template <typename Type>
struct LogNormalLPDF : public DensityComponentBase<Type> {
  /**
   * @brief Natural log of the standard deviation of the distribution on the
   * log scale. The argument can be a vector or scalar, where the latter is
   * referenced for each instance through the use of
   * \ref fims::Vector::get_force_scalar(size_t) "get_force_scalar()".
   */
  fims::Vector<Type> log_sd;

  /** @brief Constructor.
   */
  LogNormalLPDF() : DensityComponentBase<Type>() {}

  /** @brief Destructor.
   */
  virtual ~LogNormalLPDF() {}


   /**
   * @brief Calculates the log of the lognormal probability density function.
   *
  * \f[
   * \log f(x) = -\log(x) - \log(\sigma) - \frac{1}{2}\log(2\pi)
   * - \frac{(\log(x)-\mu)^2}{2\sigma^2}
   * \f]
   *
   * The corresponding lognormal probability density is:
   *
   * \f[
   * f(x) = \frac{1}{x\sigma\sqrt{2\pi}}
   * \exp\left(-\frac{(\log(x)-\mu)^2}{2\sigma^2}\right)
   * \f]
   *
   * For random effects, the implementation omits the
   * \f$-\log(x)\f$ term from the log-density above.
   *
   * where: 
   * \f$x\f$ is the input,
   * \f$\mu\f$ is the mean of the distribution of \f$\mathrm{ln(x)}\f$
   * \f$\sigma\f$ is the standard deviation of \f$\mathrm{ln}(x)\f$.
   *
   * @par Assumptions
   * The log of \f$x\f$ follows a normal distribution with mean \f$\mu\f$
   * and standard deviation \f$\sigma\f$, resulting in a right-skewed
   * lognormal distribution.
   * \f$x > 0\f$, since \f$\log(x)\f$ is evaluated within the distribution.
   * \f$\sigma > 0\f$.
   * The dimensions of \f$\mu\f$ and \f$\sigma\f$ must either be scalar
   * or match the dimensions of \f$x\f$.
   *
   * @details FIMS stores the logarithm of \f$\sigma\f$ in `log_sd`
   * and takes its exponential when evaluating the distribution.
   * For data inputs, values equal to `na_value` are skipped and
   * contribute zero to the total log-likelihood.
   *
   */
  virtual const Type evaluate() {
    // set vector size based on input type (prior, process, or data)
    size_t n_x = this->get_n_x();
    // get expected value vector size
    size_t n_expected = this->get_n_expected();
    // setup vector for recording the log probability density function values
    this->lpdf_vec.resize(n_x);
    std::fill(this->lpdf_vec.begin(), this->lpdf_vec.end(),
              static_cast<Type>(0));
    this->lpdf = static_cast<Type>(0);

    // Dimension checks
    // TODO: fix dimension check as expected values no longer used for data
    if (n_x != n_expected) {
      if (n_expected == 1) {
        n_expected = n_x;
      } else if (n_x > n_expected) {
        n_x = n_expected;
      }
    }

    if (this->log_sd.size() > 1 && n_x != this->log_sd.size()) {
      throw std::invalid_argument(
          "LognormalLPDF::Vector index out of bounds. The size of observed "
          "data does not equal the size of the log_sd vector. The observed "
          "data vector is of size " +
          std::to_string(n_x) + " and the log_sd vector is of size " +
          std::to_string(this->log_sd.size()));
    }

    for (size_t i = 0; i < n_x; i++) {
#ifdef TMB_MODEL
      if (this->input_type == "data") {
        // if data, check if there are any NA values and skip lpdf calculation
        // https://doi.org/10.1016/j.fishres.2015.12.002 for the use of
        // lognormal constant
        if (this->get_observed(i) != this->data_observed_values->na_value) {
          this->lpdf_vec[i] =
              dnorm(log(this->get_observed(i)), this->get_expected(i),
                    fims_math::exp(log_sd.get_force_scalar(i)), true) -
              log(this->get_observed(i));
        } else {
          this->lpdf_vec[i] = 0;
        }
      } else {
        if (this->input_type == "random_effects") {
          // if random effects, no lognormal constant needs to be applied
          this->lpdf_vec[i] =
              dnorm(log(this->get_observed(i)), this->get_expected(i),
                    fims_math::exp(log_sd.get_force_scalar(i)), true);
        } else {
          this->lpdf_vec[i] =
              dnorm(log(this->get_observed(i)), this->get_expected(i),
                    fims_math::exp(log_sd.get_force_scalar(i)), true) -
              log(this->get_observed(i));
        }
      }

      this->lpdf += this->lpdf_vec[i];
      if (this->simulate_flag) {
        FIMS_SIMULATE_F(this->of) {  // preprocessor definition in interface.hpp
                                     // this simulates data that is mean biased
          if (this->input_type == "data") {
            this->data_observed_values->at(i) = fims_math::exp(
                rnorm(this->get_expected(i),
                      fims_math::exp(log_sd.get_force_scalar(i))));
          }
          if (this->input_type == "random_effects") {
            (*this->re)[i] = fims_math::exp(
                rnorm(this->get_expected(i),
                      fims_math::exp(log_sd.get_force_scalar(i))));
          }
          if (this->input_type == "prior") {
            (*(this->priors[i]))[0] = fims_math::exp(
                rnorm(this->get_expected(i),
                      fims_math::exp(log_sd.get_force_scalar(i))));
          }
        }
      }
#endif
    }
#ifdef TMB_MODEL
    vector<Type> lognormal_observed_values = this->observed_values.to_tmb();
    //  FIMS_REPORT_F(lognormal_observed_values, this->of);
#endif
    return (this->lpdf);
  }
};
}  // namespace fims_distributions
#endif
