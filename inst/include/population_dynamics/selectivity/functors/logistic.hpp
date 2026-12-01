/**
 * @file logistic.hpp
 * @brief Declares the LogisticSelectivity class which implements the logistic
 * function from fims_math in the selectivity module.
 * @copyright This file is part of the NOAA, National Marine Fisheries Service
 * Fisheries Integrated Modeling System project. See LICENSE in the source
 * folder for reuse information.
 */
#ifndef POPULATION_DYNAMICS_SELECTIVITY_LOGISTIC_HPP
#define POPULATION_DYNAMICS_SELECTIVITY_LOGISTIC_HPP

#include "common/fims_math.hpp"
#include "common/fims_vector.hpp"
#include "selectivity_base.hpp"

namespace fims_popdy {

/**
 *  @brief Calculates relative selectivity as a logistic function of age
 *
 * \f[
 *  S(x) = \frac{1}{1 + \exp[-k(x-x_{50})]}
 * \f]
 *  
 * where:
 * - \f$S(x)\f$ is dimensionless relative selectivity.
 * - \f$x\f$ is the age being evaluated.
 * - \f$x_{50}\f$ is the age where selectivity equals 0.5
 *  (`inflection_point`).
 * - \f$k\f$ is the slope coefficient (`slope`), in inverse age units.
 * 
 * The selectivity curve can be either ascending or descending depending on
 * the sign of the slope parameter:
 * - Positive slope: ascending curve (selectivity increases from 0 to 1)
 * - Negative slope: descending curve (selectivity decreases from 1 to 0)
 *  A zero slope gives constant selectivity of 0.5.
 * 
 * @par Assumptions 
 * The increasing selectivity interpretation assumes a positive slope.
 * The input and midpoint must use consistent units.
 */
template <typename Type>
struct LogisticSelectivity : public SelectivityBase<Type> {
  fims::Vector<Type>
      /**
       * @brief The age at which 50% of fish are selected for models that start
       * at age zero and each age bin represents one year.
       * @details The 50% quantile of the value of the quantity of interest (x).
       */
      inflection_point;
  /**
   * @brief How quickly selectivity changes with age around the inflection
   * point, per year of age. Larger absolute values give a steeper, more
   * knife-edge curve; negative values give a curve that declines with age.
   */
  fims::Vector<Type> slope;

  LogisticSelectivity() : SelectivityBase<Type>() {}

  virtual ~LogisticSelectivity() {}

  /**
   * @brief Calculates relative selectivity at the supplied age.
   * @param x The independent variable in the logistic function (e.g., age or
   * size in selectivity).
   * @return Dimensionless relative selectivity
   */
  virtual const Type evaluate(const Type &x) {
    return fims_math::logistic<Type>(inflection_point[0], slope[0], x);
  }

  /**
   * @copydoc LogisticSelectivity::evaluate(const Type &x)
   * @param pos Zero-based parameter position, e.g., which model year.
   * A single-element parameter vector reuses its value at every position.
   * For a longer vector, the specified position is used; an out-of-bounds
   * position raises an error.
   */
  virtual const Type evaluate(const Type &x, size_t pos) {
    return fims_math::logistic<Type>(inflection_point.get_force_scalar(pos),
                                     slope.get_force_scalar(pos), x);
  }
};

}  // namespace fims_popdy

#endif /* POPULATION_DYNAMICS_SELECTIVITY_LOGISTIC_HPP */
