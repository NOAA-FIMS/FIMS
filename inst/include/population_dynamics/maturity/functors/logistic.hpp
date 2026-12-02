/**
 * @file logistic.hpp
 * @brief Defines the LogisticMaturity class, which inherits from the
 * MaturityBase class.
 * @copyright This file is part of the NOAA, National Marine Fisheries Service
 * Fisheries Integrated Modeling System project. See LICENSE in the source
 * folder for reuse information.
 *
 */
#ifndef POPULATION_DYNAMICS_MATURITY_LOGISTIC_HPP
#define POPULATION_DYNAMICS_MATURITY_LOGISTIC_HPP

#include "common/fims_math.hpp"
#include "common/fims_vector.hpp"
#include "maturity_base.hpp"

namespace fims_popdy {

/**
 *  @brief Calculates logistic age-based maturity.
 *
 * \f[
 * \frac{1.0}{ 1.0 + \exp(-1.0 * slope_t (x - {inflection\_point}_t))}
 * \f]
 *
 * where:
 * - \f$x\f$ is the age being evaluated.
 * - \f$t\f$ is the index or position, if relevant, e.g., time.
 * - \f${inflection\_point}_t\f$ is the age at which 50% of fish
 *   are mature (`inflection_point`).
 * - \f$slope_t\f$ is the slope coefficient (`slope`), in inverse age units.
 *
 * @par Assumptions
 * The increasing maturity interpretation assumes a positive slope.
 * The input age and inflection point must use consistent units.
 */
template <typename Type>
struct LogisticMaturity : public MaturityBase<Type> {
  /**
   * @brief The age at which 50% of fish are mature.
   */
  fims::Vector<Type> inflection_point;
  /**
   * @brief How quickly the proportion mature changes with age around the
   * inflection point, per year of age. Larger absolute values give a steeper,
   * more knife-edge maturity curve.
   */
  fims::Vector<Type> slope;

  LogisticMaturity() : MaturityBase<Type>() {}

  /**
   * @brief Method of the logistic maturity class that implements the
   * logistic function from FIMS math.
   *
   * @copydetails MaturityBase::evaluate(const Type&)
   */

  virtual const Type evaluate(const Type& x) {
    return fims_math::logistic<Type>(inflection_point[0], slope[0], x);
  }

  /**
   * @brief @copybrief evaluate(const Type&)
   * @copydetails MaturityBase::evaluate(const Type&, size_t)
   */
  virtual const Type evaluate(const Type& x, size_t pos) {
    return fims_math::logistic<Type>(inflection_point.get_force_scalar(pos),
                                     slope.get_force_scalar(pos), x);
  }
};

}  // namespace fims_popdy

#endif /* POPULATION_DYNAMICS_MATURITY_LOGISTIC_HPP */
