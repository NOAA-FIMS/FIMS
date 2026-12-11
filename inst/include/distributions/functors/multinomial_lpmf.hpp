/**
 * @file multinomial_lpmf.hpp
 * @brief Implements the MultinomialLPMF distribution functor used by FIMS to
 * evaluate the observation-level and total log-likelihood contributions under
 * a multinomial error model for data, priors, and random effects.
 * @copyright This file is part of the NOAA, National Marine Fisheries Service
 * Fisheries Integrated Modeling System project. See LICENSE in the source
 * folder for reuse information.
 */
#ifndef MULTINOMIAL_LPMF
#define MULTINOMIAL_LPMF

#include "density_components_base.hpp"
#include "../../common/fims_vector.hpp"

namespace fims_distributions {
/**
 * @copybrief multinomial_lpmf.hpp
 *
 * @details This implementation relies on [TMB's R-style `dmultinom()`
 * utility]( https://kaskr.github.io/adcomp/group__R__style__distribution.html)
 * to compute row-wise multinomial log-probability mass contributions from
 * observed counts (`x_vector`) and expected proportions (`prob_vector`).
 * Specifically, when evaluating the multinomial likelihood, observations are
 * passed to `dmultinom(..., give_log = true)`.
 *
 * For `data` input, if any element in a row is equal to `na_value`, the entire
 * row is skipped and contributes zero to the objective. Contributions are
 * stored in `lpdf_vec`, which has one element per bin. Each bin of a row holds
 * the row's log-probability mass divided by the number of bins, so the sum of
 * `lpdf_vec` equals `lpdf`, and every element of a skipped row stays zero. The
 * summed total is returned by `evaluate()` and stored in `lpdf`.
 *
 * Row observations could be counts of each age for a given time step, where
 * additional time steps would be additional rows. Thus, columns are bins.
 *
 * Before the row is evaluated, `offset_expected` (\f$c_e\f$) is added to each
 * expected proportion and `offset_observed` (\f$c_o\f$) to each observed
 * proportion, and both are rescaled. With \f$K\f$ bins and a row sample size
 * of \f$n = \sum_k x_k\f$:
 * \f[
 * \tilde{p}_{k} = \frac{p_{k} + c_e}{1 + Kc_e}, \qquad
 * \tilde{x}_{k} = \frac{x_{k} + c_o n}{1 + Kc_o}.
 * \f]
 * Expected proportions in a row sum to 1, so \f$\tilde{p}\f$ also sums to 1,
 * and \f$\tilde{x}\f$ sums to \f$n\f$. Without an expected offset, a bin with
 * an expected proportion of 0 makes the row, and the objective, NaN or
 * infinite. When the 2 offsets are equal, the observed proportions are still
 * the best fit. Reported observed and expected values do not include the
 * offsets.
 */
template <typename Type>
struct MultinomialLPMF : public DensityComponentBase<Type> {
  /**
   * @brief Dimensions of the number of rows and columns of the multivariate
   * dataset.
   */
  fims::Vector<size_t> dims;

  /** @brief Constant added to each expected proportion, 1e-5 by default. */
  Type offset_expected = static_cast<Type>(1e-5);

  /** @brief Constant added to each observed proportion, 1e-5 by default. */
  Type offset_observed = static_cast<Type>(1e-5);

  /** @brief Constructor.
   */
  MultinomialLPMF() : DensityComponentBase<Type>() {}

  /** @brief Destructor.
   */
  virtual ~MultinomialLPMF() {}

