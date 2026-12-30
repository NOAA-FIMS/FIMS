/**
 * @file fims_math.hpp
 * @brief A collection of mathematical functions used in FIMS.
 * @copyright This file is part of the NOAA, National Marine Fisheries Service
 * Fisheries Integrated Modeling System project. See LICENSE in the source
 * folder for reuse information.
 */
#ifndef FIMS_MATH_HPP
#define FIMS_MATH_HPP

// note: this is modeling platform specific, must be controlled by
// preprocessing macros
#include <cmath>
#include <random>
#include <sstream>

#include "../interface/interface.hpp"
#include "fims_vector.hpp"
#include "def.hpp"

namespace fims_math {
#ifdef STD_LIB

/**
 * @brief The exponential function.
 *
 * @param x value to exponentiate. Please use fims_math::exp<double>(x) if x is
 * an integer.
 * @return the exponentiated value
 */
template <class Type>
inline const Type exp(const Type &x) {
  return std::exp(x);
}

/**
 * @brief Select a value according to whether left is less than right.
 */
template <class Type>
inline Type cond_exp_lt(const Type &left, const Type &right,
                        const Type &if_true, const Type &if_false) {
  return left < right ? if_true : if_false;
}

/**
 * @brief The natural log function (base e)
 * @param x the value to take the log of. Please use fims_math::log<double>(x)
 * if x is an integer.
 * @return
 */
template <class Type>
inline const Type log(const Type &x) {
  return std::log(x);
}

template <class Type>
inline const Type cos(const Type &x) {
  return std::cos(x);
}

template <class Type>
inline const Type sqrt(const Type &x) {
  return std::sqrt(x);
}

template <class Type>
inline const Type pow(const Type &x, const Type &y) {
  return std::pow(x, y);
}

template <class Type>
inline const Type lgamma(const Type &x) {
  return std::lgamma(x);
}

inline double Value(const double &x) { return x; }

/**
 * @brief The cumulative distribution function of the normal distribution.
 *
 * @param x The value at which to evaluate the cumulative probability.
 * @param mean The mean of the normal distribution.
 * @param sd The standard deviation of the normal distribution.
 * @return The probability that a normal random variable with the given mean
 * and standard deviation is less than or equal to x.
 */
template <class Type>
inline const Type pnorm(const Type &x, const Type &mean, const Type &sd) {
  const double z = static_cast<double>(x - mean) /
                   (static_cast<double>(sd) * std::sqrt(2.0));
  return static_cast<Type>(0.5 * (1.0 + std::erf(z)));
}

#endif

#ifdef TMB_MODEL

inline double Value(const TMBAD_FIMS_TYPE &x) { return x.Value(); }

inline double Value(const double &x) { return x; }

// Add the following line to CMakeLists.txt to enable documentation of TMB_MODEL
// in doxygen or none of the following is rendered.
// set(DOXYGEN_PREDEFINED "TMB_MODEL=1" "ENABLE_TMB_CODE")

/**
 * @brief The exponential function for a TMB model. The function specifically
 * uses std::exp, defined in cmath header, instead of ::exp because the
 * standard library function works with TMBad library, which is designed to
 * recognize and apply its automatic differentiation capabilities to functions
 * from the standard library. Also note that this function cannot be tested
 * using the compilation flag -DTMB_MODEL through CMake and Google Test.
 * @param x The value to exponentiate. Please use fims_math::exp<double>(x) if
 * x is an integer.
 * @return The exponentiated value of x.
 */
template <class Type>
inline const Type exp(const Type &x) {
  // use std::exp for double type, look for TMB version of exp if AD type
  using std::exp;
  return exp(x);
}

/**
 * @brief Select a value using a condition evaluated during AD playback.
 */
template <class Type>
inline Type cond_exp_lt(const Type &left, const Type &right,
                        const Type &if_true, const Type &if_false) {
  return TMBad::CondExpLt(left, right, if_true, if_false);
}

/**
 * @brief The natural log function (base e) for a TMB model. The function
 * specifically uses std::log, defined in cmath header, instead of ::log
 * because the standard library function works with TMBad library, which is
 * designed to recognize and apply its automatic differentiation capabilities
 * to functions from the standard library. Also note that this function cannot
 * be tested using the compilation flag -DTMB_MODEL through CMake and Google
 * Test.
 * @param x The value to log. Please use fims_math::log<double>(x) if x is an
 * integer.
 * @return The natural log of x.
 */
template <class Type>
inline const Type log(const Type &x) {
  // use std::log for double type, look for TMB version of log if AD type
  using std::log;
  return log(x);
}

/**
 * @brief The cosine of an angle function for a TMB model. The function
 * specifically uses std::cos, defined in cmath header, instead of ::cos
 * because the standard library function works with TMBad library, which is
 * designed to recognize and apply its automatic differentiation capabilities
 * to functions from the standard library. Also note that this function cannot
 * be tested using the compilation flag -DTMB_MODEL through CMake and Google
 * Test.
 * @param x The value to take the cosine of. Please use
 * fims_math::cos<double>(x) if x is an integer.
 * @return The cosine of the angle x.
 */
template <class Type>
inline const Type cos(const Type &x) {
  // use std::cos for double type, look for TMB version of cos if AD type
  using std::cos;
  return cos(x);
}

/**
 * @brief The square root function for a TMB model. The function specifically
 * uses std::sqrt, defined in cmath header, instead of ::sqrt because the
 * standard library function works with TMBad library, which is designed to
 * recognize and apply its automatic differentiation capabilities to functions
 * from the standard library. Also note that this function cannot be tested
 * using the compilation flag -DTMB_MODEL through CMake and Google Test.
 * @param x The value to take the square root of. Please use
 * fims_math::sqrt<double>(x) if x is an integer.
 * @return The square root of x.
 */
template <class Type>
inline const Type sqrt(const Type &x) {
  // use std::std for double type, look for TMB version of std if AD type
  using std::sqrt;
  return sqrt(x);
}

/**
 * @brief The power function for a TMB model. The function specifically uses
 * std::pow, defined in cmath header, instead of ::pow because the standard
 * library function works with TMBad library, which is designed to recognize
 * and apply its automatic differentiation capabilities to functions from the
 * standard library. Also note that this function cannot be tested using the
 * compilation flag -DTMB_MODEL through CMake and Google Test.
 * @param x The value to take the power of. Please use
 * fims_math::pow<double>(x) if x is an integer.
 * @param y The exponent to raise x to.
 * @return The power of x.
 */
template <class Type>
inline const Type pow(const Type &x, const Type &y) {
  // use std::pow for double type, look for TMB version of pow if AD type
  using std::pow;
  return pow(x, y);
}

/**
 * @brief Computes the natural logarithm of the absolute value of the [gamma
 * function](https://en.wikipedia.org/wiki/Gamma_function) of x for a TMB
 * model. The function specifically uses std::lgamma, defined in cmath header,
 * instead of ::lgamma because the standard library function works with TMBad
 * library, which is designed to recognize and apply its automatic
 * differentiation capabilities to functions from the standard library. Also
 * note that this function cannot be tested using the compilation flag
 * -DTMB_MODEL through CMake and Google Test.
 * @param x The value to take the natural logarithm of the absolute value of
 * the gamma function of. Please use fims_math::lgamma<double>(x) if x is an
 * integer.
 * @return The natural logarithm of the absolute value of the gamma function of
 * x.
 */
template <class Type>
inline const Type lgamma(const Type &x) {
  // use std::lgamma for double type, look for TMB version of lgamma if AD type
  return ::lgamma(x);
}

/**
 * @copydoc pnorm
 */
template <class Type>
inline const Type pnorm(const Type &x, const Type &mean, const Type &sd) {
  // Use :: to call TMB's global pnorm; an unqualified call recurses into this
  // wrapper and can hang CreateTMBModel() when growth uses normal
  // probabilities.
  return ::pnorm(x, mean, sd);
}

#endif

/**
 * @brief The general logistic function
 *
 * @details
 * The logistic function can range from zero to one or one to zero, depending on
 * the slope parameter, but it is not normalized to force values to reach those
 * ranges.
 *
 * \f[
 * \frac{1.0}{ 1.0 + \exp(-1.0 * slope (x - inflection\_point))}
 * \f]
 *
 * @param inflection_point the inflection point of the logistic function
 * @param slope the slope of the logistic function. A positive slope results in
 * an ascending logistic curve (0 to 1), while a negative slope results in a
 * descending logistic curve (1 to 0).
 * @param x the index the logistic function should be evaluated at
 * @return
 */
template <class Type>
inline const Type logistic(const Type &inflection_point, const Type &slope,
                           const Type &x) {
  return static_cast<Type>(1.0) /
         (static_cast<Type>(1.0) +
          exp(Type(-1.0) * slope * (x - inflection_point)));
}

/**
 * @brief A logit function for bounding of parameters
 *
 * \f[
 * -\mathrm{log}(b-x) + \mathrm{log}(x-a)
 * \f]
 * @param a lower bound
 * @param b upper bound
 * @param x the parameter in bounded space
 * @return the parameter in real space
 *
 */
template <class Type>
inline const Type logit(const Type &a, const Type &b, const Type &x) {
  return -fims_math::log(b - x) + fims_math::log(x - a);
}

/**
 * @brief An inverse logit function for bounding of parameters
 *
 * \f[
 * a+\frac{b-a}{1+\mathrm{exp}(-\mathrm{logit}(x))}
 * \f]
 * @param a lower bound
 * @param b upper bound
 * @param logit_x the parameter in real space
 * @return the parameter in bounded space
 *
 */
template <class Type>
inline const Type inv_logit(const Type &a, const Type &b, const Type &logit_x) {
  return a + (b - a) / (static_cast<Type>(1.0) + fims_math::exp(-logit_x));
}

/**
 * @brief The general double logistic function
 *
 * \f[
 * \frac{1.0}{ 1.0 + \exp(-1.0 * slope_{asc} (x - inflection\_point_{asc}))}
 * \frac{1.0}{ 1.0 + \exp(slope_{desc} (x - inflection\_point_{desc}))}
 * \f]
 *
 * The descending limb is written as \f$1 / (1 + \exp(z))\f$, with
 * \f$ z = slope_{desc} (x - inflection\_point_{desc}) \f$, so it stays above 0
 * in double precision until \f$ \exp(z) \f$ overflows.
 *
 * @param inflection_point_asc the inflection point of the ascending limb of the
 * double logistic function
 * @param slope_asc the slope of the ascending limb of the double logistic
 * function
 * @param inflection_point_desc the inflection point of the descending limb of
 * the double logistic function, where inflection_point_desc >
 * inflection_point_asc
 * @param slope_desc the slope of the descending limb of the double logistic
 * function
 * @param x the index the logistic function should be evaluated at
 * @return
 */

template <class Type>
inline const Type double_logistic(const Type &inflection_point_asc,
                                  const Type &slope_asc,
                                  const Type &inflection_point_desc,
                                  const Type &slope_desc, const Type &x) {
  return (static_cast<Type>(1.0)) /
         (static_cast<Type>(1.0) +
          exp(Type(-1.0) * slope_asc * (x - inflection_point_asc))) *
         (static_cast<Type>(1.0) /
          (static_cast<Type>(1.0) +
           exp(slope_desc * (x - inflection_point_desc))));
}

/**
 *
 * Used when x could evaluate to zero, which will result in a NaN for
 * derivative values.
 *
 * Evaluates:
 *
 * \f$ (x^2+C)^.5 \f$
 *
 * The result is never below \f$ \sqrt{C} \f$, so ad_fabs(0) is about 0.0032
 * with the default C.
 *
 * @param x value to keep positive
 * @param C A positive constant that sets how smooth the result is. Default
 * is 1e-5.
 * @return A smooth approximation of the absolute value of x.
 * @throws std::invalid_argument if C is not greater than 0.
 */
template <class Type>
const Type ad_fabs(const Type &x, Type C = 1e-5) {
  // C = 0 gives the exact |x|, which has a NaN derivative at x = 0. C < 0
  // gives NaN when |x| is small. C is a fixed setting, not an estimated
  // value, so checking it once when TMB records the tape is enough.
  if (fims_math::Value(C) <= 0.0) {
    throw std::invalid_argument("fims_math::ad_fabs: C is " +
                                fims::to_string(fims_math::Value(C)) +
                                ", which is not greater than 0.");
  }
  return sqrt((x * x) + C);
}

/**
 *
 * Returns the minimum between a and b in a continuous manner using:
 *
 * (a + b - fims_math::ad_fabs(a - b, C))*.5;
 * Reference: \ref fims_math::ad_fabs()
 *
 * The result is never above the true minimum. The error is largest,
 * \f$ \sqrt{C} / 2 \f$, when a = b. It is about \f$ C / (4|a - b|) \f$ when
 * \f$ |a - b| \f$ is much larger than \f$ \sqrt{C} \f$. Use a smaller C when
 * a and b can be close.
 *
 * @param a The first value.
 * @param b The second value.
 * @param C A positive constant that sets how smooth the result is. A smaller
 * C gives a smaller error but a sharper bend at a = b. Default is 1e-5.
 * @return A smooth approximation of the minimum of a and b.
 * @throws std::invalid_argument if C is not greater than 0.
 */

template <typename Type>
inline const Type ad_min(const Type &a, const Type &b, Type C = 1e-5) {
  return (a + b - fims_math::ad_fabs(a - b, C)) * static_cast<Type>(0.5);
}

/**
 * Returns the maximum between a and b in a continuous manner using:
 *
 * (a + b + fims_math::ad_fabs(a - b, C)) *.5;
 * Reference: \ref fims_math::ad_fabs()
 *
 * The result is never below the true maximum. The error is largest,
 * \f$ \sqrt{C} / 2 \f$, when a = b. It is about \f$ C / (4|a - b|) \f$ when
 * \f$ |a - b| \f$ is much larger than \f$ \sqrt{C} \f$. With the default C,
 * ad_max(x, 1e-8) is about 0.0016 at x = 0, not 1e-8, and is 2.4% above x
 * at x = 0.01. Use a smaller C when values near the floor matter.
 *
 * @param a The first value.
 * @param b The second value.
 * @param C A positive constant that sets how smooth the result is. A smaller
 * C gives a smaller error but a sharper bend at a = b. Default is 1e-5.
 * @return A smooth approximation of the maximum of a and b.
 * @throws std::invalid_argument if C is not greater than 0.
 */
template <typename Type>
inline const Type ad_max(const Type &a, const Type &b, Type C = 1e-5) {
  return (a + b + fims_math::ad_fabs(a - b, C)) * static_cast<Type>(.5);
}

/**
 * @brief Converts values at true age, proportions or expected numbers, to
 * values at observed age using an ageing error matrix.
 *
 * @details
 * Ageing error spreads fish of one true age across several observed ages, so
 * the expected composition of observed ages is
 *
 * \f[
 * p^{obs}_{a'} = \sum_{a} p_{a} E_{a,a'}
 * \f]
 *
 * where \f$ E_{a,a'} \f$ is the probability that a fish of true age \f$ a \f$
 * is read as age \f$ a' \f$. Each row of \f$ E \f$ sums to 1, so the total
 * is unchanged. The caller checks the length of `ageing_error`.
 *
 * @tparam Type The scalar type, a TMB AD type or double.
 * @param proportion_at_true_age Values at true age, 1 per model age.
 * @param ageing_error 1 matrix for all years or 1 per year, with true age as
 * rows and observed age varying fastest.
 * @param year Year index, used only when there is 1 matrix per year.
 * @return Values at observed age, 1 per model age.
 */
template <typename Type>
inline fims::Vector<Type> apply_ageing_error(
    const fims::Vector<Type> &proportion_at_true_age,
    const fims::Vector<Type> &ageing_error, size_t year = 0) {
  const size_t n_ages = proportion_at_true_age.size();
  const size_t matrix_size = n_ages * n_ages;
  const size_t matrix_offset =
      (ageing_error.size() == matrix_size) ? 0 : year * matrix_size;

  fims::Vector<Type> proportion_at_observed_age(n_ages, static_cast<Type>(0.0));
  for (size_t true_age = 0; true_age < n_ages; true_age++) {
    for (size_t observed_age = 0; observed_age < n_ages; observed_age++) {
      proportion_at_observed_age[observed_age] +=
          proportion_at_true_age[true_age] *
          ageing_error[matrix_offset + true_age * n_ages + observed_age];
    }
  }
  return proportion_at_observed_age;
}

/**
 * Sum elements of a vector
 *
 * @brief
 *
 * @param v A vector of constants.
 * @return A single numeric value.
 */
template <class T>
T sum(const std::vector<T> &v) {
  T ret = 0.0;
  for (size_t i = 0; i < v.size(); i++) {
    ret += v[i];
  }
  return ret;
}

/**
 * Sum elements of a vector
 *
 * @brief
 *
 * @param v A vector of constants.
 * @return A single numeric value.
 */
template <class T>
T sum(const fims::Vector<T> &v) {
  T ret = 0.0;
  for (size_t i = 0; i < v.size(); i++) {
    ret += v[i];
  }
  return ret;
}

/**
 * @brief Dirichlet-multinomial probability mass function (linear
 * parameterization).
 *
 * Calculates the log-probability of the Dirichlet-multinomial distribution
 * using the linear parameterization (theta) as in Fisch et al (2021)
 * \cite fishres:Fisch:2021:ALF. Let
 * \f$ n = \sum x_i \f$ be the total count and \f$ \alpha_i = \theta n p_i \f$
 * be the category-specific precision. The log-likelihood is:
 * \f[
 * \begin{aligned}
 * \ln \mathcal{L}(x \mid p, \theta) &= \ln \Gamma(n + 1) - \sum_{i} \ln
 * \Gamma(x_i + 1) \\
 * &\quad + \ln \Gamma(\theta n) - \ln \Gamma(n + \theta n) \\
 * &\quad + \sum_{i} \left[ \ln \Gamma(x_i + \theta n p_i) - \ln \Gamma(\theta n
 * p_i) \right]
 * \end{aligned}
 * \f]
 *
 * @param x Vector of observed counts for each category.
 * @param p Vector of predicted probabilities for each category (must sum to 1).
 * @param theta The linear overdispersion parameter (theta > 0).
 * @param give_log Integer flag; if 1, returns log-probability, else raw
 * probability. The default is 0, providing the raw probability.
 * @return The log-likelihood or likelihood scalar.
 */

template <typename Type>
inline const Type ddirichlet_multinom(const fims::Vector<Type> &x,
                                      const fims::Vector<Type> &p,
                                      const Type &theta, int give_log = 0) {
  Type n = fims_math::sum(x);
  Type theta_n = theta * n;

  // 1. Base Multinomial combinatorial term: log(n!) = lgamma(n + 1)
  Type log_like = fims_math::lgamma(n + static_cast<Type>(1.0));

  // 2. Dirichlet base precision terms: log(Gamma(theta*n)) - log(Gamma(n +
  // theta*n))
  log_like += fims_math::lgamma(theta_n) - fims_math::lgamma(n + theta_n);

  // 3. Category-specific terms requiring a loop for compatibility
  for (size_t i = 0; i < x.size(); ++i) {
    // Calculate the category-specific precision alpha_i
    Type alpha_i = theta_n * p[i];
    Type x_i = x[i];

    // Subtract log(x_i!)
    log_like -= fims_math::lgamma(x_i + static_cast<Type>(1.0));

    // Add log(Gamma(x_i + alpha_i)) - log(Gamma(alpha_i))
    log_like += fims_math::lgamma(x_i + alpha_i) - fims_math::lgamma(alpha_i);
  }

  if (give_log) {
    return log_like;
  } else {
    return fims_math::exp(log_like);
  }
}

}  // namespace fims_math

#endif /* FIMS_MATH_HPP */