  /**
   * @brief Evaluates the log of the multinomial probability mass function.
   *
   * \f[
   * \log f(\underline{y}) = \log(n!)
   * - \sum^{k}_{i=1}\log(y_{i}!)
   * + \sum^{k}_{i=1}y_{i}\log(p_{i})
   * \f]
   *
   * and the multinomial probability mass function is:
   * \f[
   * f(\underline{y}) = \frac{n!}{y_{1}!...
   * y_{k}!}p^{y_{1}}_{1}...p^{y_{k}}_{k}
   * \f]
   *
   * where:
   *
   * \f$k\f$ is the number of categories,
   * \f$n\f$ is the sample size,
   * \f$y\f$ is a vector of counts of length \f$k\f$.
   * For data inputs, if there is an `na_value` in the vector, the entire
   * row is skipped and contributes zero to the total log-likelihood.
   * \f$p\f$ is a non-negative vector of length \f$k\f$, specifying the
   * probabilities for the categories, which must sum to 1.
   * Expected age and length compositions are normalized by the model
   * before being passed to this distribution.
   *
   * @par Assumptions
   * For a true multinomial probability mass function, \f$y\f$ contains
   * non-negative integer counts from independent trials with the same
   * category probabilities. Each trial belongs to exactly one category.
   * The total sample size, \f$n\f$, is calculated internally by summing
   * over inputs, \f$n = \sum^{k}_{i=1}y_{i}\f$.
   * \f$\mu_{i}\f$ is the mean of \f$y_{i}\f$ and is equal to \f$np_{i}\f$.
   * \f$\sigma^{2}_{i}\f$ is the variance of \f$y_{i}\f$ and is equal to
   * \f$np_{i}(1-p_{i})\f$.
   *
   * @details TMB allows non-integer values in \f$y\f$ by using gamma
   * functions in place of factorials. The resulting expression is a
   * pseudo-likelihood rather than a true discrete probability mass function.
   * Zero category probabilities can produce undefined numerical results
   * in the current implementation, even when the corresponding count is zero.
   * Each equation describes one row; `evaluate()` returns the sum of
   * row log-probability contributions.
   */
  virtual const Type evaluate() {
    // set dims using data_observed_values if no user input
    size_t n_vals = 1;
    if (dims.size() != 2) {
      dims.resize(this->data_observed_values->get_dimension_vector().size());
      for (size_t i = 0;
           i < this->data_observed_values->get_dimension_vector().size(); ++i) {
        dims[i] = this->data_observed_values->get_dimension_vector()[i];
        n_vals *= dims[i];
      }
    } else {
      n_vals = dims[0] * dims[1];
    }

    // setup vector for recording the log probability density function values
    this->lpdf = static_cast<Type>(0.0); /**< total log probability mass
                                           contribution of the distribution */
    this->lpdf_vec.resize(n_vals);
    std::fill(this->lpdf_vec.begin(), this->lpdf_vec.end(), 0);
    size_t lpdf_vec_idx = 0; /**< index for lpdf_vec vector */
    // Dimension checks
    if (this->input_type == "data") {
      if (this->data_expected_values) {
        if (n_vals != this->data_expected_values->size()) {
          throw std::invalid_argument(
              "MultinomialLPDF: Vector index out of bounds. The dimension of "
              "the "
              "number of rows times the number of columns is of size " +
              std::to_string(n_vals) + " and the expected vector is of size " +
              std::to_string(this->data_expected_values->size()));
        }
      }
    } else {
      if (n_vals != this->observed_values.size()) {
        throw std::invalid_argument(
            "MultinomialLPDF: Vector index out of bounds. The dimension of the "
            "number of  rows times the number of columns is of size " +
            std::to_string(n_vals) + " and the observed vector is of size " +
            std::to_string(this->observed_values.size()));
      }
      if (this->observed_values.size() != this->expected_values.size()) {
        throw std::invalid_argument(
            "MultinomialLPDF: Vector index out of bounds. The dimension of the "
            "observed vector of size " +
            std::to_string(this->observed_values.size()) +
            " and the expected vector is of size " +
            std::to_string(this->expected_values.size()));
      }
    }

    for (size_t i = 0; i < dims[0]; i++) {
      // for each row, create new observed_values and prob vectors
      fims::Vector<Type> observed_values_vector;
      fims::Vector<Type> prob_vector;
      observed_values_vector.resize(n_vals / dims[0]);
      prob_vector.resize(n_vals / dims[0]);

      // Skips the entire row if any values are NA
      bool containsNA = false;

#ifdef TMB_MODEL
      for (size_t j = 0; j < n_vals / dims[0]; j++) {
        if (this->input_type == "data") {
          // if data, check if there are any NA values and skip lpdf calculation
          // for entire row if there are
          if (this->get_observed(static_cast<size_t>(i),
                                 static_cast<size_t>(j)) ==
              this->data_observed_values->na_value) {
            containsNA = true;
            break;
          }
          if (!containsNA) {
            size_t idx = (i * (n_vals / dims[0])) + j;
            observed_values_vector[j] = this->get_observed(i, j);
            prob_vector[j] = this->get_expected(idx);
          }
        } else {
          // if not data (i.e. prior or process), use observed_values vector
          // instead of data_observed_values
          size_t idx = (i * (n_vals / dims[0])) + j;
          observed_values_vector[j] = this->get_observed(idx);
          prob_vector[j] = this->get_expected(idx);
        }
      }

      if (!containsNA) {
        // Dividing by 1 + K * offset keeps the expected row summing to 1 and
        // the observed row summing to its sample size.
        const Type n_bins = static_cast<Type>(n_vals / dims[0]);
        Type sample_size = static_cast<Type>(0.0);
        for (size_t j = 0; j < n_vals / dims[0]; j++) {
          sample_size += observed_values_vector[j];
        }
        const Type expected_scale =
            static_cast<Type>(1.0) + n_bins * this->offset_expected;
        const Type observed_scale =
            static_cast<Type>(1.0) + n_bins * this->offset_observed;
        for (size_t j = 0; j < n_vals / dims[0]; j++) {
          prob_vector[j] =
              (prob_vector[j] + this->offset_expected) / expected_scale;
          observed_values_vector[j] = (observed_values_vector[j] +
                                       this->offset_observed * sample_size) /
                                      observed_scale;
        }
        Type row_lpmf = dmultinom(observed_values_vector.to_tmb(),
                                  prob_vector.to_tmb(), true);
        // The row log-probability mass has no unique split across bins because
        // the log(n!) term belongs to the whole row. Each bin reports an equal
        // share so that summing lpdf_vec over a composition counts each row
        // once.
        std::fill(this->lpdf_vec.begin() + lpdf_vec_idx,
                  this->lpdf_vec.begin() + lpdf_vec_idx + n_vals / dims[0],
                  row_lpmf / static_cast<Type>(n_vals / dims[0]));

        this->lpdf += row_lpmf;
      }
      lpdf_vec_idx += n_vals / dims[0];
/*
if (this->simulate_flag)
{
    FIMS_SIMULATE_F(this->of)
    {
        fims::Vector<Type> sim_observed;
        sim_observed.resize(n_vals/dims[0]);
        sim_observed = rmultinom(prob_vector);
        sim_observed.resize(this->observed_values.size());
        for (size_t j = 0; j < n_vals/dims[0]; j++)
        {
            idx = (i * (n_vals/dims[0])) + j;
            this->observed_values[idx] = sim_observed[j];
        }
    }
}
*/
#endif
    }

#ifdef TMB_MODEL
#endif
    return (this->lpdf);
  }
};
}  // namespace fims_distributions
#endif
